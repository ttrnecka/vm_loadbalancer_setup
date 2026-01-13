package main

import (
	"fmt"
	"log"
	"net/http"
	"os"
	"time"
)

func main() {
	// Get hostname to identify which server is responding
	hostname, err := os.Hostname()
	if err != nil {
		hostname = "unknown"
	}

	// Health check endpoint
	http.HandleFunc("/health", func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusOK)
		fmt.Fprintf(w, "OK")
	})

	// Main endpoint
	http.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		currentTime := time.Now().Format("2006-01-02 15:04:05")
		response := fmt.Sprintf("Hello from %s!\nTime: %s\nRemote Address: %s\n", 
			hostname, currentTime, r.RemoteAddr)
		
		log.Printf("Request from %s", r.RemoteAddr)
		fmt.Fprintf(w, response)
	})

	// Info endpoint with more details
	http.HandleFunc("/info", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		response := fmt.Sprintf(`{
  "hostname": "%s",
  "timestamp": "%s",
  "client_ip": "%s",
  "method": "%s",
  "path": "%s"
}`, hostname, time.Now().Format(time.RFC3339), r.RemoteAddr, r.Method, r.URL.Path)
		
		fmt.Fprintf(w, response)
	})

	port := ":8080"
	log.Printf("Starting server on %s (hostname: %s)", port, hostname)
	if err := http.ListenAndServe(port, nil); err != nil {
		log.Fatal(err)
	}
}