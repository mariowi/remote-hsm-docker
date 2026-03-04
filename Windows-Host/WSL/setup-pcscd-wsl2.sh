#!/bin/bash
# setup-pcscd-wsl2.sh
# Permanently configures pcscd in WSL2 with --disable-polkit
# Run in WSL2: ./setup-pcscd-wsl2.sh

echo "════════════════════════════════════════════════════════"
echo "  WSL2: configure pcscd with --disable-polkit           "
echo "════════════════════════════════════════════════════════"
echo ""

# Check if systemd is used
if command -v systemctl > /dev/null 2>&1; then
    echo "✓ systemd detected"
    echo ""
    
    # Create systemd override
    echo "Create systemd service override..."
    sudo mkdir -p /etc/systemd/system/pcscd.service.d/
    
    sudo tee /etc/systemd/system/pcscd.service.d/disable-polkit.conf > /dev/null << 'EOF'
[Service]
# Override: Start pcscd WITHOUT polkit authorization
# Necessary for SSH tunnels to remote servers
ExecStart=/usr/sbin/pcscd --foreground --auto-exit --disable-polkit
EOF
    
    echo "✓ Override created: /etc/systemd/system/pcscd.service.d/disable-polkit.conf"
    echo ""
    
    # Reload and restart
    echo "Reloading systemd..."
    sudo systemctl daemon-reload
    
    echo "Restart pcscd..."
    sudo systemctl restart pcscd
    
    echo "✓ pcscd restarted"
    echo ""
    
    # Show Status
    echo "Status:"
    sudo systemctl status pcscd --no-pager | head -20
    echo ""
    
    echo "Current pcscd process line:"
    ps aux | grep pcscd | grep -v grep
    echo ""
    
    if ps aux | grep pcscd | grep -q "disable-polkit"; then
        echo "✓✓✓ pcscd runs WITH --disable-polkit ✓✓✓"
    else
        echo "✗ pcscd is running WITHOUT --disable-polkit"
        echo "  Please start manually: sudo pcscd --disable-polkit"
    fi
    
else
    echo "⚠ No systemd - manual configuration required"
    echo ""
    echo "Start pcscd manually with:"
    echo "  sudo pkill pcscd"
    echo "  sudo pcscd --disable-polkit"
    echo ""
    echo "For permanent start after reboot:"
    echo "  Add to ~/.bashrc:"
    echo "  sudo pcscd --disable-polkit 2>/dev/null || true"
fi

echo ""
echo "═════════════════════════════════════════════════════════════════"
echo "  Finished! From now on pcscd always starts with --disable-polkit"
echo "═════════════════════════════════════════════════════════════════"
echo ""
