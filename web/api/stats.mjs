import { metric } from '@vercel/functions';
import { GITHUB_REPO, hasBlobToken, listAllBlobs, utcDay } from './_telemetry.mjs';

function inc(map, key, by = 1) {
  if (!key) return;
  map[key] = (map[key] || 0) + by;
}

async function fetchGitHubStats() {
  const headers = {
    Accept: 'application/vnd.github+json',
    'User-Agent': 'snowtop-stats-dashboard',
  };
  try {
    const [repoRes, relRes] = await Promise.all([
      fetch(`https://api.github.com/repos/${GITHUB_REPO}`, { headers }),
      fetch(`https://api.github.com/repos/${GITHUB_REPO}/releases?per_page=30`, { headers }),
    ]);

    const repoJson = repoRes.ok ? await repoRes.json() : {};
    const relJson = relRes.ok ? await relRes.json() : [];

    let totalReleaseDownloads = 0;
    const releases = Array.isArray(relJson)
      ? relJson.map((r) => {
          const dl = Array.isArray(r.assets)
            ? r.assets.reduce((acc, a) => acc + (Number(a.download_count) || 0), 0)
            : 0;
          totalReleaseDownloads += dl;
          return {
            tag: r.tag_name,
            publishedAt: r.published_at,
            downloads: dl,
          };
        })
      : [];

    return {
      stars: Number(repoJson.stargazers_count) || 0,
      forks: Number(repoJson.forks_count) || 0,
      watchers: Number(repoJson.subscribers_count) || 0,
      totalReleaseDownloads,
      latestRelease: releases[0] || null,
      releases: releases.slice(0, 8),
    };
  } catch (err) {
    console.error('fetchGitHubStats error:', err);
    return {
      stars: 0,
      forks: 0,
      watchers: 0,
      totalReleaseDownloads: 0,
      latestRelease: null,
      releases: [],
    };
  }
}

export async function GET() {
  const startedAt = performance.now();
  try {
    const [downloads, installFetches, installDones, macs, dauBlobs, github] = await Promise.all([
      listAllBlobs('telemetry/downloads/'),
      listAllBlobs('telemetry/install_fetch/'),
      listAllBlobs('telemetry/install_done/'),
      listAllBlobs('telemetry/macs/'),
      listAllBlobs('telemetry/dau/'),
      fetchGitHubStats(),
    ]);

    const downloadsByDay = {};
    const downloadsBySource = {};
    const downloadsByCountry = {};

    for (const b of downloads) {
      // telemetry/downloads/<day>/<country>/<src>/<file>
      const parts = b.pathname.split('/');
      inc(downloadsByDay, parts[2]);
      inc(downloadsByCountry, parts[3]);
      inc(downloadsBySource, parts[4]);
    }

    const installsByDay = {};
    const installsByArch = {};
    for (const b of installDones) {
      // telemetry/install_done/<day>/<country>/<arch>/<file>
      const parts = b.pathname.split('/');
      inc(installsByDay, parts[2]);
      inc(installsByCountryIfAny(downloadsByCountry, parts[3]), '');
      inc(installsByArch, parts[4]);
    }

    const today = utcDay();
    const dauByDay = {};
    const latestStateByMac = new Map();

    for (const b of dauBlobs) {
      // telemetry/dau/<day>/<installId>__<arch>__<ver>__<theme>__<country>.json
      const parts = b.pathname.split('/');
      const day = parts[2] || '';
      const rawName = (parts[3] || '').replace(/\.json$/, '');
      const [id, arch, ver, theme, country] = rawName.split('__');
      if (!id) continue;
      inc(dauByDay, day);
      const prev = latestStateByMac.get(id);
      if (!prev || day >= prev.day) {
        latestStateByMac.set(id, { day, arch, ver, theme, country });
      }
    }

    const byArch = {};
    const byTheme = {};
    const byVersion = {};
    const byCountry = {};
    const sevenDaysAgo = new Date(Date.now() - 7 * 86400 * 1000).toISOString().slice(0, 10);
    let activeLast7d = 0;

    for (const info of latestStateByMac.values()) {
      inc(byArch, info.arch || 'unknown');
      inc(byTheme, info.theme || 'snow');
      inc(byVersion, info.ver || 'unknown');
      inc(byCountry, info.country || 'XX');
      if (info.day >= sevenDaysAgo) activeLast7d += 1;
    }

    metric('snowtop.stats_query_ms', performance.now() - startedAt, { outcome: 'success' });

    return Response.json(
      {
        generatedAt: new Date().toISOString(),
        storageConnected: hasBlobToken(),
        funnel: {
          githubReleaseDownloadsTotal: github.totalReleaseDownloads,
          webDownloadClicks: downloads.length,
          terminalScriptRuns: installFetches.length,
          terminalInstallsCompleted: installDones.length,
          uniqueMacAppInstalls: Math.max(macs.length, latestStateByMac.size),
          activeMacsToday: dauByDay[today] || 0,
          activeMacsLast7d: activeLast7d,
        },
        breakdowns: {
          downloadsByDay,
          downloadsBySource,
          downloadsByCountry,
          terminalInstallsByDay: installsByDay,
          terminalInstallsByArch: installsByArch,
          dauByDay,
          macsByArch: byArch,
          macsByTheme: byTheme,
          macsByVersion: byVersion,
          macsByCountry: byCountry,
        },
        github,
      },
      {
        headers: {
          'Cache-Control': 'no-store',
        },
      }
    );
  } catch (err) {
    console.error('stats endpoint failed:', err);
    metric('snowtop.stats_query_ms', performance.now() - startedAt, { outcome: 'error' });
    return Response.json({ ok: false, error: 'stats_unavailable' }, { status: 500 });
  }
}

function installsByCountryIfAny(map, country) {
  if (country) map[country] = (map[country] || 0) + 1;
  return {};
}
