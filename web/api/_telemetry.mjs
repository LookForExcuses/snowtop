import { list, put } from '@vercel/blob';
import { geolocation } from '@vercel/functions';

export const LATEST_VERSION = '1.3.0';
export const CRITICAL_BELOW_VERSION = '1.2.0';
export const GITHUB_REPO = 'LookForExcuses/snowtop';
export const GITHUB_LATEST_ZIP = `https://github.com/${GITHUB_REPO}/releases/latest/download/Snowtop-${LATEST_VERSION}.zip`;
export const CDN_FALLBACK_ZIP = `https://snowtop-chi.vercel.app/downloads/Snowtop-${LATEST_VERSION}.zip`;
export const UPDATE_TITLE = `Доступна актуальная сборка Snowtop v${LATEST_VERSION}`;
export const UPDATE_NOTICE =
  'Живой котёнок-компаньон (6 пород, следит глазами за мышкой и прыгает по окнам), поповер кастомизации с 12 шапками и шарингом, автономный мини-уборщик, сборка снеговиков из снежков и 3D-градиенты осадков.';

export function cleanTag(raw, fallback = 'unknown', maxLen = 28) {
  if (typeof raw !== 'string') return fallback;
  const cleaned = raw.trim().replace(/[^a-zA-Z0-9._-]/g, '').slice(0, maxLen);
  return cleaned || fallback;
}

export function utcDay(date = new Date()) {
  return date.toISOString().slice(0, 10);
}

export function shortId() {
  return Math.random().toString(36).slice(2, 10);
}

export function detectCountry(request) {
  try {
    const geo = geolocation(request);
    if (geo && geo.country) return cleanTag(geo.country.toUpperCase(), 'XX', 4);
  } catch (_) {}
  const hdr = request.headers.get('x-vercel-ip-country');
  return hdr ? cleanTag(hdr.toUpperCase(), 'XX', 4) : 'XX';
}

export function hasBlobToken() {
  return Boolean(process.env.BLOB_READ_WRITE_TOKEN);
}

export async function recordEvent(kind, segments, payload = {}) {
  if (!hasBlobToken()) return;
  const day = utcDay();
  const safeSegs = segments.map((s) => cleanTag(String(s), 'na', 28));
  const pathname = `telemetry/${kind}/${day}/${safeSegs.join('/')}/${Date.now()}-${shortId()}.json`;
  await put(
    pathname,
    JSON.stringify({
      ts: new Date().toISOString(),
      kind,
      ...payload,
    }),
    {
      access: 'private',
      addRandomSuffix: false,
      allowOverwrite: true,
      contentType: 'application/json',
    }
  );
}

export async function recordMacHeartbeat({
  installId,
  appVersion,
  osVersion,
  arch,
  theme,
  country,
  event,
}) {
  if (!hasBlobToken()) return;
  const id = cleanTag(installId, '', 64);
  if (id.length < 8) return;

  const safeVer = cleanTag(appVersion, LATEST_VERSION, 16);
  const safeOS = cleanTag(osVersion, 'unknown', 20);
  const safeArch = cleanTag(arch, 'arm64', 12);
  const safeTheme = cleanTag(theme, 'snow', 16);
  const safeCountry = cleanTag(country, 'XX', 4);
  const nowIso = new Date().toISOString();
  const day = utcDay();

  const body = JSON.stringify({
    installId: id,
    lastSeen: nowIso,
    event: cleanTag(event, 'active', 20),
    appVersion: safeVer,
    osVersion: safeOS,
    arch: safeArch,
    theme: safeTheme,
    country: safeCountry,
  });

  await Promise.all([
    put(`telemetry/macs/${id}.json`, body, {
      access: 'private',
      addRandomSuffix: false,
      allowOverwrite: true,
      contentType: 'application/json',
    }),
    put(
      `telemetry/dau/${day}/${id}__${safeArch}__${safeVer}__${safeTheme}__${safeCountry}.json`,
      body,
      {
        access: 'private',
        addRandomSuffix: false,
        allowOverwrite: true,
        contentType: 'application/json',
      }
    ),
  ]);
}

export async function listAllBlobs(prefix) {
  if (!hasBlobToken()) return [];
  const items = [];
  let cursor;
  for (let page = 0; page < 15; page++) {
    const res = await list({
      prefix,
      limit: 1000,
      ...(cursor ? { cursor } : {}),
    });
    if (res && Array.isArray(res.blobs)) {
      items.push(...res.blobs);
    }
    if (!res || !res.hasMore || !res.cursor) break;
    cursor = res.cursor;
  }
  return items;
}
