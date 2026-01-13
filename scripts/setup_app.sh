#!/bin/bash
set -e

APP_NUM=$1

echo "==================================="
echo "Setting up Go application on app${APP_NUM}..."
echo "==================================="

# Set up Go environment
export PATH=$PATH:/usr/local/go/bin
export GOPATH=/root/go

# Create a dedicated user for the application
sudo useradd -r -s /bin/false -d /opt/myapp myapp || true

# Create application directory
APP_DIR="/opt/myapp"
sudo mkdir -p ${APP_DIR}

# Copy and build the application
sudo cp /tmp/main.go ${APP_DIR}/
cd ${APP_DIR}
sudo /usr/local/go/bin/go build -o myapp main.go

# Set ownership and permissions
sudo chown -R myapp:myapp ${APP_DIR}
sudo chmod 755 ${APP_DIR}/myapp

echo "Building Go application..."
ls -lh ${APP_DIR}/myapp

# Create systemd service file
sudo tee /etc/systemd/system/myapp.service > /dev/null <<EOF
[Unit]
Description=My Go Application
After=network.target

[Service]
Type=simple
User=myapp
Group=myapp
WorkingDirectory=${APP_DIR}
ExecStart=${APP_DIR}/myapp
Restart=always
RestartSec=5
StandardOutput=journal
StandardError=journal

# Security hardening
NoNewPrivileges=true
PrivateTmp=true
ProtectSystem=strict
ProtectHome=true
ReadWritePaths=${APP_DIR}

[Install]
WantedBy=multi-user.target
EOF

# Reload systemd, enable and start the service
sudo systemctl daemon-reload
sudo systemctl enable myapp.service
sudo systemctl start myapp.service

# Wait a moment for the service to start
sleep 2

# Check service status
echo ""
echo "Service status:"
sudo systemctl status myapp.service --no-pager || true

# Test if the application is responding
echo ""
echo "Testing application..."
sleep 1
curl -s http://localhost:8080 || echo "Application not responding yet"

echo ""
echo "==================================="
echo "Application setup complete!"
echo "Running as user: myapp"
echo "==================================="