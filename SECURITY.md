# Security Policy — Stratum-Laravel

**Maintainer:** Sandra Gabriela Puerto Torres / Isora Cloud Group  
**Security Operations:** security@isora.com.co  
**General Contact:** contact@isora.com.co  

---

## 1. Supported Versions

This deployment pattern strictly follows the active support lifecycle of Laravel and PHP:

| Software | Supported Versions | Status |
|---|---|---|
| PHP | 8.3, 8.4 | :white_check_mark: Active |
| Laravel | 11.x, 12.x | :white_check_mark: Active |
| Stratum Baseline | 1.x / 2.x | :white_check_mark: Supported |

---

## 2. Security Hardening Measures

- **Zero Host Ports:** No public ports are bound directly to physical host interfaces in production.
- **Rootless Operation:** Unprivileged execution as `www-data` (UID 1000).
- **Capability Dropping:** Container drops all capabilities (`cap_drop: [ALL]`).
- **Read-Only / Tmpfs:** High-risk write directories are restricted; `/tmp` operates in-memory via `tmpfs`.
- **Pre-execution Hardening Hook:** Optional `scripts/harden-security.sh` can disable dangerous PHP execution primitives (`exec`, `system`, `passthru`, etc.).

---

## 3. Reporting a Vulnerability

If you discover any security-related issues in this deployment pattern, please email **security@isora.com.co** instead of using the issue tracker. All security vulnerabilities will be promptly acknowledged within 48 hours and remediated responsibly.
