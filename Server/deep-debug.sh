#!/bin/bash
# deep-debug.sh
# Deep debugging of pcscd socket communication
# Run on Ubuntu Server

CONTAINER="${1:-ejbca-nitrokey-reverse-tunnel}"

echo "════════════════════════════════════════════════════════"
echo "  Deep PC/SC debug"
echo "════════════════════════════════════════════════════════"
echo ""

if docker ps > /dev/null 2>&1; then
    DOCKER="docker"
else
    DOCKER="sudo docker"
fi

##########################################################
echo "1. SSH tunnel status on Ubuntu Server:"
echo "─────────────────────────────────────────────────────"
echo "Active SSH remote forwards:"
ps aux | grep "ssh.*-R\|ssh.*StreamLocal" | grep -v grep || echo "  No SSH tunnel found with -R!"
echo ""

##########################################################
echo "2. Socket details on Ubuntu Server:"
echo "─────────────────────────────────────────────────────"
ls -la /run/pcscd/pcscd.comm 2>/dev/null || echo "  Socket not available!"
echo ""

# Check which process is holding the socket
echo "Which process is holding the socket?"
# ss shows Unix domain socket connections
ss -xp 2>/dev/null | grep pcscd || echo "  (ss -xp: no connections)"
lsof /run/pcscd/pcscd.comm 2>/dev/null || echo "  (lsof: no process is holding the socket)"
echo ""

##########################################################
echo "3. Is pcscd active on the Ubuntu server?"
echo "─────────────────────────────────────────────────────"
if pgrep -x pcscd > /dev/null; then
    echo "✓ pcscd läuft (PID: $(pgrep -x pcscd))"
    ps aux | grep pcscd | grep -v grep
else
    echo "✗ pcscd does NOT run on Ubuntu Server"
    echo "  This is CORRECT if the socket comes via SSH tunnel"
fi
echo ""

##########################################################
echo "4. Test: Can Ubuntu Server itself use the socket?"
echo "─────────────────────────────────────────────────────"
echo "Test pkcs11-tool directly on Ubuntu Server..."
if command -v pkcs11-tool > /dev/null 2>&1; then

    # Suche die Library
    for lib in \
        /usr/lib/x86_64-linux-gnu/opensc-pkcs11.so \
        /usr/lib64/opensc-pkcs11.so \
        /usr/lib/opensc-pkcs11.so; do
        if [ -f "$lib" ]; then
            HOST_LIB="$lib"
            break
        fi
    done

    if [ -n "$HOST_LIB" ]; then
        echo "Library: $HOST_LIB"
        PCSCD_COMM=/run/pcscd/pcscd.comm pkcs11-tool \
            --module "$HOST_LIB" \
            --list-slots 2>&1
    else
        echo "OpenSC not installed on Ubuntu Server"
        echo "  sudo apt install -y opensc"
    fi
else
    echo "pkcs11-tool not found"
    echo "  sudo apt install -y opensc"
fi
echo ""

##########################################################
echo "5. Test: What does the container user really see?"
echo "─────────────────────────────────────────────────────"

# Container users and groups
echo "Container Users/Groups:"
$DOCKER exec "$CONTAINER" id 2>&1
echo ""

# Kann Container-User den Socket lesen?
echo "Can Container-User open the socket?"
$DOCKER exec "$CONTAINER" sh -c "
    if [ -S /run/pcscd/pcscd.comm ]; then
        echo '✓ Socket is visible'
        ls -la /run/pcscd/pcscd.comm
        # Attempt to read (will fail but shows if permission is there)
        if [ -r /run/pcscd/pcscd.comm ]; then
            echo '✓ Socket is readable (permissions OK)'
        else
            echo '✗ Socket is NOT readable (permission problem!)'
        fi
        if [ -w /run/pcscd/pcscd.comm ]; then
            echo '✓ Socket is writable (permissions OK)'
        else
            echo '✗ Socket is NOT writable (permission problem!)'
        fi
    else
        echo '✗ Socket missing!'
    fi
