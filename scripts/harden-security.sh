#!/bin/sh
# ==============================================================================
# STRATUM-LARAVEL — Optional Security Hardening Script
# ==============================================================================
# Controlled by environment variable: ENABLE_SECURITY_HARDENING=true
# When enabled: Disables high-risk PHP functions (exec, system, shell_exec, etc.)
#               and mitigates script injection.
# When disabled (default): Keeps standard developer flexibility intact.

set -e

# Detect active PHP conf.d directory dynamically
CONF_DIR=""
for dir in /etc/php84/conf.d /etc/php83/conf.d /etc/php82/conf.d /etc/php*/conf.d /usr/local/etc/php/conf.d; do
    if [ -d "$dir" ]; then
        CONF_DIR="$dir"
        break
    fi
done

if [ "${ENABLE_SECURITY_HARDENING:-false}" = "true" ]; then
    echo "[Stratum-Laravel] Applying optional production security hardening..."
    
    if [ -n "$CONF_DIR" ] && [ -d "$CONF_DIR" ]; then
        cat << 'EOF' > "$CONF_DIR/99-stratum-security.ini"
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
        echo "[Stratum-Laravel] Security hardening successfully applied to $CONF_DIR/99-stratum-security.ini"
    fi
else
    echo "[Stratum-Laravel] Developer mode: Security hardening disabled (ENABLE_SECURITY_HARDENING=false)."
    if [ -n "$CONF_DIR" ] && [ -f "$CONF_DIR/99-stratum-security.ini" ]; then
        rm -f "$CONF_DIR/99-stratum-security.ini"
        echo "[Stratum-Laravel] Removed existing hardening INI file."
    fi
fi

