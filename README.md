# Vagrant Load Balanced Go Application

Complete infrastructure setup with Go application, NGINX load balancing, and Keepalived HA.

## Architecture

```
                    ┌─────────────────┐
                    │  Virtual IP     │
                    │  192.168.56.100 │
                    └────────┬────────┘
                             │
              ┌──────────────┴──────────────┐
              │                             │
      ┌───────▼───────┐             ┌───────▼───────┐
      │  lb1 (MASTER) │             │  lb2 (BACKUP) │
      │ 192.168.56.21 │             │ 192.168.56.22 │
      │ NGINX         │             │ NGINX         │
      └───────┬───────┘             └───────┬───────┘
              │                             │
              └──────────────┬──────────────┘
                             │
              ┌──────────────┴──────────────┐
              │                             │
      ┌───────▼───────┐             ┌───────▼───────┐
      │     app1      │             │     app2      │
      │ 192.168.56.11 │             │ 192.168.56.12 │
      │ Go App :8080  │             │ Go App :8080  │
      └───────────────┘             └───────────────┘
```

## Directory Structure

```
.
├── Vagrantfile
├── README.md
├── app/
│   └── main.go
└── scripts/
    ├── install_go.sh
    ├── setup_app.sh
    ├── setup_nginx.sh
    └── setup_keepalived.sh
```

## Prerequisites

- [Vagrant](https://www.vagrantup.com/downloads) (2.2.0 or later)
- [VirtualBox](https://www.virtualbox.org/wiki/Downloads) (6.0 or later)
- At least 4GB of free RAM

## Quick Start

1. **Create the directory structure:**

```bash
mkdir -p vagrant-lb-demo/{app,scripts}
cd vagrant-lb-demo
```

2. **Create all the files** (Vagrantfile and all scripts as provided in the artifacts)

3. **Start the environment:**

```bash
vagrant up
```

This will provision all 4 VMs (approximately 10-15 minutes):
- app1, app2: Go application servers
- lb1, lb2: NGINX load balancers with Keepalived

4. **Test the setup:**

From your host machine:
```bash
# Test via Virtual IP (will hit either app1 or app2)
curl http://192.168.56.100

# Test multiple times to see session persistence
for i in {1..10}; do curl http://192.168.56.100; echo "---"; done

# Check detailed info
curl http://192.168.56.100/info

# Check load balancer health
curl http://192.168.56.21/lb-health  # lb1
curl http://192.168.56.22/lb-health  # lb2
```

## Testing High Availability

### Test 1: Load Balancer Failover

```bash
# SSH into lb1 (the master)
vagrant ssh lb1

# Stop keepalived to simulate failure
sudo systemctl stop keepalived

# Exit and test from host
exit
curl http://192.168.56.100  # Should still work via lb2

# Restart lb1
vagrant ssh lb1 -c "sudo systemctl start keepalived"
```

### Test 2: Application Server Failure

```bash
# Stop one application server
vagrant ssh app1 -c "sudo systemctl stop myapp"

# Test from host - should still work via app2
curl http://192.168.56.100

# Restart app1
vagrant ssh app1 -c "sudo systemctl start myapp"
```

## Monitoring

### Check which LB has the Virtual IP:

```bash
vagrant ssh lb1 -c "ip addr show | grep 192.168.56.100"
vagrant ssh lb2 -c "ip addr show | grep 192.168.56.100"
```

### View logs:

```bash
# Keepalived logs
vagrant ssh lb1 -c "sudo journalctl -u keepalived -f"

# NGINX access logs
vagrant ssh lb1 -c "sudo tail -f /var/log/nginx/loadbalancer_access.log"

# Application logs
vagrant ssh app1 -c "sudo journalctl -u myapp -f"
```

### Check service status:

```bash
# On load balancers
vagrant ssh lb1 -c "sudo systemctl status nginx keepalived"

# On app servers
vagrant ssh app1 -c "sudo systemctl status myapp"
```

## VM Management

```bash
# Start all VMs
vagrant up

# Start specific VM
vagrant up app1

# Stop all VMs
vagrant halt

# Restart all VMs
vagrant reload

# Destroy all VMs
vagrant destroy -f

# SSH into a VM
vagrant ssh app1
vagrant ssh lb1

# Check status
vagrant status
```

## Configuration Details

### Application Servers (app1, app2)
- **OS**: Ubuntu 22.04 LTS
- **Go Version**: 1.21.5
- **Port**: 8080
- **Service**: systemd (myapp.service)
- **Binary**: /opt/myapp/myapp

### Load Balancers (lb1, lb2)
- **OS**: Ubuntu 22.04 LTS
- **NGINX**: Latest from Ubuntu repos
- **Keepalived**: Latest from Ubuntu repos
- **Virtual IP**: 192.168.56.100
- **Load Balancing**: IP hash (session persistence)

### Endpoints

- `/` - Main endpoint (returns hostname and timestamp)
- `/info` - JSON info endpoint
- `/health` - Application health check
- `/lb-health` - Load balancer health check

## Session Persistence

The setup uses NGINX's `ip_hash` directive, which ensures that:
- Requests from the same client IP always go to the same backend server
- Sessions are maintained without requiring application-level session sharing
- If a backend server fails, clients are redistributed to remaining servers

## Troubleshooting

### VMs won't start
- Check VirtualBox is installed and running
- Ensure you have enough RAM available (4GB minimum)
- Try: `vagrant destroy -f && vagrant up`

### Can't reach Virtual IP
- Check Keepalived status: `vagrant ssh lb1 -c "sudo systemctl status keepalived"`
- Verify VIP assignment: `vagrant ssh lb1 -c "ip addr show"`
- Check VRRP packets aren't blocked by firewall

### Application not responding
- Check Go app status: `vagrant ssh app1 -c "sudo systemctl status myapp"`
- View app logs: `vagrant ssh app1 -c "sudo journalctl -u myapp -n 50"`
- Test directly: `vagrant ssh app1 -c "curl localhost:8080"`

### NGINX errors
- Check config: `vagrant ssh lb1 -c "sudo nginx -t"`
- View error log: `vagrant ssh lb1 -c "sudo tail -f /var/log/nginx/loadbalancer_error.log"`
- Verify backends are reachable: `vagrant ssh lb1 -c "curl http://192.168.56.11:8080"`

## Customization

### Change Go Application
Edit `app/main.go` and run:
```bash
vagrant provision app1 app2
```

### Modify NGINX Configuration
Edit `scripts/setup_nginx.sh` and run:
```bash
vagrant provision lb1 lb2
```

### Add More Application Servers
Modify the Vagrantfile and increase the loop count in the app section, then update the NGINX backend configuration.

## Clean Up

```bash
# Stop and delete all VMs
vagrant destroy -f

# Remove Vagrant boxes (optional)
vagrant box remove ubuntu/jammy64
```

## Notes

- All VMs use the 192.168.56.0/24 private network
- Session persistence is based on client IP (ip_hash)
- The master load balancer (lb1) has priority 101
- Keepalived authentication password: VagrantLB2024
- Virtual IP fails over automatically within 2-3 seconds