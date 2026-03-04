# File Index - Remote HSM Docker

## 📚 Start Here

1. **README.md** (17 KB) - **READ THIS FIRST!**
   - Complete documentation
   - Architecture explanation
   - Installation guide
   - Troubleshooting
   - All script descriptions

2. **FILES_SUMMARY.md** (4 KB) - Overview of translated files

3. **TRANSLATION_GUIDE.md** (2 KB) - Guide for further translations

## 🚀 Quick Start Files

- **setup-ubuntu-server.sh** (7.4 KB) - One-time server setup
- **setup-pcscd-wsl2.sh** (2.7 KB) - Configure pcscd in WSL2
- **setup-sudo-nopasswd.sh** (2.1 KB) - Passwordless sudo setup
- **remote-hsm-docker.sh** (22 KB) - **Main tunnel script**

## 🐳 Docker Files

- **Dockerfile** (3.0 KB) - EJBCA with pcsc-lite 2.x
- **docker-compose.yml** (2.0 KB) - Service definition
- **ejbca/** (directory) - Configuration files

## 🪟 Windows Automation

- **start-nitrokey-tunnel-advanced.bat** (2.2 KB) - **One-click start**
- **attach-nitrokey-wsl.ps1** (5.4 KB) - Attach USB to WSL2
- **stop-nitrokey-tunnel.bat** (958 B) - Stop tunnel

## 🔍 Diagnostic Tools

- **deep-debug.sh** (8.1 KB) - **Comprehensive diagnostics**
- **test-pkcs11-container.sh** (8.1 KB) - Test HSM in container
- **container-deep-debug.sh** (4.2 KB) - Container-specific debug
- **lib-debug.sh** (3.8 KB) - Library dependency check
- **version-check.sh** (2.9 KB) - pcsc-lite version check

## 🛠️ Helper Scripts

- **rebuild-check.sh** (4.5 KB) - Rebuild and verify Docker image
- **rebuild-ejbca.sh** (5.0 KB) - Automated image rebuild
- **fix-compose-image.sh** (2.5 KB) - Fix docker-compose config
- **apply-socket-fix.sh** (4.4 KB) - Fix socket permissions
- **server-onetime-setup.sh** (4.3 KB) - Server prep script

## 📖 Additional Documentation

- **QUICKSTART.md** (4.1 KB) - Fast setup guide
- **WINDOWS-SETUP.md** (2.6 KB) - Windows-specific instructions
- **README-DOCKER.md** (9.5 KB) - Docker details
- **README-SSH-TUNNEL.md** (11 KB) - SSH tunnel details
- **SSH-REVERSE-TUNNEL.md** (7.5 KB) - Reverse tunnel explanation
- **REMOTE-HSM-WINDOWS-WSL2.md** (8.2 KB) - WSL2 setup guide

## 🗂️ File Organization by Use Case

### First Time Setup - Server
```bash
1. setup-ubuntu-server.sh
2. Dockerfile + docker-compose.yml
3. docker compose build
```

### First Time Setup - Windows/WSL2
```bash
1. attach-nitrokey-wsl.ps1 (Windows, as Admin)
2. setup-pcscd-wsl2.sh (in WSL2)
3. setup-sudo-nopasswd.sh (in WSL2)
4. Edit: remote-hsm-docker.sh (set REMOTE_HOST, REMOTE_USER)
```

### Daily Use
```bash
# Automatic (Recommended):
start-nitrokey-tunnel-advanced.bat (Windows, as Admin)

# Manual:
1. attach-nitrokey-wsl.ps1 (Windows)
2. remote-hsm-docker.sh (WSL2)
```

### Troubleshooting
```bash
# On Server:
deep-debug.sh
test-pkcs11-container.sh
container-deep-debug.sh

# In WSL2:
ps aux | grep pcscd
sudo pcsc_scan
```

### Rebuilding Docker Image
```bash
# If you need to update the container:
rebuild-check.sh
# Or:
rebuild-ejbca.sh
```

## 📊 File Size Overview

| Category | Files | Total Size |
|----------|-------|------------|
| Documentation | 11 | ~80 KB |
| Main Scripts | 5 | ~45 KB |
| Docker Files | 3 | ~6 KB |
| Windows Scripts | 3 | ~10 KB |
| Diagnostic Tools | 6 | ~35 KB |
| Helper Scripts | 5 | ~22 KB |
| **Total** | **33** | **~198 KB** |

## 🎯 Most Important Files

If you only need the essentials:

1. **README.md** - Complete guide
2. **remote-hsm-docker.sh** - Main script
3. **setup-ubuntu-server.sh** - Server setup
4. **Dockerfile + docker-compose.yml** - Container config
5. **start-nitrokey-tunnel-advanced.bat** - Windows automation
6. **deep-debug.sh** - When things go wrong

## ✅ Translation Status

- ✅ **README.md** - Complete English (newly written)
- ✅ **Shell scripts (.sh)** - Comments and messages translated
- ⚠️ **PowerShell (.ps1)** - Mostly English already
- ⚠️ **Batch files (.bat)** - Minimal German, mostly technical

## 🔒 Security Notes

All scripts are provided as-is. Please review before use:
- Scripts require sudo/admin privileges
- SSH keys are used for authentication
- pcscd runs with `--disable-polkit` flag
- Firewall rules should be configured separately

## 📝 License

All files: GNU Affero General Public License v3.0 (AGPL-3.0)

## 🤝 Support

Questions? Issues?
1. Read **README.md** thoroughly
2. Run **deep-debug.sh** for diagnostics
3. Check existing GitHub issues
4. Open new issue with debug output

---

**Quick Command Reference:**

```bash
# Server
./setup-ubuntu-server.sh          # One-time setup
./deep-debug.sh                    # Diagnostics
docker compose build               # Build image
docker compose up -d               # Start EJBCA

# WSL2
./setup-pcscd-wsl2.sh             # Configure pcscd
./setup-sudo-nopasswd.sh          # Remove password prompts
./remote-hsm-docker.sh            # Start tunnel (keep open!)

# Windows (PowerShell as Admin)
.\attach-nitrokey-wsl.ps1         # Attach HSM to WSL2
.\start-nitrokey-tunnel-advanced.bat  # All-in-one automation
```

**Remember:** Keep the tunnel window open while using the HSM!

---

Last updated: 2026-03-01
