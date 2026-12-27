# Performance benchmark

LeadTend accepts no performance claim without a benchmark. This
document describes the repeatable benchmark suite, exactly what its
numbers represent, and their limits.

## Run it

```bash
# Host benchmark + CI guards (proxies, see below):
tool/benchmark.sh
# -> build/perf/results.json + a human table

# Real phone, profile mode, real frame timings (one command):
flutter devices                      # find the device id
tool/benchmark.sh device <device-id>
# -> flutter drive --profile with integration_test/perf_benchmark_test.dart
```

Surfaces measured: Explore, Services catalog, Pricing, Blog, public
Search, Updates, Bookmarks, Login, customer Dashboard, Activity
(notifications), My Services, CRM Leads, CRM Directory, CRM Pipeline.
Each surface is opened twice (cached/instant provider future and a
300 ms delayed provider future simulating network), scrolled with a
scripted drag + fling, and — where it has search — typed into.

## Data

Injected **only at the provider/repository boundary**, the same seam
production uses; the network is never touched.

- Public surfaces use the dated real capture
  (`test/golden/real_public_data.dart`): the real 79-service catalog
  and real blog articles from leadtend.tech (2026-12-27).
- Staff/customer surfaces have no real capture in this repo (and must
  never ship one), so volume is labelled synthetic fixtures in
  `test/perf/benchmark_fixtures.dart` (100 leads/contacts/accounts/
  opportunities, 40 orders, ~130 timeline milestones, 60 bookmarks).
  Fixtures exist only in test code, never in the app or screenshots.

## What the numbers mean — and what they do not

### On a real device (`tool/benchmark.sh device`, profile mode)

`SchedulerBinding.addTimingsCallback` delivers real engine
`FrameTiming`s. Reported per script: build duration, raster
duration, and total span — avg, p50, p90, p95, worst, % of frames
over 16.7 ms and over 33.3 ms (60 Hz budgets). These are true frame
times for the scripted scroll/fling/typing on that phone. They
measure rendering only: data is local fixtures, so they say nothing
about network latency or backend speed. The 300 ms delayed open
simulates one network fetch at the provider seam, nothing more.

### On the host (`tool/benchmark.sh`, `flutter test`, CI)

There is no GPU/raster thread and no real vsync in the host test
binding, so `FrameTiming` callbacks **do not fire** (reported as
`frameTimings: {frames: 0}` — never faked). Host numbers are
proxies, comparable run-to-run on the same machine:

- **Element census + built Card/ListTile counts** for one phone
  viewport (390×844): structural proof a list virtualizes (builds a
  window) instead of building its whole dataset.
- **Per-frame pump wall time** (build+layout+paint of one
  `tester.pump()` on the host CPU, debug build): avg/p50/p90/p95/
  worst and % over the frame budgets. Useful for before/after on the
  same machine; **not device FPS** and inflated by host load.
- **Dirty-rebuild counts** during scroll/typing (via
  `debugOnRebuildDirtyWidget`, split into true rebuilds vs first
  builds of newly mounted items): catches rebuild storms.
- **Open latency**: frames + wall time until meaningful content
  (a data-only text) renders, cached vs 300 ms-delayed provider.
- **Cold-start proxy**: the cached open above (first meaningful
  frame from `pumpWidget`). True cold start (process launch → first
  frame) needs a device: `flutter run --profile --trace-startup`
  writes `build/start_up_info.json`; the device benchmark's cached
  open is the in-app part of it.

### CI gate

CI gates only on **counts/ratios** — built-item ceilings per surface
and typing-rebuild ceilings in
`test/perf/benchmark_surfaces_test.dart` — never on absolute host
milliseconds (shared runners are noisy; a ms gate would flake).
Absolute numbers are published as the `perf-benchmark` CI artifact
(`PERF_RESULT` JSON lines) for trend inspection.

## APK/AAB size

Measured from the CI Android job artifacts (debug + release APK
sizes are printed in the job log and the APKs uploaded). This
benchmark wave added no runtime dependencies and no assets, so size
delta is code-only; see the baseline file for the recorded sizes.

## Baseline

`docs/perf/baseline-2026-12-27.md` records the before/after table for
the benchmark wave (host proxies + environment), with raw JSON in
`docs/perf/baseline-host-2026-12-27.json` (before) and
`docs/perf/after-host-2026-12-27.json` (after). Re-run
`tool/benchmark.sh` on the same machine class to compare; re-run on a
real phone for frame-time truth.
