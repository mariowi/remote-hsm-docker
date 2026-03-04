#!/bin/bash
# Ubuntu Server Setup for Remote HSM with Docker EJBCA
# Installs necessary packages on the Ubuntu server

set -e

echo "════════════════════════════════════════════════════════"
echo "  Ubuntu Server Setup for Remote HSM + Docker EJBCA"
echo "════════════════════════════════════════════════════════"
echo ""

# Check whether as root or with sudo
if [ "$EUID" -ne 0 ]; then
    echo "This script must be run as root or with sudo!"
    echo "Usage: sudo ./setup-ubuntu-server.sh"
    exit 1
fi

# Determine the current user
if [ ! -z "$SUDO_USER" ]; then
    CURRENT_USER="$SUDO_USER"
elif [ ! -z "$USER" ]; then
    CURRENT_USER="$USER"
else
    CURRENT_USER=$(whoami)
fi

echo ""
echo "Current user: $CURRENT_USER"

echo "Step 1: Update system..."
apt update -qq
echo "✓ System updated"
echo ""

echo "Step 2: Install PC/SC and OpenSC..."
apt install -y \
    pcscd \
    libpcsclite1 \
    pcsc-tools \
    opensc \
    opensc-pkcs11

echo "✓ PC/SC and OpenSC installed"
echo ""

echo "Step 3: Create pcscd group and prepare socket directory..."
# 1. Create dedicated pcscd group (SAFE - no 777!)
echo "Create dedicated 'pcscd' group..."
if ! getent group pcscd > /dev/null 2>&1; then
    groupadd --system pcscd
    echo "✓ Group 'pcscd' created"
else
    echo "✓ Group 'pcscd' already exists"
fi

# Add user to pcscd group
if ! groups "$CURRENT_USER" | grep -q '\bpcscd\b'; then
    usermod -aG pcscd "$CURRENT_USER"
    echo "✓ User '$CURRENT_USER' added to group 'pcscd'"
else
    echo "✓ User '$CURRENT_USER' is already in group 'pcscd'"
fi
echo ""

# 2. Securely create PC/SC socket directory
echo "Create /run/pcscd directory securely..."

# Directory belongs to root:pcscd, only group is allowed to write
mkdir -p /run/pcscd
chown root:pcscd /run/pcscd
chmod 770 /run/pcscd        # rwxrwx--- (root and pcscd group only)

mkdir -p /var/run/pcscd
chown root:pcscd /var/run/pcscd
chmod 770 /var/run/pcscd

echo "✓ /run/pcscd created"
echo "  Owner: root:pcscd"
echo "  Permissions: 770 (root and pcscd group only)"
ls -la /run/ | grep pcscd
echo ""

# 3. systemd tmpfiles.d so that the directory is retained during reboot
echo "Persistent directory configuration..."
cat > /etc/tmpfiles.d/pcscd.conf << 'EOF'
# PC/SC socket directory - secure group-based access
d /run/pcscd 0770 root pcscd -
EOF
echo "✓ tmpfiles.d configuration created (/etc/tmpfiles.d/pcscd.conf)"
echo ""

# 4. Disable pcscd (comes via SSH tunnel)
echo "4. Disable pcscd service..."
systemctl stop pcscd 2>/dev/null || true
systemctl disable pcscd 2>/dev/null || true
pkill pcscd 2>/dev/null || true
echo "✓ pcscd disabled (provided via SSH tunnel)"
echo ""



echo "Step 4: Install Docker (if not available)..."
if ! command -v docker &> /dev/null; then
    echo "Installing Docker..."
    
    # Docker GPG Key
    apt install -y ca-certificates curl gnupg
    install -m 0755 -d /etc/apt/keyrings
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
    chmod a+r /etc/apt/keyrings/docker.gpg
    
    # Docker Repository
    echo \
      "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
      $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
      tee /etc/apt/sources.list.d/docker.list > /dev/null
    
    # Install Docker
    apt update
    apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
    
    echo "✓ Docker installed"
else
    echo "✓ Docker is already installed"
fi
echo ""

echo "Step 5: Configure Docker group and users..."

# Check whether docker group exists
if ! getent group docker > /dev/null 2>&1; then
    echo "Create docker group..."
    groupadd docker
    echo "✓ docker group created"
else
    echo "✓ docker group already exists"
fi

# Check if user is already in docker group
if groups "$CURRENT_USER" | grep -q '\bdocker\b'; then
    echo "✓ User '$CURRENT_USER' is already in docker group"
else
    echo "Add user '$CURRENT_USER' to docker group..."
    usermod -aG docker "$CURRENT_USER"
    echo "✓ User added to docker group"
    echo ""
    echo "⚠ IMPORTANT: Changes only take effect after logout/login!"
    echo "   Either:"
    echo "   1. Log out and log in again"
    echo "   2. Or for this session: newgrp docker"
fi

# Restart Docker daemon to activate group
echo ""
echo "Restarting Docker daemon..."
systemctl restart docker
sleep 2

echo "✓ Docker daemon restarted"
echo ""

echo "Step 6: Test Installation..."
echo ""

echo "Docker Version:"
docker --version

echo ""
echo "PC/SC Tools:"
which pcscd pcsc_scan opensc-tool pkcs11-tool

echo ""
echo "Docker group test:"
if groups "$CURRENT_USER" | grep -q '\bdocker\b'; then
    echo "✓ User is in docker group"
    
    # Test whether docker works without sudo
    echo ""
    echo "Testing Docker access (as $CURRENT_USER)..."
    if su - "$CURRENT_USER" -c "docker ps" > /dev/null 2>&1; then
        echo "✓ Docker works without sudo"
    else
        echo "⚠ Docker access does not work yet"
        echo "  → Logout/Login required"
        echo "  → Or for this session: newgrp docker"
    fi
else
    echo "⚠ User is NOT in docker group"
    echo "  → Manual correction: sudo usermod -aG docker $CURRENT_USER"
fi

echo ""
echo "════════════════════════════════════════════════════════"
echo "✓ Ubuntu Server setup complete!"
echo "════════════════════════════════════════════════════════"
echo ""

if ! su - "$CURRENT_USER" -c "docker ps" > /dev/null 2>&1; then
    echo "⚠⚠⚠ IMPORTANT NOTICE ⚠⚠⚠"
    echo ""
    echo "Docker group membership is not yet active!"
    echo ""
    echo "Please perform ONE of the following actions:"
    echo ""
    echo "Option 1 (recommended):"
    echo "  exit                    # Close this SSH session"
    echo "  ssh mario@server        # Re-login"
    echo ""
    echo "Option 2 (for this session only):"
    echo "  newgrp docker"
    echo ""
    echo "Afterwards, you can use Docker commands without sudo."
    echo ""
fi

echo ""
echo "Security configuration:"
echo ""
echo "  Group  'pcscd'       → Created"
echo "  /run/pcscd           → root:pcscd / 770 (ONLY group has access)"
echo "  tmpfiles.d           → /etc/tmpfiles.d/pcscd.conf (Reboot-persistent)"
echo "  pcscd service        → Disabled (provided via SSH tunnel)"
echo "  docker group         → $CURRENT_USER added"
echo ""
echo "  members of pcscd group: $(getent group pcscd | cut -d: -f4)"
echo ""
echo "⚠ IMPORTANT: Logout/login required for groups to take effect!"
echo ""
echo "  exit"
echo "  ssh $CURRENT_USER@$(hostname)"
echo ""
echo "Afterwards from WSL2:"
echo "  ./remote-hsm-docker.sh"
echo ""