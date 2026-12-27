#!/usr/bin/env bash
# Stand up the LeadTend backend LOCALLY (isolated throwaway DB) and prove
# the real auth flow end to end. Never touches production.
#
# What it does:
#   1. Generates throwaway local-only passwords (never printed/persisted).
#   2. Creates a unique database leadtend_e2e_<suffix> on local PostgreSQL.
#   3. Builds leadgen-api if the binary is missing, runs migrations
#      (provisions the restricted leadgen_app role), loads the dev seed.
#   4. Starts the API on 127.0.0.1:$PORT (default 18080), role=api.
#   5. Proves: health, register customer -> /auth/me (role_key=customer)
#      -> /permissions/me (customer.* only, no leads.view)
#      -> /customer/profile 200, /leads 403
#      -> owner login -> /permissions/me has leads.view -> /leads 200
#      -> logout -> /auth/me 401.
#   6. Kills the API, drops the throwaway DB, restores the local postgres
#      password to $RESTORE_PG_PASSWORD (default: postgres, the local
#      test-harness convention on this VM).
#
# Prerequisites: PostgreSQL 16 installed and cluster running on 5432
# (pg_lsclusters), sudo peer access to the postgres OS user, cargo,
# python3, curl. See docs/E2E-LOCAL-NOTES.md for the install commands.
#
# Env overrides: BACKEND_DIR, PORT, KEEP_DB=1, SKIP_BUILD=1.
set -euo pipefail

BACKEND_DIR="${BACKEND_DIR:-$HOME/workspace/leadgen-crm-platform}"
PORT="${PORT:-18080}"
BASE="http://127.0.0.1:$PORT"
SUFFIX="$(date +%s)$$"
DB="leadtend_e2e_$SUFFIX"
export PATH="$HOME/.cargo/bin:$PATH"

gen() { openssl rand -hex 16; }
PG_PW="$(gen)"
export LEADGEN_APP_PASSWORD="$(gen)"
export ADMIN_PASSWORD="$(gen)Aa1!"
export CUSTOMER_PASSWORD="$(gen)Aa1!"
API_PID=""

cleanup() {
  [ -n "$API_PID" ] && kill "$API_PID" 2>/dev/null || true
  if [ "${KEEP_DB:-0}" != "1" ]; then
    sudo -u postgres psql -qc "DROP DATABASE IF EXISTS $DB WITH (FORCE);" || true
  fi
  # Restore the local harness password (this script rotated it above).
  sudo -u postgres psql -qc \
    "ALTER USER postgres PASSWORD '${RESTORE_PG_PASSWORD:-postgres}';" || true
}
trap cleanup EXIT

command -v pg_lsclusters >/dev/null || {
  echo "PostgreSQL not installed; see docs/E2E-LOCAL-NOTES.md" >&2; exit 1; }
pg_lsclusters | grep -q online || pg_ctlcluster 16 main start

# Local-only: set a generated superuser password for TCP connections.
sudo -u postgres psql -qc "ALTER USER postgres PASSWORD '$PG_PW';"
sudo -u postgres psql -qc "CREATE DATABASE $DB;"

if [ "${SKIP_BUILD:-0}" != "1" ] || [ ! -x "$BACKEND_DIR/target/debug/leadgen-api" ]; then
  (cd "$BACKEND_DIR" && cargo build -p leadgen-api)
fi
BIN="$BACKEND_DIR/target/debug/leadgen-api"

export MIGRATION_DATABASE_URL="postgres://postgres:$PG_PW@127.0.0.1:5432/$DB"
DATABASE_URL="$MIGRATION_DATABASE_URL" "$BIN" migrate >/dev/null
PGPASSWORD="$PG_PW" psql -h 127.0.0.1 -U postgres -d "$DB" \
  -v ON_ERROR_STOP=1 -q \
  -f "$BACKEND_DIR/database/seeds/development/seed.sql"

