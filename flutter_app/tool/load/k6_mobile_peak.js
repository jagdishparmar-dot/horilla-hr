/**
 * ClockMe mobile peak+30% load outline (checklist 6.1).
 *
 * Usage:
 *   k6 run flutter_app/tool/load/k6_mobile_peak.js \
 *     -e API_BASE_URL=https://hr.example.com/api/v1 \
 *     -e TEST_USERNAME=... \
 *     -e TEST_PASSWORD=... \
 *     -e VUS=26 \
 *     -e DURATION=2m
 *
 * Defaults assume ~20 concurrent employees at peak → 26 VUs (+30%).
 * Thresholds align with PerformanceBudgets.interactiveGetP95Target (1.5s).
 */

import http from 'k6/http';
import { check, sleep } from 'k6';

const base = (__ENV.API_BASE_URL || '').replace(/\/$/, '');
const user = __ENV.TEST_USERNAME || '';
const pass = __ENV.TEST_PASSWORD || '';
const vus = Number(__ENV.VUS || 26);
const duration = __ENV.DURATION || '2m';
// Horilla UserRateThrottle default is 600/min per user. Sharing one JWT
// across N VUs at ~1 rps each will 429. Set PACE_FOR_SINGLE_USER=1 to keep
// aggregate rate under ~500/min when only one test account is available.
const paceSingle = __ENV.PACE_FOR_SINGLE_USER === '1';
const sleepSec = paceSingle ? Math.max(vus / 8, 1.5) : 1;

export const options = {
  vus,
  duration,
  thresholds: {
    // 429s from a shared single-user hammer are expected without pacing /
    // multi-user creds; still fail the run so we notice.
    http_req_failed: ['rate<0.01'],
    http_req_duration: ['p(95)<1500'],
    checks: ['rate>0.99'],
  },
};

export function setup() {
  if (!base || !user || !pass) {
    throw new Error(
      'Set API_BASE_URL, TEST_USERNAME, and TEST_PASSWORD before running.',
    );
  }
  const login = http.post(
    `${base}/auth/login/`,
    JSON.stringify({ username: user, password: pass }),
    { headers: { 'Content-Type': 'application/json', Accept: 'application/json' } },
  );
  const ok = check(login, {
    'login 200': (r) => r.status === 200,
    'login has access': (r) => {
      try {
        return Boolean(r.json('access'));
      } catch (_) {
        return false;
      }
    },
  });
  if (!ok) {
    throw new Error(`Login failed: ${login.status} ${login.body}`);
  }
  return { access: login.json('access') };
}

export default function (data) {
  const headers = {
    Authorization: `Bearer ${data.access}`,
    Accept: 'application/json',
  };
  const home = http.get(`${base}/mobile/home/`, { headers });
  check(home, {
    'home 200': (r) => r.status === 200,
  });
  if (home.status === 429 && __ITER < 2) {
    console.warn(
      `throttled (429) — UserRateThrottle; use distinct users or PACE_FOR_SINGLE_USER=1. body=${String(home.body).slice(0, 120)}`,
    );
  } else if (home.status !== 200 && __ITER < 3) {
    console.warn(`home status=${home.status} body=${String(home.body).slice(0, 160)}`);
  }
  sleep(sleepSec);
}
