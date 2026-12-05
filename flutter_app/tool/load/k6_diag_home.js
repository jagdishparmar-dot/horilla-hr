/**
 * Diagnose /mobile/home/ failures under load — status code histogram + samples.
 */
import http from 'k6/http';
import { sleep } from 'k6';
import { Counter } from 'k6/metrics';
import { SharedArray } from 'k6/data';
import exec from 'k6/execution';

const base = (__ENV.API_BASE_URL || '').replace(/\/$/, '');
const homeStatus = new Counter('home_status');

export const options = {
  vus: Number(__ENV.VUS || 26),
  duration: __ENV.DURATION || '45s',
};

export function setup() {
  const login = http.post(
    `${base}/auth/login/`,
    JSON.stringify({
      username: __ENV.TEST_USERNAME,
      password: __ENV.TEST_PASSWORD,
    }),
    {
      headers: {
        'Content-Type': 'application/json',
        Accept: 'application/json',
      },
    },
  );
  if (login.status !== 200) {
    throw new Error(`login ${login.status} ${String(login.body).slice(0, 300)}`);
  }
  console.warn(`login ok; starting ${__ENV.VUS || 26} VUs`);
  return {
    access: login.json('access'),
    refresh: login.json('refresh'),
  };
}

export default function (data) {
  const home = http.get(`${base}/mobile/home/`, {
    headers: {
      Authorization: `Bearer ${data.access}`,
      Accept: 'application/json',
    },
  });
  homeStatus.add(1, { code: String(home.status) });

  if (home.status !== 200) {
    // Sample ~10% of failures so we see bodies after throttle kicks in.
    if (Math.random() < 0.1) {
      const retry =
        home.headers['Retry-After'] || home.headers['retry-after'] || '';
      console.warn(
        `t=${String(exec.scenario.progress).slice(0, 5)} status=${home.status} retry-after=${retry} body=${String(home.body).slice(0, 240)}`,
      );
    }
  }
  sleep(1);
}

export function handleSummary(data) {
  const metrics = data.metrics || {};
  const tagged = {};
  for (const [name, metric] of Object.entries(metrics)) {
    if (!name.startsWith('home_status')) continue;
    tagged[name] = metric.values || metric;
  }
  // k6 embeds tags in metric names like home_status{code:429}
  const codes = {};
  for (const key of Object.keys(metrics)) {
    const m = /^home_status\{code:(\d+)\}$/.exec(key);
    if (m) {
      codes[m[1]] = metrics[key].values?.count ?? metrics[key].count ?? 0;
    }
  }
  const out = {
    codes,
    http_req_failed: metrics.http_req_failed?.values || null,
    http_reqs: metrics.http_reqs?.values || null,
  };
  return {
    'tool/load/k6_diag_summary.json': `${JSON.stringify(out, null, 2)}\n`,
    stdout: `\nSTATUS HISTOGRAM:\n${JSON.stringify(codes, null, 2)}\n`,
  };
}