DATABASE_URL="postgres://leadgen_app:$LEADGEN_APP_PASSWORD@127.0.0.1:5432/$DB" \
REQUIRE_RESTRICTED_DB_ROLE=true \
CONTACT_IP_HASH_SECRET="$(openssl rand -hex 24)" \
API_BIND="127.0.0.1:$PORT" CORS_ORIGIN="$BASE" PUBLIC_BASE_URL="$BASE" \
ADMIN_EMAIL=owner@e2e.local \
RUNTIME_ROLE=api AI_ENGINE_ENABLED=false ANALYSIS_COVERAGE_ENABLED=false \
ENRICHMENT_WORKER_ENABLED=false RETENTION_ENABLED=false \
  "$BIN" api >/tmp/leadtend-e2e-api.log 2>&1 &
API_PID=$!

for _ in $(seq 1 60); do
  curl -sf "$BASE/health/live" >/dev/null && break || sleep 1
done
curl -sf "$BASE/health/live" >/dev/null || {
  echo "API did not come up; log:" >&2; tail -20 /tmp/leadtend-e2e-api.log >&2; exit 1; }

BASE="$BASE" python3 - <<'PYEOF'
import http.cookiejar, json, os, urllib.error, urllib.request
BASE = os.environ["BASE"]
def client():
    cj = http.cookiejar.CookieJar()
    return urllib.request.build_opener(urllib.request.HTTPCookieProcessor(cj))
def call(op, method, path, body=None):
    req = urllib.request.Request(
        BASE + path, method=method,
        data=json.dumps(body).encode() if body is not None else None,
        headers={"Content-Type": "application/json", "Origin": BASE})
    try:
        with op.open(req) as r:
            return r.status, json.loads(r.read() or b"{}")
    except urllib.error.HTTPError as e:
        return e.code, json.loads(e.read() or b"{}")
def perm_keys(b):
    p = b.get("permissions", b) if isinstance(b, dict) else b
    if isinstance(p, dict): return sorted(p)
    return sorted(i.get("key", str(i)) if isinstance(i, dict) else str(i) for i in p)
def check(name, got, want):
    print(f"{name}: {got} (want {want})")
    assert got == want, f"{name}: got {got}, want {want}"

cust = client()
s, b = call(cust, "POST", "/api/v1/auth/register", {
    "email": "customer@e2e.local", "password": os.environ["CUSTOMER_PASSWORD"],
    "display_name": "E2E Customer", "accept_terms": True,
    "accept_privacy": True, "accept_license": True, "accept_marketing": False})
check("register customer", s, 201)
s, b = call(cust, "GET", "/api/v1/auth/me")
check("customer /auth/me", s, 200)
assert b["role_key"] == "customer", b
print("customer role_key:", b["role_key"], "| legacy role:", b["role"],
      "| workspace slug:", b["workspace"]["slug"])
s, b = call(cust, "GET", "/api/v1/permissions/me")
check("customer /permissions/me", s, 200)
keys = perm_keys(b); print("customer permissions:", keys)
assert "leads.view" not in keys and "customer.profile.view" in keys
s, _ = call(cust, "GET", "/api/v1/customer/profile")
check("customer /customer/profile (own data)", s, 200)
s, b = call(cust, "GET", "/api/v1/leads")
check("customer /leads (staff only)", s, 403)

staff = client()
s, b = call(staff, "POST", "/api/v1/auth/login", {
    "identifier": "admin", "password": os.environ["ADMIN_PASSWORD"]})
check("owner login", s, 200)
assert b["role_key"] == "owner", b
s, b = call(staff, "GET", "/api/v1/permissions/me")
check("owner /permissions/me", s, 200)
keys = perm_keys(b)
print(f"owner permissions: {len(keys)} keys, leads.view={'leads.view' in keys}")
assert "leads.view" in keys
s, b = call(staff, "GET", "/api/v1/leads")
check("owner /leads", s, 200)
print("owner /leads total:", b.get("total"))

s, _ = call(cust, "POST", "/api/v1/auth/logout", {})
check("customer logout", s, 204)
s, _ = call(cust, "GET", "/api/v1/auth/me")
check("customer /auth/me after logout", s, 401)
s, _ = call(staff, "POST", "/api/v1/auth/logout", {})
check("owner logout", s, 204)
s, _ = call(staff, "GET", "/api/v1/auth/me")
check("owner /auth/me after logout", s, 401)
print("ALL LOCAL E2E AUTH CHECKS PASSED")
PYEOF
