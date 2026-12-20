import { metric, waitUntil } from '@vercel/functions';
import {
  cleanTag,
  detectCountry,
  LATEST_VERSION,
  recordEvent,
  recordMacHeartbeat,
} from './_telemetry.mjs';

export async function POST(request) {
  let body = {};
  try {
    body = await request.json();
  } catch (_) {
    return Response.json({ ok: false, error: 'invalid_json' }, { status: 400 });
  }

  const event = cleanTag(body.event || 'active', 'active', 24);
  const country = detectCountry(request);
  const arch = cleanTag(body.arch || 'arm64', 'arm64', 12);
  const osVersion = cleanTag(body.osVersion || 'unknown', 'unknown', 20);
  const appVersion = cleanTag(body.appVersion || LATEST_VERSION, LATEST_VERSION, 16);
  const theme = cleanTag(body.theme || 'snow', 'snow', 16);

  try {
    if (event === 'install_complete') {
      metric('snowtop.install_complete', 1, { arch, outcome: 'success' });
      waitUntil(
        recordEvent('install_done', [country, arch], {
          country,
          arch,
          osVersion,
          appVersion,
        }).catch((err) => {
          console.error('install_done telemetry failed:', err);
        })
      );
      return Response.json({ ok: true, recorded: 'install_complete' });
    }

    const installId = cleanTag(body.installId || '', '', 64);
    if (installId.length < 8) {
      return Response.json({ ok: false, error: 'missing_install_id' }, { status: 400 });
    }

    metric('snowtop.app_heartbeat', 1, { arch, theme, outcome: 'success' });
    waitUntil(
      recordMacHeartbeat({
        installId,
        appVersion,
        osVersion,
        arch,
        theme,
        country,
        event,
      }).catch((err) => {
        console.error('mac heartbeat write failed:', err);
      })
    );

    return Response.json({ ok: true, recorded: event });
  } catch (err) {
    console.error('telemetry POST failed:', err);
    metric('snowtop.app_heartbeat', 1, { arch, theme, outcome: 'error' });
    return Response.json({ ok: false, error: 'server_error' }, { status: 500 });
  }
}
