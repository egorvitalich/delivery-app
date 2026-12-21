package handlers

import "net/http"

// CORS разрешает браузерному фронтенду обращаться к API с другого origin
// (например, страница открыта с Live Server на :5500, а API - на :8080).
// Авторизация идёт через заголовок Authorization (Bearer), а не через cookie,
// поэтому Access-Control-Allow-Origin: * здесь безопасен.
func CORS(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Access-Control-Allow-Origin", "*")
		w.Header().Set("Access-Control-Allow-Headers", "Content-Type, Authorization")
		w.Header().Set("Access-Control-Allow-Methods", "GET, POST, PUT, PATCH, DELETE, OPTIONS")

		if r.Method == http.MethodOptions {
			w.WriteHeader(http.StatusNoContent)
			return
		}
		next.ServeHTTP(w, r)
	})
}
