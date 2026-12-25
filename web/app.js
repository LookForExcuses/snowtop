(() => {
  'use strict';

  const reducedMotion = Boolean(
    window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches
  );

  function trackEvent(name, props) {
    if (typeof window.va === 'function') {
      try {
        window.va('event', { name, data: props || {} });
      } catch (_) {}
    }
  }

  document.querySelectorAll('a[download]').forEach((link) => {
    link.addEventListener('click', () => {
      trackEvent('download_mac_zip', {
        location: link.classList.contains('nav-cta') ? 'navbar' : 'page'
      });
    });
  });

  // 1. Page Theme Toggle (Night / Day)
  const htmlEl = document.documentElement;
  const themeBtn = document.getElementById('theme-toggle');
  const themeLabel = document.getElementById('theme-label');

  function setPageTheme(mode) {
    const next = mode === 'day' ? 'day' : 'night';
    htmlEl.setAttribute('data-theme', next);
    if (themeBtn && themeLabel) {
      const isDay = next === 'day';
      themeBtn.setAttribute('aria-pressed', String(isDay));
      themeLabel.textContent = isDay ? 'Ночь' : 'День';
    }
    try {
      localStorage.setItem('snowtop-theme', next);
    } catch (_) {}
  }

  let savedPageTheme = 'night';
  try {
    const t = localStorage.getItem('snowtop-theme');
    if (t === 'day' || t === 'night') savedPageTheme = t;
  } catch (_) {}
  setPageTheme(savedPageTheme);

  if (themeBtn) {
    themeBtn.addEventListener('click', () => {
      setPageTheme(htmlEl.getAttribute('data-theme') === 'day' ? 'night' : 'day');
    });
  }

  // 2. Mobile Drawer
  const mobileBtn = document.getElementById('mobile-menu-btn');
  const mobileDrawer = document.getElementById('mobile-drawer');

  function setDrawer(open) {
    if (!mobileBtn || !mobileDrawer) return;
    mobileBtn.setAttribute('aria-expanded', String(open));
    mobileDrawer.hidden = !open;
  }

  if (mobileBtn && mobileDrawer) {
    mobileBtn.addEventListener('click', () => {
      setDrawer(mobileBtn.getAttribute('aria-expanded') !== 'true');
    });
    mobileDrawer.querySelectorAll('a').forEach((a) => {
      a.addEventListener('click', () => setDrawer(false));
    });
  }

  // 3. Inline One-Click CLI Copy Bars & macOS Sequoia Gatekeeper Modal
  const installCmd = 'curl -fsSL https://snowtop-chi.vercel.app/install.sh | bash';
  const xattrCmd = 'xattr -dr com.apple.quarantine /Applications/Snowtop.app && open /Applications/Snowtop.app';
  let motionPaused = reducedMotion;

  function wireCopyBar(btnId, statusId, textToCopy) {
    const btn = document.getElementById(btnId);
    const statusEl = document.getElementById(statusId);
    if (!btn || !statusEl) return;
    let timer = null;
    btn.addEventListener('click', async () => {
      try {
        await navigator.clipboard.writeText(textToCopy);
      } catch (_) {
        const ta = document.createElement('textarea');
        ta.value = textToCopy;
        ta.style.position = 'fixed';
        ta.style.opacity = '0';
        document.body.appendChild(ta);
        ta.select();
        document.execCommand('copy');
        document.body.removeChild(ta);
      }
      btn.classList.add('is-copied');
      statusEl.textContent = 'Скопировано';
      trackEvent('copy_terminal_install', { source: btnId });
      if (timer) clearTimeout(timer);
      timer = setTimeout(() => {
        btn.classList.remove('is-copied');
        statusEl.textContent = 'Копировать';
      }, 2000);
    });
  }

  wireCopyBar('hero-copy-cli', 'hero-copy-status', installCmd);
  wireCopyBar('setup-copy-cli', 'setup-copy-status', installCmd);
  wireCopyBar('modal-copy-curl', 'modal-copy-curl-status', installCmd);
  wireCopyBar('modal-copy-xattr', 'modal-copy-xattr-status', xattrCmd);

  const downloadModal = document.getElementById('download-modal');
  const downloadModalClose = document.getElementById('download-modal-close');
  const downloadModalDone = document.getElementById('download-modal-done');
  let lastDownloadTrigger = null;

  function openDownloadModal(triggerEl) {
    if (!downloadModal) return;
    lastDownloadTrigger = triggerEl || document.activeElement;
    downloadModal.hidden = false;
    if (downloadModalClose) {
      downloadModalClose.focus();
    }
  }

  function closeDownloadModal() {
    if (!downloadModal || downloadModal.hidden) return;
    downloadModal.hidden = true;
    if (lastDownloadTrigger && typeof lastDownloadTrigger.focus === 'function') {
      lastDownloadTrigger.focus();
    }
    lastDownloadTrigger = null;
  }

  if (downloadModalClose) {
    downloadModalClose.addEventListener('click', closeDownloadModal);
  }
  if (downloadModalDone) {
    downloadModalDone.addEventListener('click', closeDownloadModal);
  }
  if (downloadModal) {
    downloadModal.addEventListener('click', (e) => {
      if (e.target === downloadModal) closeDownloadModal();
    });
  }

  document.querySelectorAll('[data-download-zip]').forEach((link) => {
    link.addEventListener('click', () => {
      const src = link.getAttribute('data-download-zip') || 'page';
      trackEvent('download_mac_zip', { location: src });
      openDownloadModal(link);
    });
  });

  document.addEventListener('keydown', (e) => {
    if (downloadModal && !downloadModal.hidden && e.key === 'Tab') {
      const focusables = Array.from(
        downloadModal.querySelectorAll('button:not(:disabled), a[href]')
      );
      if (focusables.length > 0) {
        const first = focusables[0];
        const last = focusables[focusables.length - 1];
        if (e.shiftKey && document.activeElement === first) {
          e.preventDefault();
          last.focus();
        } else if (!e.shiftKey && document.activeElement === last) {
          e.preventDefault();
          first.focus();
        }
      }
    }
    if (e.key === 'Escape') {
      if (downloadModal && !downloadModal.hidden) {
        closeDownloadModal();
        return;
      }
      const pop = document.getElementById('sim-live-popover');
      const trig = document.getElementById('sim-popover-trigger');
      if (pop && !pop.hidden) {
        pop.hidden = true;
        if (trig) {
          trig.setAttribute('aria-expanded', 'false');
          trig.focus();
        }
      } else if (mobileDrawer && !mobileDrawer.hidden) {
        setDrawer(false);
        if (mobileBtn) mobileBtn.focus();
      }
    }
  });

  // 4. Cinetic Film Showcase Controls & Timecode Chapters (#cinetic-video)
  const filmVideo = document.getElementById('cinetic-video');
  const filmSoundBtn = document.getElementById('film-sound-btn');
  const filmSoundLabel = document.getElementById('film-sound-label');
  const filmReplayBtn = document.getElementById('film-replay-btn');
  const chapterBtns = Array.from(document.querySelectorAll('.chapter-btn[data-film-seek]'));

  if (filmVideo) {
    if (reducedMotion) {
      filmVideo.removeAttribute('autoplay');
      filmVideo.pause();
    }
    function syncFilmSoundUI() {
      if (!filmSoundBtn || !filmSoundLabel) return;
      const unmuted = !filmVideo.muted;
      filmSoundBtn.setAttribute('aria-pressed', String(unmuted));
      filmSoundLabel.textContent = unmuted ? 'Звук включён' : 'Включить звук';
    }
    if (filmSoundBtn) {
      filmSoundBtn.addEventListener('click', () => {
        filmVideo.muted = !filmVideo.muted;
        if (!filmVideo.muted && filmVideo.paused) {
          filmVideo.play().catch(() => {});
        }
        syncFilmSoundUI();
        trackEvent('film_toggle_sound', { unmuted: !filmVideo.muted });
      });
    }
    if (filmReplayBtn) {
      filmReplayBtn.addEventListener('click', () => {
        filmVideo.currentTime = 0;
        filmVideo.play().catch(() => {});
        trackEvent('film_replay', {});
      });
    }
    chapterBtns.forEach((btn) => {
      btn.addEventListener('click', () => {
        const sec = Number(btn.getAttribute('data-film-seek') || '0');
        filmVideo.currentTime = sec;
        filmVideo.play().catch(() => {});
        chapterBtns.forEach((b) => b.classList.toggle('is-current', b === btn));
        trackEvent('film_chapter_seek', { second: sec });
      });
    });
    filmVideo.addEventListener('timeupdate', () => {
      const t = filmVideo.currentTime || 0;
      let activeIdx = 0;
      chapterBtns.forEach((b, idx) => {
        if (t >= Number(b.getAttribute('data-film-seek') || '0')) activeIdx = idx;
      });
      chapterBtns.forEach((b, idx) => b.classList.toggle('is-current', idx === activeIdx));
    });
    filmVideo.addEventListener('volumechange', syncFilmSoundUI);
  }

  // Shared canvas drawing helpers (Real Vector macOS Dock Icons & Figurines)
  function rrPath(c, x, y, w, h, r) {
    c.beginPath();
    c.moveTo(x + r, y);
    c.lineTo(x + w - r, y);
    c.quadraticCurveTo(x + w, y, x + w, y + r);
    c.lineTo(x + w, y + h - r);
    c.quadraticCurveTo(x + w, y + h, x + w - r, y + h);
    c.lineTo(x + r, y + h);
    c.quadraticCurveTo(x, y + h, x, y + h - r);
    c.lineTo(x, y + r);
    c.quadraticCurveTo(x, y, x + r, y);
    c.closePath();
  }

  function drawRealMacIcon(c, kind, x, y, s) {
    const r = s * 0.24;
    c.save();
    rrPath(c, x, y, s, s, r);
    c.clip();

    if (kind === 'finder') {
      const g = c.createLinearGradient(x, y, x, y + s);
      g.addColorStop(0, '#5BB8FF');
      g.addColorStop(1, '#1E78E8');
      c.fillStyle = g;
      c.fillRect(x, y, s, s);
      c.fillStyle = 'rgba(195, 232, 255, 0.88)';
      c.beginPath();
      c.moveTo(x + s * 0.52, y);
      c.lineTo(x + s, y);
      c.lineTo(x + s, y + s);
      c.lineTo(x + s * 0.47, y + s);
      c.quadraticCurveTo(x + s * 0.44, y + s * 0.5, x + s * 0.52, y);
      c.fill();
      c.strokeStyle = '#15386B';
      c.lineWidth = Math.max(1.4, s * 0.055);
      c.lineCap = 'round';
      c.beginPath();
      c.moveTo(x + s * 0.53, y + s * 0.16);
      c.quadraticCurveTo(x + s * 0.47, y + s * 0.46, x + s * 0.5, y + s * 0.54);
      c.lineTo(x + s * 0.58, y + s * 0.54);
      c.stroke();
      c.fillStyle = '#15386B';
      c.beginPath();
      c.arc(x + s * 0.32, y + s * 0.38, s * 0.048, 0, Math.PI * 2);
      c.arc(x + s * 0.70, y + s * 0.38, s * 0.048, 0, Math.PI * 2);
      c.fill();
      c.beginPath();
      c.arc(x + s * 0.5, y + s * 0.58, s * 0.23, 0.2 * Math.PI, 0.8 * Math.PI);
      c.stroke();
    } else if (kind === 'safari') {
      c.fillStyle = '#F4F7FC';
      c.fillRect(x, y, s, s);
      const g = c.createLinearGradient(x, y, x, y + s);
      g.addColorStop(0, '#36A8FF');
      g.addColorStop(1, '#1266D6');
      c.fillStyle = g;
      c.beginPath();
      c.arc(x + s * 0.5, y + s * 0.5, s * 0.4, 0, Math.PI * 2);
      c.fill();
      c.fillStyle = '#FF4B4B';
      c.beginPath();
      c.moveTo(x + s * 0.72, y + s * 0.28);
      c.lineTo(x + s * 0.55, y + s * 0.55);
      c.lineTo(x + s * 0.45, y + s * 0.45);
      c.closePath();
      c.fill();
      c.fillStyle = '#FFFFFF';
      c.beginPath();
      c.moveTo(x + s * 0.28, y + s * 0.72);
      c.lineTo(x + s * 0.55, y + s * 0.55);
      c.lineTo(x + s * 0.45, y + s * 0.45);
      c.closePath();
      c.fill();
    } else if (kind === 'vscode') {
      c.fillStyle = '#182132';
      c.fillRect(x, y, s, s);
      c.strokeStyle = '#2496FF';
      c.lineWidth = Math.max(2, s * 0.11);
      c.lineCap = 'round';
      c.lineJoin = 'round';
      c.beginPath();
      c.moveTo(x + s * 0.70, y + s * 0.22);
      c.lineTo(x + s * 0.30, y + s * 0.58);
      c.lineTo(x + s * 0.22, y + s * 0.50);
      c.moveTo(x + s * 0.70, y + s * 0.78);
      c.lineTo(x + s * 0.30, y + s * 0.42);
      c.lineTo(x + s * 0.22, y + s * 0.50);
      c.moveTo(x + s * 0.70, y + s * 0.22);
      c.lineTo(x + s * 0.70, y + s * 0.78);
      c.stroke();
    } else if (kind === 'terminal') {
      const g = c.createLinearGradient(x, y, x, y + s);
      g.addColorStop(0, '#2B313D');
      g.addColorStop(1, '#12151C');
      c.fillStyle = g;
      c.fillRect(x, y, s, s);
      c.strokeStyle = '#F8FAFC';
      c.lineWidth = Math.max(1.8, s * 0.075);
      c.lineCap = 'round';
      c.lineJoin = 'round';
      c.beginPath();
      c.moveTo(x + s * 0.24, y + s * 0.33);
      c.lineTo(x + s * 0.42, y + s * 0.49);
      c.lineTo(x + s * 0.24, y + s * 0.65);
      c.stroke();
      c.strokeStyle = '#38BDF8';
      c.beginPath();
      c.moveTo(x + s * 0.50, y + s * 0.65);
      c.lineTo(x + s * 0.75, y + s * 0.65);
      c.stroke();
    } else if (kind === 'telegram') {
      const g = c.createLinearGradient(x, y, x, y + s);
      g.addColorStop(0, '#38BDF8');
      g.addColorStop(1, '#0284C7');
      c.fillStyle = g;
      c.fillRect(x, y, s, s);
      c.fillStyle = '#FFFFFF';
      c.beginPath();
      c.moveTo(x + s * 0.76, y + s * 0.25);
      c.lineTo(x + s * 0.20, y + s * 0.48);
      c.lineTo(x + s * 0.40, y + s * 0.56);
      c.lineTo(x + s * 0.64, y + s * 0.75);
      c.closePath();
      c.fill();
    } else if (kind === 'notes') {
      c.fillStyle = '#FFFFFF';
      c.fillRect(x, y, s, s);
      c.fillStyle = '#F59E0B';
      c.fillRect(x, y, s, s * 0.28);
      c.fillStyle = '#CBD5E1';
      c.fillRect(x + s * 0.16, y + s * 0.45, s * 0.68, Math.max(1.5, s * 0.05));
      c.fillRect(x + s * 0.16, y + s * 0.61, s * 0.68, Math.max(1.5, s * 0.05));
      c.fillRect(x + s * 0.16, y + s * 0.77, s * 0.46, Math.max(1.5, s * 0.05));
    } else if (kind === 'snowtop') {
      const g = c.createLinearGradient(x, y, x, y + s);
      g.addColorStop(0, '#1D3557');
      g.addColorStop(1, '#0D192B');
      c.fillStyle = g;
      c.fillRect(x, y, s, s);
      c.fillStyle = '#FFFFFF';
      c.beginPath();
      c.moveTo(x + s * 0.12, y + s * 0.34);
      c.quadraticCurveTo(x + s * 0.32, y + s * 0.18, x + s * 0.52, y + s * 0.24);
      c.quadraticCurveTo(x + s * 0.74, y + s * 0.18, x + s * 0.88, y + s * 0.34);
      c.lineTo(x + s * 0.88, y + s * 0.39);
      c.lineTo(x + s * 0.12, y + s * 0.39);
      c.closePath();
      c.fill();
      c.strokeStyle = '#7FD0FF';
      c.lineWidth = Math.max(1.6, s * 0.06);
      c.lineCap = 'round';
      const cx = x + s * 0.5;
      const cy = y + s * 0.64;
      const cr = s * 0.19;
      for (let a = 0; a < 3; a++) {
        const ang = (a * Math.PI) / 3;
        c.beginPath();
        c.moveTo(cx - Math.cos(ang) * cr, cy - Math.sin(ang) * cr);
        c.lineTo(cx + Math.cos(ang) * cr, cy + Math.sin(ang) * cr);
        c.stroke();
      }
    } else {
      const g = c.createLinearGradient(x, y, x, y + s);
      g.addColorStop(0, '#94A3B8');
      g.addColorStop(1, '#475569');
      c.fillStyle = g;
      c.fillRect(x, y, s, s);
      c.strokeStyle = '#F1F5F9';
      c.lineWidth = Math.max(2, s * 0.09);
      c.setLineDash([s * 0.09, s * 0.06]);
      c.beginPath();
      c.arc(x + s * 0.5, y + s * 0.5, s * 0.25, 0, Math.PI * 2);
      c.stroke();
      c.setLineDash([]);
      c.fillStyle = '#1E293B';
      c.beginPath();
      c.arc(x + s * 0.5, y + s * 0.5, s * 0.11, 0, Math.PI * 2);
      c.fill();
    }
    c.restore();

    c.strokeStyle = 'rgba(255,255,255,0.22)';
    c.lineWidth = 1;
    rrPath(c, x, y, s, s, r);
    c.stroke();
  }

  // 5. Diagonal Volumetric Light Rays in Hero (#hero-rays)
  const raysCanvas = document.getElementById('hero-rays');
  let activeSeasonTint = [90, 185, 255];

  if (raysCanvas && raysCanvas.getContext) {
    const rctx = raysCanvas.getContext('2d');
    const RW = 1440;
    const RH = 760;
    let rayT = 0;

    function drawRays() {
      rctx.clearRect(0, 0, RW, RH);
      rctx.save();
      rctx.translate(RW * 0.54, RH * 0.42);
      rctx.rotate(-0.62);

      const [tr, tg, tb] = activeSeasonTint;
      const beams = [
        { x: -240, w: 95, a: 0.16, ph: 0.2 },
        { x: -85, w: 150, a: 0.26, ph: 1.4 },
        { x: 90, w: 110, a: 0.21, ph: 2.7 },
        { x: 235, w: 70, a: 0.13, ph: 4.1 }
      ];

      for (const b of beams) {
        const pulse = 0.84 + 0.16 * Math.sin(rayT + b.ph);
        const gx = b.x + Math.sin(rayT * 0.6 + b.ph) * 16;
        const g = rctx.createLinearGradient(gx - b.w, 0, gx + b.w, 0);
        g.addColorStop(0, `rgba(${tr}, ${tg}, ${tb}, 0)`);
        g.addColorStop(0.42, `rgba(${tr}, ${tg}, ${tb}, ${(b.a * pulse).toFixed(3)})`);
        g.addColorStop(0.54, `rgba(235, 245, 255, ${(b.a * 1.05 * pulse).toFixed(3)})`);
        g.addColorStop(1, `rgba(${tr}, ${tg}, ${tb}, 0)`);
        rctx.fillStyle = g;
        rctx.fillRect(gx - b.w, -620, b.w * 2, 1240);
      }
      rctx.restore();
    }

    drawRays();
    function tickRays() {
      rayT += 0.013;
      drawRays();
      requestAnimationFrame(tickRays);
    }
    if (!reducedMotion) requestAnimationFrame(tickRays);
  }

  // 6. Brand-New Multi-Window macOS Desktop Stage (#mac-sim-canvas)
  const simCanvas = document.getElementById('mac-sim-canvas');
  const popoverTrigger = document.getElementById('sim-popover-trigger');
  const menubarGlyph = document.getElementById('sim-menubar-glyph');
  const livePopover = document.getElementById('sim-live-popover');
  const activeAppNameEl = document.getElementById('sim-active-app-name');
  const modeCaption = document.getElementById('sim-mode-caption');
  const sceneBtns = Array.from(document.querySelectorAll('[data-scene]'));
  const seasonDockBtns = Array.from(document.querySelectorAll('[data-season-tab]'));
  const ledgerRows = Array.from(document.querySelectorAll('.ledger-row[data-ledger-season]'));
  const pauseBtn = document.getElementById('sim-pause-btn');
  const pauseLabel = document.getElementById('sim-pause-label');
  const popoverSeasonBtns = Array.from(document.querySelectorAll('.sp-season-btn[data-theme-pick]'));
  const dirBtns = Array.from(document.querySelectorAll('.sp-dir-btn[data-dir]'));
  const spSegBtns = Array.from(document.querySelectorAll('.sp-seg-btn[data-sp-tab]'));
  const spPaneWeather = document.getElementById('sp-pane-weather');
  const spPaneExclusions = document.getElementById('sp-pane-exclusions');

  const spSwitch = document.getElementById('sp-toggle-enabled');
  const spStatusLine = document.getElementById('sp-status-line');
  const spIntensity = document.getElementById('sp-range-intensity');
  const spLblIntensity = document.getElementById('sp-lbl-intensity');
  const spOutIntensity = document.getElementById('sp-out-intensity');
  const spDrift = document.getElementById('sp-range-drift');
  const spLblDrift = document.getElementById('sp-lbl-drift');
  const spOutDrift = document.getElementById('sp-out-drift');
  const spWind = document.getElementById('sp-range-wind');
  const spOutWind = document.getElementById('sp-out-wind');
  const spChkDock = document.getElementById('sp-chk-dock');
  const spLblDock = document.getElementById('sp-lbl-dock');
  const spChkShovel = document.getElementById('sp-chk-shovel');
  const spLblTool = document.getElementById('sp-lbl-tool');
  const spChkSnowman = document.getElementById('sp-chk-snowman');
  const spLblMascot = document.getElementById('sp-lbl-mascot');
  const spChkPet = document.getElementById('sp-chk-pet');
  const spChkCleaner = document.getElementById('sp-chk-cleaner');
  const spBtnSweep = document.getElementById('sp-btn-sweep');
  const spBtnClear = document.getElementById('sp-btn-clear');

  const spExclDia = document.getElementById('sp-excl-dia');
  const spExclTg = document.getElementById('sp-excl-tg');
  const spExclCode = document.getElementById('sp-excl-code');

  const MENUBAR_PATHS = {
    snow: 'M10 2v16M3.1 6l13.8 8M16.9 6 3.1 14M10 4.5 8 2.8M10 4.5l2-1.7M10 15.5 8 17.2M10 15.5l2 1.7',
    rain: 'M5.5 11.5a3.5 3.5 0 0 1 .4-7A4.6 4.6 0 0 1 15 6a3 3 0 0 1-.5 5.5H5.5ZM7 14l-1.2 2.6M10.5 14l-1.2 2.6M14 14l-1.2 2.6',
    autumn: 'M15.8 4.2C10.5 4.2 6 7.5 5 12.8c5.3-1 8.6-5.5 10.8-8.6ZM4.2 15.8l5.8-5.8',
    desert: 'M3 9.5h10.5a2 2 0 1 0-1.8-2.8M3 13h12.5a1.8 1.8 0 1 1-1.5 2.8'
  };

  const SEASON_META = {
    snow: {
      name: 'Зима',
      tint: [90, 185, 255],
      skyTop: '#0F1B2E',
      skyBot: '#080D18',
      pileScale: 1.0,
      statusOn: 'Снег ложится на окна',
      statusOff: 'Снегопад на паузе',
      intensityTitle: 'Интенсивность снега',
      driftTitle: 'Высота сугробов',
      dockTitle: 'Снег на панели Dock',
      toolTitle: 'Маленькая лопатка',
      mascotTitle: 'Маленький снеговичок',
      captionWin: 'Зима: перетаскивайте окна VS Code и Telegram, чистите сугробы синей лопаткой и двигайте снеговичка'
    },
    rain: {
      name: 'Дождь',
      tint: [45, 165, 248],
      skyTop: '#0D1D2C',
      skyBot: '#060C14',
      pileScale: 0.48,
      statusOn: 'Дождь стучит по окнам',
      statusOff: 'Дождь на паузе',
      intensityTitle: 'Сила ливня',
      driftTitle: 'Глубина луж',
      dockTitle: 'Лужи на панели Dock',
      toolTitle: 'Резиновый сгон воды',
      mascotTitle: 'Мини-зонтик от капель',
      captionWin: 'Дождь: косые струи собирают глянцевые лужи с кругами, а мини-зонтик отбивает падающие капли'
    },
    autumn: {
      name: 'Осень',
      tint: [240, 142, 38],
      skyTop: '#1F1512',
      skyBot: '#0B090C',
      pileScale: 0.86,
      statusOn: 'Листопад кружит над окнами',
      statusOff: 'Листопад на паузе',
      intensityTitle: 'Густота листопада',
      driftTitle: 'Слой листвы',
      dockTitle: 'Листва на панели Dock',
      toolTitle: 'Садовые мини-грабли',
      mascotTitle: 'Ёжик с осенним листиком',
      captionWin: 'Осень: кленовые листья кружатся по ветру и укрывают крыши VS Code и Telegram рядом с ёжиком'
    },
    desert: {
      name: 'Пустыня',
      tint: [232, 176, 68],
      skyTop: '#211910',
      skyBot: '#0B0908',
      pileScale: 0.95,
      statusOn: 'Песок наметает барханы',
      statusOff: 'Песчаная буря на паузе',
      intensityTitle: 'Сила песчаной бури',
      driftTitle: 'Высота барханов',
      dockTitle: 'Барханы на панели Dock',
      toolTitle: 'Кисть археолога',
      mascotTitle: 'Цветущий кактус и перекати-поле',
      captionWin: 'Пустыня: песчаный ветер наметает золотые барханы и катит перекати-поле мимо цветущего кактуса'
    }
  };

  const AUTUMN_COLORS = ['#DC452B', '#F3A014', '#E66E1C', '#C77E22', '#A63A28'];
  const SAND_COLORS = ['rgba(238,202,132,0.88)', 'rgba(220,174,98,0.84)', 'rgba(246,222,166,0.82)'];
  const DOCK_ICONS = ['finder', 'safari', 'vscode', 'terminal', 'telegram', 'notes', 'snowtop', 'settings'];

  if (simCanvas && simCanvas.getContext) {
    const ctx = simCanvas.getContext('2d');
    const W = 1188;
    const H = 620;

    const state = {
      theme: 'snow',
      scene: 'window',
      weatherEnabled: true,
      flakeLimit: 240,
      maxPile: 13,
      wind: 0,
      gusty: false,
      dockSnowPref: true,
      showShovel: true,
      showSnowman: true,
      showPet: true,
      autoCleaner: true,
      exclDia: false,
      exclTg: false,
      exclCode: false,
      frontWin: 'code',
      simTick: 0
    };

    // Two real draggable macOS windows on the desktop + foreground Dia Browser
    const codeWin = {
      id: 'code',
      appName: 'Code',
      x: 74, y: 102, w: 626, h: 356, alpha: 1,
      tx: 74, ty: 102, tw: 626, th: 356, tAlpha: 1,
      pile: new Float32Array(760),
      leaves: []
    };

    const tgWin = {
      id: 'tg',
      appName: 'Telegram',
      x: 656, y: 162, w: 458, h: 304, alpha: 1,
      tx: 656, ty: 162, tw: 458, th: 304, tAlpha: 1,
      pile: new Float32Array(560),
      leaves: []
    };

    const exclWin = {
      x: 164, y: 78, w: 860, h: 424, alpha: 0, tAlpha: 0
    };

    const dock = { x: 326, y: 542, w: 536, h: 62, r: 21 };
    const dockPile = new Float32Array(dock.w);
    let dockLeaves = [];
    let ripples = [];
    let bursts = [];
    let tumbleweeds = [];
    const pointerPt = { x: W * 0.56, y: H * 0.48 };
    const simPet = { x: 460, y: 82, dir: 1, blink: 0, stride: 0 };
    const simCleaner = { x: 730, y: 120, dir: 1 };
    let simBalls = [];

    const shovel = {
      x: codeWin.x + 440,
      y: codeWin.y - 2,
      targetSurface: 'code',
      relRatio: 0.72,
      attached: true,
      angle: -0.28,
      sweeping: false,
      sweepPos: 0
    };

    const snowman = {
      x: codeWin.x + 150,
      y: codeWin.y - 2,
      targetSurface: 'code',
      relRatio: 0.24,
      attached: true,
      bounce: 0
    };

    function switchPopoverTab(tabName) {
      spSegBtns.forEach((b) => {
        const on = b.getAttribute('data-sp-tab') === tabName;
        b.classList.toggle('is-active', on);
        b.setAttribute('aria-selected', String(on));
      });
      if (spPaneWeather) spPaneWeather.hidden = tabName !== 'weather';
      if (spPaneExclusions) spPaneExclusions.hidden = tabName !== 'exclusions';
    }

    spSegBtns.forEach((btn) => {
      btn.addEventListener('click', () => {
        const t = btn.getAttribute('data-sp-tab');
        if (t) switchPopoverTab(t);
      });
    });

    function currentEffectiveWind() {
      let w = state.wind;
      const tSec = state.simTick / 60;
      if (state.gusty) {
        const swing = state.theme === 'desert' ? 1.6 : 1.3;
        w = Math.max(-2.5, Math.min(2.5, state.wind * 0.5 + Math.sin(tSec * 0.65) * swing + 0.4 * Math.sin(tSec * 1.5)));
      } else if (state.theme === 'desert' && Math.abs(w) < 0.15) {
        w += 0.68;
      }
      return w;
    }

    function driftNoise(j, seed) {
      if (state.theme === 'rain') {
        return 0.78 + 0.11 * Math.sin(j / 68 + seed) + 0.06 * Math.sin(j / 29 + seed * 2);
      }
      if (state.theme === 'desert') {
        const w = currentEffectiveWind();
        const s = Math.sin(j / 48 + seed - w * 0.35);
        const crest = s >= 0 ? Math.pow(s, 0.75) : -Math.pow(-s, 1.3);
        return Math.max(0.24, Math.min(1, 0.58 + 0.28 * crest + 0.10 * Math.sin(j / 22 + seed * 2)));
      }
      const n = 0.54 + 0.23 * Math.sin(j / 43 + seed) + 0.14 * Math.sin(j / 17 + seed * 2) + 0.09 * Math.sin(j / 89 + seed * 3);
      return Math.max(0.28, Math.min(1, n * 1.12));
    }

    function effectiveCap() {
      return state.maxPile * SEASON_META[state.theme].pileScale;
    }

    function seedWindowPile(winObj, factor, seed) {
      const nw = Math.max(10, Math.round(winObj.tw));
      const cap = effectiveCap();
      for (let j = 0; j < winObj.pile.length; j++) {
        if (j > 1 && j < nw - 1) {
          const tap = Math.min(1, Math.min(j, nw - j) / 22);
          let val = cap * factor * driftNoise(j, seed) * tap;
          if (state.theme === 'rain' && state.showSnowman && snowman.targetSurface === winObj.id) {
            const ux = nw * snowman.relRatio;
            val *= (1 - 0.85 * Math.exp(-((j - ux) * (j - ux)) / 900));
          }
          winObj.pile[j] = val;
        } else {
          winObj.pile[j] = 0;
        }
      }
      winObj.leaves = [];
      if (state.theme === 'autumn') {
        for (let x = 22; x < nw - 22; x += 19) {
          winObj.leaves.push({
            relX: x + (Math.random() - 0.5) * 8,
            size: 3.6 + Math.random() * 1.5,
            angle: (Math.random() - 0.5) * 1.2,
            variant: Math.floor(Math.random() * AUTUMN_COLORS.length)
          });
        }
      }
    }

    function seedPiles(winFactor, dockFactor) {
      seedWindowPile(codeWin, state.exclCode ? 0 : winFactor, 1.7);
      seedWindowPile(tgWin, state.exclTg ? 0 : winFactor * 0.92, 2.9);
      const cap = effectiveCap();
      for (let j = 1; j < dock.w - 1; j++) {
        const tap = Math.min(1, Math.min(j, dock.w - j) / 7);
        dockPile[j] = cap * dockFactor * driftNoise(j, 4.3) * tap;
      }
      dockLeaves = [];
      if (state.theme === 'autumn') {
        for (let x = 16; x < dock.w - 16; x += 20) {
          dockLeaves.push({
            relX: x,
            size: 3.5 + Math.random() * 1.4,
            angle: (Math.random() - 0.5) * 1.2,
            variant: Math.floor(Math.random() * AUTUMN_COLORS.length)
          });
        }
      }
    }

    const flakes = [];
    function spawnParticle(randomY) {
      const th = state.theme;
      const w = currentEffectiveWind();
      const pad = Math.abs(w) * (th === 'rain' || th === 'desert' ? 280 : 180) + 30;
      const x = -pad + Math.random() * (W + pad * 2);
      const y = randomY ? Math.random() * H : -10;
      if (th === 'snow') {
        const r = 1.3 + Math.random() * 2.3;
        flakes.push({ x, y, vx: 0, vy: 0.65 + r * 0.35, r, ph: Math.random() * 6.28, sw: 0.2 + Math.random() * 0.5, spin: 0, spinSpd: 0, variant: 0 });
      } else if (th === 'rain') {
        const r = 1.0 + Math.random() * 1.3;
        flakes.push({ x, y, vx: w * 3.1, vy: 8.2 + r * 2.6, r, ph: Math.random() * 6.28, sw: 0.05, spin: 0, spinSpd: 0, variant: 0 });
      } else if (th === 'autumn') {
        const r = 3.4 + Math.random() * 2.0;
        flakes.push({
          x, y, vx: 0, vy: 0.8 + r * 0.16, r,
          ph: Math.random() * 6.28,
          sw: 0.45 + Math.random() * 0.55,
          spin: Math.random() * 6.28,
          spinSpd: (Math.random() - 0.5) * 0.12,
          variant: Math.floor(Math.random() * AUTUMN_COLORS.length)
        });
      } else {
        const r = 1.0 + Math.random() * 1.5;
        flakes.push({
          x, y, vx: w * 2.8, vy: 1.4 + r * 0.48, r,
          ph: Math.random() * 6.28,
          sw: 0.25 + Math.random() * 0.45,
          spin: 0, spinSpd: 0,
          variant: Math.floor(Math.random() * SAND_COLORS.length)
        });
      }
    }

    function resetSeasonParticles() {
      flakes.length = 0;
      ripples = [];
      bursts = [];
      tumbleweeds = [];
      const count = state.theme === 'autumn' ? 55 : 140;
      for (let i = 0; i < count; i++) spawnParticle(true);
      if (state.theme === 'desert') {
        tumbleweeds.push({
          surface: state.scene === 'dock' ? 'dock' : 'code',
          x: codeWin.x + 80,
          y: codeWin.y - 12,
          vx: 1.5,
          r: 9.5,
          angle: 0,
          hop: 0
        });
      }
    }

    seedPiles(0.76, 0.72);
    resetSeasonParticles();

    function spawnBurst(x, y, count, kickX) {
      if (bursts.length > 120) return;
      for (let i = 0; i < count; i++) {
        bursts.push({
          x,
          y,
          vx: (kickX || 0) * 0.25 + (Math.random() - 0.5) * 3.4,
          vy: -(0.9 + Math.random() * 2.4),
          size: state.theme === 'autumn' ? 3.5 : 1.8 + Math.random() * 1.2,
          life: 0,
          maxLife: state.theme === 'rain' ? 14 : 24,
          theme: state.theme,
          variant: Math.floor(Math.random() * 5),
          spin: Math.random() * 6.28
        });
      }
    }

    function cornerInset(ix, n, rad) {
      const d = Math.min(ix, n - ix);
      if (d >= rad) return 0;
      const t = rad - d;
      return rad - Math.sqrt(Math.max(0, rad * rad - t * t));
    }

    function driftSpan(topY, ix, n, h, isDock) {
      const rad = isDock ? dock.r : 11;
      const c = cornerInset(ix, n, rad);
      const edgeY = topY + c;
      const upH = Math.min(h, Math.max(0, edgeY));
      const d = Math.min(ix, n - ix);
      if (isDock) {
        const endCap = Math.min(1, d / 5);
        const cornerWrap = d < rad ? (1 - d / rad) * Math.min(h * 0.58, 6.4) : 0;
        return { upperY: edgeY - upH, lowerY: edgeY + (2.4 + cornerWrap) * endCap };
      }
      const fade = Math.min(1, d / 14);
      return { upperY: edgeY - upH, lowerY: edgeY + 1.9 * fade };
    }

    function isDockActive() {
      if (!state.dockSnowPref) return false;
      if (codeWin.alpha > 0.25 && codeWin.y + codeWin.h >= dock.y - 10) return false;
      if (tgWin.alpha > 0.25 && tgWin.y + tgWin.h >= dock.y - 10) return false;
      if (exclWin.alpha > 0.3 && exclWin.y + exclWin.h >= dock.y - 10) return false;
      return true;
    }

    function surfaceForId(id) {
      if (id === 'dock') return dock;
      if (id === 'tg') return tgWin;
      return codeWin;
    }

    function setPopoverVisible(open) {
      if (!livePopover || !popoverTrigger) return;
      livePopover.hidden = !open;
      popoverTrigger.setAttribute('aria-expanded', String(open));
    }

    function updateCaption() {
      if (!modeCaption) return;
      const meta = SEASON_META[state.theme];
      if (state.scene === 'dock') {
        modeCaption.textContent = `${meta.name} на панели Dock: окна скрыты (Cmd+H), осадки плавно огибают закруглённые края капсулы`;
      } else if (state.scene === 'popover') {
        modeCaption.textContent = 'Нативное окно Snowtop v1.4: переключайте сезоны, питомца-котёнка, авто-уборщик и стиль фигурок (клик по небу бросает снежок)';
      } else if (state.scene === 'excluded' || state.exclDia) {
        modeCaption.textContent = 'Щит исключений (z-order): поверх окна Dia Browser нет ни частиц, ни сугробов задних окон';
      } else {
        modeCaption.textContent = meta.captionWin;
      }
    }

    function syncSeasonLabels() {
      const meta = SEASON_META[state.theme];
      activeSeasonTint = meta.tint;
      if (menubarGlyph) {
        const p = menubarGlyph.querySelector('path');
        if (p) p.setAttribute('d', MENUBAR_PATHS[state.theme]);
      }
      if (spStatusLine) {
        spStatusLine.textContent = state.weatherEnabled ? meta.statusOn : meta.statusOff;
      }
      if (spLblIntensity) spLblIntensity.textContent = meta.intensityTitle;
      if (spLblDrift) spLblDrift.textContent = meta.driftTitle;
      if (spLblDock) spLblDock.textContent = meta.dockTitle;
      if (spLblTool) spLblTool.textContent = meta.toolTitle;
      if (spLblMascot) spLblMascot.textContent = meta.mascotTitle;

      seasonDockBtns.forEach((btn) => {
        const on = btn.getAttribute('data-season-tab') === state.theme;
        btn.classList.toggle('is-active', on);
        btn.setAttribute('aria-pressed', String(on));
      });
      ledgerRows.forEach((row) => {
        const on = row.getAttribute('data-ledger-season') === state.theme;
        row.classList.toggle('is-current', on);
      });
      popoverSeasonBtns.forEach((btn) => {
        const on = btn.getAttribute('data-theme-pick') === state.theme;
        btn.classList.toggle('is-selected', on);
      });
      updateWindOutput();
      updateCaption();
    }

    function setSeason(newTheme) {
      if (!SEASON_META[newTheme]) return;
      state.theme = newTheme;
      syncSeasonLabels();
      seedPiles(0.76, 0.72);
      resetSeasonParticles();
      trackEvent('simulator_season', { season: newTheme });
      renderSim();
    }

    function applyScene(sceneName) {
      state.scene = sceneName;
      sceneBtns.forEach((b) => {
        const active = b.getAttribute('data-scene') === sceneName;
        b.classList.toggle('is-active', active);
        b.setAttribute('aria-selected', String(active));
      });

      if (sceneName === 'window') {
        codeWin.tx = 74; codeWin.ty = 102; codeWin.tw = 626; codeWin.th = 356; codeWin.tAlpha = 1;
        tgWin.tx = 656; tgWin.ty = 162; tgWin.tw = 458; tgWin.th = 304; tgWin.tAlpha = 1;
        exclWin.tAlpha = 0;
        state.exclDia = false;
        if (spExclDia) spExclDia.checked = false;
        shovel.targetSurface = 'code'; shovel.attached = true;
        snowman.targetSurface = 'code'; snowman.attached = true;
        setPopoverVisible(false);
        if (activeAppNameEl) activeAppNameEl.textContent = 'Code';
      } else if (sceneName === 'dock') {
        codeWin.tAlpha = 0;
        tgWin.tAlpha = 0;
        exclWin.tAlpha = 0;
        state.dockSnowPref = true;
        if (spChkDock) spChkDock.checked = true;
        shovel.targetSurface = 'dock'; shovel.attached = true;
        snowman.targetSurface = 'dock'; snowman.attached = true;
        setPopoverVisible(false);
        if (activeAppNameEl) activeAppNameEl.textContent = 'Finder';
      } else if (sceneName === 'popover') {
        codeWin.tx = 54; codeWin.ty = 108; codeWin.tw = 550; codeWin.th = 340; codeWin.tAlpha = 1;
        tgWin.tx = 410; tgWin.ty = 192; tgWin.tw = 398; tgWin.th = 278; tgWin.tAlpha = 1;
        exclWin.tAlpha = state.exclDia ? 1 : 0;
        shovel.targetSurface = 'code'; shovel.attached = true;
        snowman.targetSurface = 'code'; snowman.attached = true;
        switchPopoverTab('weather');
        setPopoverVisible(true);
        if (activeAppNameEl) activeAppNameEl.textContent = 'Code';
      } else if (sceneName === 'excluded') {
        codeWin.tx = 74; codeWin.ty = 102; codeWin.tw = 626; codeWin.th = 356; codeWin.tAlpha = 1;
        tgWin.tx = 656; tgWin.ty = 162; tgWin.tw = 458; tgWin.th = 304; tgWin.tAlpha = 1;
        state.exclDia = true;
        if (spExclDia) spExclDia.checked = true;
        exclWin.tAlpha = 1;
        setPopoverVisible(false);
        if (activeAppNameEl) activeAppNameEl.textContent = 'Dia';
      }

      updateCaption();
      trackEvent('simulator_scene', { scene: sceneName });
      if (reducedMotion) {
        codeWin.x = codeWin.tx; codeWin.y = codeWin.ty; codeWin.w = codeWin.tw; codeWin.h = codeWin.th; codeWin.alpha = codeWin.tAlpha;
        tgWin.x = tgWin.tx; tgWin.y = tgWin.ty; tgWin.w = tgWin.tw; tgWin.h = tgWin.th; tgWin.alpha = tgWin.tAlpha;
        exclWin.alpha = exclWin.tAlpha;
        renderSim();
      }
    }

    if (spExclDia) {
      spExclDia.addEventListener('change', () => {
        state.exclDia = spExclDia.checked;
        exclWin.tAlpha = state.exclDia ? 1 : 0;
        if (activeAppNameEl) activeAppNameEl.textContent = state.exclDia ? 'Dia' : 'Code';
        updateCaption();
      });
    }
    if (spExclTg) {
      spExclTg.addEventListener('change', () => {
        state.exclTg = spExclTg.checked;
        if (state.exclTg) {
          tgWin.pile.fill(0);
          tgWin.leaves = [];
        } else {
          seedWindowPile(tgWin, 0.72, 2.9);
        }
      });
    }
    if (spExclCode) {
      spExclCode.addEventListener('change', () => {
        state.exclCode = spExclCode.checked;
        if (state.exclCode) {
          codeWin.pile.fill(0);
          codeWin.leaves = [];
        } else {
          seedWindowPile(codeWin, 0.76, 1.7);
        }
      });
    }

    seasonDockBtns.forEach((btn) => {
      btn.addEventListener('click', () => {
        const th = btn.getAttribute('data-season-tab');
        if (th) setSeason(th);
      });
    });

    ledgerRows.forEach((row) => {
      row.addEventListener('click', () => {
        const th = row.getAttribute('data-ledger-season');
        if (th) {
          setSeason(th);
          const stageEl = document.getElementById('simulator');
          if (stageEl) {
            const box = stageEl.getBoundingClientRect();
            if (box.top < -80 || box.bottom > window.innerHeight + 120) {
              stageEl.scrollIntoView({ behavior: reducedMotion ? 'auto' : 'smooth', block: 'center' });
            }
          }
        }
      });
    });

    document.addEventListener('keydown', (e) => {
      if (e.metaKey || e.ctrlKey || e.altKey) return;
      const tag = (e.target && e.target.tagName) ? e.target.tagName.toLowerCase() : '';
      if (tag === 'input' || tag === 'textarea' || tag === 'select') return;
      if (e.key === '1') setSeason('snow');
      else if (e.key === '2') setSeason('rain');
      else if (e.key === '3') setSeason('autumn');
      else if (e.key === '4') setSeason('desert');
    });

    popoverSeasonBtns.forEach((btn) => {
      btn.addEventListener('click', () => {
        const th = btn.getAttribute('data-theme-pick');
        if (th) setSeason(th);
      });
    });

    sceneBtns.forEach((btn, idx) => {
      btn.addEventListener('click', () => {
        const sc = btn.getAttribute('data-scene');
        if (sc) applyScene(sc);
      });
      btn.addEventListener('keydown', (e) => {
        if (e.key === 'ArrowRight' || e.key === 'ArrowLeft') {
          e.preventDefault();
          const dir = e.key === 'ArrowRight' ? 1 : -1;
          const next = sceneBtns[(idx + dir + sceneBtns.length) % sceneBtns.length];
          next.focus();
          const sc = next.getAttribute('data-scene');
          if (sc) applyScene(sc);
        }
      });
    });

    if (popoverTrigger) {
      popoverTrigger.addEventListener('click', () => {
        const isOpen = livePopover && !livePopover.hidden;
        if (isOpen) setPopoverVisible(false);
        else applyScene('popover');
      });
    }

    function updateWindOutput() {
      if (!spOutWind) return;
      let activeDir = null;
      if (state.gusty) {
        spOutWind.textContent = 'Живые порывы';
        activeDir = 'gusts';
      } else if (Math.abs(state.wind) < 0.12) {
        spOutWind.textContent = 'Прямо (0.0)';
        activeDir = 'down';
      } else {
        const dirWord = state.wind > 0 ? 'Вправо' : 'Влево';
        spOutWind.textContent = `${dirWord} (${Math.abs(state.wind).toFixed(1)})`;
        if (state.wind <= -0.8) activeDir = 'left';
        if (state.wind >= 0.8) activeDir = 'right';
      }
      dirBtns.forEach((b) => {
        b.classList.toggle('is-selected', b.getAttribute('data-dir') === activeDir);
      });
    }

    dirBtns.forEach((btn) => {
      btn.addEventListener('click', () => {
        const d = btn.getAttribute('data-dir');
        if (d === 'left') { state.gusty = false; state.wind = -1.4; }
        else if (d === 'down') { state.gusty = false; state.wind = 0; }
        else if (d === 'right') { state.gusty = false; state.wind = 1.4; }
        else if (d === 'gusts') { state.gusty = true; }
        if (spWind) spWind.value = String(state.wind);
        updateWindOutput();
      });
    });

    if (spSwitch) {
      spSwitch.addEventListener('click', () => {
        state.weatherEnabled = !state.weatherEnabled;
        spSwitch.classList.toggle('is-on', state.weatherEnabled);
        spSwitch.setAttribute('aria-checked', String(state.weatherEnabled));
        syncSeasonLabels();
        renderSim();
      });
    }

    if (spIntensity && spOutIntensity) {
      spIntensity.addEventListener('input', () => {
        state.flakeLimit = Number(spIntensity.value);
        const word = state.flakeLimit < 150 ? 'Лёгкий' : state.flakeLimit < 320 ? 'Умеренный' : 'Сильный';
        spOutIntensity.textContent = `${word} (${state.flakeLimit})`;
      });
    }

    if (spDrift && spOutDrift) {
      spDrift.addEventListener('input', () => {
        state.maxPile = Number(spDrift.value);
        spOutDrift.textContent = `${state.maxPile} pt`;
        seedPiles(0.76, 0.72);
        renderSim();
      });
    }

    if (spWind) {
      spWind.addEventListener('input', () => {
        state.gusty = false;
        state.wind = Number(spWind.value);
        updateWindOutput();
      });
    }

    if (spChkDock) {
      spChkDock.addEventListener('change', () => {
        state.dockSnowPref = spChkDock.checked;
        renderSim();
      });
    }
    if (spChkShovel) {
      spChkShovel.addEventListener('change', () => {
        state.showShovel = spChkShovel.checked;
        renderSim();
      });
    }
    if (spChkSnowman) {
      spChkSnowman.addEventListener('change', () => {
        state.showSnowman = spChkSnowman.checked;
        renderSim();
      });
    }
    if (spChkPet) {
      spChkPet.addEventListener('change', () => {
        state.showPet = spChkPet.checked;
        renderSim();
      });
    }
    if (spChkCleaner) {
      spChkCleaner.addEventListener('change', () => {
        state.autoCleaner = spChkCleaner.checked;
        renderSim();
      });
    }

    if (spBtnSweep) {
      spBtnSweep.addEventListener('click', () => {
        state.showShovel = true;
        if (spChkShovel) spChkShovel.checked = true;
        shovel.sweeping = true;
        shovel.attached = false;
        shovel.sweepPos = 12;
        shovel.angle = 0.16;
      });
    }

    if (spBtnClear) {
      spBtnClear.addEventListener('click', () => {
        codeWin.pile.fill(0);
        tgWin.pile.fill(0);
        dockPile.fill(0);
        codeWin.leaves = [];
        tgWin.leaves = [];
        dockLeaves = [];
        ripples = [];
        renderSim();
      });
    }

    // Pointer Dragging on Canvas (Code Window, Telegram Window, Seasonal Tool, Seasonal Mascot)
    let dragKind = null;
    let dragDX = 0;
    let dragDY = 0;

    function toCanvasPt(evt) {
      const r = simCanvas.getBoundingClientRect();
      return {
        x: ((evt.clientX - r.left) / r.width) * W,
        y: ((evt.clientY - r.top) / r.height) * H
      };
    }

    function nearPoint(pt, tx, ty, rad) {
      const dx = pt.x - tx;
      const dy = pt.y - ty;
      return dx * dx + dy * dy <= rad * rad;
    }

    function hitTitlebar(pt, wObj) {
      return wObj.alpha > 0.5 && pt.x >= wObj.x && pt.x <= wObj.x + wObj.w && pt.y >= wObj.y && pt.y <= wObj.y + 40;
    }

    simCanvas.addEventListener('pointerdown', (evt) => {
      const pt = toCanvasPt(evt);
      if (state.showShovel && exclWin.alpha < 0.4 && nearPoint(pt, shovel.x, shovel.y - 12, 26)) {
        dragKind = 'shovel';
        shovel.attached = false;
        shovel.sweeping = false;
        shovel.angle = 0;
        dragDX = pt.x - shovel.x;
        dragDY = pt.y - shovel.y;
        simCanvas.setPointerCapture(evt.pointerId);
        return;
      }
      if (state.showSnowman && exclWin.alpha < 0.4 && nearPoint(pt, snowman.x, snowman.y - 16, 26)) {
        dragKind = 'snowman';
        snowman.attached = false;
        dragDX = pt.x - snowman.x;
        dragDY = pt.y - snowman.y;
        simCanvas.setPointerCapture(evt.pointerId);
        return;
      }
      if (exclWin.alpha < 0.4) {
        const order = state.frontWin === 'tg' ? [tgWin, codeWin] : [codeWin, tgWin];
        for (const wObj of order) {
          if (hitTitlebar(pt, wObj)) {
            dragKind = wObj.id;
            state.frontWin = wObj.id;
            if (activeAppNameEl) activeAppNameEl.textContent = wObj.appName;
            dragDX = pt.x - wObj.x;
            dragDY = pt.y - wObj.y;
            simCanvas.setPointerCapture(evt.pointerId);
            return;
          }
        }
        // Empty desktop / content click drops a bouncing snowball or seasonal projectile
        if (state.weatherEnabled) {
          simBalls.push({
            x: pt.x,
            y: Math.max(12, pt.y - 34),
            vx: (Math.random() - 0.5) * 1.8,
            vy: -1.4,
            r: 6.2,
            bounces: 0,
            life: 0,
            theme: state.theme
          });
          if (simBalls.length > 14) simBalls.shift();
          spawnBurst(pt.x, Math.max(12, pt.y - 24), 4, 0);
        }
      }
    });

    function scrapeWindowWithTool(wObj, x0, x1) {
      if (wObj.alpha <= 0.5 || shovel.y < wObj.y - 28 || shovel.y > wObj.y + 28) return false;
      let scraped = false;
      const keep = Math.max(0, wObj.y - shovel.y);
      const nw = Math.round(wObj.w);
      for (let j = 0; j < nw; j++) {
        const gx = wObj.x + j;
        if (gx >= x0 && gx <= x1 && wObj.pile[j] > keep + 0.2) {
          wObj.pile[j] = keep;
          scraped = true;
        }
      }
      if (state.theme === 'autumn' && keep < 2) {
        wObj.leaves = wObj.leaves.filter((lf) => (wObj.x + lf.relX < x0 || wObj.x + lf.relX > x1));
      }
      return scraped;
    }

    simCanvas.addEventListener('pointermove', (evt) => {
      const pt = toCanvasPt(evt);
      pointerPt.x = pt.x;
      pointerPt.y = pt.y;
      if (!dragKind) {
        const hoverHit =
          (state.showShovel && exclWin.alpha < 0.4 && nearPoint(pt, shovel.x, shovel.y - 12, 26)) ||
          (state.showSnowman && exclWin.alpha < 0.4 && nearPoint(pt, snowman.x, snowman.y - 16, 26)) ||
          (exclWin.alpha < 0.4 && (hitTitlebar(pt, codeWin) || hitTitlebar(pt, tgWin)));
        simCanvas.style.cursor = hoverHit ? 'grab' : 'default';
        return;
      }

      simCanvas.style.cursor = 'grabbing';
      if (dragKind === 'code' || dragKind === 'tg') {
        const wObj = dragKind === 'tg' ? tgWin : codeWin;
        wObj.x = Math.max(0, Math.min(W - wObj.w, pt.x - dragDX));
        wObj.y = Math.max(14, Math.min(H - 110, pt.y - dragDY));
        wObj.tx = wObj.x;
        wObj.ty = wObj.y;
        renderSim();
      } else if (dragKind === 'shovel') {
        const prevX = shovel.x;
        shovel.x = Math.max(16, Math.min(W - 16, pt.x - dragDX));
        shovel.y = Math.max(8, Math.min(H - 10, pt.y - dragDY));
        const x0 = Math.min(prevX, shovel.x) - 13;
        const x1 = Math.max(prevX, shovel.x) + 13;
        let scraped = scrapeWindowWithTool(codeWin, x0, x1) || scrapeWindowWithTool(tgWin, x0, x1);

        if (isDockActive() && shovel.y >= dock.y - 28 && shovel.y <= dock.y + 28) {
          const keep = Math.max(0, dock.y - shovel.y);
          for (let j = 0; j < dock.w; j++) {
            const gx = dock.x + j;
            if (gx >= x0 && gx <= x1 && dockPile[j] > keep + 0.2) {
              dockPile[j] = keep;
              scraped = true;
            }
          }
          if (state.theme === 'autumn' && keep < 2) {
            dockLeaves = dockLeaves.filter((lf) => (dock.x + lf.relX < x0 || dock.x + lf.relX > x1));
          }
        }
        if (scraped) spawnBurst(shovel.x, shovel.y - 4, 2, shovel.x - prevX);
        renderSim();
      } else if (dragKind === 'snowman') {
        snowman.x = Math.max(20, Math.min(W - 20, pt.x - dragDX));
        snowman.y = Math.max(16, Math.min(H - 10, pt.y - dragDY));
        renderSim();
      }
    });

    function finishSimDrag() {
      if (dragKind === 'shovel' || dragKind === 'snowman') {
        const actor = dragKind === 'shovel' ? shovel : snowman;
        if (isDockActive() && actor.x >= dock.x + 12 && actor.x <= dock.x + dock.w - 12 && actor.y >= dock.y - 34 && actor.y <= dock.y + 34) {
          actor.targetSurface = 'dock';
          actor.relRatio = (actor.x - dock.x) / dock.w;
          actor.attached = true;
          if (dragKind === 'shovel') shovel.angle = -0.28;
        } else {
          for (const wObj of (state.frontWin === 'tg' ? [tgWin, codeWin] : [codeWin, tgWin])) {
            if (wObj.alpha > 0.5 && actor.x >= wObj.x + 12 && actor.x <= wObj.x + wObj.w - 12 && actor.y >= wObj.y - 34 && actor.y <= wObj.y + 34) {
              actor.targetSurface = wObj.id;
              actor.relRatio = (actor.x - wObj.x) / wObj.w;
              actor.attached = true;
              if (dragKind === 'shovel') shovel.angle = -0.28;
              break;
            }
          }
        }
      }
      dragKind = null;
      simCanvas.style.cursor = 'default';
      renderSim();
    }

    simCanvas.addEventListener('pointerup', finishSimDrag);
    simCanvas.addEventListener('pointercancel', finishSimDrag);

    function stepSim() {
      state.simTick += 1;
      for (const wObj of [codeWin, tgWin]) {
        wObj.x += (wObj.tx - wObj.x) * 0.14;
        wObj.y += (wObj.ty - wObj.y) * 0.14;
        wObj.w += (wObj.tw - wObj.w) * 0.14;
        wObj.h += (wObj.th - wObj.h) * 0.14;
        wObj.alpha += (wObj.tAlpha - wObj.alpha) * 0.14;
      }
      exclWin.alpha += (exclWin.tAlpha - exclWin.alpha) * 0.14;
      snowman.bounce *= 0.84;

      const dockActive = isDockActive();
      if (!dockActive) {
        for (let j = 0; j < dock.w; j++) dockPile[j] *= 0.72;
        if (shovel.targetSurface === 'dock') shovel.targetSurface = 'code';
        if (snowman.targetSurface === 'dock') snowman.targetSurface = 'code';
      }

      if (shovel.sweeping) {
        const onDock = codeWin.alpha < 0.3 && dockActive;
        const target = onDock ? dock : codeWin;
        const surfW = onDock ? dock.w : Math.round(codeWin.w);
        const arr = onDock ? dockPile : codeWin.pile;
        shovel.sweepPos += 13;
        shovel.x = target.x + shovel.sweepPos;
        shovel.y = target.y + 2;
        for (let d = -14; d <= 14; d++) {
          const idx = Math.round(shovel.sweepPos + d);
          if (idx >= 0 && idx < surfW) arr[idx] = 0;
        }
        if (state.theme === 'autumn') {
          if (onDock) dockLeaves = dockLeaves.filter((lf) => Math.abs(lf.relX - shovel.sweepPos) > 16);
          else codeWin.leaves = codeWin.leaves.filter((lf) => Math.abs(lf.relX - shovel.sweepPos) > 16);
        }
        if (state.simTick % 2 === 0) spawnBurst(shovel.x, target.y - 3, 2, 5);
        if (shovel.sweepPos >= surfW - 20) {
          shovel.sweeping = false;
          shovel.attached = true;
          shovel.targetSurface = onDock ? 'dock' : 'code';
          shovel.angle = -0.28;
        }
      }

      function syncFigure(fig, moundAmp, isUmbrella) {
        if (!fig.attached) return;
        const useDock = (fig.targetSurface === 'dock' && dockActive) || (codeWin.alpha < 0.3 && dockActive);
        const surf = useDock ? dock : surfaceForId(fig.targetSurface);
        const sw = useDock ? dock.w : Math.round(surf.w);
        const arr = useDock ? dockPile : surf.pile;
        const ix = Math.max(14, Math.min(sw - 15, Math.round(sw * fig.relRatio)));
        fig.x = surf.x + ix;
        const isExcl = (!useDock && ((surf.id === 'code' && state.exclCode) || (surf.id === 'tg' && state.exclTg)));
        if (!isUmbrella && !isExcl) {
          for (let j = Math.max(1, ix - 12); j < Math.min(sw - 1, ix + 13); j++) {
            const m = moundAmp * Math.exp(-((j - ix) * (j - ix)) / 30);
            if (arr[j] < m) arr[j] = m;
          }
        }
        const sp = driftSpan(surf.y, ix, sw, arr[ix], useDock);
        fig.y = isUmbrella ? surf.y + 1.5 : sp.upperY + 2.5;
      }

      if (state.showShovel && !shovel.sweeping) syncFigure(shovel, state.theme === 'rain' ? 0 : 2.6, state.theme === 'rain');
      if (state.showSnowman) syncFigure(snowman, state.theme === 'rain' ? 0 : 3.0, state.theme === 'rain');

      // v1.4 Live Pet patrol & cursor eye tracking + Auto-Cleaner patrol + Bouncing snowballs
      const petSurf = (codeWin.alpha < 0.3 && dockActive) ? dock : (state.frontWin === 'tg' ? tgWin : codeWin);
      if (state.showPet && state.weatherEnabled && exclWin.alpha < 0.75) {
        const minPX = petSurf.x + 28;
        const maxPX = petSurf.x + petSurf.w - 28;
        if (simPet.x < minPX || simPet.x > maxPX) {
          simPet.x = Math.max(minPX, Math.min(maxPX, simPet.x));
        }
        simPet.x += simPet.dir * 0.72;
        if (simPet.x >= maxPX) { simPet.x = maxPX; simPet.dir = -1; }
        else if (simPet.x <= minPX) { simPet.x = minPX; simPet.dir = 1; }
        simPet.stride += 0.16;
        if (state.simTick % 190 === 0) simPet.blink = 8;
        else if (simPet.blink > 0) simPet.blink -= 1;
        const pArr = petSurf === dock ? dockPile : petSurf.pile;
        const pix = Math.max(0, Math.min(pArr.length - 1, Math.round(simPet.x - petSurf.x)));
        const hop = Math.abs(Math.sin(simPet.stride)) * 1.4;
        simPet.y = petSurf.y - (state.theme === 'rain' ? 0 : (pArr[pix] || 0) * 0.6) - hop;
      }

      const cleanSurf = (codeWin.alpha < 0.3 && dockActive) ? dock : (tgWin.alpha > 0.5 ? tgWin : codeWin);
      if (state.autoCleaner && state.weatherEnabled && exclWin.alpha < 0.75) {
        const minCX = cleanSurf.x + 26;
        const maxCX = cleanSurf.x + cleanSurf.w - 26;
        if (simCleaner.x < minCX || simCleaner.x > maxCX) {
          simCleaner.x = Math.max(minCX, Math.min(maxCX, simCleaner.x));
        }
        simCleaner.x += simCleaner.dir * 1.1;
        if (simCleaner.x >= maxCX) { simCleaner.x = maxCX; simCleaner.dir = -1; }
        else if (simCleaner.x <= minCX) { simCleaner.x = minCX; simCleaner.dir = 1; }
        const cArr = cleanSurf === dock ? dockPile : cleanSurf.pile;
        const cix = Math.max(0, Math.min(cArr.length - 1, Math.round(simCleaner.x - cleanSurf.x)));
        let shaved = false;
        for (let d = -12; d <= 12; d++) {
          const j = cix + d;
          if (j >= 0 && j < cArr.length && cArr[j] > 1.2) {
            cArr[j] = Math.max(0, cArr[j] - 1.1);
            shaved = true;
          }
        }
        if (shaved && state.simTick % 4 === 0) {
          spawnBurst(simCleaner.x + simCleaner.dir * 10, cleanSurf.y - 4, 1, simCleaner.dir * 2.5);
        }
        simCleaner.y = cleanSurf.y + 1;
      }

      for (let bi = simBalls.length - 1; bi >= 0; bi--) {
        const b = simBalls[bi];
        b.vy += 0.34;
        b.x += b.vx;
        b.y += b.vy;
        b.life += 1;
        const surfaces = [
          ...(codeWin.alpha > 0.5 && !state.exclCode ? [{ s: codeWin, isDock: false }] : []),
          ...(tgWin.alpha > 0.5 && !state.exclTg ? [{ s: tgWin, isDock: false }] : []),
          ...(dockActive ? [{ s: dock, isDock: true }] : [])
        ];
        if (b.vy > 0) {
          for (const item of surfaces) {
            const surf = item.s;
            if (b.x >= surf.x + 8 && b.x <= surf.x + surf.w - 8 && b.y >= surf.y - 4 && b.y <= surf.y + 16) {
              b.y = surf.y - 4;
              b.vy = -b.vy * 0.56;
              b.vx *= 0.85;
              b.bounces += 1;
              const arr = item.isDock ? dockPile : surf.pile;
              const hitIdx = Math.round(b.x - surf.x);
              for (let d = -10; d <= 10; d++) {
                const j = hitIdx + d;
                if (j >= 0 && j < arr.length) arr[j] = Math.max(0, arr[j] * 0.45);
              }
              spawnBurst(b.x, surf.y - 2, 3, b.vx);
              break;
            }
          }
        }
        if (b.bounces >= 3 || b.y > H + 30 || b.life > 240) {
          simBalls.splice(bi, 1);
        }
      }

      if (reducedMotion || !state.weatherEnabled) return;

      const targetLimit = state.theme === 'autumn' ? Math.round(state.flakeLimit * 0.44) : state.flakeLimit;
      const spawns = state.theme === 'rain' ? 4 : state.theme === 'desert' ? 3 : 1;
      for (let s = 0; s < spawns; s++) {
        if (flakes.length < targetLimit && Math.random() < 0.88) spawnParticle(false);
      }

      const w = currentEffectiveWind();
      const cap = effectiveCap();
      const umbrellaActive = state.theme === 'rain' && state.showSnowman && exclWin.alpha < 0.4;
      const winOrder = state.frontWin === 'tg' ? [tgWin, codeWin] : [codeWin, tgWin];

      for (let i = flakes.length - 1; i >= 0; i--) {
        const f = flakes[i];
        const py = f.y;
        f.ph += state.theme === 'autumn' ? 0.045 : 0.03;
        f.spin += f.spinSpd;
        if (state.theme === 'snow') f.vx = Math.sin(f.ph) * f.sw + w * 1.15;
        else if (state.theme === 'rain') f.vx = w * 3.1;
        else if (state.theme === 'autumn') f.vx = Math.sin(f.ph) * f.sw * 1.8 + w * 1.45;
        else f.vx = w * 2.8 + Math.sin(f.ph * 1.5) * 0.4;

        f.x += f.vx;
        f.y += f.vy;

        if (f.y > H + 12 || f.x < -380 || f.x > W + 380) {
          flakes.splice(i, 1);
          continue;
        }

        if (exclWin.alpha > 0.5 && f.x >= exclWin.x && f.x <= exclWin.x + exclWin.w && f.y >= exclWin.y && f.y <= exclWin.y + exclWin.h) {
          flakes.splice(i, 1);
          continue;
        }

        if (umbrellaActive && Math.abs(f.x - snowman.x) <= 23) {
          const domeY = snowman.y - 22 - (1 - Math.pow((f.x - snowman.x) / 23, 2)) * 7;
          if (py <= domeY + 4 && f.y >= domeY - 2) {
            snowman.bounce = Math.min(2.2, snowman.bounce + 0.7);
            spawnBurst(f.x, domeY, 2, (f.x - snowman.x) * 0.3);
            flakes.splice(i, 1);
            continue;
          }
        }

        let consumed = false;
        for (const wObj of winOrder) {
          if (wObj.alpha <= 0.5) continue;
          const isExcl = (wObj.id === 'code' && state.exclCode) || (wObj.id === 'tg' && state.exclTg);
          if (isExcl) {
            if (f.x >= wObj.x && f.x <= wObj.x + wObj.w && f.y >= wObj.y && f.y <= wObj.y + wObj.h) {
              flakes.splice(i, 1);
              consumed = true;
              break;
            }
            continue;
          }
          const nw = Math.round(wObj.w);
          const ix = Math.floor(f.x - wObj.x);
          if (ix > 2 && ix < nw - 2) {
            const sp = driftSpan(wObj.y, ix, nw, wObj.pile[ix], false);
            const surf = Math.max(0, sp.upperY);
            if (py <= surf && f.y >= surf) {
              const inc = f.r * (state.theme === 'rain' ? 0.16 : 0.24);
              const seed = wObj.id === 'code' ? 1.7 : 2.9;
              for (let d = -15; d <= 15; d++) {
                const j = ix + d;
                if (j >= 1 && j < nw - 1) {
                  const localCap = cap * driftNoise(j, seed) * Math.min(1, Math.min(j, nw - j) / 20);
                  if (wObj.pile[j] < localCap) {
                    wObj.pile[j] = Math.min(localCap, wObj.pile[j] + inc * Math.exp(-(d * d) / 56));
                  }
                }
              }
              if (state.theme === 'autumn' && ix > 14 && ix < nw - 14) {
                if (wObj.leaves.length > 40) wObj.leaves.shift();
                wObj.leaves.push({ relX: ix, size: f.r * 0.9, angle: (Math.random() - 0.5) * 1.2, variant: f.variant });
              } else if (state.theme === 'rain' && ripples.length < 24 && Math.random() < 0.45) {
                ripples.push({ surface: wObj.id, relX: ix, age: 0, maxR: 6 + Math.random() * 6 });
              }
              flakes.splice(i, 1);
              consumed = true;
              break;
            }
            if (f.y > wObj.y + 5 && f.y < wObj.y + wObj.h) {
              flakes.splice(i, 1);
              consumed = true;
              break;
            }
          }
        }
        if (consumed) continue;

        if (dockActive) {
          const ix = Math.floor(f.x - dock.x);
          if (ix > 1 && ix < dock.w - 1) {
            const sp = driftSpan(dock.y, ix, dock.w, dockPile[ix], true);
            if (py <= sp.upperY && f.y >= sp.upperY) {
              const inc = f.r * (state.theme === 'rain' ? 0.2 : 0.32);
              for (let d = -15; d <= 15; d++) {
                const j = ix + d;
                if (j >= 1 && j < dock.w - 1) {
                  const localCap = cap * driftNoise(j, 4.3) * Math.min(1, Math.min(j, dock.w - j) / 7);
                  if (dockPile[j] < localCap) {
                    dockPile[j] = Math.min(localCap, dockPile[j] + inc * Math.exp(-(d * d) / 60));
                  }
                }
              }
              if (state.theme === 'autumn' && ix > 10 && ix < dock.w - 10) {
                if (dockLeaves.length > 34) dockLeaves.shift();
                dockLeaves.push({ relX: ix, size: f.r * 0.88, angle: (Math.random() - 0.5) * 1.2, variant: f.variant });
              } else if (state.theme === 'rain' && ripples.length < 24 && Math.random() < 0.45) {
                ripples.push({ surface: 'dock', relX: ix, age: 0, maxR: 5 + Math.random() * 5 });
              }
              flakes.splice(i, 1);
            }
          }
        }
      }

      for (let i = bursts.length - 1; i >= 0; i--) {
        const b = bursts[i];
        b.life += 1;
        if (b.life >= b.maxLife) { bursts.splice(i, 1); continue; }
        b.x += b.vx;
        b.y += b.vy;
        b.vy += b.theme === 'autumn' ? 0.06 : 0.16;
        b.spin += 0.12;
      }

      for (let i = ripples.length - 1; i >= 0; i--) {
        ripples[i].age += 0.07;
        if (ripples[i].age >= 1) ripples.splice(i, 1);
      }

      if (state.theme === 'desert') {
        if (tumbleweeds.length === 0 && state.simTick % 130 === 0) {
          const useDock = codeWin.alpha < 0.3 && dockActive;
          const surf = useDock ? dock : codeWin;
          const sw = useDock ? dock.w : Math.round(codeWin.w);
          const goRight = w >= -0.05;
          tumbleweeds.push({
            surface: useDock ? 'dock' : 'code',
            x: goRight ? surf.x + 16 : surf.x + sw - 16,
            y: surf.y - 10,
            vx: (goRight ? 1 : -1) * (1.0 + Math.abs(w) * 0.7),
            r: 8.5 + Math.random() * 2.5,
            angle: 0,
            hop: Math.random() * 6.28
          });
        }
        for (let i = tumbleweeds.length - 1; i >= 0; i--) {
          const tw = tumbleweeds[i];
          const dir = w >= -0.05 ? 1 : -1;
          tw.vx = tw.vx * 0.94 + dir * (1.0 + Math.abs(w) * 0.75) * 0.06;
          tw.x += tw.vx;
          tw.angle += tw.vx / tw.r;
          tw.hop += 0.16;
          const isD = tw.surface === 'dock';
          const surf = isD ? dock : codeWin;
          const sw = isD ? dock.w : Math.round(codeWin.w);
          const arr = isD ? dockPile : codeWin.pile;
          if ((isD ? dockActive : codeWin.alpha > 0.4) && tw.x >= surf.x + 8 && tw.x <= surf.x + sw - 8) {
            const ix = Math.max(0, Math.min(sw - 1, Math.floor(tw.x - surf.x)));
            const sp = driftSpan(surf.y, ix, sw, arr[ix], isD);
            tw.y = sp.upperY - tw.r * 0.85 - Math.abs(Math.sin(tw.hop)) * 4.2;
          } else {
            tw.y += 3.2;
          }
          if (tw.y > H + 30 || tw.x < -50 || tw.x > W + 50) tumbleweeds.splice(i, 1);
        }
      }

      for (const wObj of [codeWin, tgWin]) {
        const nw = Math.round(wObj.w);
        for (let j = 1; j < nw - 1; j++) {
          let s = wObj.pile[j] * 0.92 + (wObj.pile[j - 1] + wObj.pile[j + 1]) * 0.04;
          if (state.theme === 'rain') {
            s = Math.max(0, s - 0.004);
            if (umbrellaActive && snowman.targetSurface === wObj.id && Math.abs(wObj.x + j - snowman.x) < 20) s *= 0.96;
          }
          wObj.pile[j] = s > cap * 1.2 ? s * 0.985 : s;
        }
      }
      if (dockActive) {
        for (let j = 1; j < dock.w - 1; j++) {
          let s = dockPile[j] * 0.92 + (dockPile[j - 1] + dockPile[j + 1]) * 0.04;
          if (state.theme === 'rain') s = Math.max(0, s - 0.004);
          dockPile[j] = s > cap * 1.2 ? s * 0.985 : s;
        }
      }
    }

    function drawLeaf(x, y, size, angle, flip, color) {
      ctx.save();
      ctx.translate(x, y);
      ctx.rotate(angle);
      ctx.scale(1, Math.max(0.28, flip));
      ctx.fillStyle = color;
      ctx.beginPath();
      ctx.moveTo(-size * 1.15, 0);
      ctx.quadraticCurveTo(-size * 0.1, -size * 0.92, size * 1.15, 0);
      ctx.quadraticCurveTo(-size * 0.1, size * 0.92, -size * 1.15, 0);
      ctx.closePath();
      ctx.fill();
      ctx.strokeStyle = 'rgba(255, 232, 160, 0.45)';
      ctx.lineWidth = 0.8;
      ctx.beginPath();
      ctx.moveTo(-size * 1.3, 0);
      ctx.lineTo(size * 0.85, 0);
      ctx.stroke();
      ctx.restore();
    }

    function drawDriftPolygon(x0, topY, widthN, pileArr, isDock, leavesArr, surfId) {
      const step = isDock ? 2 : 3;
      let runUp = [];
      let runDn = [];

      function flushRun() {
        if (runUp.length < 2) { runUp = []; runDn = []; return; }
        ctx.save();
        ctx.shadowColor = 'rgba(0, 0, 0, 0.32)';
        ctx.shadowBlur = 4;
        ctx.shadowOffsetY = 1.5;
        if (state.theme === 'snow') ctx.fillStyle = 'rgba(248, 251, 255, 0.98)';
        else if (state.theme === 'rain') ctx.fillStyle = 'rgba(72, 188, 252, 0.62)';
        else if (state.theme === 'autumn') ctx.fillStyle = 'rgba(194, 96, 32, 0.90)';
        else ctx.fillStyle = 'rgba(220, 174, 96, 0.96)';

        ctx.beginPath();
        ctx.moveTo(runUp[0].x, runUp[0].y);
        for (let k = 1; k < runUp.length; k++) {
          const mx = (runUp[k - 1].x + runUp[k].x) / 2;
          const my = (runUp[k - 1].y + runUp[k].y) / 2;
          ctx.quadraticCurveTo(runUp[k - 1].x, runUp[k - 1].y, mx, my);
        }
        ctx.lineTo(runUp[runUp.length - 1].x, runUp[runUp.length - 1].y);
        for (let k = runDn.length - 1; k >= 0; k--) ctx.lineTo(runDn[k].x, runDn[k].y);
        ctx.closePath();
        ctx.fill();

        if (state.theme !== 'snow') {
          ctx.shadowBlur = 0;
          ctx.strokeStyle = state.theme === 'rain'
            ? 'rgba(205, 244, 255, 0.85)'
            : state.theme === 'autumn'
              ? 'rgba(245, 162, 36, 0.78)'
              : 'rgba(252, 228, 164, 0.9)';
          ctx.lineWidth = 1.4;
          ctx.beginPath();
          ctx.moveTo(runUp[0].x, runUp[0].y);
          for (let k = 1; k < runUp.length; k++) ctx.lineTo(runUp[k].x, runUp[k].y);
          ctx.stroke();
        }
        ctx.restore();
        runUp = [];
        runDn = [];
      }

      for (let j = 0; j < widthN; j += step) {
        if (pileArr[j] > 0.14) {
          const sp = driftSpan(topY, j, widthN, pileArr[j], isDock);
          runUp.push({ x: x0 + j, y: sp.upperY });
          runDn.push({ x: x0 + j, y: sp.lowerY });
        } else {
          flushRun();
        }
      }
      flushRun();

      if (state.theme === 'autumn' && leavesArr && leavesArr.length) {
        for (const lf of leavesArr) {
          const ix = Math.max(0, Math.min(widthN - 1, Math.floor(lf.relX)));
          const sp = driftSpan(topY, ix, widthN, pileArr[ix], isDock);
          drawLeaf(x0 + lf.relX, sp.upperY + 1, lf.size, lf.angle, 0.82, AUTUMN_COLORS[lf.variant % AUTUMN_COLORS.length]);
        }
      }

      if (state.theme === 'rain' && ripples.length) {
        for (const rp of ripples) {
          if (rp.surface !== surfId) continue;
          const ix = Math.max(0, Math.min(widthN - 1, Math.floor(rp.relX)));
          const sp = driftSpan(topY, ix, widthN, pileArr[ix], isDock);
          ctx.strokeStyle = `rgba(215, 246, 255, ${((1 - rp.age) * 0.75).toFixed(2)})`;
          ctx.lineWidth = 1.1;
          ctx.beginPath();
          ctx.ellipse(x0 + rp.relX, sp.upperY, rp.maxR * rp.age, 1.6, 0, 0, Math.PI * 2);
          ctx.stroke();
        }
      }
    }

    function drawSeasonalTool(x, y, angle) {
      ctx.save();
      ctx.translate(x, y);
      ctx.rotate(-angle);
      if (state.theme === 'snow') {
        ctx.strokeStyle = '#A66E3A'; ctx.lineWidth = 3.4; ctx.lineCap = 'round';
        ctx.beginPath(); ctx.moveTo(0, -6); ctx.lineTo(0, -29); ctx.stroke();
        ctx.strokeStyle = '#C9D6E8'; ctx.lineWidth = 2.4;
        rrPath(ctx, -5, -35, 10, 7, 2.5); ctx.stroke();
        ctx.fillStyle = '#3B89E6'; ctx.strokeStyle = '#184A8C'; ctx.lineWidth = 1.3;
        rrPath(ctx, -7, -11, 14, 13, 3); ctx.fill(); ctx.stroke();
      } else if (state.theme === 'rain') {
        ctx.strokeStyle = '#38465C'; ctx.lineWidth = 3.8; ctx.lineCap = 'round';
        ctx.beginPath(); ctx.moveTo(0, -5); ctx.lineTo(0, -30); ctx.stroke();
        ctx.fillStyle = '#C4D2E2'; rrPath(ctx, -13, -6, 26, 4, 1.5); ctx.fill();
        ctx.fillStyle = '#18C0FC'; rrPath(ctx, -14, -2.5, 28, 4, 1.5); ctx.fill();
      } else if (state.theme === 'autumn') {
        ctx.strokeStyle = '#986030'; ctx.lineWidth = 3.3; ctx.lineCap = 'round';
        ctx.beginPath(); ctx.moveTo(0, -10); ctx.lineTo(0, -33); ctx.stroke();
        ctx.strokeStyle = '#F2981A'; ctx.lineWidth = 1.9;
        for (const tx of [-10, -6, -2, 2, 6, 10]) {
          ctx.beginPath(); ctx.moveTo(tx * 0.25, -10); ctx.lineTo(tx, 1); ctx.stroke();
        }
      } else {
        ctx.fillStyle = '#764624'; rrPath(ctx, -3.5, -32, 7, 20, 3); ctx.fill();
        ctx.fillStyle = '#DAAE42'; rrPath(ctx, -5.5, -13, 11, 5.5, 1.5); ctx.fill();
        ctx.fillStyle = '#F0D69E';
        ctx.beginPath(); ctx.moveTo(-5.5, -7.5); ctx.lineTo(5.5, -7.5); ctx.lineTo(9.5, 1.5); ctx.lineTo(-9.5, 1.5); ctx.closePath(); ctx.fill();
      }
      ctx.restore();
    }

    function drawSeasonalMascot(x, y) {
      ctx.save();
      ctx.translate(x, y);
      if (state.theme === 'snow') {
        ctx.strokeStyle = '#734827'; ctx.lineWidth = 1.8; ctx.lineCap = 'round';
        ctx.beginPath(); ctx.moveTo(-5, -16); ctx.lineTo(-14, -22); ctx.moveTo(5, -16); ctx.lineTo(14, -21); ctx.stroke();
        const balls = [[0, -6, 9, 7.8], [0, -17, 6.8, 6.2], [0, -26.5, 5.2, 4.9]];
        ctx.fillStyle = '#FAFBFD'; ctx.strokeStyle = '#B8CBE3'; ctx.lineWidth = 1;
        for (const [bx, by, rx, ry] of balls) {
          ctx.beginPath(); ctx.ellipse(bx, by, rx, ry, 0, 0, Math.PI * 2); ctx.fill(); ctx.stroke();
        }
        ctx.fillStyle = '#D13B3D'; rrPath(ctx, -5.8, -23.5, 11.6, 3.2, 1.5); ctx.fill();
        ctx.fillStyle = '#1D222B';
        ctx.beginPath(); ctx.arc(-2, -27.5, 1, 0, Math.PI * 2); ctx.arc(1.8, -27.5, 1, 0, Math.PI * 2); ctx.fill();
        ctx.fillStyle = '#F58220';
        ctx.beginPath(); ctx.moveTo(0.2, -26.8); ctx.lineTo(6.2, -25.8); ctx.lineTo(0.2, -25.0); ctx.closePath(); ctx.fill();
        ctx.fillStyle = '#182438';
        rrPath(ctx, -6.2, -32.4, 12.4, 2.2, 1); ctx.fill();
        rrPath(ctx, -4.2, -38.2, 8.4, 6, 1.2); ctx.fill();
      } else if (state.theme === 'rain') {
        const sq = snowman.bounce * 1.4;
        ctx.strokeStyle = '#BECDE2'; ctx.lineWidth = 2.1;
        ctx.beginPath(); ctx.moveTo(0, -2); ctx.lineTo(0, -33 + sq); ctx.stroke();
        ctx.strokeStyle = '#F43F5E'; ctx.lineWidth = 2.5;
        ctx.beginPath(); ctx.arc(3.5, -1, 3.5, Math.PI, 0, true); ctx.stroke();
        const by = -19 + sq;
        const ty = -34 + sq * 1.2;
        ctx.fillStyle = '#F43F5E';
        ctx.beginPath();
        ctx.moveTo(-23, by);
        ctx.quadraticCurveTo(-17, ty, 0, ty);
        ctx.quadraticCurveTo(17, ty, 23, by);
        ctx.quadraticCurveTo(15, by - 3.5, 8, by);
        ctx.quadraticCurveTo(0, by - 3.5, -8, by);
        ctx.quadraticCurveTo(-15, by - 3.5, -23, by);
        ctx.closePath();
        ctx.fill();
        ctx.fillStyle = '#FFE4E6';
        ctx.beginPath();
        ctx.moveTo(-7, by);
        ctx.quadraticCurveTo(-4, ty + 2, 0, ty);
        ctx.quadraticCurveTo(4, ty + 2, 7, by);
        ctx.closePath();
        ctx.fill();
      } else if (state.theme === 'autumn') {
        const br = Math.sin(state.simTick * 0.08) * 0.6;
        ctx.fillStyle = '#5C3824';
        ctx.beginPath();
        ctx.moveTo(-15, -1);
        const angs = [2.8, 2.5, 2.2, 1.9, 1.6, 1.3, 1.0, 0.72];
        for (let i = 0; i < angs.length; i++) {
          const ro = i % 2 === 0 ? 15 : 13.5;
          ctx.lineTo(-2 + Math.cos(angs[i]) * ro, -8.5 - br - Math.sin(angs[i]) * ro * 0.86);
          ctx.lineTo(-2 + Math.cos(angs[i] - 0.14) * 11, -8.5 - br - Math.sin(angs[i] - 0.14) * 9.5);
        }
        ctx.lineTo(8, -1);
        ctx.closePath();
        ctx.fill();
        ctx.fillStyle = '#F4DCB8';
        ctx.beginPath();
        ctx.moveTo(-7, -0.5);
        ctx.quadraticCurveTo(-2, -13, 4.5, -12 - br * 0.4);
        ctx.quadraticCurveTo(11, -10, 15.5, -6 - br * 0.5);
        ctx.quadraticCurveTo(4, 0.5, -7, -0.5);
        ctx.closePath();
        ctx.fill();
        ctx.fillStyle = '#181A1E';
        ctx.beginPath();
        ctx.arc(7.6, -7.6, 1.3, 0, Math.PI * 2);
        ctx.arc(15, -6 - br * 0.5, 1.6, 0, Math.PI * 2);
        ctx.fill();
        drawLeaf(-4.5, -19.5 - br * 0.6, 5.4, -0.35, 0.85, '#EE5C22');
      } else {
        ctx.fillStyle = '#C66238';
        ctx.beginPath(); ctx.moveTo(-7.5, 0); ctx.lineTo(7.5, 0); ctx.lineTo(9.5, -8); ctx.lineTo(-9.5, -8); ctx.closePath(); ctx.fill();
        rrPath(ctx, -10.5, -10.5, 21, 3.2, 1.4); ctx.fill();
        ctx.fillStyle = '#269248';
        rrPath(ctx, -5.2, -35, 10.4, 25.5, 5.2); ctx.fill();
        ctx.strokeStyle = '#269248'; ctx.lineWidth = 5.2; ctx.lineCap = 'round';
        ctx.beginPath();
        ctx.moveTo(-4, -18); ctx.quadraticCurveTo(-12.5, -18, -12.5, -23); ctx.lineTo(-12.5, -28);
        ctx.moveTo(4, -21); ctx.quadraticCurveTo(12.2, -21, 12.2, -26); ctx.lineTo(12.2, -31);
        ctx.stroke();
        ctx.fillStyle = '#F64470';
        ctx.beginPath();
        ctx.arc(-2, -36.5, 2.4, 0, Math.PI * 2);
        ctx.arc(2, -36.5, 2.4, 0, Math.PI * 2);
        ctx.arc(0, -38.2, 2.4, 0, Math.PI * 2);
        ctx.fill();
        ctx.fillStyle = '#FCD238';
        ctx.beginPath(); ctx.arc(0, -37, 1.5, 0, Math.PI * 2); ctx.fill();
      }
      ctx.restore();
    }

    function drawTumbleweed(tw) {
      ctx.save();
      ctx.translate(tw.x, tw.y);
      ctx.rotate(tw.angle);
      ctx.strokeStyle = 'rgba(176, 126, 64, 0.92)';
      ctx.lineWidth = 1.3;
      for (let i = 0; i < 5; i++) {
        ctx.save();
        ctx.rotate(i * 0.62);
        ctx.beginPath();
        ctx.ellipse(0, 0, tw.r, tw.r * 0.68, 0, 0, Math.PI * 2);
        ctx.stroke();
        ctx.restore();
      }
      ctx.restore();
    }

    // Real VS Code Window Renderer (Syntax-highlighted Swift code + Sidebar + Status Bar)
    function drawVSCodeAppWindow() {
      if (codeWin.alpha <= 0.03) return;
      const x = codeWin.x;
      const y = codeWin.y;
      const w = codeWin.w;
      const h = codeWin.h;

      ctx.save();
      ctx.globalAlpha = Math.max(0, Math.min(1, codeWin.alpha));
      ctx.shadowColor = 'rgba(0, 0, 0, 0.62)';
      ctx.shadowBlur = 32;
      ctx.shadowOffsetY = 14;
      ctx.fillStyle = '#141923';
      ctx.strokeStyle = state.exclCode ? '#38BDF8' : 'rgba(255, 255, 255, 0.14)';
      ctx.lineWidth = state.exclCode ? 1.5 : 1;
      rrPath(ctx, x, y, w, h, 11);
      ctx.fill();
      ctx.stroke();

      ctx.save();
      rrPath(ctx, x, y, w, h, 11);
      ctx.clip();
      ctx.shadowColor = 'transparent';
      ctx.shadowBlur = 0;
      ctx.shadowOffsetY = 0;

      // Titlebar
      ctx.fillStyle = '#1B2230';
      ctx.fillRect(x, y, w, 36);
      const lights = [[x + 18, '#ED6A5E'], [x + 36, '#F4BF4F'], [x + 54, '#61C554']];
      for (const [lx, col] of lights) {
        ctx.fillStyle = col;
        ctx.beginPath(); ctx.arc(lx, y + 18, 5.5, 0, Math.PI * 2); ctx.fill();
      }
      ctx.fillStyle = '#D8E1EF';
      ctx.font = '600 12.5px -apple-system, BlinkMacSystemFont, sans-serif';
      ctx.fillText('VS Code · SnowtopCore.swift (перетащите за заголовок)', x + 76, y + 22);

      // Left File Explorer Sidebar
      const sideW = 144;
      ctx.fillStyle = '#10151F';
      ctx.fillRect(x, y + 36, sideW, h - 60);
      ctx.fillStyle = '#73829C';
      ctx.font = '600 10px -apple-system, BlinkMacSystemFont, sans-serif';
      ctx.fillText('SNOWTOP', x + 14, y + 56);

      const files = [
        ['SnowtopCore.swift', true],
        ['SnowtopUI.swift', false],
        ['main.swift', false],
        ['run_tests.swift', false]
      ];
      files.forEach(([fname, active], idx) => {
        const fy = y + 66 + idx * 24;
        if (active) {
          ctx.fillStyle = 'rgba(56, 189, 248, 0.16)';
          ctx.fillRect(x + 6, fy, sideW - 12, 21);
        }
        ctx.fillStyle = active ? '#F8FAFC' : '#94A3B8';
        ctx.font = '500 11px ui-monospace, SFMono-Regular, Menlo, monospace';
        ctx.fillText(fname, x + 14, fy + 14);
      });

      // Editor Tab Bar
      ctx.fillStyle = '#161D2A';
      ctx.fillRect(x + sideW, y + 36, w - sideW, 28);
      ctx.fillStyle = '#141923';
      ctx.fillRect(x + sideW, y + 36, 152, 28);
      ctx.fillStyle = '#38BDF8';
      ctx.fillRect(x + sideW, y + 36, 152, 2);
      ctx.fillStyle = '#F1F5F9';
      ctx.font = '500 11.5px ui-monospace, SFMono-Regular, Menlo, monospace';
      ctx.fillText('SnowtopCore.swift', x + sideW + 14, y + 54);

      // Syntax-Highlighted Swift Code Lines
      const codeLines = [
        [['#C084FC', 'public enum '], ['#38BDF8', 'WeatherTheme'], ['#CBD5E1', ': String {']],
        [['#CBD5E1', '  '], ['#C084FC', 'case '], ['#F8FAFC', 'snow, rain, autumn, desert']],
        [['#CBD5E1', '}']],
        [['#64748B', '// Прозрачный слой: клики проходят в окно']],
        [['#C084FC', 'public func '], ['#60A5FA', 'attachRoof'], ['#CBD5E1', '(_ win: NSWindow) {']],
        [['#F8FAFC', '  win.ignoresMouseEvents = '], ['#F59E0B', 'true']],
        [['#F8FAFC', '  win.level = .statusBar']],
        [['#CBD5E1', '}']],
        [['#C084FC', 'let '], ['#F8FAFC', 'wind = effectiveWind(gusts: '], ['#34D399', state.gusty ? 'true' : 'false'], ['#CBD5E1', ')']]
      ];

      codeLines.forEach((tokens, idx) => {
        const ly = y + 86 + idx * 23;
        if (idx === 5) {
          ctx.fillStyle = 'rgba(56, 189, 248, 0.08)';
          ctx.fillRect(x + sideW, ly - 14, w - sideW, 22);
        }
        ctx.fillStyle = '#475569';
        ctx.font = '400 11px ui-monospace, SFMono-Regular, Menlo, monospace';
        ctx.fillText(String(idx + 1).padStart(2, ' '), x + sideW + 12, ly);

        let cx = x + sideW + 38;
        ctx.font = '500 12px ui-monospace, SFMono-Regular, Menlo, monospace';
        for (const [col, txt] of tokens) {
          ctx.fillStyle = col;
          ctx.fillText(txt, cx, ly);
          cx += ctx.measureText(txt).width;
        }
      });

      // Bottom VS Code Status Bar
      ctx.fillStyle = '#1D4ED8';
      ctx.fillRect(x, y + h - 24, w, 24);
      ctx.fillStyle = '#FFFFFF';
      ctx.font = '500 11px ui-monospace, SFMono-Regular, Menlo, monospace';
      ctx.fillText('main  ·  0 ошибок  ·  Swift 6.0  ·  Universal macOS', x + 14, y + h - 8);

      ctx.restore();
      ctx.restore();
    }

    // Real Telegram macOS Companion Window Renderer
    function drawTelegramAppWindow() {
      if (tgWin.alpha <= 0.03) return;
      const x = tgWin.x;
      const y = tgWin.y;
      const w = tgWin.w;
      const h = tgWin.h;

      ctx.save();
      ctx.globalAlpha = Math.max(0, Math.min(1, tgWin.alpha));
      ctx.shadowColor = 'rgba(0, 0, 0, 0.60)';
      ctx.shadowBlur = 30;
      ctx.shadowOffsetY = 12;
      ctx.fillStyle = '#17212B';
      ctx.strokeStyle = state.exclTg ? '#38BDF8' : 'rgba(255, 255, 255, 0.14)';
      ctx.lineWidth = state.exclTg ? 1.5 : 1;
      rrPath(ctx, x, y, w, h, 11);
      ctx.fill();
      ctx.stroke();

      ctx.save();
      rrPath(ctx, x, y, w, h, 11);
      ctx.clip();
      ctx.shadowColor = 'transparent';
      ctx.shadowBlur = 0;
      ctx.shadowOffsetY = 0;

      // Telegram Header
      ctx.fillStyle = '#202B38';
      ctx.fillRect(x, y, w, 40);
      const lights = [[x + 18, '#ED6A5E'], [x + 36, '#F4BF4F'], [x + 54, '#61C554']];
      for (const [lx, col] of lights) {
        ctx.fillStyle = col;
        ctx.beginPath(); ctx.arc(lx, y + 20, 5.2, 0, Math.PI * 2); ctx.fill();
      }
      ctx.fillStyle = '#F1F5F9';
      ctx.font = '600 12.5px -apple-system, BlinkMacSystemFont, sans-serif';
      ctx.fillText('Telegram · Snowtop macOS', x + 76, y + 24);

      // Chat Bubbles
      const bubbles = [
        { me: false, yOff: 56, w: 300, h: 48, l1: 'Проверил Snowtop v1.4 на двух окнах', l2: 'Питомец следит за мышкой, уборщик чистит крыши' },
        { me: true, yOff: 118, w: 286, h: 48, l1: 'Добавили дождь, осень и пустыню', l2: 'Плюс наклон ветра и живые порывы' },
        { me: false, yOff: 180, w: 262, h: 36, l1: 'И клики по чату проходят насквозь', l2: '' }
      ];

      for (const b of bubbles) {
        const bx = b.me ? x + w - b.w - 18 : x + 18;
        const by = y + b.yOff;
        ctx.fillStyle = b.me ? '#2B5278' : '#232F3D';
        rrPath(ctx, bx, by, b.w, b.h, 10);
        ctx.fill();
        ctx.fillStyle = '#F1F5F9';
        ctx.font = '400 12px -apple-system, BlinkMacSystemFont, sans-serif';
        ctx.fillText(b.l1, bx + 12, by + 19);
        if (b.l2) {
          ctx.fillStyle = '#9FB3C8';
          ctx.fillText(b.l2, bx + 12, by + 37);
        }
      }

      // Message input field
      ctx.fillStyle = '#202B38';
      ctx.fillRect(x, y + h - 42, w, 42);
      ctx.fillStyle = '#131A24';
      rrPath(ctx, x + 14, y + h - 33, w - 28, 24, 12);
      ctx.fill();
      ctx.fillStyle = '#6C7F96';
      ctx.font = '400 11.5px -apple-system, BlinkMacSystemFont, sans-serif';
      ctx.fillText('Написать сообщение...', x + 28, y + h - 17);

      ctx.restore();
      ctx.restore();
    }

    function drawWindowWithRoof(wObj) {
      if (wObj.id === 'code') drawVSCodeAppWindow();
      else drawTelegramAppWindow();

      const isExcl = (wObj.id === 'code' && state.exclCode) || (wObj.id === 'tg' && state.exclTg);
      if (state.weatherEnabled && exclWin.alpha < 0.75 && !isExcl && wObj.alpha > 0.35) {
        drawDriftPolygon(wObj.x, wObj.y, Math.round(wObj.w), wObj.pile, false, wObj.leaves, wObj.id);
      }
    }

    function renderSim() {
      const meta = SEASON_META[state.theme];
      const [tr, tg, tb] = meta.tint;

      // Season-reactive macOS Desktop Wallpaper
      const bg = ctx.createLinearGradient(0, 0, 0, H);
      bg.addColorStop(0, meta.skyTop);
      bg.addColorStop(1, meta.skyBot);
      ctx.fillStyle = bg;
      ctx.fillRect(0, 0, W, H);

      const glow = ctx.createRadialGradient(W * 0.48, 56, 20, W * 0.48, 160, 620);
      glow.addColorStop(0, `rgba(${tr}, ${tg}, ${tb}, 0.18)`);
      glow.addColorStop(1, `rgba(${tr}, ${tg}, ${tb}, 0)`);
      ctx.fillStyle = glow;
      ctx.fillRect(0, 0, W, H);

      // Subtle architectural desktop horizon ridge
      ctx.fillStyle = 'rgba(255, 255, 255, 0.022)';
      ctx.beginPath();
      ctx.moveTo(0, H);
      ctx.lineTo(0, 430);
      ctx.quadraticCurveTo(310, 370, 620, 420);
      ctx.quadraticCurveTo(910, 465, W, 395);
      ctx.lineTo(W, H);
      ctx.closePath();
      ctx.fill();

      // Real Vector-Icon macOS Dock Capsule
      ctx.save();
      ctx.shadowColor = 'rgba(0, 0, 0, 0.55)';
      ctx.shadowBlur = 22;
      ctx.shadowOffsetY = 6;
      ctx.fillStyle = 'rgba(22, 28, 40, 0.84)';
      ctx.strokeStyle = 'rgba(255, 255, 255, 0.16)';
      ctx.lineWidth = 1;
      rrPath(ctx, dock.x, dock.y, dock.w, dock.h, dock.r);
      ctx.fill();
      ctx.stroke();
      ctx.restore();

      for (let i = 0; i < DOCK_ICONS.length; i++) {
        const ix = dock.x + 22 + i * 63;
        const iy = dock.y + 10;
        drawRealMacIcon(ctx, DOCK_ICONS[i], ix, iy, 40);
        if (i === 0 || i === 2 || i === 4 || i === 6) {
          ctx.fillStyle = 'rgba(255, 255, 255, 0.78)';
          ctx.beginPath();
          ctx.arc(ix + 20, dock.y + dock.h - 4.5, 1.8, 0, Math.PI * 2);
          ctx.fill();
        }
      }

      if (state.weatherEnabled && exclWin.alpha < 0.75 && dockPile.some((v) => v > 0.16)) {
        drawDriftPolygon(dock.x, dock.y, dock.w, dockPile, true, dockLeaves, 'dock');
      }

      // Draw Back Window then Front Window (true z-order!)
      const backWin = state.frontWin === 'tg' ? codeWin : tgWin;
      const frontWin = state.frontWin === 'tg' ? tgWin : codeWin;
      drawWindowWithRoof(backWin);
      drawWindowWithRoof(frontWin);

      // Figurines, Live Pet, Auto-Cleaner & Tumbleweed
      if (state.weatherEnabled && exclWin.alpha < 0.75) {
        if (state.theme === 'snow') {
          const frostTL = ctx.createRadialGradient(0, 0, 8, 0, 0, 175);
          frostTL.addColorStop(0, 'rgba(185, 228, 255, 0.14)');
          frostTL.addColorStop(1, 'rgba(185, 228, 255, 0)');
          ctx.fillStyle = frostTL;
          ctx.fillRect(0, 0, 180, 180);
        } else if (state.theme === 'rain') {
          const rbColors = ['rgba(255,105,97,0.06)', 'rgba(255,214,10,0.06)', 'rgba(50,215,75,0.06)', 'rgba(100,210,255,0.06)', 'rgba(191,90,242,0.05)'];
          rbColors.forEach((col, ri) => {
            ctx.save();
            ctx.strokeStyle = col;
            ctx.lineWidth = 7;
            ctx.beginPath();
            ctx.arc(W * 0.78, 260, 190 - ri * 7, Math.PI * 1.08, Math.PI * 1.92);
            ctx.stroke();
            ctx.restore();
          });
        }
        if (state.showShovel && shovel.attached) drawSeasonalTool(shovel.x, shovel.y, shovel.angle);
        if (state.showSnowman) drawSeasonalMascot(snowman.x, snowman.y);
        if (state.autoCleaner) {
          ctx.save();
          ctx.translate(simCleaner.x, simCleaner.y);
          ctx.scale(simCleaner.dir, 1);
          // Mini sweeper / snowplow
          ctx.fillStyle = state.theme === 'rain' ? '#FACC15' : state.theme === 'autumn' ? '#EA580C' : state.theme === 'desert' ? '#D97706' : '#F59E0B';
          rrPath(ctx, -14, -14, 24, 11, 4);
          ctx.fill();
          ctx.fillStyle = '#334155';
          rrPath(ctx, -7, -21, 13, 8, 3);
          ctx.fill();
          // Blade in front
          ctx.fillStyle = '#94A3B8';
          ctx.fillRect(10, -11, 4, 10);
          // Flashing beacon
          const beacon = (Math.floor(state.simTick / 12) % 2) === 0;
          ctx.fillStyle = beacon ? '#FB923C' : '#FDE047';
          ctx.beginPath(); ctx.arc(-1, -23, 2.6, 0, Math.PI * 2); ctx.fill();
          // Wheels
          ctx.fillStyle = '#0F172A';
          ctx.beginPath(); ctx.arc(-8, -2, 3.8, 0, Math.PI * 2); ctx.arc(5, -2, 3.8, 0, Math.PI * 2); ctx.fill();
          ctx.restore();
        }
        if (state.showPet) {
          ctx.save();
          ctx.translate(simPet.x, simPet.y);
          // Tail
          const wag = Math.sin(state.simTick * 0.12) * 3;
          ctx.strokeStyle = '#EA580C';
          ctx.lineWidth = 3.2;
          ctx.lineCap = 'round';
          ctx.beginPath();
          ctx.moveTo(-simPet.dir * 8, -5);
          ctx.quadraticCurveTo(-simPet.dir * 16, -12 + wag, -simPet.dir * 13, -19 + wag);
          ctx.stroke();
          // Body & Head (Ginger Tabby Kitten)
          ctx.fillStyle = '#F97316';
          rrPath(ctx, -9, -13, 18, 12, 6);
          ctx.fill();
          ctx.beginPath(); ctx.arc(simPet.dir * 4, -18, 8.2, 0, Math.PI * 2); ctx.fill();
          // Ears
          ctx.beginPath();
          ctx.moveTo(simPet.dir * 4 - 6, -23); ctx.lineTo(simPet.dir * 4 - 8, -30); ctx.lineTo(simPet.dir * 4 - 1, -25);
          ctx.moveTo(simPet.dir * 4 + 1, -25); ctx.lineTo(simPet.dir * 4 + 8, -30); ctx.lineTo(simPet.dir * 4 + 6, -23);
          ctx.fill();
          // Tiny cozy red scarf
          ctx.fillStyle = '#DC2626';
          rrPath(ctx, -5, -13, 15, 3.5, 1.5);
          ctx.fill();
          // Santa hat on kitten in snow
          if (state.theme === 'snow') {
            ctx.fillStyle = '#DC2626';
            ctx.beginPath();
            ctx.moveTo(simPet.dir * 4 - 6, -25);
            ctx.lineTo(simPet.dir * 4 - 1, -34);
            ctx.lineTo(simPet.dir * 4 + 6, -25);
            ctx.closePath();
            ctx.fill();
            ctx.fillStyle = '#FFFFFF';
            rrPath(ctx, simPet.dir * 4 - 7, -26, 14, 3.2, 1.5);
            ctx.fill();
            ctx.beginPath(); ctx.arc(simPet.dir * 4 - 1, -34, 2.3, 0, Math.PI * 2); ctx.fill();
          }
          // Cursor-tracking golden eyes
          const ex = simPet.x + simPet.dir * 4;
          const ey = simPet.y - 18;
          const edx = pointerPt.x - ex;
          const edy = pointerPt.y - ey;
          const edist = Math.max(1, Math.hypot(edx, edy));
          const ox = (edx / edist) * 1.1;
          const oy = (edy / edist) * 0.9;
          if (simPet.blink > 0) {
            ctx.strokeStyle = '#1E293B';
            ctx.lineWidth = 1.4;
            ctx.beginPath();
            ctx.moveTo(simPet.dir * 4 - 4.2, -18.5); ctx.lineTo(simPet.dir * 4 - 1.4, -18.5);
            ctx.moveTo(simPet.dir * 4 + 1.4, -18.5); ctx.lineTo(simPet.dir * 4 + 4.2, -18.5);
            ctx.stroke();
          } else {
            ctx.fillStyle = '#FEF08A';
            ctx.beginPath(); ctx.arc(simPet.dir * 4 - 2.8, -18.5, 2.1, 0, Math.PI * 2); ctx.arc(simPet.dir * 4 + 2.8, -18.5, 2.1, 0, Math.PI * 2); ctx.fill();
            ctx.fillStyle = '#0F172A';
            ctx.beginPath(); ctx.arc(simPet.dir * 4 - 2.8 + ox, -18.5 + oy, 1.0, 0, Math.PI * 2); ctx.arc(simPet.dir * 4 + 2.8 + ox, -18.5 + oy, 1.0, 0, Math.PI * 2); ctx.fill();
          }
          ctx.restore();
        }
        for (const b of simBalls) {
          ctx.fillStyle = b.theme === 'snow' ? '#F8FAFC' : b.theme === 'rain' ? '#60A5FA' : b.theme === 'autumn' ? '#FB923C' : '#FBBF24';
          ctx.strokeStyle = 'rgba(15, 23, 42, 0.28)';
          ctx.lineWidth = 1;
          ctx.beginPath(); ctx.arc(b.x, b.y, b.r, 0, Math.PI * 2); ctx.fill(); ctx.stroke();
        }
        if (state.theme === 'desert') {
          for (const tw of tumbleweeds) drawTumbleweed(tw);
        }
        if (state.showShovel && !shovel.attached) drawSeasonalTool(shovel.x, shovel.y, shovel.angle);
      }

      // Excluded foreground window ("Dia Browser") with detailed realistic dashboard
      if (exclWin.alpha > 0.03) {
        ctx.save();
        ctx.globalAlpha = Math.max(0, Math.min(1, exclWin.alpha));
        ctx.shadowColor = 'rgba(0, 0, 0, 0.75)';
        ctx.shadowBlur = 42;
        ctx.shadowOffsetY = 16;
        ctx.fillStyle = '#0F141E';
        ctx.strokeStyle = '#38BDF8';
        ctx.lineWidth = 1.5;
        rrPath(ctx, exclWin.x, exclWin.y, exclWin.w, exclWin.h, 13);
        ctx.fill();
        ctx.stroke();

        ctx.save();
        rrPath(ctx, exclWin.x, exclWin.y, exclWin.w, exclWin.h, 13);
        ctx.clip();
        ctx.shadowColor = 'transparent';
        ctx.shadowBlur = 0;
        ctx.shadowOffsetY = 0;

        ctx.fillStyle = '#182030';
        ctx.fillRect(exclWin.x, exclWin.y, exclWin.w, 44);
        const lights = [[exclWin.x + 22, '#ED6A5E'], [exclWin.x + 40, '#F4BF4F'], [exclWin.x + 58, '#61C554']];
        for (const [lx, col] of lights) {
          ctx.fillStyle = col;
          ctx.beginPath(); ctx.arc(lx, exclWin.y + 22, 5.5, 0, Math.PI * 2); ctx.fill();
        }

        // URL Pill
        ctx.fillStyle = '#0E131D';
        rrPath(ctx, exclWin.x + 84, exclWin.y + 9, exclWin.w - 104, 26, 8);
        ctx.fill();
        ctx.fillStyle = '#E2E8F0';
        ctx.font = '500 12px ui-monospace, SFMono-Regular, Menlo, monospace';
        ctx.fillText('dia://workspace/analytics', exclWin.x + 98, exclWin.y + 26);

        ctx.fillStyle = 'rgba(56, 189, 248, 0.18)';
        rrPath(ctx, exclWin.x + exclWin.w - 250, exclWin.y + 12, 220, 20, 10);
        ctx.fill();
        ctx.fillStyle = '#7DD3FC';
        ctx.font = '600 11px -apple-system, BlinkMacSystemFont, sans-serif';
        ctx.fillText('В исключениях Snowtop · 0 частиц', exclWin.x + exclWin.w - 238, exclWin.y + 26);

        // Clean Workspace Content inside Dia
        ctx.fillStyle = '#F8FAFC';
        ctx.font = '600 19px -apple-system, BlinkMacSystemFont, sans-serif';
        ctx.fillText('Dia Browser · Чистое рабочее окно поверх любого сезона', exclWin.x + 34, exclWin.y + 92);

        ctx.fillStyle = '#94A3B8';
        ctx.font = '400 13.5px -apple-system, BlinkMacSystemFont, sans-serif';
        ctx.fillText('Осадки задних окон, падающие частицы и фигурки обрезаются строго по контуру окна.', exclWin.x + 34, exclWin.y + 118);

        const cards = [
          ['Частиц над окном', '0', 'Строгий z-order щит'],
          ['Клики мыши', '100%', 'Нативный фокус macOS'],
          ['Системные доступы', '0', 'Без записи экрана']
        ];
        cards.forEach(([lbl, val, sub], idx) => {
          const cx = exclWin.x + 34 + idx * 268;
          const cy = exclWin.y + 150;
          ctx.fillStyle = '#161E2D';
          ctx.strokeStyle = 'rgba(255,255,255,0.08)';
          rrPath(ctx, cx, cy, 250, 128, 12);
          ctx.fill();
          ctx.stroke();
          ctx.fillStyle = '#94A3B8';
          ctx.font = '500 12px -apple-system, BlinkMacSystemFont, sans-serif';
          ctx.fillText(lbl, cx + 18, cy + 28);
          ctx.fillStyle = '#FFFFFF';
          ctx.font = '700 30px -apple-system, BlinkMacSystemFont, sans-serif';
          ctx.fillText(val, cx + 18, cy + 72);
          ctx.fillStyle = '#38BDF8';
          ctx.font = '600 12px -apple-system, BlinkMacSystemFont, sans-serif';
          ctx.fillText(sub, cx + 18, cy + 104);
        });

        ctx.restore();
        ctx.restore();
      }

      // Falling / Blowing Particles & Bursts
      if (state.weatherEnabled) {
        for (const f of flakes) {
          if (
            exclWin.alpha > 0.5 &&
            f.x >= exclWin.x - 2 && f.x <= exclWin.x + exclWin.w + 2 &&
            f.y >= exclWin.y - 2 && f.y <= exclWin.y + exclWin.h + 2
          ) continue;
          if (
            state.exclCode && codeWin.alpha > 0.5 &&
            f.x >= codeWin.x - 2 && f.x <= codeWin.x + codeWin.w + 2 &&
            f.y >= codeWin.y - 2 && f.y <= codeWin.y + codeWin.h + 2
          ) continue;
          if (
            state.exclTg && tgWin.alpha > 0.5 &&
            f.x >= tgWin.x - 2 && f.x <= tgWin.x + tgWin.w + 2 &&
            f.y >= tgWin.y - 2 && f.y <= tgWin.y + tgWin.h + 2
          ) continue;

          if (state.theme === 'snow') {
            ctx.fillStyle = 'rgba(255, 255, 255, 0.9)';
            ctx.beginPath(); ctx.arc(f.x, f.y, f.r, 0, Math.PI * 2); ctx.fill();
          } else if (state.theme === 'rain') {
            ctx.strokeStyle = 'rgba(155, 220, 255, 0.58)';
            ctx.lineWidth = Math.max(1, f.r * 0.85);
            ctx.beginPath();
            ctx.moveTo(f.x - f.vx * 1.8, f.y - f.vy * 1.8);
            ctx.lineTo(f.x, f.y);
            ctx.stroke();
          } else if (state.theme === 'autumn') {
            drawLeaf(f.x, f.y, f.r, f.spin, Math.abs(Math.cos(f.ph * 0.9)), AUTUMN_COLORS[f.variant % AUTUMN_COLORS.length]);
          } else {
            ctx.strokeStyle = SAND_COLORS[f.variant % SAND_COLORS.length];
            ctx.lineWidth = f.r * 1.1;
            ctx.beginPath();
            ctx.moveTo(f.x - f.vx * 1.1, f.y - f.vy * 0.9);
            ctx.lineTo(f.x, f.y);
            ctx.stroke();
          }
        }

        for (const b of bursts) {
          const fade = Math.max(0, 1 - b.life / b.maxLife);
          if (b.theme === 'autumn') {
            ctx.globalAlpha = fade;
            drawLeaf(b.x, b.y, b.size, b.spin, 0.8, AUTUMN_COLORS[b.variant % AUTUMN_COLORS.length]);
            ctx.globalAlpha = 1;
          } else {
            ctx.fillStyle = b.theme === 'snow'
              ? `rgba(255,255,255,${(0.9 * fade).toFixed(2)})`
              : b.theme === 'rain'
                ? `rgba(165,230,255,${(0.85 * fade).toFixed(2)})`
                : `rgba(244,214,142,${(0.8 * fade).toFixed(2)})`;
            ctx.beginPath(); ctx.arc(b.x, b.y, b.size, 0, Math.PI * 2); ctx.fill();
          }
        }
      }
    }

    const fallbackImg = document.querySelector('.sim-lcp-fallback');
    if (fallbackImg) fallbackImg.style.opacity = '0';

    syncSeasonLabels();
    renderSim();

    function syncPauseBtn() {
      if (!pauseBtn || !pauseLabel) return;
      pauseBtn.setAttribute('aria-pressed', String(motionPaused));
      pauseLabel.textContent = motionPaused ? 'Пуск' : 'Пауза';
      pauseBtn.setAttribute(
        'aria-label',
        motionPaused ? 'Возобновить анимацию погоды' : 'Поставить анимацию погоды на паузу'
      );
    }

    if (pauseBtn) {
      syncPauseBtn();
      pauseBtn.addEventListener('click', () => {
        motionPaused = !motionPaused;
        syncPauseBtn();
      });
    }

    function simLoop() {
      if (!motionPaused) {
        stepSim();
        renderSim();
      }
      requestAnimationFrame(simLoop);
    }
    requestAnimationFrame(simLoop);
  }

  // 7. Brand-New 60fps Animated Product Onboarding Stage (#setup-stage-canvas)
  const stepData = [
    {
      tag: 'ШАГ 01 · УСТАНОВКА НА SEQUOIA И TAHOE',
      title: 'Перенесите Snowtop.app в Программы или запустите одну команду',
      desc: 'Команда Терминала ставит Snowtop в /Applications, снимает карантин браузера и запускает утилиту за 5 секунд. При ручной установке из архива перетащите Snowtop.app в /Applications: если macOS Sequoia покажет окно «Файл „Snowtop“ не был открыт», нажмите «Готово», затем откройте Системные настройки → Конфиденциальность и безопасность → Открыть в любом случае.',
      pills: ['macOS 13+ (Sequoia / Tahoe)', 'Автозапуск при входе', '0 разрешений']
    },
    {
      tag: 'ШАГ 02 · СЕЗОНЫ И ВЕТЕР',
      title: 'Меняйте зиму, дождь, осень, пустыню и угол наклона на лету',
      desc: 'Откройте меню утилиты в строке меню Mac: переключайте четыре сезона в один клик, задавайте угол ветра кнопками «Влево», «Прямо», «Вправо» или включайте режим живых порывов, который сам плавно меняет направление.',
      pills: ['4 сезона в одном меню', 'Наклон от -2.4 до +2.4', 'Режим живых порывов']
    },
    {
      tag: 'ШАГ 03 · ФИГУРКИ И DOCK',
      title: 'Интерактивные миниатюры в каждом сезоне и обтекание Dock',
      desc: 'У каждого сезона свои фигурки: настраиваемый 3D-снеговик и лопатка зимой, зонтик с 4 скинами и сгон в дождь, ёжик и грабли осенью, кактус и перекати-поле в пустыне. Плюс живой котёнок (6 пород, следит за курсором и прыгает по окнам), 12 шапок в кастомайзере, автономный уборщик и броски снежков по Option+Клик.',
      pills: ['Точный захват по силуэту', 'Скрытие окон: Cmd+H', 'Отключаются в 1 клик']
    },
    {
      tag: 'ШАГ 04 · ИСКЛЮЧЕНИЯ ДЛЯ РАБОТЫ',
      title: 'Отключите погоду для любого рабочего приложения за пару секунд',
      desc: 'Во вкладке «Исключения» выберите любое открытое приложение. Когда его окно на переднем плане, поверх него полностью скрываются и падающие частицы, и фигурки, и осадки задних окон.',
      pills: ['Сохранение по Bundle ID', 'Строгий z-order щит', 'Встроенный баг-репорт']
    }
  ];

  let activeStepIdx = 0;
  const keycaps = Array.from(document.querySelectorAll('.mac-keycap[data-step]'));
  const spcPanel = document.getElementById('step-stage-panel');
  const spcTag = document.getElementById('spc-step-tag');
  const spcTitle = document.getElementById('spc-title');
  const spcDesc = document.getElementById('spc-desc');
  const spcShortcuts = document.getElementById('spc-shortcuts');
  const setupCanvas = document.getElementById('setup-stage-canvas');

  function activateStep(idx, focusKey) {
    const info = stepData[idx];
    if (!info) return;
    activeStepIdx = idx;
    keycaps.forEach((k, i) => {
      const on = i === idx;
      k.classList.toggle('is-lit', on);
      k.setAttribute('aria-selected', String(on));
      k.tabIndex = on ? 0 : -1;
      if (on && spcPanel) spcPanel.setAttribute('aria-labelledby', k.id);
    });
    if (spcTag) spcTag.textContent = info.tag;
    if (spcTitle) spcTitle.textContent = info.title;
    if (spcDesc) spcDesc.textContent = info.desc;
    if (spcShortcuts) {
      spcShortcuts.innerHTML = '';
      info.pills.forEach((p) => {
        const span = document.createElement('span');
        span.className = 'kbd-pill';
        span.textContent = p;
        spcShortcuts.appendChild(span);
      });
    }
    if (focusKey && keycaps[idx]) keycaps[idx].focus();
    drawSetupStage();
  }

  keycaps.forEach((btn, idx) => {
    btn.tabIndex = idx === 0 ? 0 : -1;
    btn.addEventListener('click', () => activateStep(idx, false));
    btn.addEventListener('keydown', (e) => {
      if (e.key === 'ArrowRight' || e.key === 'ArrowDown' || e.key === 'ArrowLeft' || e.key === 'ArrowUp') {
        e.preventDefault();
        const dir = e.key === 'ArrowRight' || e.key === 'ArrowDown' ? 1 : -1;
        const next = (idx + dir + keycaps.length) % keycaps.length;
        activateStep(next, true);
      }
    });
  });

  let setupTick = 0;
  function drawSetupStage() {
    if (!setupCanvas || !setupCanvas.getContext) return;
    const sc = setupCanvas.getContext('2d');
    const SW = 720;
    const SH = 310;

    const bg = sc.createLinearGradient(0, 0, 0, SH);
    bg.addColorStop(0, '#101827');
    bg.addColorStop(1, '#090E17');
    sc.fillStyle = bg;
    sc.fillRect(0, 0, SW, SH);

    if (activeStepIdx === 0) {
      // STEP 01: Live macOS Menu Bar + Terminal installation & immediate snowfall
      const cycle = setupTick % 260;
      const typedLen = Math.min(48, Math.floor(cycle * 0.65));
      const installed = cycle > 92;

      // Top macOS Menu Bar
      sc.fillStyle = '#182234';
      rrPath(sc, 24, 18, SW - 48, 34, 9);
      sc.fill();
      sc.fillStyle = '#E2E8F0';
      sc.font = '600 12px -apple-system, BlinkMacSystemFont, sans-serif';
      sc.fillText('Terminal   Файл   Правка   Окно', 42, 39);

      if (installed) {
        const popP = Math.min(1, (cycle - 92) / 16);
        sc.fillStyle = 'rgba(56, 189, 248, 0.22)';
        sc.strokeStyle = '#38BDF8';
        rrPath(sc, SW - 188, 23, 94, 24, 6);
        sc.fill();
        sc.stroke();
        sc.fillStyle = '#F8FAFC';
        sc.font = '600 11.5px -apple-system, BlinkMacSystemFont, sans-serif';
        sc.fillText('❄ Snowtop', SW - 175, 39);
        if (popP < 1) {
          sc.strokeStyle = `rgba(56, 189, 248, ${(1 - popP).toFixed(2)})`;
          sc.beginPath();
          sc.arc(SW - 141, 35, 14 + popP * 22, 0, Math.PI * 2);
          sc.stroke();
        }
      }
      sc.fillStyle = '#94A3B8';
      sc.fillText('09:41', SW - 76, 39);

      // Terminal Window
      const tx = 74;
      const ty = 88;
      const tw = SW - 148;
      const th = 186;
      sc.fillStyle = '#131A26';
      sc.strokeStyle = 'rgba(255,255,255,0.14)';
      rrPath(sc, tx, ty, tw, th, 11);
      sc.fill();
      sc.stroke();

      const lights = [[tx + 18, '#ED6A5E'], [tx + 34, '#F4BF4F'], [tx + 50, '#61C554']];
      for (const [lx, col] of lights) {
        sc.fillStyle = col;
        sc.beginPath(); sc.arc(lx, ty + 16, 4.8, 0, Math.PI * 2); sc.fill();
      }
      drawRealMacIcon(sc, 'snowtop', tx + tw - 54, ty + 14, 38);

      const cmdFull = 'curl -fsSL snowtop-chi.vercel.app/install.sh | bash';
      sc.fillStyle = '#38BDF8';
      sc.font = '500 12.5px ui-monospace, SFMono-Regular, Menlo, monospace';
      sc.fillText('~ % ', tx + 22, ty + 62);
      sc.fillStyle = '#F8FAFC';
      sc.fillText(cmdFull.slice(0, typedLen), tx + 54, ty + 62);

      if (cycle > 76) {
        sc.fillStyle = '#94A3B8';
        sc.fillText('→ Установка Snowtop.app v1.4.0 (arm64 + x86_64) в /Applications...', tx + 22, ty + 94);
      }
      if (installed) {
        sc.fillStyle = '#34D399';
        sc.fillText('✓ Карантин снят · Snowtop запущен в строке меню macOS', tx + 22, ty + 124);

        // Live snowdrift growing on Terminal roof
        const grow = Math.min(1, (cycle - 95) / 55);
        sc.fillStyle = '#F8FAFC';
        sc.beginPath();
        sc.moveTo(tx + 8, ty + 2);
        for (let k = 0; k <= 24; k++) {
          const u = k / 24;
          const h = 13 * grow * Math.sin(Math.PI * u) * (0.85 + 0.15 * Math.sin(u * 16));
          sc.lineTo(tx + 8 + u * (tw - 16), ty - h);
        }
        sc.lineTo(tx + tw - 8, ty + 2);
        sc.closePath();
        sc.fill();

        for (let i = 0; i < 24; i++) {
          const fx = 40 + ((i * 83 + setupTick * 0.4) % (SW - 80));
          const fy = 56 + ((i * 47 + setupTick * 1.5) % 230);
          sc.fillStyle = 'rgba(255,255,255,0.82)';
          sc.beginPath(); sc.arc(fx, fy, 2 + (i % 2), 0, Math.PI * 2); sc.fill();
        }
      }
    } else if (activeStepIdx === 1) {
      // STEP 02: Live 4-Season Switcher + Animated Wind Tilt Vector Gauge
      const idx = Math.floor((setupTick / 120) % 4);
      const themes = [
        { id: 'snow', label: 'Зима', wind: '↓ Прямо (0.0)', wVal: 0, col: '#38BDF8' },
        { id: 'rain', label: 'Дождь', wind: '↘ Вправо (1.4)', wVal: 1.4, col: '#149EF0' },
        { id: 'autumn', label: 'Осень', wind: '~ Живые порывы', wVal: Math.sin(setupTick * 0.06) * 1.5, col: '#E66E1F' },
        { id: 'desert', label: 'Пустыня', wind: '↙ Влево (1.5)', wVal: -1.5, col: '#D99929' }
      ];
      const cur = themes[idx];

      // Native Popover Card Preview
      sc.fillStyle = '#182132';
      sc.strokeStyle = 'rgba(255,255,255,0.14)';
      rrPath(sc, 42, 34, 340, 242, 14);
      sc.fill();
      sc.stroke();

      sc.fillStyle = '#F8FAFC';
      sc.font = '600 13.5px -apple-system, BlinkMacSystemFont, sans-serif';
      sc.fillText('Snowtop v1.4 · Сезон и наклон ветра', 60, 62);

      themes.forEach((t, i) => {
        const bx = 58 + i * 78;
        const by = 78;
        const sel = i === idx;
        sc.fillStyle = sel ? `${t.col}30` : '#111826';
        sc.strokeStyle = sel ? t.col : 'rgba(255,255,255,0.1)';
        rrPath(sc, bx, by, 72, 48, 8);
        sc.fill();
        sc.stroke();
        sc.fillStyle = sel ? '#FFFFFF' : '#94A3B8';
        sc.font = `${sel ? '600' : '500'} 11.5px -apple-system, BlinkMacSystemFont, sans-serif`;
        sc.fillText(t.label, bx + 13, by + 30);
      });

      sc.fillStyle = '#CBD5E1';
      sc.font = '500 12px -apple-system, BlinkMacSystemFont, sans-serif';
      sc.fillText('Направление:', 60, 156);
      sc.fillStyle = cur.col;
      sc.font = '600 12px ui-monospace, SFMono-Regular, Menlo, monospace';
      sc.fillText(cur.wind, 166, 156);

      // Slider bar
      sc.fillStyle = '#0F1522';
      rrPath(sc, 60, 174, 304, 6, 3);
      sc.fill();
      const norm = (cur.wVal + 2.4) / 4.8;
      const knobX = 60 + norm * 304;
      sc.fillStyle = cur.col;
      rrPath(sc, Math.min(212, knobX), 174, Math.abs(knobX - 212), 6, 3);
      sc.fill();
      sc.fillStyle = '#FFFFFF';
      sc.beginPath(); sc.arc(knobX, 177, 8, 0, Math.PI * 2); sc.fill();

      sc.fillStyle = '#94A3B8';
      sc.font = '400 11.5px -apple-system, BlinkMacSystemFont, sans-serif';
      sc.fillText('Угол частиц меняется мгновенно без перезапуска', 60, 218);

      // Right live wind vector preview box
      const vx = 414;
      const vy = 34;
      const vw = 264;
      const vh = 242;
      sc.fillStyle = '#121A29';
      sc.strokeStyle = `${cur.col}66`;
      rrPath(sc, vx, vy, vw, vh, 14);
      sc.fill();
      sc.stroke();

      sc.save();
      rrPath(sc, vx, vy, vw, vh, 14);
      sc.clip();
      for (let i = 0; i < 28; i++) {
        const px = vx + ((((i * 37 + setupTick * cur.wVal * 2.4) % vw) + vw) % vw);
        const py = vy + ((i * 29 + setupTick * (cur.id === 'rain' ? 7 : 2.3)) % vh);
        if (cur.id === 'rain') {
          sc.strokeStyle = '#7DD3FC';
          sc.lineWidth = 1.6;
          sc.beginPath(); sc.moveTo(px, py); sc.lineTo(px - cur.wVal * 7, py - 16); sc.stroke();
        } else {
          sc.fillStyle = cur.col;
          sc.beginPath(); sc.arc(px, py, cur.id === 'autumn' ? 4 : 2.4, 0, Math.PI * 2); sc.fill();
        }
      }
      sc.restore();

      // Compass vector arrow
      const cx = vx + vw / 2;
      const cy = vy + vh / 2;
      sc.fillStyle = 'rgba(15, 23, 42, 0.78)';
      sc.strokeStyle = cur.col;
      sc.beginPath(); sc.arc(cx, cy, 42, 0, Math.PI * 2); sc.fill(); sc.stroke();
      const ang = Math.atan2(2.2, cur.wVal);
      sc.strokeStyle = '#FFFFFF';
      sc.lineWidth = 2.6;
      sc.beginPath();
      sc.moveTo(cx - Math.cos(ang) * 20, cy - Math.sin(ang) * 20);
      sc.lineTo(cx + Math.cos(ang) * 22, cy + Math.sin(ang) * 22);
      sc.stroke();
    } else if (activeStepIdx === 2) {
      // STEP 03: Real Vector macOS Dock + 4 Seasonal Figurines Showcase
      const dx = 94;
      const dy = 204;
      const dw = 532;
      const dh = 66;

      // 4 Seasonal mascot showcase badges above the Dock
      const cards = [
        ['Зима', 'Снеговик и лопатка', '#38BDF8'],
        ['Дождь', 'Зонтик и сгон', '#149EF0'],
        ['Осень', 'Ёжик и грабли', '#E66E1F'],
        ['Пустыня', 'Кактус и перекати-поле', '#D99929']
      ];
      cards.forEach(([title, sub, col], i) => {
        const cx = 36 + i * 166;
        sc.fillStyle = '#151E2E';
        sc.strokeStyle = `${col}66`;
        rrPath(sc, cx, 32, 154, 76, 11);
        sc.fill();
        sc.stroke();
        sc.fillStyle = col;
        sc.font = '600 12px -apple-system, BlinkMacSystemFont, sans-serif';
        sc.fillText(title, cx + 14, 56);
        sc.fillStyle = '#E2E8F0';
        sc.font = '500 11.5px -apple-system, BlinkMacSystemFont, sans-serif';
        sc.fillText(sub, cx + 14, 82);
      });

      // Real Vector macOS Dock with wrapped snow/sand cap
      sc.fillStyle = 'rgba(24, 32, 46, 0.92)';
      sc.strokeStyle = 'rgba(255,255,255,0.18)';
      rrPath(sc, dx, dy, dw, dh, 22);
      sc.fill();
      sc.stroke();

      DOCK_ICONS.forEach((ic, i) => {
        drawRealMacIcon(sc, ic, dx + 20 + i * 63, dy + 12, 42);
      });

      // Wrapped drift cap around Dock rounded corners
      sc.fillStyle = '#F8FAFC';
      sc.beginPath();
      sc.moveTo(dx - 3, dy + 14);
      sc.quadraticCurveTo(dx - 2, dy - 10, dx + 24, dy - 11);
      for (let k = 1; k <= 20; k++) {
        const u = k / 20;
        sc.lineTo(dx + 24 + u * (dw - 48), dy - 10 - Math.sin(u * 14 + setupTick * 0.04) * 3);
      }
      sc.quadraticCurveTo(dx + dw + 2, dy - 10, dx + dw + 3, dy + 14);
      sc.lineTo(dx + dw - 4, dy + 4);
      sc.lineTo(dx + 4, dy + 4);
      sc.closePath();
      sc.fill();

      // Animated mini snowman + rolling tumbleweed on Dock
      const smX = dx + 135;
      sc.fillStyle = '#FFFFFF';
      sc.beginPath(); sc.arc(smX, dy - 16, 8, 0, Math.PI * 2); sc.arc(smX, dy - 28, 5.5, 0, Math.PI * 2); sc.fill();
      sc.fillStyle = '#EF4444';
      sc.fillRect(smX - 5, dy - 24, 10, 2.5);

      const twX = dx + 240 + ((setupTick * 1.4) % 240);
      const twY = dy - 19 - Math.abs(Math.sin(setupTick * 0.16)) * 6;
      sc.save();
      sc.translate(twX, twY);
      sc.rotate(setupTick * 0.12);
      sc.strokeStyle = '#D99929';
      sc.lineWidth = 1.6;
      sc.beginPath(); sc.ellipse(0, 0, 9, 6, 0, 0, Math.PI * 2); sc.stroke();
      sc.beginPath(); sc.ellipse(0, 0, 6, 9, 0, 0, Math.PI * 2); sc.stroke();
      sc.restore();
    } else {
      // STEP 04: Z-Order Exclusions Shield (Back VS Code covered in snow vs Front Dia Browser 100% clean)
      // Back window (VS Code)
      sc.fillStyle = '#151D2B';
      sc.strokeStyle = 'rgba(255,255,255,0.14)';
      rrPath(sc, 44, 54, 380, 196, 11);
      sc.fill();
      sc.stroke();
      sc.fillStyle = '#94A3B8';
      sc.font = '600 12px ui-monospace, SFMono-Regular, Menlo, monospace';
      sc.fillText('VS Code · Фон со снегом', 64, 80);

      // Snowdrift on back VS Code
      sc.fillStyle = '#F8FAFC';
      sc.beginPath();
      sc.moveTo(50, 56);
      for (let k = 0; k <= 18; k++) {
        const u = k / 18;
        sc.lineTo(50 + u * 368, 54 - 13 * Math.sin(Math.PI * u));
      }
      sc.lineTo(418, 56);
      sc.closePath();
      sc.fill();

      // Front excluded Dia Browser window
      const slide = Math.sin(setupTick * 0.025) * 18;
      const fx = 236 + slide;
      const fy = 86;
      const fw = 436;
      const fh = 190;

      // Falling flakes clipped strictly outside Dia Browser!
      for (let i = 0; i < 36; i++) {
        const px = 24 + ((i * 59 + setupTick * 0.5) % (SW - 48));
        const py = 16 + ((i * 41 + setupTick * 1.8) % (SH - 24));
        if (px >= fx - 4 && px <= fx + fw + 4 && py >= fy - 4 && py <= fy + fh + 4) continue;
        sc.fillStyle = 'rgba(255,255,255,0.85)';
        sc.beginPath(); sc.arc(px, py, 2.2, 0, Math.PI * 2); sc.fill();
      }

      sc.save();
      sc.shadowColor = 'rgba(0,0,0,0.65)';
      sc.shadowBlur = 26;
      sc.fillStyle = '#0F172A';
      sc.strokeStyle = '#38BDF8';
      sc.lineWidth = 1.8;
      rrPath(sc, fx, fy, fw, fh, 12);
      sc.fill();
      sc.stroke();
      sc.restore();

      sc.fillStyle = 'rgba(56, 189, 248, 0.18)';
      rrPath(sc, fx + 20, fy + 20, 250, 24, 12);
      sc.fill();
      sc.fillStyle = '#7DD3FC';
      sc.font = '600 11.5px -apple-system, BlinkMacSystemFont, sans-serif';
      sc.fillText('Щит исключений · company.thebrowser.dia', fx + 32, fy + 36);

      sc.fillStyle = '#FFFFFF';
      sc.font = '600 15px -apple-system, BlinkMacSystemFont, sans-serif';
      sc.fillText('Dia Browser · 0 частиц поверх рабочего окна', fx + 20, fy + 76);
      sc.fillStyle = '#94A3B8';
      sc.font = '400 12.5px -apple-system, BlinkMacSystemFont, sans-serif';
      sc.fillText('Сугробы заднего окна VS Code и снежинки автоматически', fx + 20, fy + 106);
      sc.fillText('скрываются внутри границ исключённого приложения.', fx + 20, fy + 126);
    }
  }

  drawSetupStage();
  function setupLoop() {
    if (!motionPaused) {
      setupTick += 1;
      drawSetupStage();
    }
    requestAnimationFrame(setupLoop);
  }
  requestAnimationFrame(setupLoop);
})();
