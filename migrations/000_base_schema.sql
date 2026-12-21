-- База данных автоматизированной системы доставки еды (PostgreSQL 18)
-- Выполнять в Query Tool на заранее созданной пустой базе dostavka.

-- Перечислимый тип для вида транспорта курьера
CREATE TYPE transport_type AS ENUM ('пешком', 'велосипед', 'самокат', 'автомобиль');

-- Справочник статусов заказа (автоинкремент через serial, как в методичке)
CREATE TABLE order_statuses (
    status_id   serial PRIMARY KEY,
    status_name varchar(30) NOT NULL,
    CONSTRAINT order_statuses_name_key UNIQUE (status_name)
);

CREATE TABLE users (
    user_id       integer GENERATED ALWAYS AS IDENTITY,
    username      varchar(50)  NOT NULL,
    password_hash varchar(255) NOT NULL,
    email         varchar(100) NOT NULL,
    name          varchar(50)  NOT NULL,
    second_name   varchar(50)  NOT NULL,
    full_name     varchar(101) GENERATED ALWAYS AS (second_name || ' ' || name) STORED,
    CONSTRAINT users_pkey PRIMARY KEY (user_id),
    CONSTRAINT users_username_key UNIQUE (username),
    CONSTRAINT users_email_key UNIQUE (email),
    CONSTRAINT users_email_check CHECK (email LIKE '%_@_%._%')
);

CREATE TABLE restaurants (
    restaurant_id integer GENERATED ALWAYS AS IDENTITY,
    name          varchar(100) NOT NULL,
    email         varchar(100) NOT NULL,
    address       text         NOT NULL,
    phone_number  varchar(12)  NOT NULL,
    open_time     time         NOT NULL,
    close_time    time         NOT NULL,
    CONSTRAINT restaurants_pkey PRIMARY KEY (restaurant_id),
    CONSTRAINT restaurants_email_key UNIQUE (email),
    CONSTRAINT restaurants_phone_check CHECK (phone_number SIMILAR TO '\+7[0-9]{10}'),
    CONSTRAINT restaurants_time_check CHECK (open_time <> close_time)
);

