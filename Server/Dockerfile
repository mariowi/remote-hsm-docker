# Dockerfile for EJBCA with remote-hsm (Nitrokey via SSH tunnel)
#
# Problem: EJBCA (Rocky 9) has pcsc-lite 1.9.4, WSL2 has 2.0.3 → mismatch
# Solution: Use pcsc-lite 2.x from Ubuntu 22.04 (glibc-compatible!)
#           AlmaLinux 9 EPEL doesn't have 2.x, AlmaLinux 10 needs too new glibc

FROM keyfactor/ejbca-ce:latest AS ejbca-base

# ── Stage 1: Get pcsc-lite 2.x from Ubuntu 22.04 ─────────
FROM ubuntu:22.04 AS pcsc-extractor

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        libpcsclite1 \
    && rm -rf /var/lib/apt/lists/*

# Show version
RUN echo "=== Ubuntu 22.04 pcsc-lite ===" && \
    dpkg -l libpcsclite1 | grep libpcsclite && \
    ls -lah /usr/lib/x86_64-linux-gnu/libpcsclite*

# Check size (follow the symlink with -L!)
RUN SIZE=$(stat -L -c%s /usr/lib/x86_64-linux-gnu/libpcsclite.so.1) && \
    echo "File size: $SIZE bytes (43KB expected)" && \
    if [ "$SIZE" -lt 30000 ]; then \
        echo "ERROR: libpcsclite too small ($SIZE bytes)!"; \
        exit 1; \
    else \
        echo "✓ Size OK (>30KB = Version 2.x)"; \
    fi

# Collect library (Ubuntu uses x86_64-linux-gnu path)
RUN mkdir -p /collect && \
    cp -L /usr/lib/x86_64-linux-gnu/libpcsclite.so.1 \
          /collect/libpcsclite.so.1.0.0 && \
    echo "Collected: $(du -h /collect/libpcsclite.so.1.0.0)"

# ── Stage 2: Final EJBCA Image ───────────────────────────
FROM ejbca-base

USER 0:0

# install OpenSC
RUN microdnf install -y opensc && microdnf clean all

# Replace old libpcsclite with Ubuntu version
RUN echo "=== Before replacemen ===" && \
    ls -lah /usr/lib64/libpcsclite* && \
    rm -f /usr/lib64/libpcsclite.so.1 \
          /usr/lib64/libpcsclite.so.1.0.0

COPY --from=pcsc-extractor /collect/libpcsclite.so.1.0.0 /usr/lib64/

RUN chmod 755 /usr/lib64/libpcsclite.so.1.0.0 && \
    ln -sf libpcsclite.so.1.0.0 /usr/lib64/libpcsclite.so.1 && \
    ldconfig

# Final verification
RUN echo "=== After replacement ===" && \
    ls -lah /usr/lib64/libpcsclite* && \
    echo "Symlink:" && readlink /usr/lib64/libpcsclite.so.1 && \
    echo "Size:" && du -h /usr/lib64/libpcsclite.so.1.0.0 && \
    SIZE=$(stat -L -c%s /usr/lib64/libpcsclite.so.1.0.0) && \
    echo "Bytes: $SIZE" && \
    if [ "$SIZE" -lt 30000 ]; then \
        echo "ERROR: Final library is too small!"; \
        exit 1; \
    fi && \
    echo "✓ Version 2.x installed" && \
    echo "" && \
    echo "glibc compatibility:" && \
    ldd /usr/lib64/libpcsclite.so.1.0.0 | grep -E "libc.so|not found" && \
    echo "" && \
    echo "All dependencies OK?" && \
    ! ldd /usr/lib64/libpcsclite.so.1.0.0 | grep "not found"

RUN mkdir -p /run/pcscd /usr/lib64/pkcs11 && \
    ln -sf /usr/lib64/opensc-pkcs11.so /usr/lib64/pkcs11/opensc-pkcs11.so

USER 10001:0
CMD ["/opt/keyfactor/bin/start.sh"]
