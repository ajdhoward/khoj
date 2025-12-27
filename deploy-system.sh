#!/bin/bash
# Adam's Automated Linux Optimization & Deployment System
# Run this script to deploy all components with minimal interaction

set -euo pipefail
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${GREEN}==============================================${NC}"
echo -e "${GREEN}Adam's Linux Optimization System - Deployer${NC}"
echo -e "${GREEN}==============================================${NC}"

# Check for root privileges
if [ "$EUID" -ne 0 ]; then
    echo -e "${YELLOW}This script requires root privileges. Re-running with sudo...${NC}"
    exec sudo "$0" "$@"
fi

# Step 1: Install base dependencies
echo -e "${YELLOW}[1/6] Installing base dependencies...${NC}"
apt update
DEBIAN_FRONTEND=noninteractive apt install -y git curl wget python3 python3-venv python3-pip build-essential dkms linux-headers-$(uname -r) lshw lm-sensors htop neofetch rsync

# Step 2: Clone and set up the main MCP server
echo -e "${YELLOW}[2/6] Deploying primary AI system agent...${NC}"
mkdir -p /opt
git clone https://github.com/rhel-lightspeed/linux-mcp-server.git   /opt/linux-mcp-server
cd /opt/linux-mcp-server
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt

# Create systemd service for MCP server
cat > /etc/systemd/system/linux-mcp-server.service << 'SERVICE'
[Unit]
Description=Linux MCP Server - AI System Agent
After=network.target

[Service]
Type=simple
User=root
WorkingDirectory=/opt/linux-mcp-server
ExecStart=/opt/linux-mcp-server/.venv/bin/python /opt/linux-mcp-server/main.py
Restart=always
RestartSec=10
Environment="PATH=/opt/linux-mcp-server/.venv/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"

[Install]
WantedBy=multi-user.target
SERVICE

systemctl daemon-reload
systemctl enable linux-mcp-server.service
systemctl start linux-mcp-server.service

# Step 3: Set up package management AI
echo -e "${YELLOW}[3/6] Deploying package management AI...${NC}"
git clone https://github.com/pazuzu1w/ubuntu_mcp_server.git   /opt/ubuntu_mcp_server
cd /opt/ubuntu_mcp_server
chmod +x setup.sh
./setup.sh --auto

# Step 4: Configure DisplayLink drivers for monitors
echo -e "${YELLOW}[4/6] Configuring DisplayLink drivers...${NC}"
DEBIAN_FRONTEND=noninteractive apt install -y linux-headers-$(uname -r) dkms build-essential
mkdir -p /tmp/displaylink
cd /tmp/displaylink

# Download and install DisplayLink driver
wget https://www.synaptics.com/sites/default/files/exe_files/2023-05/DisplayLink%20USB%20Graphics%20Software%20for%20Ubuntu%205.7.0-EXE.zip  
unzip *.zip
chmod +x *.run
./DisplayLink*.run --no-dkms --force

# Step 5: Configure Android ADB support
echo -e "${YELLOW}[5/6] Setting up Android device management...${NC}"
DEBIAN_FRONTEND=noninteractive apt install -y adb fastboot
usermod -aG plugdev $SUDO_USER

# Create udev rules for Android devices
cat > /etc/udev/rules.d/51-android.rules << 'RULES'
SUBSYSTEM=="usb", ATTR{idVendor}=="18d1", MODE="0666", GROUP="plugdev"
SUBSYSTEM=="usb", ATTR{idVendor}=="04e8", MODE="0666", GROUP="plugdev"
SUBSYSTEM=="usb", ATTR{idVendor}=="22b8", MODE="0666", GROUP="plugdev"
SUBSYSTEM=="usb", ATTR{idVendor}=="0bb4", MODE="0666", GROUP="plugdev"
SUBSYSTEM=="usb", ATTR{idVendor}=="109b", MODE="0666", GROUP="plugdev"
SUBSYSTEM=="usb", ATTR{idVendor}=="04dd", MODE="0666", GROUP="plugdev"
SUBSYSTEM=="usb", ATTR{idVendor}=="05c6", MODE="0666", GROUP="plugdev"
SUBSYSTEM=="usb", ATTR{idVendor}=="0b05", MODE="0666", GROUP="plugdev"
SUBSYSTEM=="usb", ATTR{idVendor}=="0fce", MODE="0666", GROUP="plugdev"
SUBSYSTEM=="usb", ATTR{idVendor}=="2314", MODE="0666", GROUP="plugdev"
RULES

