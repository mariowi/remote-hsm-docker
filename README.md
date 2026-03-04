# Remote HSM for Dockerized EJBCA

## Introduction

This project enables you to use a locally connected Hardware Security Module (HSM) with a remote EJBCA instance running in a Docker container. The solution uses an SSH tunnel to securely forward the PC/SC socket from your local Windows/WSL2 environment to the remote Docker host.

The project is inspired by [fladna9/remote-hsm](https://github.com/fladna9/remote-hsm). Which is described in detail on [PKI and HSM in a SME – 4/4 – Forwarding an HSM to remote EJBCA](https://fladnag.net/?page_id=232)

**Key Features:**
- ✅ Secure SSH tunnel for HSM communication
- ✅ Works with Nitrokey HSM and other PKCS#11 compatible devices
- ✅ Automated setup scripts for Windows, WSL2, and Ubuntu Server
- ✅ No HSM drivers needed on the remote server
- ✅ Full integration with dockerized EJBCA

## Architecture

```
┌─────────────────┐         ┌──────────────────┐         ┌─────────────────────┐
│  Windows Host   │         │   Ubuntu Server  │         │  EJBCA Container    │
│                 │         │                  │         │                     │
│  ┌───────────┐  │   SSH   │  ┌─────────────┐ │  Mount  │  ┌───────────────┐  │
│  │ pcscd     │──┼─Tunnel──┼─▶│/run/pcscd/ │─┼────────▶│  │ OpenSC +      │  │
│  │ (WSL2)    │  │         │  │pcscd.comm   │ │         │  │ PKCS#11       │  │
│  └───────────┘  │         │  └─────────────┘ │         │  └───────────────┘  │
│       ▲         │         │                  │         │         │           │
│       │         │         │                  │         │         ▼           │
│  ┌────┴──────┐  │         │                  │         │  ┌───────────────┐  │
│  │  Nitrokey │  │         │                  │         │  │    EJBCA      │  │
│  │  HSM      │  │         │                  │         │  │  Crypto Token │  │
│  └───────────┘  │         │                  │         │  └───────────────┘  │
└─────────────────┘         └──────────────────┘         └─────────────────────┘
```

## Why Remote HSM?

**Use Case:** You want to run EJBCA on a remote server (cloud, VM, or datacenter) but keep the HSM physically with you for security reasons.

**Challenges Solved:**
1. USB HSMs cannot be directly attached to remote Docker containers
2. Physical HSM access is often required for security compliance
3. Network-based HSMs are expensive
4. Cloud providers don't support USB passthrough

**This Solution:**
- Keeps the HSM locally under your physical control
- Establishes a secure encrypted tunnel to the remote server
- Forwards the PC/SC smart card interface
- Makes the HSM appear as if it were directly connected to the Docker container

## Requirements

### Local Machine (Windows)
- Windows 11 (tested) or Windows 10 with WSL2
- WSL2 with Ubuntu 22.04 or 24.04
- usbipd-win installed (for USB passthrough to WSL2)
- PowerShell 5.1 or higher
- Nitrokey HSM or compatible PKCS#11 device

### Remote Server
- Ubuntu Server 22.04 or 24.04 (tested)
- Docker and Docker Compose installed
- SSH access with key-based authentication recommended
- Minimum 2GB RAM, 20GB disk space

### Network
- SSH access from local machine to remote server (port 22)
- Stable internet connection for the SSH tunnel

## Quick Start

### 1. Server Setup (One-Time)

On your Ubuntu Server:

```bash
# Download and run the setup script
wget https://raw.githubusercontent.com/yourusername/remote-hsm-docker/main/Server/setup-ubuntu-server.sh
chmod +x setup-ubuntu-server.sh
./setup-ubuntu-server.sh

# Create project directory
mkdir -p ~/ejbca
cd ~/ejbca

# Copy files from this repository:
# - Server/Dockerfile
# - Server/docker-compose.yml
# - Server/ejbca/conf/web.properties
# - Server/deep-debug.sh (optional, for troubleshooting)
# Set owner for web.properties to 10001:0 (requiered for all Files mounted to ejbca container)
# Adapt docker-compose.yml to your own needs


# Build and start EJBCA
docker compose build
docker compose up -d
```

### 2. Windows Setup (One-Time)

On your Windows machine:

1. Install usbipd-win:
   - Download from https://github.com/dorssel/usbipd-win/releases
   - Run installer as Administrator

2. Install WSL2 with Ubuntu:
   ```powershell
   wsl --install -d Ubuntu-24.04
   ```

3. Copy scripts to your Windows machine:
   - `Windows-Host/attach-nitrokey-wsl.ps1`
   - `Windows-Host/start-nitrokey-tunnel-advanced.bat`
   - `Windows-Host/WSL/*` → Copy to WSL home directory

4. In WSL2, run setup scripts:
   ```bash
   chmod +x setup-*.sh remote-hsm-docker.sh
   
   # Configure pcscd to run without polkit restrictions
   ./setup-pcscd-wsl2.sh
   
   # Allow sudo commands without password (optional but recommended)
   ./setup-sudo-nopasswd.sh
   
   # Edit remote-hsm-docker.sh and set your server details:
   # - REMOTE_HOST: Your server IP or hostname
   # - REMOTE_USER: Your SSH username
   nano remote-hsm-docker.sh
   ```

### 3. Daily Usage

**Automatic Method (Recommended):**

1. Plug in your Nitrokey HSM
2. Right-click `start-nitrokey-tunnel-advanced.bat` → Run as Administrator
3. The script will:
   - Attach the Nitrokey to WSL2
   - Start the SSH tunnel
   - Keep the tunnel alive in a separate window

**Manual Method:**

1. In PowerShell (as Administrator):
   ```powershell
   # Attach Nitrokey to WSL2
   .\attach-nitrokey-wsl.ps1
   ```

2. In WSL2:
   ```bash
   # Start the tunnel
   ./remote-hsm-docker.sh
   ```

3. Keep the WSL2 window open! The tunnel stays active as long as the script runs.

### 4. Using the HSM in EJBCA

1. Open EJBCA admin interface: `https://your-server:8443/ejbca/adminweb/`

2. Navigate to: **CA Functions → Crypto Tokens**

3. Create a new Crypto Token:
   - **Type:** PKCS#11
   - **PKCS#11 Library:** `/usr/lib64/opensc-pkcs11.so`
   - **Slot List Index:** `0` (or use Slot Label: `SmartCard-HSM`)
   - **Authentication Code:** Your Nitrokey PIN

4. Test the token - if successful, you'll see your HSM's keys!

## Troubleshooting

### HSM Not Detected

**On Ubuntu Server:**
```bash
# Run diagnostic script
cd ~/ejbca
./deep-debug.sh
```

This will show you:
- SSH tunnel status
- Socket permissions
- Container access to HSM
- Detailed error messages

**Common Issues:**

1. **"No slots" error:**
   - Check if pcscd is running with `--disable-polkit` in WSL2:
     ```bash
     ps aux | grep pcscd
     ```
   - Should show: `/usr/sbin/pcscd --disable-polkit`

2. **Socket permission denied:**
   - Check socket permissions on server:
     ```bash
     ls -la /run/pcscd/pcscd.comm
     # Should be: srw-rw---- mario pcscd
     ```

3. **SSH tunnel disconnects:**
   - Check network stability
   - Look for "ServerAlive" messages
   - Restart `remote-hsm-docker.sh`

4. **Container can't access socket:**
   - Verify in docker-compose.yml:
     ```yaml
     group_add:
       - "988"  # pcscd group GID
     volumes:
       - /run/pcscd:/run/pcscd
     ```

### Debug Mode

Enable verbose output in scripts:

**WSL (remote-hsm-docker.sh):**
```bash
# Uncomment this line:
set -x
```

**PowerShell (attach-nitrokey-wsl.ps1):**
Add `-Verbose` when running commands.

## Script Reference

### Server Scripts

#### `setup-ubuntu-server.sh`
**Purpose:** One-time setup script for the Ubuntu server.

**What it does:**
- Installs Docker and Docker Compose
- Installs required packages (opensc, pcscd)
- Creates `pcscd` group for socket permissions
- Configures system for HSM access
- Sets up directory structure

**Usage:**
```bash
./setup-ubuntu-server.sh
```

#### `Dockerfile`
**Purpose:** Builds the EJBCA container with HSM support.

**What it does:**
- Uses EJBCA CE base image (Rocky Linux 9)
- Replaces `libpcsclite` 1.9.4 with version 2.x from Ubuntu 22.04
  - Fixes "CMD_VERSION" compatibility issue with WSL2 pcscd 2.0.3
- Installs OpenSC for PKCS#11 support
- Configures socket access for the container

**Build:**
```bash
docker compose build
```

#### `docker-compose.yml`
**Purpose:** Defines the EJBCA container and dependencies.

**Key configurations:**
- **group_add:** Adds container user to `pcscd` group for socket access
- **volumes:** Mounts `/run/pcscd` for HSM communication
- **healthcheck:** Ensures MariaDB is ready before EJBCA starts
- **ports:** Exposes EJBCA web interfaces (8080, 8443)

#### `deep-debug.sh`
**Purpose:** Comprehensive diagnostic tool for troubleshooting.

**What it checks:**
1. SSH tunnel status and process
2. Socket file permissions and ownership
3. pcscd daemon status on server
4. Direct socket access test
5. Container user permissions
6. PKCS#11 library access from container
7. Detailed protocol-level debugging

**Usage:**
```bash
./deep-debug.sh
```

### Windows Host Scripts

#### `attach-nitrokey-wsl.ps1`
**Purpose:** Attaches the Nitrokey USB device to WSL2.

**What it does:**
- Checks for Administrator privileges
- Verifies usbipd-win is installed
- Detects Nitrokey HSM automatically
- Binds and attaches device to WSL2
- Handles already-attached devices gracefully

**Usage:**
```powershell
.\attach-nitrokey-wsl.ps1
```

**Options:**
- **D**etach: Remove device from WSL2
- **R**e-attach: Detach and re-attach (useful if device misbehaves)
- **A**bort: Cancel operation

#### `start-nitrokey-tunnel-advanced.bat`
**Purpose:** Master automation script for daily use.

**What it does:**
1. Checks Administrator privileges
2. Verifies WSL2 is running
3. Calls `attach-nitrokey-wsl.ps1` to attach HSM
4. Opens Windows Terminal with `remote-hsm-docker.sh` running
5. Keeps tunnel window open and monitored

**Usage:**
- Right-click → "Run as Administrator"

**Configuration (edit these variables):**
```batch
set WSL_DISTRO=Ubuntu
set REMOTE_SERVER=172.25.250.11
set REMOTE_USER=mario
```
### Alternative batch scripts to start/stop
The scripts are stored under `./Windows-Host/AUTO_BATCH_files/`.
#### `start-nitrokey-tunnel.bat`
**Purpose:** Simple script to use the Nitrokey HSM in a remote Docker container

**What it does:**
1. Checks Administrator privileges
2. Verifies WSL2 is running
3. Calls `attach-nitrokey-wsl.ps1` to attach HSM
4. Opens Windows Terminal with `remote-hsm-docker.sh` running
5. Keeps tunnel window open and monitored

**Usage:**
- Right-click → "Run as Administrator"

#### `start-nitrokey-silent.bat`
**Purpose:** Simple script to start the Nitrokey Tunnel in the background.

**What it does:**
1. Checks Administrator privileges
2. Verifies WSL2 is running
3. Calls `attach-nitrokey-wsl.ps1` to attach HSM
4. Opens Windows Terminal with `remote-hsm-docker.sh` running
5. Keeps tunnel window open and monitored

**Usage:**
- Right-click → "Run as Administrator"

#### `stop-nitrokey-tunnel.bat`
**Purpose:** Simple script to stop the Nitrokey Tunnel running in the background..

**What it does:**
1. Checks if `remote-hsm-docker.sh` is running
2. Terminates SSH tunnel in WSL2
3. Detach Nitrokey from WSL2

**Usage:**
- Right-click → "Run as Administrator"


### WSL Scripts

#### `remote-hsm-docker.sh`
**Purpose:** Main script that establishes the HSM tunnel.

**What it does:**
1. **Local Prerequisites:**
   - Ensures pcscd runs with `--disable-polkit`
   - Verifies Nitrokey is detected
   - Checks OpenSC library exists

2. **Remote Server Checks:**
   - Tests SSH connectivity
   - Verifies Docker access
   - Confirms container is running

3. **SSH Tunnel:**
   - Creates reverse tunnel: `/run/pcscd/pcscd.comm` (remote) ← `/var/run/pcscd/pcscd.comm` (local)
   - Sets correct socket permissions (660, group: pcscd)
   - Monitors tunnel health (ServerAlive)

4. **Container Configuration:**
   - Verifies socket mount in container
   - Tests PKCS#11 access from container

5. **Keep-Alive:**
   - Runs until Ctrl+C is pressed
   - Maintains tunnel connection

**Configuration (edit at top of file):**
```bash
REMOTE_HOST="your-server-ip"
REMOTE_USER="your-username"
DOCKER_CONTAINER="ejbca-nitrokey-reverse-tunnel"
```

**Usage:**
```bash
./remote-hsm-docker.sh
```

**Important:** Keep this terminal window open! Closing it terminates the tunnel.

#### `setup-pcscd-wsl2.sh`
**Purpose:** Configures pcscd to run without polkit restrictions.

**What it does:**
- Creates systemd service override
- Adds `--disable-polkit` flag to pcscd startup
- Restarts pcscd with new configuration
- Prevents automatic socket-triggered start (which doesn't use override)

**Why necessary:**
- By default, pcscd 2.x uses polkit for authorization
- Remote connections (via SSH tunnel) are rejected as "unauthorized"
- `--disable-polkit` allows socket-based access without user authentication
- This is safe because the SSH tunnel itself provides authentication

**Usage (one-time):**
```bash
./setup-pcscd-wsl2.sh
```

#### `setup-sudo-nopasswd.sh`
**Purpose:** Allows specific sudo commands without password prompt.

**What it does:**
- Creates `/etc/sudoers.d/pcscd-nopasswd` file
- Allows passwordless sudo for:
  - `/usr/sbin/pcscd` commands
  - `systemctl` operations on pcscd
  - `pkill pcscd`
  - `pcsc_scan` for testing

**Why necessary:**
- `remote-hsm-docker.sh` may need to restart pcscd
- Without this, you'd have to enter password during script execution
- Improves automation and user experience

**Security:**
- Only specific commands are allowed
- Only for the current user
- All commands are HSM-related, low security risk

**Usage (optional, one-time):**
```bash
./setup-sudo-nopasswd.sh
```

### Batch Files (AUTO_BATCH_files/)

These are older/alternative automation scripts. The main script `start-nitrokey-tunnel-advanced.bat` in the Windows-Host root is recommended instead.

## Security Considerations

### What This Solution Does

✅ **Encrypts all HSM communication** via SSH tunnel
✅ **Requires physical HSM access** - you control the device
✅ **No HSM drivers on remote server** - attack surface reduced
✅ **SSH key authentication recommended** - no passwords in transit

### What to Be Aware Of

⚠️ **Single point of failure:** If your Windows machine goes offline, EJBCA loses HSM access
⚠️ **Network dependency:** Unstable connection = interrupted HSM operations
⚠️ **polkit disabled:** Local pcscd allows socket access without user authentication (mitigated by SSH tunnel authentication)

### Best Practices

1. **Use SSH key-based authentication:**
   ```bash
   ssh-keygen -t ed25519
   ssh-copy-id user@remote-server
   ```

2. **Restrict SSH access:**
   - Configure firewall to allow SSH only from your IP
   - Use fail2ban to prevent brute-force attacks

3. **Monitor the tunnel:**
   - The `remote-hsm-docker.sh` window shows connection status
   - Set up alerts for tunnel disconnection

4. **Backup HSM data:**
   - Export your keys periodically
   - Store DKEK shares securely (for Nitrokey HSM)

5. **Physical security:**
   - Keep the HSM in a locked drawer when not in use
   - Remove HSM from USB when tunnel is not needed

## Advanced Configuration

### Custom PKCS#11 Library Path

If not using OpenSC, edit in `remote-hsm-docker.sh`:

```bash
LOCAL_HSM_LIB="/path/to/your/pkcs11.so"
```

And in EJBCA Crypto Token configuration:
```
PKCS#11 Library: /usr/lib64/your-library.so
```

### Multiple HSMs

To support multiple HSMs, modify `remote-hsm-docker.sh`:

```bash
# List all available slots
pcsc_scan -n

# Use specific slot in EJBCA:
Slot List Index: 1  # Second HSM
```

### Auto-Start on Boot

**Windows (optional):**

1. Create a scheduled task:
   - Trigger: At log on
   - Action: Run `start-nitrokey-tunnel-advanced.bat`
   - Run with highest privileges

**Not recommended for production** - you should manually start the tunnel when needed for security.

## Technical Details

### The pcsc-lite Version Mismatch Problem

**Background:**
- EJBCA base image (Rocky Linux 9) includes `pcsc-lite 1.9.4`
- WSL2 Ubuntu uses `pcscd 2.0.3`
- These versions use incompatible protocols:
  - v1.9.4: Legacy protocol
  - v2.0.3: Introduces `CMD_VERSION` handshake

**Error without fix:**
```
Your pcscd is too old and does not support CMD_VERSION
```

**Solution:**
The Dockerfile replaces the container's `libpcsclite.so.1` with version 2.x from Ubuntu 22.04:

```dockerfile
FROM ubuntu:22.04 AS pcsc-extractor
RUN apt-get install -y libpcsclite1
# Extract libpcsclite.so.1 (43KB, version 2.x)

FROM keyfactor/ejbca-ce:latest
# Replace old libpcsclite.so.1 (15KB, v1.9.4)
COPY --from=pcsc-extractor /collect/libpcsclite.so.1.0.0 /usr/lib64/
RUN ln -sf libpcsclite.so.1.0.0 /usr/lib64/libpcsclite.so.1
```

**Result:** Container and WSL2 both use v2.x protocol → Compatible! ✓

### Socket Permissions and Groups

**Problem:** Docker containers run as non-root user, can't access root-owned sockets.

**Solution:** Group-based permissions:

1. **Server:** Create `pcscd` group
   ```bash
   sudo groupadd -r pcscd
   sudo usermod -aG pcscd $USER
   ```

2. **Socket:** Owned by `user:pcscd`, permissions `660`
   ```bash
   srw-rw---- mario pcscd /run/pcscd/pcscd.comm
   ```

3. **Container:** Added to `pcscd` group via docker-compose.yml
   ```yaml
   group_add:
     - "988"  # GID of pcscd group
   ```

4. **Result:** Container user (UID 10001) can access socket via group membership! ✓

## Known bugs
- Currently no operation with mariadb is possible with the configuration in `docker-compose.yml`. Therefore the AREA is commented out and the internal H2 DB is used.
      
   There is currently no time for deeper troubleshooting

## Changelog

### Version 1.0 (2026-02-27)
- Initial release
- Support for Nitrokey HSM via WSL2
- Dockerized EJBCA with remote HSM access
- Automated setup scripts for Windows and Ubuntu
- Comprehensive troubleshooting tools

## Contributing

Contributions are welcome! Please:
1. Fork the repository
2. Create a feature branch
3. Test your changes thoroughly
4. Submit a pull request with clear description

## License

This project is licensed under the Apache-2.0 license.

See [LICENSE](LICENSE) file for details.

## Credits

- Original `remote-hsm.sh` concept: https://github.com/fladna9/remote-hsm
- Adapted for Docker and enhanced by Mario Wicke
- EJBCA Community Edition: https://www.ejbca.org/
- Nitrokey HSM: https://www.nitrokey.com/
- OpenSC Project: https://github.com/OpenSC/OpenSC
- Claude 4.5 Sonnet was used as an AI assistant

## Support

For issues, questions, or feature requests:
- Open an issue on GitHub
- Check existing issues for solutions
- Run `deep-debug.sh` and include output in bug reports

---

**Made with ❤️ for secure, accessible PKI infrastructure**
