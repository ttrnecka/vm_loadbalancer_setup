#!/bin/bash
set -e

echo "==================================="
echo "Installing and configuring NGINX..."
echo "==================================="

# Update package list and install NGINX
sudo apt-get update
sudo apt-get install -y nginx

# Create NGINX load balancer configuration
sudo tee /etc/nginx/sites-available/loadbalancer > /dev/null <<'EOF'
upstream backend_servers {
    # IP hash for session persistence
    ip_hash;
    
    # Backend application servers
    server 192.168.56.11:8080 max_fails=3 fail_timeout=30s;
    server 192.168.56.12:8080 max_fails=3 fail_timeout=30s;
    
    # Keep connections alive
    keepalive 32;
}

server {
    listen 80;
    listen 192.168.56.100:80;  # Explicitly listen on VIP
    server_name _;
    
    access_log /var/log/nginx/loadbalancer_access.log;
    error_log /var/log/nginx/loadbalancer_error.log;
    
    # Health check endpoint
    location /lb-health {
        access_log off;
        return 200 "Load Balancer OK\n";
        add_header Content-Type text/plain;
    }
    
    # Proxy all requests to backend
    location / {
        proxy_pass http://backend_servers;
        
        # Preserve client information
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        
        # Timeouts
        proxy_connect_timeout 5s;
        proxy_send_timeout 60s;
        proxy_read_timeout 60s;
        
        # HTTP 1.1 for keepalive
        proxy_http_version 1.1;
        proxy_set_header Connection "";
    }
}
EOF

# Enable the configuration
sudo ln -sf /etc/nginx/sites-available/loadbalancer /etc/nginx/sites-enabled/
sudo rm -f /etc/nginx/sites-enabled/default

# Test NGINX configuration
sudo nginx -t

# Restart NGINX
sudo systemctl restart nginx
sudo systemctl enable nginx

echo "NGINX configuration complete!"
echo "Testing NGINX..."
sudo systemctl status nginx --no-pager || true