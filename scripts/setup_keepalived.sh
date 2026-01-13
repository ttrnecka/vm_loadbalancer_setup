#!/bin/bash
set -e

STATE=$1        # MASTER or BACKUP
PRIORITY=$2     # 101 for master, 100 for backup
LOCAL_IP=$3     # Local IP of this LB

echo "==================================="
echo "Installing and configuring Keepalived..."
echo "State: ${STATE}, Priority: ${PRIORITY}"
echo "==================================="

# Install arping first (needed by keepalived)
sudo apt-get update
sudo apt-get install -y iputils-arping keepalived

# Get the network interface name - must be the interface with our LOCAL_IP
INTERFACE=$(ip -o -4 addr show | grep "${LOCAL_IP}" | awk '{print $2}')

echo "Using network interface: ${INTERFACE}"
echo "Local IP: ${LOCAL_IP}"

# Verify we found the right interface
if [ -z "$INTERFACE" ]; then
    echo "ERROR: Could not find interface for IP ${LOCAL_IP}"
    exit 1
fi

# Virtual IP address
VIP="192.168.56.100"

# Create Keepalived configuration
sudo tee /etc/keepalived/keepalived.conf > /dev/null <<EOF
global_defs {
    router_id LB_${STATE}
    script_user root
    enable_script_security
}

# Health check script for NGINX
vrrp_script check_nginx {
    script "/usr/bin/killall -0 nginx"
    interval 2
    weight 2
    fall 2
    rise 2
}

vrrp_instance VI_1 {
    state ${STATE}
    interface ${INTERFACE}
    virtual_router_id 51
    priority ${PRIORITY}
    advert_int 1
    
    # Don't transition to MASTER until this node is certain
    # Helps avoid split-brain scenarios
    nopreempt
    
    # Use unicast instead of multicast for VirtualBox compatibility
    unicast_src_ip ${LOCAL_IP}
    unicast_peer {
        192.168.56.21
        192.168.56.22
    }
    
    authentication {
        auth_type PASS
        auth_pass VagrantLB2024
    }
    
    virtual_ipaddress {
        ${VIP}/24 dev ${INTERFACE}
    }
    
    # Aggressive gratuitous ARP settings for better failover
    garp_master_delay 1
    garp_master_repeat 5
    garp_lower_prio_delay 10
    garp_lower_prio_repeat 5
    garp_master_refresh 60
    
    track_script {
        check_nginx
    }
    
    # Notify scripts for state changes
    notify_master "/etc/keepalived/notify_master.sh"
    notify_backup "/etc/keepalived/notify_backup.sh"
}
EOF

# Create a simple notification script
sudo tee /etc/keepalived/notify.sh > /dev/null <<'EOF'
#!/bin/bash
TYPE=$1
STATE=$2

case $STATE in
    "MASTER")
        logger "Keepalived: Transitioned to MASTER state"
        ;;
    "BACKUP")
        logger "Keepalived: Transitioned to BACKUP state"
        ;;
    "FAULT")
        logger "Keepalived: Transitioned to FAULT state"
        ;;
esac
EOF

sudo chmod +x /etc/keepalived/notify.sh

# Create master notification script to send gratuitous ARP
sudo tee /etc/keepalived/notify_master.sh > /dev/null <<EOF
#!/bin/bash
# Send gratuitous ARP when becoming master
/usr/bin/arping -c 5 -I ${INTERFACE} -s ${VIP} ${VIP} > /dev/null 2>&1 &
logger "Keepalived: Sent gratuitous ARP for ${VIP}"
EOF

sudo chmod +x /etc/keepalived/notify_master.sh

# Install arping if not present
sudo apt-get install -y iputils-arping

# Enable IP forwarding (required for VRRP)
sudo sysctl -w net.ipv4.ip_forward=1
sudo sysctl -w net.ipv4.ip_nonlocal_bind=1
echo "net.ipv4.ip_forward=1" | sudo tee -a /etc/sysctl.conf
echo "net.ipv4.ip_nonlocal_bind=1" | sudo tee -a /etc/sysctl.conf

# Restart keepalived
sudo systemctl restart keepalived
sudo systemctl enable keepalived

# Wait for keepalived to fully start
sleep 5

# If this is the master, send gratuitous ARP immediately
if [ "${STATE}" == "MASTER" ]; then
    echo "Sending gratuitous ARP for VIP..."
    sudo arping -c 5 -I ${INTERFACE} -s ${VIP} ${VIP} > /dev/null 2>&1 || true
fi

echo ""
echo "Keepalived status:"
sudo systemctl status keepalived --no-pager || true

echo ""
echo "IP addresses:"
ip addr show ${INTERFACE} || ip addr show

echo ""
echo "==================================="
echo "Keepalived setup complete!"
echo "Virtual IP: ${VIP}"
echo "Interface: ${INTERFACE}"
echo "==================================="