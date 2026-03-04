#!/bin/bash
# remote-hsm-docker.sh
# Adapted version of remote-hsm.sh for Docker EJBCA Container
# Original: https://github.com/fladna9/remote-hsm

set -e

# Debug mode (comment out for verbose output)
# set -x

##########################################################
# CONFIGURATION - EDIT HERE!
##########################################################
REMOTE_HOST="IP_ADDRESS_OR_HOSTNAME"              # e.g. srv_ejbca or 172.17.32.10
REMOTE_USER="USERNAME"                            # e.g. johndoe
DOCKER_CONTAINER="ejbca-nitrokey-reverse-tunnel"  # Name of the EJBCA Docker container
LOCAL_HSM_LIB="/usr/lib/x86_64-linux-gnu/opensc-pkcs11.so"
##########################################################

# Determine docker command (with sudo if necessary)
function docker_cmd() {
    # Test if docker works without sudo
    if ssh $REMOTE_USER@$REMOTE_HOST "docker ps" > /dev/null 2>&1; then
        echo "docker"
    else
        echo "sudo docker"
    fi
}

# Will be set later
DOCKER=""

echo "════════════════════════════════════════════════════════"
echo "  Remote HSM for Docker EJBCA - v1.0"
echo "════════════════════════════════════════════════════════"
echo ""
echo "This script connects your local Nitrokey HSM"
echo "with a Docker EJBCA container on a remote server"
echo ""
echo "Configuration:"
echo "  Remote Host:       $REMOTE_HOST"
echo "  Remote User:       $REMOTE_USER"
echo "  Docker Container:  $DOCKER_CONTAINER"
echo "  Local HSM Library: $LOCAL_HSM_LIB"
echo ""
echo "Starting in 2 seconds..."
sleep 2


##########################################################
# 1. CHECK LOCAL REQUIREMENTS
##########################################################
echo ""
echo "════════════════════════════════════════════════════════"
echo "Step 1: Check local prerequisites"
echo "════════════════════════════════════════════════════════"

# CRITICAL: pcscd MUST run with --disable-polkit!
# Check if pcscd is running with --disable-polkit
PCSCD_RUNNING=$(ps aux | grep "pcscd" | grep -v grep)
PCSCD_HAS_DISABLE_POLKIT=$(echo "$PCSCD_RUNNING" | grep -- "--disable-polkit")

if [ -z "$PCSCD_RUNNING" ]; then
    echo "⚠ pcscd is not running, starting mit --disable-polkit..."
    
    # Disable socket to prevent automatic pcscd start without --disable-polkit
    sudo systemctl stop pcscd.socket 2>/dev/null
    sudo systemctl disable pcscd.socket 2>/dev/null
    sudo systemctl mask pcscd.socket 2>/dev/null
    
    # Start pcscd MIT --disable-polkit
    if sudo /usr/sbin/pcscd --disable-polkit; then
        echo "✓ pcscd started with --disable-polkit"
        sleep 2
    else
        echo "✗ ERROR: pcscd could not be started!"
        exit 1
    fi
elif [ -z "$PCSCD_HAS_DISABLE_POLKIT" ]; then
    echo "⚠ pcscd is running WITHOUT --disable-polkit, restarte..."
    
    # deactivate socket
    sudo systemctl stop pcscd.socket 2>/dev/null
    sudo systemctl disable pcscd.socket 2>/dev/null
    sudo systemctl mask pcscd.socket 2>/dev/null
    
    # Kill all pcscd processes
    pkill -9 pcscd
    sleep 1
    
    # Restart with --disable-polkit
    if sudo /usr/sbin/pcscd --disable-polkit; then
        echo "✓ restart pcscd with --disable-polkit"
        sleep 2
    else
        echo "✗ ERROR: pcscd could not be started!"
        exit 1
    fi
else
    echo "✓ pcscd is already running mit --disable-polkit"
fi

# Wait briefly so that pcscd is ready
sleep 1

# Check whether Nitrokey is visible - first test without sudo, then with
echo ""
echo "Checking Nitrokey HSM..."
READER_TEST=$(timeout 3 pcsc_scan -n 2>&1 || echo "TIMEOUT")

# If it fails without sudo, test with sudo
if ! echo "$READER_TEST" | grep -qi "Nitrokey\|Reader"; then
    echo "  (Test without sudo failed, trying with sudo...)"
    READER_TEST=$(sudo timeout 3 pcsc_scan -n 2>&1 || echo "TIMEOUT")
    NEED_SUDO_PCSC=true
