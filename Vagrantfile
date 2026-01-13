# -*- mode: ruby -*-
# vi: set ft=ruby :

Vagrant.configure("2") do |config|
  # Base box - Ubuntu 22.04 LTS
  config.vm.box = "ubuntu/jammy64"
  
  # Network configuration
  # Private network for internal communication
  NETWORK_PREFIX = "192.168.56"
  
  #############################################
  # Application VMs (2 VMs running Go app)
  #############################################
  (1..2).each do |i|
    config.vm.define "app#{i}" do |app|
      app.vm.hostname = "app#{i}"
      app.vm.network "private_network", ip: "#{NETWORK_PREFIX}.1#{i}"
      
      app.vm.provider "virtualbox" do |vb|
        vb.name = "app#{i}"
        vb.memory = "1024"
        vb.cpus = 1
      end
      
      # Provision Go application
      app.vm.provision "shell", path: "scripts/install_go.sh"
      app.vm.provision "file", source: "app/main.go", destination: "/tmp/main.go"
      app.vm.provision "shell", path: "scripts/setup_app.sh", args: [i]
    end
  end
  
  #############################################
  # Load Balancer VMs (2 VMs with NGINX + Keepalived)
  #############################################
  (1..2).each do |i|
    config.vm.define "lb#{i}" do |lb|
      lb.vm.hostname = "lb#{i}"
      lb.vm.network "private_network", ip: "#{NETWORK_PREFIX}.2#{i}"
      
      # Port forward for easier host access (optional)
      if i == 1
        lb.vm.network "forwarded_port", guest: 80, host: 8080, host_ip: "127.0.0.1"
      end
      
      lb.vm.provider "virtualbox" do |vb|
        vb.name = "lb#{i}"
        vb.memory = "512"
        vb.cpus = 1
        # Enable promiscuous mode for proper VIP handling
        # vb.customize ["modifyvm", :id, "--nicpromisc2", "allow-all"]
      end
      
      # Provision NGINX and Keepalived
      lb.vm.provision "shell", path: "scripts/setup_nginx.sh"
      
      # Configure Keepalived (pass priority: 101 for lb1, 100 for lb2)
      priority = i == 1 ? 101 : 100
      state = i == 1 ? "MASTER" : "BACKUP"
      lb.vm.provision "shell", path: "scripts/setup_keepalived.sh", 
        args: [state, priority, "#{NETWORK_PREFIX}.2#{i}"]
    end
  end
  
  #############################################
  # Post-provision message
  #############################################
  config.vm.provision "shell", inline: <<-SHELL
    echo "=========================================="
    echo "Deployment Complete!"
    echo "=========================================="
    echo "App VMs:"
    echo "  app1: #{NETWORK_PREFIX}.11:8080"
    echo "  app2: #{NETWORK_PREFIX}.12:8080"
    echo ""
    echo "Load Balancers:"
    echo "  lb1 (MASTER): #{NETWORK_PREFIX}.21"
    echo "  lb2 (BACKUP): #{NETWORK_PREFIX}.22"
    echo ""
    echo "Virtual IP: #{NETWORK_PREFIX}.100"
    echo ""
    echo "Test the setup:"
    echo "  curl http://#{NETWORK_PREFIX}.100"
    echo "=========================================="
  SHELL
end