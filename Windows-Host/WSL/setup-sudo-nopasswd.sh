#!/bin/bash
# setup-sudo-nopasswd.sh
# Allows sudo pcscd and sudo systemctl ... pcscd without password
# Run in WSL2

echo "════════════════════════════════════════════════════════"
echo "  onfigure sudo without password for pcscd"
echo "════════════════════════════════════════════════════════"
echo ""

SUDOERS_FILE="/etc/sudoers.d/pcscd-nopasswd"
CURRENT_USER=$(whoami)

echo "User: $CURRENT_USER"
echo "File: $SUDOERS_FILE"
echo ""

# Create sudoers file with NOPASSWD for pcscd and related commands
sudo tee "$SUDOERS_FILE" > /dev/null << EOF
# Allow $CURRENT_USER to start/stop pcscd without password
$CURRENT_USER ALL=(root) NOPASSWD: /usr/sbin/pcscd
$CURRENT_USER ALL=(root) NOPASSWD: /usr/bin/systemctl start pcscd*
$CURRENT_USER ALL=(root) NOPASSWD: /usr/bin/systemctl stop pcscd*
$CURRENT_USER ALL=(root) NOPASSWD: /usr/bin/systemctl restart pcscd*
$CURRENT_USER ALL=(root) NOPASSWD: /usr/bin/systemctl status pcscd*
$CURRENT_USER ALL=(root) NOPASSWD: /usr/bin/pkill * pcscd
$CURRENT_USER ALL=(root) NOPASSWD: /usr/bin/timeout * pcsc_scan*
$CURRENT_USER ALL=(root) NOPASSWD: /usr/bin/systemctl stop pcscd.socket
$CURRENT_USER ALL=(root) NOPASSWD: /usr/bin/systemctl disable pcscd.socket
$CURRENT_USER ALL=(root) NOPASSWD: /usr/bin/systemctl mask pcscd.socket
$CURRENT_USER ALL=(root) NOPASSWD: /usr/sbin/pcscd --disable-polkit
EOF

# Set correct permissions
sudo chmod 0440 "$SUDOERS_FILE"

# Validate
if sudo visudo -c; then
    echo "✓ sudoers configuration valid"
    echo ""
    echo "From now on you no longer need a password for:"
    echo "  - sudo pcscd"
    echo "  - sudo systemctl ... pcscd"
    echo "  - sudo pcsc_scan"
else
    echo "✗ ERROR: sudoers Syntax invalid!"
    sudo rm -f "$SUDOERS_FILE"
    exit 1
fi

echo ""
echo "Test: sudo pcscd --version (should NOT require a password)"
sudo pcscd --version

echo ""
echo "✓ Done!"
