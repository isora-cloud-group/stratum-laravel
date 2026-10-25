# Changelog — Stratum-Laravel (Enterprise Laravel Workload)

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [2.1.0] - 2026-10-24

### Added
- Enterprise-hardened PHP 8.4 / Laravel 11/12 runtime configuration.
- Split-horizon persistence integration via Stratum Layer 4 TCP Stream proxy.
- Dedicated, sovereign Redis instance for session state, queue workers, and cache.
- FSL-1.1-Apache-2.0 licensing.

### Security
- Unprivileged UID `1000` execution across PHP-FPM and Nginx.
- Linux capability dropping (`cap_drop: ALL`) and privilege escalation prevention (`no-new-privileges: true`).
- Enforced zero host port publishing (`0.0.0.0` / `127.0.0.1`).