chmod 644 /etc/udev/rules.d/51-android.rules
udevadm control --reload-rules
udevadm trigger

# Step 6: System optimization and backup setup
echo -e "${YELLOW}[6/6] Finalizing system optimization...${NC}"
echo 'vm.swappiness=10' >> /etc/sysctl.conf
echo 'vm.vfs_cache_pressure=50' >> /etc/sysctl.conf
sysctl -p

# Create backup script
mkdir -p /opt/system-backup
cat > /opt/system-backup/backup.sh << 'BACKUP'
#!/bin/bash
BACKUP_DIR="/mnt/external-backup/system-backup"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
mkdir -p "$BACKUP_DIR/$TIMESTAMP"

# Backup system configuration
rsync -a --exclude='.cache' /etc/ "$BACKUP_DIR/$TIMESTAMP/etc/"
rsync -a --exclude='.cache' /home/$SUDO_USER/.config/ "$BACKUP_DIR/$TIMESTAMP/home_config/"

# Backup package lists
dpkg --get-selections > "$BACKUP_DIR/$TIMESTAMP/package_list.txt"
snap list > "$BACKUP_DIR/$TIMESTAMP/snap_list.txt" 2>/dev/null || true

echo "Backup completed at $TIMESTAMP" >> /var/log/system-backup.log
BACKUP

chmod +x /opt/system-backup/backup.sh

# Create restore script
cat > /opt/system-backup/restore.sh << 'RESTORE'
#!/bin/bash
if [ $# -eq 0 ]; then
    echo "Usage: $0 <backup_timestamp>"
    echo "Available backups:"
    ls -la /mnt/external-backup/system-backup/
    exit 1
fi

BACKUP_DIR="/mnt/external-backup/system-backup/$1"

# Restore system configuration
if [ -d "$BACKUP_DIR/etc" ]; then
    rsync -a "$BACKUP_DIR/etc/" /etc/
fi

# Restore user configuration
if [ -d "$BACKUP_DIR/home_config" ]; then
    rsync -a "$BACKUP_DIR/home_config/" /home/$SUDO_USER/.config/
fi

echo "System restored from backup $1" >> /var/log/system-restore.log
RESTORE

chmod +x /opt/system-backup/restore.sh

# Create cron job for daily backups
(crontab -l 2>/dev/null; echo "0 2 * * * /opt/system-backup/backup.sh") | crontab -

echo -e "${GREEN}==============================================${NC}"
echo -e "${GREEN}Deployment Complete!${NC}"
echo -e "${GREEN}==============================================${NC}"
echo -e "${YELLOW}Next Steps:${NC}"
echo -e "1. ${GREEN}Mount your external drive to /mnt/external-backup${NC}"
echo -e "2. ${GREEN}Reboot your system: sudo reboot${NC}"
echo -e "3. ${GREEN}After reboot, verify services:${NC}"
echo -e "   systemctl status linux-mcp-server ubuntu-mcp-server"
echo -e "4. ${GREEN}Check system status:${NC}"
echo -e "   htop"
echo -e "5. ${GREEN}Run backup manually:${NC}"
echo -e "   sudo /opt/system-backup/backup.sh"
echo -e "6. ${GREEN}Manage packages with AI:${NC}"
echo -e "   cd /opt/ubuntu_mcp_server && ./manage-packages.sh"
echo -e "7. ${GREEN}System documentation:${NC}"
echo -e "   /opt/linux-mcp-server/docs/README.md"

exit 0