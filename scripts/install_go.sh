#!/bin/bash
set -e

echo "==================================="
echo "Installing Go..."
echo "==================================="

# Go version to install
GO_VERSION="1.21.5"

# Download and install Go
cd /tmp
wget -q https://go.dev/dl/go${GO_VERSION}.linux-amd64.tar.gz

# Remove any existing Go installation
sudo rm -rf /usr/local/go

# Extract Go
sudo tar -C /usr/local -xzf go${GO_VERSION}.linux-amd64.tar.gz

# Set up Go environment variables
cat >> /home/vagrant/.profile <<'EOF'
export PATH=$PATH:/usr/local/go/bin
export GOPATH=$HOME/go
export PATH=$PATH:$GOPATH/bin
EOF

# Make Go available for root as well
cat >> /root/.profile <<'EOF'
export PATH=$PATH:/usr/local/go/bin
export GOPATH=/root/go
export PATH=$PATH:$GOPATH/bin
EOF

# Set environment for current session
export PATH=$PATH:/usr/local/go/bin

# Verify installation
/usr/local/go/bin/go version

echo "Go installed successfully!"