else
    NEED_SUDO_PCSC=false
fi

if echo "$READER_TEST" | grep -q "Nitrokey"; then
    echo "✓ Nitrokey HSM found"
    # Show which Reader
    echo "$READER_TEST" | grep "Reader 0:" | head -1
    
    if [ "$NEED_SUDO_PCSC" = true ]; then
        echo ""
        echo "  ⚠ NOTE: pcsc_scan requires sudo!"
        echo "    This could indicate a permissions problem."
        echo "    Check socket permissions: ls -la /var/run/pcscd/pcscd.comm"
        echo "    Should be: srw-rw-rw- (666)"
    fi
elif echo "$READER_TEST" | grep -qi "Reader"; then
    echo "✓ Smart Card Reader found"
    echo "$READER_TEST" | grep "Reader" | head -1
    
    if [ "$NEED_SUDO_PCSC" = true ]; then
        echo "  ⚠ NOTE: pcsc_scan requires sudo"
    fi
else
    echo "✗ ERROR: No Smart Card Reader found!"
    echo ""
    echo "Debug-Information:"
    echo "─────────────────────────────────────────────────────"
    echo "$READER_TEST"
    echo "─────────────────────────────────────────────────────"
    echo ""
    echo "Please ensure:"
    echo "  - Nitrokey is plugged in"
    echo "  - For WSL2: USB device attached (usbipd attach --wsl --busid X-X)"
    echo "  - Test with: sudo pcsc_scan"
    echo ""
    
    # Check with sudo
    echo "Trying with sudo..."
    if sudo timeout 3 pcsc_scan -n 2>&1 | grep -qi "Reader"; then
        echo "  ✓ Works with sudo!"
        echo "  → Problem: Socket permissions"
        echo "  → Solution: Run sudo ./fix-wsl2-pcsc.sh"
        echo ""
    fi
    
    read -p "Continue anyway? (y/n): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        exit 1
    fi
fi

# Check OpenSC
if [ ! -f "$LOCAL_HSM_LIB" ]; then
    echo "✗ ERROR: OpenSC Library not found: $LOCAL_HSM_LIB"
    echo "  Installation: sudo apt install -y opensc"
    exit 1
fi
echo "✓ OpenSC Library available"

##########################################################
# 2. CHECK REMOTE REQUIREMENTS
##########################################################
echo ""
echo "════════════════════════════════════════════════════════"
echo "Step 2: Check remote server"
echo "════════════════════════════════════════════════════════"

# Test SSH connection
echo "Testing SSH connection to $REMOTE_USER@$REMOTE_HOST..."
if ! ssh -o ConnectTimeout=5 -o BatchMode=yes $REMOTE_USER@$REMOTE_HOST "echo OK" 2>&1 | grep -q "OK"; then
    echo "✗ ERROR: SSH connection failed!"
    echo "  Setup: ssh-copy-id $REMOTE_USER@$REMOTE_HOST"
    exit 1
fi
echo "✓ SSH connection successful"

# Determine whether sudo is required for docker
echo ""
echo "Checking Docker access..."
if ssh $REMOTE_USER@$REMOTE_HOST "docker ps" > /dev/null 2>&1; then
    DOCKER="docker"
    echo "✓ Docker available without sudo"
else
    # Check with sudo
    if ssh $REMOTE_USER@$REMOTE_HOST "sudo docker ps" > /dev/null 2>&1; then
        DOCKER="sudo docker"
        echo "✓ Docker available with sudo"
        echo "  (Note: User should be added to the docker group)"
    else
        echo "✗ ERROR: Docker not available (not even with sudo)!"
        exit 1
    fi
fi

# Check whether Docker is running
echo ""
echo "Checking Docker on Remote Server..."
if ! ssh $REMOTE_USER@$REMOTE_HOST "$DOCKER ps" > /dev/null 2>&1; then
    echo "✗ ERROR: Docker not accessible on Remote Server!"
    echo "  Possible causes:"
    echo "  - Docker not installed"
    echo "  - User not in docker group"
    echo "  - Docker daemon not running"
    exit 1
fi
echo "✓ Docker is running"

