# E2E — authenticated proof against a local backend (never production)

Proven 2026-12-27 on the build VM: the private backend
(`~/workspace/leadgen-crm-platform`, Rust axum + PostgreSQL 16) runs
locally against an isolated throwaway database and the full auth flow
works. No accounts were created on production (https://leadtend.tech).

Rerunnable proof: `tool/e2e_local_backend.sh` (see its header).
App-level counterpart: `integration_test/auth_e2e_test.dart` exercises
the app's own ApiClient + AuthRepository against the same local backend;
it is skipped unless `LEADTEND_E2E_BASE_URL`,
`LEADTEND_E2E_STAFF_IDENTIFIER` and `LEADTEND_E2E_STAFF_PASSWORD`
(local-only) defines are provided, and refuses production hosts. It
generates throwaway passwords per run, creates a unique
`leadtend_e2e_<suffix>` DB, migrates, seeds, starts the API on
`127.0.0.1:18080` (`PORT` override), asserts every status below, then
kills the API, drops the DB, and restores the local `postgres`
password to `postgres` (the VM test-harness convention).

## One-time VM setup (PostgreSQL 16)

The VM had no PostgreSQL and no docker. The stock apt mirror
(cogentco) is slow/broken on this VM; use an azure-only sources
override in a scratch file (do not modify `/etc/apt`):

```bash
cat > ~/workspace/leadtend-e2e-scratch/azure.sources <<'EOF'
Types: deb
URIs: http://azure.archive.ubuntu.com/ubuntu
Suites: noble noble-updates noble-security
Components: main restricted universe multiverse
Signed-By: /usr/share/keyrings/ubuntu-archive-keyring.gpg
EOF
APT="apt-get -o Dir::Etc::sourcelist=$HOME/workspace/leadtend-e2e-scratch/azure.sources -o Dir::Etc::sourceparts=-"
$APT update
DEBIAN_FRONTEND=noninteractive $APT install -y postgresql-16
pg_ctlcluster 16 main start   # policy-rc.d blocks auto-start on install
pg_lsclusters                  # 16 main 5432 online
```

Observed: update ~37 s, install ~85 s, PostgreSQL 16.16.

## Build / migrate / seed / serve (what the script automates)

```bash
export PATH=$HOME/.cargo/bin:$PATH
cd ~/workspace/leadgen-crm-platform
cargo build -p leadgen-api        # observed 2m45s with cached deps

# owner connection for migrations; LEADGEN_APP_PASSWORD provisions the
# restricted runtime role leadgen_app
MIGRATION_DATABASE_URL=postgres://postgres:<generated>@127.0.0.1:5432/<db> \
DATABASE_URL=$MIGRATION_DATABASE_URL \
LEADGEN_APP_PASSWORD=<generated> \
  ./target/debug/leadgen-api migrate     # applies 53 migrations

PGPASSWORD=<generated> psql -h 127.0.0.1 -U postgres -d <db> \
  -v ON_ERROR_STOP=1 -f database/seeds/development/seed.sql
# seed = default workspace only, no users (no-mock-data rule)

DATABASE_URL=postgres://leadgen_app:<generated>@127.0.0.1:5432/<db> \
REQUIRE_RESTRICTED_DB_ROLE=true \
CONTACT_IP_HASH_SECRET=<generated, >=16 chars> \
API_BIND=127.0.0.1:18080 CORS_ORIGIN=http://127.0.0.1:18080 \
PUBLIC_BASE_URL=http://127.0.0.1:18080 \
ADMIN_EMAIL=owner@e2e.local ADMIN_PASSWORD=<generated> \
RUNTIME_ROLE=api AI_ENGINE_ENABLED=false ANALYSIS_COVERAGE_ENABLED=false \
ENRICHMENT_WORKER_ENABLED=false RETENTION_ENABLED=false \
  ./target/debug/leadgen-api api
```

Notes:

- Order matters: migrate -> seed -> serve. The seed creates the
  `default` (platform) workspace; on first serve with an empty users
  table the API bootstraps the owner from `ADMIN_EMAIL` /
  `ADMIN_PASSWORD` into that workspace (username `admin`). Public
  registration then joins the same workspace as `customer`.
- `RUNTIME_ROLE=api` = HTTP only, no background workers. Redis,
  Places, 9Router, Google, SMTP are all unconfigured locally and
  report honest disabled/degraded states; `/health/ready` still 200
  (`redis: not_configured`).
- The API ran as the restricted `leadgen_app` role (RLS enforced),
  same shape as production, not as superuser.
- Mutating requests: send `Origin: http://127.0.0.1:18080` (matching
  `CORS_ORIGIN`) or no Origin at all (non-browser clients pass the
  CSRF middleware). A foreign Origin is rejected.

## Observed evidence (2026-12-27, local only)

| Step | Result |
| --- | --- |
| `GET /health/live` | 200 `{"status":"ok"}` |
| `GET /health/ready` | 200 `database: ok, redis: not_configured` |
| `POST /api/v1/auth/register` (accept_terms/privacy/license=true) | 201, `session` cookie set |
| customer `GET /api/v1/auth/me` | 200, `role_key: customer`, workspace slug `default` |
| customer `GET /api/v1/permissions/me` | 200, 12 keys: customer.billing.view, customer.bookings.manage/view, customer.profile.update/view, legal.consent.record/view, orders.create/refund_request/update/view, support.view — no CRM keys |
| customer `GET /api/v1/customer/profile` | 200 (own data) |
| customer `GET /api/v1/customer/billing` | 200, empty invoices/payments/subscriptions |
| customer `GET /api/v1/leads` | 403 `forbidden: Missing required permission: leads.view` |
| customer `GET /api/v1/dashboard/summary` | 403 (dashboard.view) |
| `POST /api/v1/auth/login` owner (`identifier: admin`) | 200, `role_key: owner`, cookie `HttpOnly; SameSite=Lax; Path=/; Max-Age=604800` |
| owner `GET /api/v1/permissions/me` | 200, 130 permission keys incl. `leads.view` |
| owner `GET /api/v1/leads` | 200 `{"items":[],"total":0}` |
| customer login again | 200, `role_key: customer` |
| `POST /api/v1/auth/logout` | 204 |
| `GET /api/v1/auth/me` after logout | 401 `unauthorized` |
| unauthenticated `/auth/me`, `/leads` | 401 |

Gotcha for the app: `/auth/me` legacy `role` field reads
`sales_member` for a customer (synced mirror); the authoritative
field is `role_key` (`customer` / `owner` / ...), and permissions
come from `/permissions/me`. Gate CRM UI on permissions, not `role`.

## Left for on-device live test

- Point the Flutter app at `http://127.0.0.1:18080` (emulator:
  `10.0.2.2:18080`; physical device: VM LAN address + bind
  `0.0.0.0:18080` with matching CORS/PUBLIC_BASE_URL) while
  `tool/e2e_local_backend.sh` equivalents keep the API up — the
  script itself is a self-contained assert-and-exit proof, so for a
  device session run the serve block above manually with generated
  passwords kept in your shell only.
- Cookie persistence in the app's HTTP client across restart,
  logout clearing, and role-based UI gating on a real device are
  still unproven; the HTTP contract above is what they must match.
