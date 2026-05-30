package main

import (
	"fmt"
	"insigfig/internal"
	"net/http"
)

// handleLogin redirects the browser to Keycloak's authorization endpoint.
func handleLogin(w http.ResponseWriter, r *http.Request) {
}

// handleCallback is where Keycloak sends the user after they authenticate.
func handleCallback(w http.ResponseWriter, r *http.Request) {
}
func handleLogout(w http.ResponseWriter, r *http.Request) {
}

func handleHome(w http.ResponseWriter, r *http.Request) {
}

func main() {

	message := internal.TestThisFunc()
	fmt.Println(message)

	// mux := http.NewServeMux()
	// mux.HandleFunc("/", handleHome)
	// mux.HandleFunc("/login", handleLogin)
	// mux.HandleFunc("/auth-callback", handleCallback)
	// mux.HandleFunc("/logout", handleLogout)

	// log.Printf("Server listening on %s", serverPort)
	// if err := http.ListenAndServe(serverPort, mux); err != nil {
	// 	log.Fatal(err)
	// }
}