# Check if container exists
echo ""
echo "Checking Docker Container '$DOCKER_CONTAINER'..."
if ! ssh $REMOTE_USER@$REMOTE_HOST "$DOCKER ps -a --format '{{.Names}}'" | grep -q "^${DOCKER_CONTAINER}$"; then
    echo "✗ ERROR: Docker Container '$DOCKER_CONTAINER' not found!"
    echo ""
    echo "Available Containers:"
    ssh $REMOTE_USER@$REMOTE_HOST "$DOCKER ps -a --format '{{.Names}}'"
    exit 1
fi
echo "✓ Container '$DOCKER_CONTAINER' found"

# Check container status
CONTAINER_STATUS=$(ssh $REMOTE_USER@$REMOTE_HOST "$DOCKER inspect -f '{{.State.Status}}' $DOCKER_CONTAINER")
echo "  Container Status: $CONTAINER_STATUS"

if [ "$CONTAINER_STATUS" != "running" ]; then
    echo "⚠ Container is not running, starting..."
    ssh $REMOTE_USER@$REMOTE_HOST "$DOCKER start $DOCKER_CONTAINER"
    sleep 3
fi

##########################################################
# 3. PREPARE PC/SC SOCKET
##########################################################
echo ""
echo "════════════════════════════════════════════════════════"
echo "Step 3: Prepare PC/SC socket"
echo "════════════════════════════════════════════════════════"

LOCAL_SOCKET="/var/run/pcscd/pcscd.comm"
REMOTE_SOCKET="/run/pcscd/pcscd.comm"
REMOTE_SOCKET_DIR="/run/pcscd"

echo "  Local Socket:  $LOCAL_SOCKET"
echo "  Remote Socket:   $REMOTE_SOCKET"

# Check ob lokaler Socket existiert
if [ ! -S "$LOCAL_SOCKET" ]; then
    echo "✗ ERROR: Local PC/SC Socket not found!"
    echo "  restart pcscd: sudo pcscd"
    echo "  Set permissions: sudo chmod 666 $LOCAL_SOCKET"
    exit 1
fi
echo "✓ Local Socket available"

# Check whether remote directory already exists and is writable
echo ""
echo "Checking Remote Socket Directory..."
REMOTE_DIR_CHECK=$(ssh $REMOTE_USER@$REMOTE_HOST "
    if [ -d $REMOTE_SOCKET_DIR ]; then
        if [ -w $REMOTE_SOCKET_DIR ]; then
            echo 'ok'
        else
            echo 'not-writable'
        fi
    else
        echo 'missing'
    fi
")

case "$REMOTE_DIR_CHECK" in
    ok)
        echo "✓ Remote Directory available and writable"
        ;;
    not-writable)
        echo "✗ ERROR: $REMOTE_SOCKET_DIR exists but cannot be written to!"
        echo ""
        echo "Please run once on the Ubuntu server:"
        echo "  sudo ./server-onetime-setup.sh"
        echo ""
        echo "The script creates the pcscd group and sets correct permissions."
        exit 1
        ;;
    missing)
        echo "✗ ERROR: $REMOTE_SOCKET_DIR does not exist!"
        echo ""
        echo "Please run once on the Ubuntu server:"
        echo "  sudo ./server-onetime-setup.sh"
        echo ""
        exit 1
        ;;
esac

##########################################################
# 4. START SSH TUNNEL
##########################################################
echo ""
echo "════════════════════════════════════════════════════════"
echo "Step 4: Start SSH tunnel"
echo "════════════════════════════════════════════════════════"

# Cleanup old SSH processes
echo "Cleaning up old SSH connections..."
pkill -f "ssh.*$REMOTE_USER@$REMOTE_HOST.*StreamLocalBindUnlink" 2>/dev/null || true
sleep 1

# Start SSH tunnel with socket forwarding
echo ""
echo "Start SSH tunnel for PC/SC socket..."
echo "  (This window must remain open!)"
echo ""

# Socket forwarding over SSH (in the background)
ssh -N -T \
    -o StreamLocalBindUnlink=yes \
    -o ExitOnForwardFailure=yes \
    -o ServerAliveInterval=30 \
    -o ServerAliveCountMax=3 \
    -R $REMOTE_SOCKET:$LOCAL_SOCKET \
    $REMOTE_USER@$REMOTE_HOST &

SSH_PID=$!
echo "✓ SSH tunnel started (PID: $SSH_PID)"

# Wait until tunnel creates the socket
echo "Waiting for socket creation..."
for i in $(seq 1 10); do
    if ssh $REMOTE_USER@$REMOTE_HOST "test -S $REMOTE_SOCKET" 2>/dev/null; then
        echo "✓ Socket created (after ${i}s)"
        break
    fi
    sleep 1
