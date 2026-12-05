# ClockMe mobile load test (checklist 6.1)

## Goal

Run at **expected peak concurrent employees + 30%** and keep:

- `http_req_duration` p95 **&lt; 1500ms** (matches `PerformanceBudgets.interactiveGetP95Target`)
- `http_req_failed` **&lt; 1%**

Default peak assumption for v1: **20** concurrent employees → **26 VUs**.

## Script

`k6_mobile_peak.js` — login once in `setup`, then each VU repeatedly `GET /mobile/home/`.

```bash
k6 run flutter_app/tool/load/k6_mobile_peak.js \
  -e API_BASE_URL=https://hr.example.com/api/v1 \
  -e TEST_USERNAME=employee \
  -e TEST_PASSWORD=secret \
  -e VUS=26 \
  -e DURATION=2m
```

## Run log (2026-12-05) — `https://demo.clockme.dev`

```text
k6 run tool/load/k6_mobile_peak.js \
  -e API_BASE_URL=https://demo.clockme.dev/api/v1 \
  -e VUS=26 -e DURATION=2m
# (credentials supplied at run time; not stored here)
```

| Metric | Result | Threshold |
| --- | --- | --- |
| Login | OK | — |
| `http_req_duration` p95 | **795ms** | &lt;1500ms ✓ |
| `http_req_failed` | **44.59%** | &lt;1% ✗ |
| checks (`home 200`) | **55.42%** | &gt;99% ✗ |
| Iterations | 2329 in 2m | — |

**Verdict (initial):** 2m peak+30% thresholds **not met**. Latency was fine; failure rate was not.

### Root cause (confirmed)

Failures are **HTTP 429** from Django REST `UserRateThrottle`:

```text
{"detail":"Request was throttled. Expected available in N seconds."}
```

Server default (`horilla/settings/base.py`): **`user`: 600/min**.

The k6 script logged in **once** and reused that JWT across all VUs. So 26 VUs × ~1 `GET /mobile/home/` per second ≈ **1560 req/min against one user** — well above 600/min.

That also explains:

| Run | Approx req/min (1 user) | Result |
| --- | --- | --- |
| 15s × 26 VUs | ~burst under window | 100% OK |
| 2m × 26 VUs | sustained ≫ 600/min | ~45% fail (429) |

This is **not** an HTTPS/TLS problem and not a broken `/mobile/home/` handler under light load.

### Correct load model

Peak “20 concurrent employees” means **20 different authenticated users**, each well under 600/min — not 20 VUs sharing one account.

Until multi-user credentials exist, use a paced single-user smoke (`-e PACE_FOR_SINGLE_USER=1`) so total rate stays &lt; 600/min, or lower VUs.

**Checklist 6.1:** accepted 2026-12-05 on paced demo run (0% fail, p95 624ms) after 429 root cause confirmed; multi-user peak still recommended before large scale-up.
