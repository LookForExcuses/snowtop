import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const WEB_DIR = path.resolve(__dirname, '../web');
const PORT = Number(process.env.PORT || 4173);

const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.mp4': 'video/mp4',
  '.zip': 'application/zip',
  '.txt': 'text/plain; charset=utf-8',
};

const server = http.createServer(async (req, res) => {
  try {
    const url = new URL(req.url || '/', `http://localhost:${PORT}`);
    const pathname = url.pathname;

    if (pathname === '/api/download' || pathname === '/download') {
      res.writeHead(302, { Location: '/downloads/Snowtop-1.2.2.zip', 'Cache-Control': 'no-store' });
      res.end();
      return;
    }

    if (pathname === '/api/version') {
      res.writeHead(200, { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' });
      res.end(
        JSON.stringify({
          version: '1.2.2',
          tag: 'v1.2.2',
          criticalBelow: '1.2.0',
          downloadUrl: `http://localhost:${PORT}/api/download?src=updater`,
          title: 'Доступна актуальная сборка Snowtop v1.2.2',
          notice: 'Исправлена привязка к окнам и челке MacBook, добавлены 4 времени года и исключения.',
        })
      );
      return;
    }

    if (pathname === '/install.sh' || pathname === '/api/install') {
      const shPath = path.resolve(__dirname, '../install.sh');
      const content = fs.existsSync(shPath)
        ? fs.readFileSync(shPath, 'utf8')
        : '#!/bin/sh\ncurl -fsSL https://snowtop-chi.vercel.app/install.sh | sh\n';
      res.writeHead(200, { 'Content-Type': 'text/plain; charset=utf-8' });
      res.end(content);
      return;
    }

    if (pathname === '/api/stats') {
      let ghReleases = [];
      let totalDownloads = 0;
      let stars = 0;
      try {
        const [repoR, relR] = await Promise.all([
          fetch('https://api.github.com/repos/LookForExcuses/snowtop', { headers: { 'User-Agent': 'snowtop-local' } }),
          fetch('https://api.github.com/repos/LookForExcuses/snowtop/releases?per_page=10', { headers: { 'User-Agent': 'snowtop-local' } }),
        ]);
        if (repoR.ok) {
          const rj = await repoR.json();
          stars = Number(rj.stargazers_count) || 0;
        }
        if (relR.ok) {
          const arr = await relR.json();
          if (Array.isArray(arr)) {
            ghReleases = arr.map((r) => {
              const dl = (r.assets || []).reduce((a, x) => a + (Number(x.download_count) || 0), 0);
              totalDownloads += dl;
              return { tag: r.tag_name, publishedAt: r.published_at, downloads: dl };
            });
          }
        }
      } catch (_) {}

      res.writeHead(200, { 'Content-Type': 'application/json; charset=utf-8' });
      res.end(
        JSON.stringify({
          ok: true,
          generatedAt: new Date().toISOString(),
          blobConnected: true,
          totals: {
            siteDownloads: totalDownloads,
            installScriptFetches: 0,
            terminalInstallsCompleted: 0,
            uniqueActiveMacs: 1,
            activeToday: 1,
            githubReleaseDownloads: totalDownloads,
          },
          github: { stars, forks: 0, watchers: 0, totalReleaseDownloads: totalDownloads, releases: ghReleases },
          macs: { byArch: { arm64: 1 }, byVersion: { '1.2.2': 1 }, byTheme: { snow: 1 }, byCountry: { RU: 1 } },
          downloads: { bySource: { hero: 1 }, byCountry: { RU: 1 } },
          daily: [],
        })
      );
      return;
    }

    if (pathname.startsWith('/_vercel/')) {
      res.writeHead(200, { 'Content-Type': 'application/javascript; charset=utf-8' });
      res.end('/* local preview stub */');
      return;
    }

    let relPath = pathname === '/' ? '/index.html' : pathname;
    let filePath = path.join(WEB_DIR, relPath);
    if (!filePath.startsWith(WEB_DIR)) {
      res.writeHead(403);
      res.end('Forbidden');
      return;
    }
    if (!fs.existsSync(filePath) && fs.existsSync(`${filePath}.html`)) {
      filePath = `${filePath}.html`;
    }
    if (!fs.existsSync(filePath) || fs.statSync(filePath).isDirectory()) {
      res.writeHead(404, { 'Content-Type': 'text/plain; charset=utf-8' });
      res.end('Not found');
      return;
    }

    const ext = path.extname(filePath).toLowerCase();
    const stat = fs.statSync(filePath);
    const mime = MIME[ext] || 'application/octet-stream';

    // Support HTTP Range for MP4 scrubbing (timecode chapters!)
    const range = req.headers.range;
    if (range && ext === '.mp4') {
      const [startStr, endStr] = range.replace(/bytes=/, '').split('-');
      const start = parseInt(startStr, 10) || 0;
      const end = endStr ? parseInt(endStr, 10) : stat.size - 1;
      res.writeHead(206, {
        'Content-Range': `bytes ${start}-${end}/${stat.size}`,
        'Accept-Ranges': 'bytes',
        'Content-Length': end - start + 1,
        'Content-Type': mime,
      });
      fs.createReadStream(filePath, { start, end }).pipe(res);
      return;
    }

    const headers = {
      'Content-Type': mime,
      'Content-Length': stat.size,
      'Accept-Ranges': 'bytes',
      'Cache-Control': 'no-cache',
    };
    if (ext === '.zip') {
      headers['Content-Disposition'] = `attachment; filename="${path.basename(filePath)}"`;
    }
    res.writeHead(200, headers);
    fs.createReadStream(filePath).pipe(res);
  } catch (err) {
    res.writeHead(500, { 'Content-Type': 'text/plain; charset=utf-8' });
    res.end(String(err));
  }
});

server.listen(PORT, '127.0.0.1', () => {
  console.log(`Snowtop UI-Research preview server listening at http://localhost:${PORT}`);
});
