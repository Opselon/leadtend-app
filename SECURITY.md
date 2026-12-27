# Security Policy

## Reporting a vulnerability
Please report privately — do not open a public issue for security flaws.
Use GitHub private vulnerability reporting on this repository
(Security tab → Report a vulnerability), or email the support address
published at https://leadtend.tech.

Include: affected platform/version, reproduction steps, and impact.
We aim to acknowledge within a few business days.

## Scope
This repository is the open-source client. The LeadTend backend/core is
proprietary and server-side; client-side findings that require a valid
session and backend authorization bypasses are in scope. Reports about
extracting "secrets" from the binary are expected behavior — there are
none by design (see docs/SECURITY-ARCHITECTURE.md).

## Supported versions
The latest release on `main` is supported.
