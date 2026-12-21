# Delivery App - бэкенд на Go + веб-фронтенд

Учебное приложение доставки: REST API на Go (`net/http`, PostgreSQL, JWT, bcrypt)
и простая веб-страница входа/регистрации/личного кабинета в папке `web/`.

## Запуск на другом компьютере (с нуля)

Понадобятся: **Go 1.26.5+**, **PostgreSQL** (проверено на 18), **Git**.

1. Установите PostgreSQL (пароль пользователя `postgres` запомните) и Go.
   Проверьте, что команды доступны в терминале: `go version`, `psql --version`.
   Если `psql` не находится, используйте полный путь, например
   `C:\Program Files\PostgreSQL\18\bin\psql.exe`.

2. Скачайте проект:

   ```powershell
   git clone https://github.com/egorvitalich/delivery-app
   cd delivery-app
   ```

   Пока изменения из PR #2 не влиты в `main`, клонируйте ветку:
   `git clone -b feature/web-frontend https://github.com/egorvitalich/delivery-app`.

3. Создайте пустую базу `dostavka`:

   ```powershell
   createdb -U postgres dostavka
   ```

   (или в pgAdmin: правый клик по Databases -> Create -> Database -> `dostavka`).

4. Примените схему и миграцию (выполнять из корня проекта, пароль `postgres`
   спросят один раз или задайте `$env:PGPASSWORD="ваш_пароль"`):

   ```powershell
   psql -U postgres -d dostavka -f migrations\000_base_schema.sql
   psql -U postgres -d dostavka -f migrations\001_auth.sql
   ```

   `000_base_schema.sql` создаёт таблицы `users`, `customers`, `couriers`,
   `managers`, `orders` и т. д. с тестовыми данными, `001_auth.sql` добавляет
   `users.roles` и `application_info`, которые нужны бэкенду.

5. Создайте файл `internal/configs/.env` (скопируйте `.env.example` в
   `internal/configs\.env` и поправьте значения):

   ```
   DB_USER=postgres
   DB_PASSWORD=ваш_пароль_от_postgres
   DB_HOST=localhost
   DB_PORT=5432
   DB_NAME=dostavka
   SERVER_PORT=8080
   JWT_SECRET=случайная_строка_не_короче_32_символов
   JWT_TTL_HOURS=24
   ```

   Сгенерировать `JWT_SECRET` можно так:
   `[guid]::NewGuid().ToString('N') + [guid]::NewGuid().ToString('N')`.

6. Запустите сервер **из корня проекта** (папка `web` ищется относительно
   текущего каталога):

   ```powershell
   go run ./cmd/app
   ```

   В логе должно появиться `Подключено к БД` и `http://localhost:8080`.

7. Откройте в браузере <http://localhost:8080/> - страница сама обращается к API
   на том же адресе. Если открыть `web/index.html` отдельно (Live Server и т. п.),
   запросы пойдут на `http://localhost:8080`; другой адрес API можно задать
   параметром `?api=http://host:port`.

Если на другом компьютере уже есть база `dostavka` из курсовой работы, шаги
3-4 можно заменить одним применением `migrations\001_auth.sql`.

## API

| Метод | Путь | Доступ | Тело / заголовок | Ответ |
|---|---|---|---|---|
| GET | `/ping` | публичный | - | `pong` |
| GET | `/api/version` | публичный | - | `{"version": "..."}` |
| POST | `/api/register` | публичный | `email`, `password`, `username`, `name`, `second_name`, `role` | `{"token", "user_id", "roles"}` |
| POST | `/api/login` | публичный | `email`, `password` | `{"token", "user_id", "roles"}` |
| GET | `/api/me` | Bearer-токен | `Authorization: Bearer <JWT>` | данные пользователя без хеша пароля |

CORS включён (`Access-Control-Allow-Origin: *`, разрешены заголовки
`Content-Type`, `Authorization` и метод `OPTIONS`), поэтому фронтенд с другого
порта/домена тоже может обращаться к API.

## Как хранятся и проверяются пароли (bcrypt)

Пароль в базу **не сохраняется** и обратно не расшифровывается - хранится только
необратимый хеш в поле `users.password_hash` (`varchar(255)`).

- **Регистрация** (`internal/service/auth_service.go`):
  `bcrypt.GenerateFromPassword([]byte(req.Password), 12)`. Второй аргумент `12` -
  cost (сложность): 2^12 = 4096 раундов. Функция генерирует случайную соль
  (16 байт), считает хеш и возвращает строку вида
  `$2a$12$<соль><хеш>` (около 60 символов). Соль своя у каждого пароля, поэтому
  одинаковые пароли дают разные хеши. Готовый хеш пишется в `users.password_hash`.
- **Вход** (`AuthService.Login`): пользователь ищется по `email`
  (`GetByEmail` тянет `password_hash`), затем
  `bcrypt.CompareHashAndPassword(hash, []byte(req.Password))`. Функция берёт
  соль и cost из сохранённой строки, хеширует введённый пароль теми же
  параметрами и сравнивает результат за постоянное время (защита от timing-атак).
  При несовпадении возвращается `ErrInvalidCredentials` -> HTTP 401 с общим
  текстом `invalid credentials` (не раскрывается, неверен email или пароль).
- **Защита от утечки**: поле `PasswordHash` размечено тегом `json:"-"`, поэтому
  хеш никогда не попадает в JSON-ответы (`/api/register`, `/api/login`, `/api/me`).
- Ограничение bcrypt: учитываются только первые 72 байта пароля; это не
  шифрование, а односторонняя хеш-функция - восстановить пароль по хешу нельзя,
  можно только перебирать. Поэтому cost 12 выбран как компромисс между
  стойкостью к перебору и временем ответа сервера.
- После успешного входа/регистрации выдаётся JWT (HS256, срок жизни
  `JWT_TTL_HOURS`), который фронтенд кладёт в `localStorage` и отправляет в
  заголовке `Authorization: Bearer <token>`.

## Замечание по безопасности

`POST /api/register` принимает `role` от клиента, то есть любой может
зарегистрироваться менеджером или курьером. Для учебного проекта это удобно, но
в реальном приложении публичная регистрация должна создавать только `customer`,
а роли курьера/менеджера - назначаться администратором.
