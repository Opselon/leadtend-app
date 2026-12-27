#!/usr/bin/env bash
# LeadTend performance benchmark — one command, two modes.
#
#   tool/benchmark.sh              Host benchmark (CI guards + proxies):
#                                  flutter test test/perf, PERF_RESULT
#                                  JSON lines -> build/perf/results.json
#   tool/benchmark.sh device <id>  Real-phone benchmark in profile mode:
#                                  flutter drive --profile with real
#                                  FrameTiming build/raster stats.
#                                  Find <id> with: flutter devices
#
# See docs/PERFORMANCE.md for what the numbers mean and their limits.
set -euo pipefail
cd "$(dirname "$0")/.."

FLUTTER="${FLUTTER:-flutter}"
mkdir -p build/perf

extract() {
  # PERF_RESULT {...} lines -> JSON array file + human table on stdout.
  python3 - "$1" <<'PY'
import json, re, sys
rows = []
for line in open(sys.argv[1], errors="replace"):
    m = re.search(r"PERF_RESULT (\{.*\})", line)
    if m:
        try:
            rows.append(json.loads(m.group(1)))
        except json.JSONDecodeError:
            pass
with open("build/perf/results.json", "w") as f:
    json.dump(rows, f, indent=2)
print(f"\n{'surface':<15} {'elem':>6} {'cards':>5}  scroll/typing summary")
for r in rows:
    parts = []
    sp = r.get("scrollPump") or {}
    if sp:
        parts.append(
            f"scrollPump avg {sp['avgMs']}ms p95 {sp['p95Ms']}ms "
            f">{33.3}ms {sp['pctOver33_3']}%"
        )
    ft = (r.get("scrollFrameTimings") or {}).get("totalSpan") or {}
    if ft:
        parts.append(
            f"frame avg {ft['avgMs']}ms p95 {ft['p95Ms']}ms "
            f">16.7ms {ft['pctOver16_7']}% >33.3ms {ft['pctOver33_3']}%"
        )
    tp = r.get("typingPump") or {}
    if tp:
        parts.append(f"typingPump avg {tp['avgMs']}ms")
    print(
        f"{r['surface']:<15} {r.get('elements', '-'):>6} "
        f"{r.get('cardsBuilt', '-'):>5}  {'; '.join(parts)}"
    )
print(f"\n{len(rows)} surfaces -> build/perf/results.json")
PY
}

if [[ "${1:-host}" == "device" ]]; then
  DEVICE="${2:?usage: tool/benchmark.sh device <device-id> (flutter devices)}"
  "$FLUTTER" drive --profile -d "$DEVICE" \
    --driver=test_driver/integration_test.dart \
    --target=integration_test/perf_benchmark_test.dart \
    2>&1 | tee build/perf/device.log
  extract build/perf/device.log
else
  "$FLUTTER" test test/perf 2>&1 | tee build/perf/host.log
  extract build/perf/host.log
fi
