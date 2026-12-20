import { metric } from '@vercel/functions';
import {
  CDN_FALLBACK_ZIP,
  cleanTag,
  CRITICAL_BELOW_VERSION,
  GITHUB_LATEST_ZIP,
  LATEST_VERSION,
  UPDATE_NOTICE,
  UPDATE_TITLE,
} from './_telemetry.mjs';

function isNewerVersion(a, b) {
  const pa = String(a).replace(/^v/i, '').split('.').map((x) => parseInt(x, 10) || 0);
  const pb = String(b).replace(/^v/i, '').split('.').map((x) => parseInt(x, 10) || 0);
  const len = Math.max(pa.length, pb.length);
  for (let i = 0; i < len; i++) {
    const x = pa[i] || 0;
    const y = pb[i] || 0;
    if (x !== y) return x > y;
  }
  return false;
}

export async function GET(request) {
  const url = new URL(request.url);
  const client = cleanTag(url.searchParams.get('client') || '', '', 16);
  const outdated = client ? isNewerVersion(LATEST_VERSION, client) : false;

  try {
    metric('snowtop.version_check', 1, {
      outcome: 'success',
      outdated: outdated ? 'true' : 'false',
    });
  } catch (_) {}

  const payload = {
    version: LATEST_VERSION,
    tag: `v${LATEST_VERSION}`,
    criticalBelow: CRITICAL_BELOW_VERSION,
    downloadUrl: 'https://snowtop-chi.vercel.app/api/download?src=updater',
    fallbackUrl: GITHUB_LATEST_ZIP,
    cdnUrl: CDN_FALLBACK_ZIP,
    title: UPDATE_TITLE,
    notice: UPDATE_NOTICE,
  };

  return new Response(JSON.stringify(payload), {
    status: 200,
    headers: {
      'Content-Type': 'application/json; charset=utf-8',
      'Cache-Control': 'no-store',
    },
  });
}