CREATE TABLE customers (
    user_id     integer NOT NULL,
    card_number varchar(19),
    card_expiry date,
    CONSTRAINT customers_pkey PRIMARY KEY (user_id),
    CONSTRAINT fk_customer_user FOREIGN KEY (user_id) REFERENCES users (user_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT customers_card_check CHECK (card_number SIMILAR TO '[0-9]{16,19}')
);

CREATE TABLE customer_addresses (
    address_id integer GENERATED ALWAYS AS IDENTITY,
    user_id    integer NOT NULL,
    address    text    NOT NULL,
    CONSTRAINT customer_addresses_pkey PRIMARY KEY (address_id),
    CONSTRAINT fk_address_customer FOREIGN KEY (user_id) REFERENCES customers (user_id)
        ON UPDATE CASCADE ON DELETE CASCADE
);

CREATE TABLE couriers (
    user_id       integer        NOT NULL,
    restaurant_id integer        NOT NULL,
    transport     transport_type NOT NULL DEFAULT 'пешком',
    phone_number  varchar(12)    NOT NULL,
    CONSTRAINT couriers_pkey PRIMARY KEY (user_id),
    CONSTRAINT fk_courier_user FOREIGN KEY (user_id) REFERENCES users (user_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_courier_restaurant FOREIGN KEY (restaurant_id) REFERENCES restaurants (restaurant_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT couriers_phone_check CHECK (phone_number SIMILAR TO '\+7[0-9]{10}')
);

CREATE TABLE managers (
    user_id       integer     NOT NULL,
    restaurant_id integer     NOT NULL,
    phone_number  varchar(12) NOT NULL,
    CONSTRAINT managers_pkey PRIMARY KEY (user_id),
    CONSTRAINT fk_manager_user FOREIGN KEY (user_id) REFERENCES users (user_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_manager_restaurant FOREIGN KEY (restaurant_id) REFERENCES restaurants (restaurant_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT managers_phone_check CHECK (phone_number SIMILAR TO '\+7[0-9]{10}')
);

CREATE TABLE items (
    item_id       integer GENERATED ALWAYS AS IDENTITY,
    restaurant_id integer       NOT NULL,
    name          varchar(100)  NOT NULL,
    price         numeric(10,2) NOT NULL,
    is_available  boolean       NOT NULL DEFAULT true,
    description   text,
    photo         bytea,
    CONSTRAINT items_pkey PRIMARY KEY (item_id),
    CONSTRAINT fk_item_restaurant FOREIGN KEY (restaurant_id) REFERENCES restaurants (restaurant_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT items_restaurant_name_key UNIQUE (restaurant_id, name),
    CONSTRAINT items_price_check CHECK (price > 0)
);

CREATE TABLE orders (
    order_id         integer GENERATED ALWAYS AS IDENTITY,
    customer_id      integer NOT NULL,
    restaurant_id    integer NOT NULL,
    courier_id       integer,
    status_id        integer NOT NULL DEFAULT 1,
    delivery_address text    NOT NULL,
    CONSTRAINT orders_pkey PRIMARY KEY (order_id),
    CONSTRAINT fk_order_customer FOREIGN KEY (customer_id) REFERENCES customers (user_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_order_restaurant FOREIGN KEY (restaurant_id) REFERENCES restaurants (restaurant_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_order_courier FOREIGN KEY (courier_id) REFERENCES couriers (user_id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_order_status FOREIGN KEY (status_id) REFERENCES order_statuses (status_id)
        ON UPDATE CASCADE ON DELETE RESTRICT
);

CREATE TABLE order_items (
    order_id integer NOT NULL,
    item_id  integer NOT NULL,
    quantity integer NOT NULL DEFAULT 1,
    CONSTRAINT order_items_pkey PRIMARY KEY (order_id, item_id),
    CONSTRAINT fk_oi_order FOREIGN KEY (order_id) REFERENCES orders (order_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_oi_item FOREIGN KEY (item_id) REFERENCES items (item_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT order_items_quantity_check CHECK (quantity > 0)
);

-- Тестовые данные
INSERT INTO order_statuses (status_name) VALUES
    ('Создан'), ('Готовится'), ('Доставляется'), ('Доставлен'), ('Отменен');

INSERT INTO users (username, password_hash, email, name, second_name) VALUES
    ('ivanov',   '$2a$10$hash1', 'ivanov@mail.ru',   'Иван',     'Иванов'),
    ('petrova',  '$2a$10$hash2', 'petrova@mail.ru',  'Анна',     'Петрова'),
    ('sidorov',  '$2a$10$hash3', 'sidorov@mail.ru',  'Петр',     'Сидоров'),
    ('kozlov',   '$2a$10$hash4', 'kozlov@mail.ru',   'Алексей',  'Козлов'),
    ('smirnova', '$2a$10$hash5', 'smirnova@mail.ru', 'Мария',    'Смирнова'),
    ('popov',    '$2a$10$hash6', 'popov@mail.ru',    'Дмитрий',  'Попов'),
    ('volkova',  '$2a$10$hash7', 'volkova@mail.ru',  'Елена',    'Волкова'),
    ('morozov',  '$2a$10$hash8', 'morozov@mail.ru',  'Сергей',   'Морозов');

INSERT INTO restaurants (name, email, address, phone_number, open_time, close_time) VALUES
    ('Суши Мастер', 'sushi@mail.ru', 'г. Томск, пр. Ленина, 40',  '+73822123456', '10:00', '23:00'),
    ('Пицца Хаус',  'pizza@mail.ru', 'г. Томск, ул. Учебная, 12', '+73822654321', '09:00', '22:00');

INSERT INTO customers (user_id, card_number, card_expiry) VALUES
    (1, '2200123412341234', '2028-05-31'),
    (2, '4276555566667777', '2027-11-30'),
    (3, NULL, NULL);

INSERT INTO customer_addresses (user_id, address) VALUES
    (1, 'г. Томск, ул. Красноармейская, 5, кв. 12'),
    (1, 'г. Томск, пр. Фрунзе, 103, кв. 7'),
    (2, 'г. Томск, ул. Вершинина, 39, кв. 45'),
    (3, 'г. Томск, ул. Белинского, 18, кв. 3');

INSERT INTO couriers (user_id, restaurant_id, transport, phone_number) VALUES
    (4, 1, 'велосипед',  '+79131112233'),
    (5, 2, 'автомобиль', '+79134445566'),
    (6, 2, 'самокат',    '+79137778899');

INSERT INTO managers (user_id, restaurant_id, phone_number) VALUES
    (7, 1, '+79130001122'),
    (8, 2, '+79130003344');

INSERT INTO items (restaurant_id, name, price, description) VALUES
    (1, 'Ролл Филадельфия', 450.00, 'Лосось, сливочный сыр, огурец'),
    (1, 'Ролл Калифорния',  380.00, 'Краб, авокадо, икра масаго'),
    (1, 'Мисо-суп',         190.00, 'Тофу, водоросли вакаме'),
    (2, 'Пицца Маргарита',  520.00, 'Томаты, моцарелла, базилик'),
    (2, 'Пицца Пепперони',  610.00, 'Пепперони, моцарелла'),
    (2, 'Морс клюквенный',  120.00, NULL);

INSERT INTO orders (customer_id, restaurant_id, courier_id, status_id, delivery_address) VALUES
    (1, 1, 4,    4, 'г. Томск, ул. Красноармейская, 5, кв. 12'),
    (2, 2, 5,    3, 'г. Томск, ул. Вершинина, 39, кв. 45'),
    (3, 2, NULL, 2, 'г. Томск, ул. Белинского, 18, кв. 3'),
    (1, 2, NULL, 1, 'г. Томск, пр. Фрунзе, 103, кв. 7');

INSERT INTO order_items (order_id, item_id, quantity) VALUES
    (1, 1, 2), (1, 3, 1),
    (2, 4, 1), (2, 6, 2),
    (3, 5, 1),
    (4, 4, 1), (4, 5, 1);