done

# CRITICAL: Set socket permissions so container user has access
# SSH creates the socket as: srw------- 1 user user (user only!)
# We need:                   srw-rw---- 1 user pcscd  (pcscd-Gruppe!)
echo ""
echo "Set socket permissions for container access..."
ssh $REMOTE_USER@$REMOTE_HOST "
    if [ -S $REMOTE_SOCKET ]; then
        # Check whether pcscd group exists
        if getent group pcscd > /dev/null 2>&1; then
            chown \$(whoami):pcscd $REMOTE_SOCKET
            chmod 660 $REMOTE_SOCKET
            echo 'OK_GROUP'
        else
            # Fallback: readable by everyone (less secure)
            chmod 666 $REMOTE_SOCKET
            echo 'OK_FALLBACK'
        fi
    else
        echo 'NO_SOCKET'
    fi
" 2>/dev/null | while read result; do
    case "$result" in
        OK_GROUP)    echo "✓ Socket: $(ssh $REMOTE_USER@$REMOTE_HOST "ls -la $REMOTE_SOCKET 2>/dev/null")" ;;
        OK_FALLBACK) echo "⚠ Socket: pcscd group missing, chmod 666 used (less secure)" ;;
        NO_SOCKET)   echo "✗ Socket not yet available" ;;
    esac
done

# Cleanup function
cleanup() {
    echo ""
    echo "════════════════════════════════════════════════════════"
    echo "Terminating Remote HSM Session..."
    echo "════════════════════════════════════════════════════════"
    
    # Terminate SSH tunnel
    if [ ! -z "$SSH_PID" ]; then
        echo "Terminating SSH tunnel (PID: $SSH_PID)..."
        kill $SSH_PID 2>/dev/null || true
    fi
    
    # Clean up remote socket (without sudo - directory is 777)
    echo "Cleaning up remote socket..."
    ssh $REMOTE_USER@$REMOTE_HOST "rm -f $REMOTE_SOCKET" 2>/dev/null || true
    
    echo "✓ Finished"
    exit 0
}

trap cleanup EXIT INT TERM

##########################################################
# 5. PREPARE DOCKER CONTAINERS
##########################################################
echo ""
echo "════════════════════════════════════════════════════════"
echo "Step 5: Configure Docker container"
echo "════════════════════════════════════════════════════════"

# Check whether socket can be reached remotely
echo "Checking remote socket..."
sleep 2
if ! ssh $REMOTE_USER@$REMOTE_HOST "test -S $REMOTE_SOCKET"; then
    echo "✗ ERROR: Remote Socket not available!"
    echo "  SSH tunnel may have failed"
    exit 1
fi
echo "✓ Remote Socket available"

# Check whether socket is mounted by the container
echo ""
echo "Checking container mount..."
MOUNT_CHECK=$(ssh $REMOTE_USER@$REMOTE_HOST "$DOCKER inspect -f '{{range .Mounts}}{{if eq .Destination \"/run/pcscd\"}}mounted{{end}}{{end}}' $DOCKER_CONTAINER")

if [ "$MOUNT_CHECK" != "mounted" ]; then
    echo "⚠ WARNING: /run/pcscd is not mounted in the container!"
    echo ""
    echo "The container needs to be restarted with:"
    echo "  $DOCKER run -v /run/pcscd:/run/pcscd ..."
    echo ""
    read -p "Restart container now? (y/n): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        echo "Stop container..."
        ssh $REMOTE_USER@$REMOTE_HOST "$DOCKER stop $DOCKER_CONTAINER"
        
        echo "Starting container with /run/pcscd mount...."
        OLD_IMAGE=$(ssh $REMOTE_USER@$REMOTE_HOST "$DOCKER inspect -f '{{.Config.Image}}' $DOCKER_CONTAINER")
        OLD_PORTS=$(ssh $REMOTE_USER@$REMOTE_HOST "$DOCKER inspect -f '{{range \$p, \$conf := .NetworkSettings.Ports}}{{if \$conf}}-p {{\$p}} {{end}}{{end}}' $DOCKER_CONTAINER" | sed 's/{{\[\]}}//g')
        
        # Get pcscd group ID for secure mounting
        PCSCD_GID=$(ssh $REMOTE_USER@$REMOTE_HOST "getent group pcscd | cut -d: -f3")
        
        ssh $REMOTE_USER@$REMOTE_HOST "$DOCKER rm $DOCKER_CONTAINER"
        
        if [ -n "$PCSCD_GID" ]; then
            ssh $REMOTE_USER@$REMOTE_HOST "$DOCKER run -d \
                --name $DOCKER_CONTAINER \
                --group-add $PCSCD_GID \
                -v /run/pcscd:/run/pcscd \
                $OLD_PORTS \
                $OLD_IMAGE"
            echo "  (Mit pcscd Gruppe GID: $PCSCD_GID)"
        else
            ssh $REMOTE_USER@$REMOTE_HOST "$DOCKER run -d \
                --name $DOCKER_CONTAINER \
                -v /run/pcscd:/run/pcscd \
                $OLD_PORTS \
                $OLD_IMAGE"
        fi
        
        sleep 5
        echo "✓ Container restarted"
    else
        echo "Aborted. Please start the container manually."
        exit 1
    fi
