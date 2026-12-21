(function () {
    "use strict";

    const TOKEN_KEY = "dostavka_token";

    // Если страница открыта с Go-сервера (порт 8080 или тот же origin),
    // запросы идут туда же. Если с другого адреса (Live Server, file://) -
    // на localhost:8080. Другой адрес API можно задать через ?api=http://host:port.
    const params = new URLSearchParams(window.location.search);
    const sameOriginServer =
        window.location.protocol.startsWith("http") &&
        (window.location.port === "8080" || window.location.port === "");
    const API_BASE = (
        params.get("api") ||
        (sameOriginServer ? window.location.origin : "http://localhost:8080")
    ).replace(/\/$/, "");

    const $ = (id) => document.getElementById(id);

    const authScreen = $("auth-screen");
    const profileScreen = $("profile-screen");
    const loginForm = $("login-form");
    const registerForm = $("register-form");
    const authMsg = $("auth-msg");
    const profileMsg = $("profile-msg");

    function setMsg(el, text, kind) {
        el.textContent = text || "";
        el.className = "msg" + (kind ? " " + kind : "");
    }

    async function api(path, options) {
        const opts = options || {};
        const headers = Object.assign({ "Content-Type": "application/json" }, opts.headers || {});
        const token = localStorage.getItem(TOKEN_KEY);
        if (token && opts.auth !== false) {
            headers.Authorization = "Bearer " + token;
        }

        let res;
        try {
            res = await fetch(API_BASE + path, Object.assign({}, opts, { headers: headers }));
        } catch (e) {
            throw new Error("Сервер недоступен: " + API_BASE);
        }

        const text = await res.text();
        let data = null;
        if (text) {
            try {
                data = JSON.parse(text);
            } catch (e) {
                data = { raw: text };
            }
        }

        if (!res.ok) {
            const message = (data && (data.error || data.message)) || "Ошибка " + res.status;
            throw new Error(message);
        }
        return data;
    }

    function showAuth() {
        authScreen.classList.remove("hidden");
        profileScreen.classList.add("hidden");
    }

    function showProfile() {
        authScreen.classList.add("hidden");
        profileScreen.classList.remove("hidden");
    }

    function renderProfile(user) {
        $("p-id").textContent = user.id;
        $("p-username").textContent = user.username;
        $("p-email").textContent = user.email;
        $("p-name").textContent = user.name || "-";
        $("p-second-name").textContent = user.second_name || "-";
        $("p-roles").textContent = Array.isArray(user.roles) ? user.roles.join(", ") : "-";
        $("p-token").textContent = localStorage.getItem(TOKEN_KEY) || "";
    }

    async function loadProfile() {
        try {
            const user = await api("/api/me");
            renderProfile(user);
            showProfile();
            setMsg(profileMsg, "");
        } catch (e) {
            localStorage.removeItem(TOKEN_KEY);
            showAuth();
            setMsg(authMsg, "Сессия истекла, войдите снова", "error");
        }
    }

    async function loadVersion() {
        try {
            const data = await api("/api/version", { auth: false });
            $("version").textContent = "версия: " + data.version;
        } catch (e) {
            $("version").textContent = "версия: недоступна";
        }
    }

    function switchTab(tab) {
        const login = tab === "login";
        $("tab-login").classList.toggle("active", login);
        $("tab-register").classList.toggle("active", !login);
        loginForm.classList.toggle("hidden", !login);
        registerForm.classList.toggle("hidden", login);
        setMsg(authMsg, "");
    }

    $("tab-login").addEventListener("click", () => switchTab("login"));
    $("tab-register").addEventListener("click", () => switchTab("register"));

    loginForm.addEventListener("submit", async (ev) => {
        ev.preventDefault();
        setMsg(authMsg, "");
        const email = $("login-email").value.trim();
        const password = $("login-password").value;
        try {
            const data = await api("/api/login", {
                method: "POST",
                auth: false,
                body: JSON.stringify({ email: email, password: password }),
            });
            localStorage.setItem(TOKEN_KEY, data.token);
            setMsg(authMsg, "Вход выполнен", "ok");
            await loadProfile();
        } catch (e) {
            setMsg(authMsg, e.message, "error");
        }
    });

    registerForm.addEventListener("submit", async (ev) => {
        ev.preventDefault();
        setMsg(authMsg, "");
        const body = {
            username: $("reg-username").value.trim(),
            email: $("reg-email").value.trim(),
            password: $("reg-password").value,
            name: $("reg-name").value.trim(),
            second_name: $("reg-second-name").value.trim(),
            role: $("reg-role").value,
        };
        try {
            const data = await api("/api/register", {
                method: "POST",
                auth: false,
                body: JSON.stringify(body),
            });
            localStorage.setItem(TOKEN_KEY, data.token);
            setMsg(authMsg, "Регистрация выполнена", "ok");
            registerForm.reset();
            await loadProfile();
        } catch (e) {
            setMsg(authMsg, e.message, "error");
        }
    });

    $("refresh-btn").addEventListener("click", loadProfile);

    $("logout-btn").addEventListener("click", () => {
        localStorage.removeItem(TOKEN_KEY);
        setMsg(profileMsg, "");
        setMsg(authMsg, "Вы вышли из аккаунта", "ok");
        showAuth();
    });

    loadVersion();
    if (localStorage.getItem(TOKEN_KEY)) {
        loadProfile();
    } else {
        showAuth();
    }
})();
