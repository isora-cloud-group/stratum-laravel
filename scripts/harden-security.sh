#!/bin/sh
# ==============================================================================
# STRATUM-LARAVEL — Optional Security Hardening Script
# ==============================================================================
# Controlled by environment variable: ENABLE_SECURITY_HARDENING=true
# Runs safely as unprivileged www-data (UID 82) under read_only: true rootfs
# by writing into /tmp/stratum-php.d (scanned via PHP_INI_SCAN_DIR).
# ==============================================================================

set -e

TARGET_DIR="/tmp/stratum-php.d"
TARGET_FILE="$TARGET_DIR/99-stratum-security.ini"

if [ "${ENABLE_SECURITY_HARDENING:-false}" = "true" ]; then
    echo "[Stratum-Laravel] Applying optional production security hardening..."
    mkdir -p "$TARGET_DIR"
    cat << 'EOF' > "$TARGET_FILE"
; Stratum Hardened Security Configuration (Optional)
cgi.fix_pathinfo = 0
expose_php = Off
allow_url_include = Off
auto_prepend_file =
auto_append_file =
session.cookie_httponly = 1
session.cookie_secure = 1
session.use_strict_mode = 1
disable_functions = exec,passthru,shell_exec,system,proc_open,popen,show_source
zend.assertions = -1
EOF
    chmod 644 "$TARGET_FILE"
    echo "[Stratum-Laravel] Security hardening applied to $TARGET_FILE"
else
    echo "[Stratum-Laravel] Developer mode: Security hardening disabled (ENABLE_SECURITY_HARDENING=false)."
    rm -f "$TARGET_FILE"
fi