" 2>&1
echo ""

##########################################################
echo "6. Direct pkcs11-tool diagnostics in the container:"
echo "─────────────────────────────────────────────────────"
echo "With PCSC_DEBUG=1 (shows what really happens):"
echo ""

$DOCKER exec "$CONTAINER" sh -c "
    PCSCLITE_DEBUG=1 pkcs11-tool \
        --module /usr/lib64/opensc-pkcs11.so \
        --list-slots 2>&1
" | head -40
echo ""

##########################################################
echo "7. Test: opensc-tool directly in the container:"
echo "─────────────────────────────────────────────────────"
$DOCKER exec "$CONTAINER" sh -c "
    opensc-tool --list-readers 2>&1
" 2>&1
echo ""

##########################################################
echo "8. Is the SSH tunnel a forward or reverse tunnel?"
echo "─────────────────────────────────────────────────────"
echo ""
echo "IMPORTANT: There are two directions:"
echo ""
echo "  A) From WSL2 → Ubuntu Server (remote-hsm-docker.sh):"
echo "     ssh -R /run/pcscd/pcscd.comm:/var/run/pcscd/pcscd.comm user@server"
echo "     → Socket on server is served by WSL2 pcscd"
echo ""
echo "  B) Only local pcscd on Ubuntu Server"
echo "     → No tunnel necessary, pcscd directly to server"
echo ""

echo "Current SSH connections to the server (from outside):"
ss -tn state established 2>/dev/null | grep ":22" | head -10
echo ""

echo "Active SSH sockets:"
ls -la /tmp/ssh-* 2>/dev/null || echo "  (no SSH sockets in /tmp)"
echo ""

##########################################################
echo "════════════════════════════════════════════════════════"
echo "  diagnosis summary"
echo "════════════════════════════════════════════════════════"
echo ""

PROBLEM=""

# SSH tunnel active?
if ! ps aux | grep -q "ssh.*-R\|ssh.*StreamLocal" 2>/dev/null; then
    echo "⚠ No SSH remote tunnel active"
    echo "  → start remote-hsm-docker.sh on WSL2!"
    PROBLEM="no_tunnel"
fi

# Socket available?
if [ ! -S /run/pcscd/pcscd.comm ]; then
    echo "✗ No socket available"
    PROBLEM="no_socket"
fi

# Socket permissions OK?
SOCKET_PERMS=$(stat -c "%a" /run/pcscd/pcscd.comm 2>/dev/null)
SOCKET_GROUP=$(stat -c "%G" /run/pcscd/pcscd.comm 2>/dev/null)
if [ "$SOCKET_PERMS" = "600" ] || [ "$SOCKET_GROUP" = "mario" -a "$SOCKET_PERMS" = "600" ]; then
    echo "✗ Socket has too restrictive permissions: $SOCKET_PERMS ($SOCKET_GROUP)"
    echo "  → sudo chown mario:pcscd /run/pcscd/pcscd.comm"
    echo "  → sudo chmod 660 /run/pcscd/pcscd.comm"
    PROBLEM="bad_perms"
fi

if [ -z "$PROBLEM" ]; then
    echo "Socket Permissions: OK ($SOCKET_PERMS, Group: $SOCKET_GROUP)"
    echo ""
    echo "The problem is probably with socket communication:"
    echo "The socket exists, but behind it no pcscd responds."
    echo ""
    echo "Possible causes:"
    echo "  1. SSH tunnel exists, but pcscd on WSL2 does not respond"
    echo "  2. Nitrokey is no longer accessible on WSL2"  
    echo "  3. SSH connection is unstable"
    echo ""
    echo "Solution:"
    echo "  1. In WSL2: ps aux | grep pcscd"
    echo "  2. In WSL2: sudo pcsc_scan"
    echo "  3. restart remote-hsm-docker.sh"
fi
echo ""