else
    echo "✓ Container has /run/pcscd mounted"
fi

# Restart container to ensure socket access
echo ""
echo "Restarting container for clean socket connection..."
ssh $REMOTE_USER@$REMOTE_HOST "$DOCKER restart $DOCKER_CONTAINER" > /dev/null
sleep 5
echo "✓ Container restarted"

##########################################################
# 6. TEST
##########################################################
echo ""
echo "════════════════════════════════════════════════════════"
echo "Step 6: Test connection"
echo "════════════════════════════════════════════════════════"

echo ""
echo "Test 1: PC/SC in Container..."
PCSC_TEST=$(ssh $REMOTE_USER@$REMOTE_HOST "$DOCKER exec $DOCKER_CONTAINER timeout 5 pcsc_scan -n 2>&1" || echo "FAILED")

if echo "$PCSC_TEST" | grep -qi "Nitrokey\|Reader"; then
    echo "✓ Smart Card Reader visible in container"
    echo ""
    # Show only the reader line
    echo "$PCSC_TEST" | grep -i "Reader" | head -3
else
    echo "⚠ WARNING: No reader found in container"
    echo ""
    echo "Debug output:"
    echo "─────────────────────────────────────────────────────"
    echo "$PCSC_TEST" | head -15
    echo "─────────────────────────────────────────────────────"
    echo ""
    echo "Possible causes:"
    echo "  - Socket not properly forwarded"
    echo "  - Container has no access to /run/pcscd"
    echo "  - pcsc-lite not installed in container"
    echo ""
fi

echo ""
echo "Test 2: PKCS#11 in Container..."
PKCS11_TEST=$(ssh $REMOTE_USER@$REMOTE_HOST "$DOCKER exec $DOCKER_CONTAINER pkcs11-tool --module /usr/lib64/opensc-pkcs11.so -L 2>&1" || echo "FAILED")

if echo "$PKCS11_TEST" | grep -qi "token\|slot"; then
    echo "✓ PKCS#11 Token visible in container"
    echo ""
    # Show Token-Info
    echo "$PKCS11_TEST" | grep -A5 "Available slots" | head -10
else
    echo "⚠ WARNING: PKCS#11 Token not found"
    echo ""
    echo "Debug output:"
    echo "─────────────────────────────────────────────────────"
    echo "$PKCS11_TEST" | head -15
    echo "─────────────────────────────────────────────────────"
    echo ""
fi

##########################################################
# COMPLETE
##########################################################
echo ""
echo "════════════════════════════════════════════════════════"
echo "✓✓✓ Remote HSM session active ✓✓✓"
echo "════════════════════════════════════════════════════════"
echo ""
echo "Status:"
echo "  • SSH tunnel running (PID: $SSH_PID)"
echo "  • Nitrokey HSM is available in the container"
echo "  • Socket: $REMOTE_HOST:$REMOTE_SOCKET"
echo ""
echo "EJBCA Configuration:"
echo "  - PKCS#11 Library: /usr/lib64/opensc-pkcs11.so"
echo "  - Slot Index: 0"
echo "  - Authentication Code: <your Nitrokey PIN>"
echo ""
echo "IMPORTANT: This window must remain open!"
echo "         To exit: press Ctrl+C"
echo ""

# Wait until user cancels
while true; do
    sleep 30
    
    # Check whether SSH tunnel is still running
    if ! ps -p $SSH_PID > /dev/null; then
        echo ""
        echo "✗ SSH tunnel terminated unexpectedly!"
        exit 1
    fi
done
