(() => {
  'use strict';

  const reducedMotion = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  function trackEvent(name, props) {
    if (typeof window.va === 'function') {
      try {
        window.va('event', { name, data: props || {} });
      } catch (_) {}
    }
  }

  document.querySelectorAll('a[download]').forEach((link) => {
    link.addEventListener('click', () => {
      trackEvent('download_mac_zip', { location: link.classList.contains('nav-cta') ? 'navbar' : 'page' });
    });
  });

  // 1. Theme toggle (Night / Day)
  const htmlEl = document.documentElement;
  const themeBtn = document.getElementById('theme-toggle');
  const themeLabel = document.getElementById('theme-label');

  function setTheme(mode) {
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

  let savedTheme = 'night';
  try {
    const t = localStorage.getItem('snowtop-theme');
    if (t === 'day' || t === 'night') savedTheme = t;
  } catch (_) {}
  setTheme(savedTheme);

  if (themeBtn) {
    themeBtn.addEventListener('click', () => {
      setTheme(htmlEl.getAttribute('data-theme') === 'day' ? 'night' : 'day');
    });
  }

  // 2. Mobile drawer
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

  // 3. Raycast-style CLI Install Modal
  const cliModal = document.getElementById('cli-modal');
  const openModal1 = document.getElementById('open-cli-modal');
  const openModal2 = document.getElementById('open-cli-modal-2');
  const closeModalBtn = document.getElementById('close-cli-modal');
  const cliInput = document.getElementById('cli-command-input');
  const modalCopyBtn = document.getElementById('modal-copy-btn');
  const modalCopyLabel = document.getElementById('modal-copy-label');
  let lastModalTrigger = null;

  if (cliInput && window.location.protocol.startsWith('http') && !window.location.hostname.includes('127.0.0.1') && !window.location.hostname.includes('localhost')) {
    cliInput.value = `curl -fsSL ${window.location.origin}/install.sh | sh`;
  }

  function openCliModal(trigger) {
    if (!cliModal) return;
    lastModalTrigger = trigger || document.activeElement;
    cliModal.hidden = false;
    if (modalCopyBtn) modalCopyBtn.focus();
  }

  function closeCliModal() {
    if (!cliModal || cliModal.hidden) return;
    cliModal.hidden = true;
    if (lastModalTrigger && typeof lastModalTrigger.focus === 'function') {
      lastModalTrigger.focus();
    }
  }

  if (openModal1) openModal1.addEventListener('click', () => openCliModal(openModal1));
  if (openModal2) openModal2.addEventListener('click', () => openCliModal(openModal2));
  if (closeModalBtn) closeModalBtn.addEventListener('click', closeCliModal);
  if (cliModal) {
    cliModal.addEventListener('click', (e) => {
      if (e.target === cliModal) closeCliModal();
    });
  }

  if (modalCopyBtn && cliInput && modalCopyLabel) {
    modalCopyBtn.addEventListener('click', async () => {
      const cmd = cliInput.value;
      try {
        await navigator.clipboard.writeText(cmd);
      } catch (_) {
        cliInput.select();
        document.execCommand('copy');
      }
      modalCopyLabel.textContent = 'Скопировано';
      trackEvent('copy_terminal_install', {});
      setTimeout(() => {
        modalCopyLabel.textContent = 'Копировать';
      }, 2000);
    });
  }

  document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape') {
      if (cliModal && !cliModal.hidden) {
        closeCliModal();
      } else if (mobileDrawer && !mobileDrawer.hidden) {
        setDrawer(false);
        if (mobileBtn) mobileBtn.focus();
      }
    }
  });

  // 4. Diagonal Volumetric Ice-Light Rays in Hero (#hero-rays)
  const raysCanvas = document.getElementById('hero-rays');
  let globalSnowPaused = reducedMotion;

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

      const beams = [
        { x: -240, w: 95, a: 0.16, ph: 0.2 },
        { x: -85, w: 150, a: 0.28, ph: 1.4 },
        { x: 90, w: 110, a: 0.22, ph: 2.7 },
        { x: 235, w: 70, a: 0.13, ph: 4.1 }
      ];

      for (const b of beams) {
        const pulse = 0.82 + 0.18 * Math.sin(rayT + b.ph);
        const gx = b.x + Math.sin(rayT * 0.6 + b.ph) * 18;
        const g = rctx.createLinearGradient(gx - b.w, 0, gx + b.w, 0);
        g.addColorStop(0, 'rgba(70, 165, 255, 0)');
        g.addColorStop(0.42, `rgba(90, 185, 255, ${(b.a * pulse).toFixed(3)})`);
        g.addColorStop(0.54, `rgba(215, 240, 255, ${(b.a * 1.15 * pulse).toFixed(3)})`);
        g.addColorStop(1, 'rgba(70, 165, 255, 0)');
        rctx.fillStyle = g;
        rctx.fillRect(gx - b.w, -620, b.w * 2, 1240);
      }
      rctx.restore();
    }

    drawRays();
    function tickRays() {
      if (!globalSnowPaused) {
        rayT += 0.014;
        drawRays();
      }
      requestAnimationFrame(tickRays);
    }
    if (!reducedMotion) requestAnimationFrame(tickRays);
  }

  // 5. Full-Width 5-Mode macOS Simulator (#mac-sim-canvas) + Live Popover
  const simCanvas = document.getElementById('mac-sim-canvas');
  const popoverTrigger = document.getElementById('sim-popover-trigger');
  const livePopover = document.getElementById('sim-live-popover');
  const activeAppNameEl = document.getElementById('sim-active-app-name');
  const modeCaption = document.getElementById('sim-mode-caption');
  const sceneBtns = Array.from(document.querySelectorAll('.mode-dock-btn[data-scene]'));
  const autoplayBtn = document.getElementById('btn-autoplay-scenes');
  const pauseSimBtn = document.getElementById('btn-pause-sim');

  // Popover controls
  const spSwitch = document.getElementById('sp-toggle-enabled');
  const spStatusLine = document.getElementById('sp-status-line');
  const spIntensity = document.getElementById('sp-range-intensity');
  const spOutIntensity = document.getElementById('sp-out-intensity');
  const spDrift = document.getElementById('sp-range-drift');
  const spOutDrift = document.getElementById('sp-out-drift');
  const spWind = document.getElementById('sp-range-wind');
  const spOutWind = document.getElementById('sp-out-wind');
  const spChkDock = document.getElementById('sp-chk-dock');
  const spChkShovel = document.getElementById('sp-chk-shovel');
  const spChkSnowman = document.getElementById('sp-chk-snowman');
  const spBtnSweep = document.getElementById('sp-btn-sweep');
  const spBtnClear = document.getElementById('sp-btn-clear');

  let selectSimulatorScene = null;

  if (simCanvas && simCanvas.getContext) {
    const ctx = simCanvas.getContext('2d');
    const W = 1188;
    const H = 620;

    const state = {
      scene: 'window',
      autoplay: !reducedMotion,
      snowEnabled: true,
      flakeLimit: 240,
      maxPile: 12,
      wind: 0,
      dockSnowPref: true,
      showShovel: true,
      showSnowman: true
    };

    const mainWin = {
      x: 210, y: 112, w: 768, h: 340, alpha: 1,
      tx: 210, ty: 112, tw: 768, th: 340, tAlpha: 1
    };

    const exclWin = {
      x: 150, y: 74, w: 888, h: 430, alpha: 0, tAlpha: 0
    };

    const dock = { x: 364, y: 546, w: 460, h: 56, r: 20 };

    let winPile = new Float32Array(1188);
    let dockPile = new Float32Array(dock.w);

    const shovel = {
      x: 210 + 520,
      y: 114,
      targetSurface: 'win', // 'win' | 'dock'
      relRatio: 0.72,
      attached: true,
      angle: -0.28,
      sweeping: false,
      sweepPos: 0
    };

    const snowman = {
      x: 210 + 190,
      y: 112,
      targetSurface: 'win',
      relRatio: 0.25,
      attached: true
    };

    function driftNoise(j, seed) {
      const n = 0.54 + 0.23 * Math.sin(j / 43 + seed) + 0.14 * Math.sin(j / 17 + seed * 2) + 0.09 * Math.sin(j / 89 + seed * 3);
      return Math.max(0.28, Math.min(1, n * 1.12));
    }

    function seedPiles(winFactor, dockFactor) {
      const nw = Math.max(10, Math.round(mainWin.tw));
      for (let j = 0; j < winPile.length; j++) {
        if (j > 1 && j < nw - 1) {
          const tap = Math.min(1, Math.min(j, nw - j) / 24);
          winPile[j] = state.maxPile * winFactor * driftNoise(j, 1.7) * tap;
        } else {
          winPile[j] = 0;
        }
      }
      for (let j = 1; j < dock.w - 1; j++) {
        const tap = Math.min(1, Math.min(j, dock.w - j) / 7);
        dockPile[j] = state.maxPile * dockFactor * driftNoise(j, 4.3) * tap;
      }
    }
    seedPiles(0.75, 0.72);

    const flakes = [];
    function spawnFlake(randomY) {
      const r = 1.3 + Math.random() * 2.4;
      const pad = Math.abs(state.wind) * 160;
      flakes.push({
        x: -pad + Math.random() * (W + pad * 2),
        y: randomY ? Math.random() * H : -6,
        r,
        vy: 0.65 + r * 0.36,
        ph: Math.random() * 6.28,
        sw: 0.2 + Math.random() * 0.45
      });
    }
    for (let i = 0; i < 150; i++) spawnFlake(true);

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
      const headroom = Math.max(0, edgeY);
      const upH = Math.min(h, headroom);
      const squeezed = Math.max(0, h - upH);
      const d = Math.min(ix, n - ix);
      if (isDock) {
        const endCap = Math.min(1, d / 5);
        const cornerWrap = d < rad ? (1 - d / rad) * Math.min(h * 0.58, 6.2) : 0;
        return { upperY: edgeY - upH, lowerY: edgeY + (2.4 + cornerWrap) * endCap };
      }
      const fade = Math.min(1, d / 14);
      return { upperY: edgeY - upH, lowerY: edgeY + (1.8 + 0.26 * squeezed) * fade };
    }

    function isDockSnowActive() {
      if (!state.dockSnowPref) return false;
      if (mainWin.alpha > 0.25 && mainWin.w >= W * 0.85 && mainWin.h >= H * 0.82) {
        return false;
      }
      if (mainWin.alpha > 0.25 && mainWin.y + mainWin.h >= dock.y - 10) {
        return false;
      }
      if (exclWin.alpha > 0.3 && exclWin.y + exclWin.h >= dock.y - 10) {
        return false;
      }
      return true;
    }

    function setPopoverVisible(open) {
      if (!livePopover || !popoverTrigger) return;
      livePopover.hidden = !open;
      popoverTrigger.setAttribute('aria-expanded', String(open));
    }

    const sceneCaptions = {
      window: 'Крыши окон: снег копится на верхней кромке окна и на Dock, рядом живут снеговичок и лопатка',
      maximized: 'Полный экран: сугроб сжимается в 4 pt карниз выше светофора, а снег с нижнего Dock автоматически убирается',
      dock: 'Все окна скрыты (Cmd+H): снег мягко обтекает закруглённые края панели Dock и чистится лопаткой',
      popover: 'Настройка в 1 клик: двигайте ползунки и включайте или убирайте лопатку, снеговичка и снег на Dock',
      excluded: 'Щит исключений (z-order): поверх добавленного в исключения окна Dia нет ни сугробов, ни снежинок'
    };

    function applyScene(sceneName, fromUser) {
      state.scene = sceneName;
      if (fromUser) {
        state.autoplay = false;
        updateAutoplayBtn();
        trackEvent('simulator_scene', { scene: sceneName });
      }

      sceneBtns.forEach((b) => {
        const active = b.getAttribute('data-scene') === sceneName;
        b.classList.toggle('is-active', active);
        b.setAttribute('aria-selected', String(active));
      });

      if (modeCaption && sceneCaptions[sceneName]) {
        modeCaption.textContent = sceneCaptions[sceneName];
      }

      if (sceneName === 'window') {
        mainWin.tx = 210; mainWin.ty = 112; mainWin.tw = 768; mainWin.th = 340; mainWin.tAlpha = 1;
        exclWin.tAlpha = 0;
        shovel.targetSurface = 'win'; shovel.attached = true;
        snowman.targetSurface = 'win'; snowman.attached = true;
        setPopoverVisible(false);
        if (activeAppNameEl) activeAppNameEl.textContent = 'Notes';
      } else if (sceneName === 'maximized') {
        mainWin.tx = 0; mainWin.ty = 0; mainWin.tw = W; mainWin.th = H; mainWin.tAlpha = 1;
        exclWin.tAlpha = 0;
        shovel.targetSurface = 'win'; shovel.attached = true;
        snowman.targetSurface = 'win'; snowman.attached = true;
        setPopoverVisible(false);
        if (activeAppNameEl) activeAppNameEl.textContent = 'Telegram';
      } else if (sceneName === 'dock') {
        mainWin.tAlpha = 0;
        exclWin.tAlpha = 0;
        state.dockSnowPref = true;
        if (spChkDock) spChkDock.checked = true;
        for (let j = 1; j < dock.w - 1; j++) {
          const tap = Math.min(1, Math.min(j, dock.w - j) / 7);
          dockPile[j] = Math.max(dockPile[j], state.maxPile * 0.78 * driftNoise(j, 4.3) * tap);
        }
        shovel.targetSurface = 'dock'; shovel.attached = true;
        snowman.targetSurface = 'dock'; snowman.attached = true;
        setPopoverVisible(false);
        if (activeAppNameEl) activeAppNameEl.textContent = 'Finder';
      } else if (sceneName === 'popover') {
        mainWin.tx = 120; mainWin.ty = 118; mainWin.tw = 690; mainWin.th = 336; mainWin.tAlpha = 1;
        exclWin.tAlpha = 0;
        shovel.targetSurface = 'win'; shovel.attached = true;
        snowman.targetSurface = 'win'; snowman.attached = true;
        setPopoverVisible(true);
        if (activeAppNameEl) activeAppNameEl.textContent = 'Notes';
      } else if (sceneName === 'excluded') {
        mainWin.tx = 210; mainWin.ty = 112; mainWin.tw = 768; mainWin.th = 340; mainWin.tAlpha = 1;
        exclWin.tAlpha = 1;
        setPopoverVisible(false);
        if (activeAppNameEl) activeAppNameEl.textContent = 'Dia';
      }

      if (globalSnowPaused) {
        mainWin.x = mainWin.tx; mainWin.y = mainWin.ty; mainWin.w = mainWin.tw; mainWin.h = mainWin.th; mainWin.alpha = mainWin.tAlpha;
        exclWin.alpha = exclWin.tAlpha;
        renderSim();
      }
    }

    selectSimulatorScene = (s) => applyScene(s, true);

    sceneBtns.forEach((btn, idx) => {
      btn.addEventListener('click', () => {
        const sc = btn.getAttribute('data-scene');
        if (sc) applyScene(sc, true);
      });
      btn.addEventListener('keydown', (e) => {
        if (e.key === 'ArrowRight' || e.key === 'ArrowLeft') {
          e.preventDefault();
          const dir = e.key === 'ArrowRight' ? 1 : -1;
          const next = sceneBtns[(idx + dir + sceneBtns.length) % sceneBtns.length];
          next.focus();
          const sc = next.getAttribute('data-scene');
          if (sc) applyScene(sc, true);
        }
      });
    });

    if (popoverTrigger) {
      popoverTrigger.addEventListener('click', () => {
        const isOpen = !livePopover.hidden;
        if (isOpen) {
          setPopoverVisible(false);
        } else {
          applyScene('popover', true);
        }
      });
    }

    function updateAutoplayBtn() {
      if (!autoplayBtn) return;
      autoplayBtn.setAttribute('aria-pressed', String(state.autoplay));
      autoplayBtn.textContent = state.autoplay ? 'Авто-обзор: Вкл' : 'Авто-обзор: Выкл';
    }
    updateAutoplayBtn();

    function updatePauseSimBtn() {
      if (!pauseSimBtn) return;
      pauseSimBtn.setAttribute('aria-pressed', String(globalSnowPaused));
      pauseSimBtn.textContent = globalSnowPaused ? 'Пуск снега' : 'Пауза снега';
    }
    updatePauseSimBtn();

    if (autoplayBtn) {
      autoplayBtn.addEventListener('click', () => {
        state.autoplay = !state.autoplay;
        updateAutoplayBtn();
      });
    }

    if (pauseSimBtn) {
      pauseSimBtn.addEventListener('click', () => {
        globalSnowPaused = !globalSnowPaused;
        if (globalSnowPaused) {
          state.autoplay = false;
          updateAutoplayBtn();
        }
        updatePauseSimBtn();
        renderSim();
      });
    }

    // Auto-cycle scenes when autoplay is active
    const sceneOrder = ['window', 'maximized', 'dock', 'popover', 'excluded'];
    setInterval(() => {
      if (!state.autoplay || globalSnowPaused) return;
      const curIdx = sceneOrder.indexOf(state.scene);
      const nextScene = sceneOrder[(curIdx + 1) % sceneOrder.length];
      applyScene(nextScene, false);
    }, 5600);

    // Popover live controls wiring
    if (spSwitch) {
      spSwitch.addEventListener('click', () => {
        state.snowEnabled = !state.snowEnabled;
        spSwitch.classList.toggle('is-on', state.snowEnabled);
        spSwitch.setAttribute('aria-checked', String(state.snowEnabled));
        if (spStatusLine) {
          spStatusLine.textContent = state.snowEnabled ? 'Снег идёт поверх окон' : 'Снегопад на паузе';
        }
        renderSim();
      });
    }

    if (spIntensity && spOutIntensity) {
      spIntensity.addEventListener('input', () => {
        state.flakeLimit = Number(spIntensity.value);
        const word = state.flakeLimit < 140 ? 'Тихий' : state.flakeLimit < 310 ? 'Умеренный' : 'Метель';
        spOutIntensity.textContent = `${word} (${state.flakeLimit})`;
      });
    }

    if (spDrift && spOutDrift) {
      spDrift.addEventListener('input', () => {
        state.maxPile = Number(spDrift.value);
        spOutDrift.textContent = `${state.maxPile} pt`;
        renderSim();
      });
    }

    if (spWind && spOutWind) {
      spWind.addEventListener('input', () => {
        state.wind = Number(spWind.value);
        spOutWind.textContent = Math.abs(state.wind) < 0.05 ? 'Штиль' : state.wind > 0 ? `Вправо (${state.wind.toFixed(1)})` : `Влево (${state.wind.toFixed(1)})`;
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

    if (spBtnSweep) {
      spBtnSweep.addEventListener('click', () => {
        state.showShovel = true;
        if (spChkShovel) spChkShovel.checked = true;
        shovel.sweeping = true;
        shovel.attached = false;
        shovel.sweepPos = 10;
        shovel.angle = 0.14;
      });
    }

    if (spBtnClear) {
      spBtnClear.addEventListener('click', () => {
        winPile.fill(0);
        dockPile.fill(0);
        renderSim();
      });
    }

    // Pointer dragging on canvas (drag window, shovel, or snowman)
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

    simCanvas.addEventListener('pointerdown', (evt) => {
      const pt = toCanvasPt(evt);
      state.autoplay = false;
      updateAutoplayBtn();

      if (state.showShovel && exclWin.alpha < 0.4 && nearPoint(pt, shovel.x, shovel.y - 12, 26)) {
        dragKind = 'shovel';
        shovel.attached = false;
        shovel.sweeping = false;
        shovel.angle = 0;
        dragDX = pt.x - shovel.x;
        dragDY = pt.y - shovel.y;
        simCanvas.setPointerCapture(evt.pointerId);
      } else if (state.showSnowman && exclWin.alpha < 0.4 && nearPoint(pt, snowman.x, snowman.y - 16, 26)) {
        dragKind = 'snowman';
        snowman.attached = false;
        dragDX = pt.x - snowman.x;
        dragDY = pt.y - snowman.y;
        simCanvas.setPointerCapture(evt.pointerId);
      } else if (mainWin.alpha > 0.5 && exclWin.alpha < 0.4 && pt.x >= mainWin.x && pt.x <= mainWin.x + mainWin.w && pt.y >= mainWin.y && pt.y <= mainWin.y + 42) {
        dragKind = 'win';
        if (mainWin.w > 950) {
          mainWin.tw = 768;
          mainWin.th = 340;
          mainWin.w = 768;
          mainWin.h = 340;
          mainWin.x = Math.max(30, Math.min(W - 798, pt.x - 380));
        }
        dragDX = pt.x - mainWin.x;
        dragDY = pt.y - mainWin.y;
        simCanvas.setPointerCapture(evt.pointerId);
      }
    });

    simCanvas.addEventListener('pointermove', (evt) => {
      const pt = toCanvasPt(evt);
      if (!dragKind) {
        const hoverHit =
          (state.showShovel && exclWin.alpha < 0.4 && nearPoint(pt, shovel.x, shovel.y - 12, 26)) ||
          (state.showSnowman && exclWin.alpha < 0.4 && nearPoint(pt, snowman.x, snowman.y - 16, 26)) ||
          (mainWin.alpha > 0.5 && exclWin.alpha < 0.4 && pt.x >= mainWin.x && pt.x <= mainWin.x + mainWin.w && pt.y >= mainWin.y && pt.y <= mainWin.y + 42);
        simCanvas.style.cursor = hoverHit ? 'grab' : 'default';
        return;
      }

      simCanvas.style.cursor = 'grabbing';
      if (dragKind === 'win') {
        mainWin.x = Math.max(0, Math.min(W - mainWin.w, pt.x - dragDX));
        mainWin.y = Math.max(0, Math.min(H - 120, pt.y - dragDY));
        mainWin.tx = mainWin.x;
        mainWin.ty = mainWin.y;
        renderSim();
      } else if (dragKind === 'shovel') {
        const prevX = shovel.x;
        shovel.x = Math.max(16, Math.min(W - 16, pt.x - dragDX));
        shovel.y = Math.max(8, Math.min(H - 10, pt.y - dragDY));
        const x0 = Math.min(prevX, shovel.x) - 12;
        const x1 = Math.max(prevX, shovel.x) + 12;

        if (mainWin.alpha > 0.5 && shovel.y >= mainWin.y - 26 && shovel.y <= mainWin.y + 26) {
          const keep = Math.max(0, mainWin.y - shovel.y);
          const nw = Math.round(mainWin.w);
          for (let j = 0; j < nw; j++) {
            const gx = mainWin.x + j;
            if (gx >= x0 && gx <= x1 && winPile[j] > keep) winPile[j] = keep;
          }
        }
        if (isDockSnowActive() && shovel.y >= dock.y - 28 && shovel.y <= dock.y + 28) {
          const keep = Math.max(0, dock.y - shovel.y);
          for (let j = 0; j < dock.w; j++) {
            const gx = dock.x + j;
            if (gx >= x0 && gx <= x1 && dockPile[j] > keep) dockPile[j] = keep;
          }
        }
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
        if (isDockSnowActive() && actor.x >= dock.x + 12 && actor.x <= dock.x + dock.w - 12 && actor.y >= dock.y - 34 && actor.y <= dock.y + 34) {
          actor.targetSurface = 'dock';
          actor.relRatio = (actor.x - dock.x) / dock.w;
          actor.attached = true;
          if (dragKind === 'shovel') shovel.angle = -0.28;
        } else if (mainWin.alpha > 0.5 && actor.x >= mainWin.x + 12 && actor.x <= mainWin.x + mainWin.w - 12 && actor.y >= mainWin.y - 34 && actor.y <= mainWin.y + 34) {
          actor.targetSurface = 'win';
          actor.relRatio = (actor.x - mainWin.x) / mainWin.w;
          actor.attached = true;
          if (dragKind === 'shovel') shovel.angle = -0.28;
        }
      }
      dragKind = null;
      simCanvas.style.cursor = 'default';
      renderSim();
    }

    simCanvas.addEventListener('pointerup', finishSimDrag);
    simCanvas.addEventListener('pointercancel', finishSimDrag);

    function stepSim() {
      // Smooth spring-like interpolation of windows
      mainWin.x += (mainWin.tx - mainWin.x) * 0.14;
      mainWin.y += (mainWin.ty - mainWin.y) * 0.14;
      mainWin.w += (mainWin.tw - mainWin.w) * 0.14;
      mainWin.h += (mainWin.th - mainWin.h) * 0.14;
      mainWin.alpha += (mainWin.tAlpha - mainWin.alpha) * 0.14;
      exclWin.alpha += (exclWin.tAlpha - exclWin.alpha) * 0.14;

      const dockActive = isDockSnowActive();
      if (!dockActive) {
        // Melt / clear Dock snow smoothly when any app is fully expanded
        for (let j = 0; j < dock.w; j++) dockPile[j] *= 0.72;
        if (shovel.targetSurface === 'dock') shovel.targetSurface = 'win';
        if (snowman.targetSurface === 'dock') snowman.targetSurface = 'win';
      }

      // Automated shovel sweep animation
      if (shovel.sweeping) {
        const onDock = mainWin.alpha < 0.3 && dockActive;
        const surfX = onDock ? dock.x : mainWin.x;
        const surfY = onDock ? dock.y : mainWin.y;
        const surfW = onDock ? dock.w : Math.round(mainWin.w);
        const arr = onDock ? dockPile : winPile;
        shovel.sweepPos += 12;
        shovel.x = surfX + shovel.sweepPos;
        shovel.y = surfY + 2;
        for (let d = -14; d <= 14; d++) {
          const idx = Math.round(shovel.sweepPos + d);
          if (idx >= 0 && idx < surfW) arr[idx] = 0;
        }
        if (shovel.sweepPos >= surfW - 20) {
          shovel.sweeping = false;
          shovel.attached = true;
          shovel.targetSurface = onDock ? 'dock' : 'win';
          shovel.angle = -0.28;
        }
      }

      // Position attached figures
      function syncFigure(fig, moundAmp) {
        if (!fig.attached) return;
        const useDock = (fig.targetSurface === 'dock' && dockActive) || (mainWin.alpha < 0.3 && dockActive);
        const sx = useDock ? dock.x : mainWin.x;
        const sy = useDock ? dock.y : mainWin.y;
        const sw = useDock ? dock.w : Math.round(mainWin.w);
        const arr = useDock ? dockPile : winPile;
        const ix = Math.max(14, Math.min(sw - 15, Math.round(sw * fig.relRatio)));
        fig.x = sx + ix;
        for (let j = Math.max(1, ix - 13); j < Math.min(sw - 1, ix + 14); j++) {
          const m = moundAmp * Math.exp(-((j - ix) * (j - ix)) / 30);
          if (arr[j] < m) arr[j] = m;
        }
        const sp = driftSpan(sy, ix, sw, arr[ix], useDock);
        fig.y = sp.upperY + 2.5;
      }

      if (state.showShovel && !shovel.sweeping) syncFigure(shovel, 3.0);
      if (state.showSnowman) syncFigure(snowman, 3.4);

      if (globalSnowPaused || !state.snowEnabled) return;

      if (flakes.length < state.flakeLimit && Math.random() < 0.85) {
        spawnFlake(false);
      }

      const nw = Math.round(mainWin.w);
      for (let i = flakes.length - 1; i >= 0; i--) {
        const f = flakes[i];
        const py = f.y;
        f.ph += 0.03;
        f.x += Math.sin(f.ph) * f.sw + state.wind;
        f.y += f.vy;

        if (f.y > H + 6) {
          flakes.splice(i, 1);
          continue;
        }

        // Front excluded window eats flakes cleanly
        if (exclWin.alpha > 0.5 && f.x >= exclWin.x && f.x <= exclWin.x + exclWin.w && f.y >= exclWin.y && f.y <= exclWin.y + exclWin.h) {
          flakes.splice(i, 1);
          continue;
        }

        // Main window collision
        if (mainWin.alpha > 0.5) {
          const ix = Math.floor(f.x - mainWin.x);
          if (ix > 2 && ix < nw - 2) {
            const sp = driftSpan(mainWin.y, ix, nw, winPile[ix], false);
            const surf = Math.max(0, sp.upperY);
            if (py <= surf && f.y >= surf) {
              const inc = f.r * 0.25;
              for (let d = -15; d <= 15; d++) {
                const j = ix + d;
                if (j >= 1 && j < nw - 1) {
                  const cap = state.maxPile * driftNoise(j, 1.7) * Math.min(1, Math.min(j, nw - j) / 22);
                  if (winPile[j] < cap) {
                    winPile[j] = Math.min(cap, winPile[j] + inc * Math.exp(-(d * d) / 60));
                  }
                }
              }
              flakes.splice(i, 1);
              continue;
            }
            if (f.y > mainWin.y + 5 && f.y < mainWin.y + mainWin.h) {
              flakes.splice(i, 1);
              continue;
            }
          }
        }

        // Dock capsule collision
        if (dockActive) {
          const ix = Math.floor(f.x - dock.x);
          if (ix > 1 && ix < dock.w - 1) {
            const sp = driftSpan(dock.y, ix, dock.w, dockPile[ix], true);
            if (py <= sp.upperY && f.y >= sp.upperY) {
              const inc = f.r * 0.34;
              for (let d = -15; d <= 15; d++) {
                const j = ix + d;
                if (j >= 1 && j < dock.w - 1) {
                  const cap = state.maxPile * driftNoise(j, 4.3) * Math.min(1, Math.min(j, dock.w - j) / 7);
                  if (dockPile[j] < cap) {
                    dockPile[j] = Math.min(cap, dockPile[j] + inc * Math.exp(-(d * d) / 60));
                  }
                }
              }
              flakes.splice(i, 1);
              continue;
            }
          }
        }
      }

      for (let j = 1; j < nw - 1; j++) {
        const s = winPile[j] * 0.92 + (winPile[j - 1] + winPile[j + 1]) * 0.04;
        winPile[j] = s > state.maxPile * 1.15 ? s * 0.985 : s;
      }
      if (dockActive) {
        for (let j = 1; j < dock.w - 1; j++) {
          const s = dockPile[j] * 0.92 + (dockPile[j - 1] + dockPile[j + 1]) * 0.04;
          dockPile[j] = s > state.maxPile * 1.15 ? s * 0.985 : s;
        }
      }
    }

    function roundRectPath(x, y, w, h, r) {
      ctx.beginPath();
      ctx.moveTo(x + r, y);
      ctx.lineTo(x + w - r, y);
      ctx.quadraticCurveTo(x + w, y, x + w, y + r);
      ctx.lineTo(x + w, y + h - r);
      ctx.quadraticCurveTo(x + w, y + h, x + w - r, y + h);
      ctx.lineTo(x + r, y + h);
      ctx.quadraticCurveTo(x, y + h, x, y + h - r);
      ctx.lineTo(x, y + r);
      ctx.quadraticCurveTo(x, y, x + r, y);
      ctx.closePath();
    }

    function drawDriftPolygon(x0, topY, widthN, pileArr, isDock) {
      const up = [];
      const dn = [];
      const step = isDock ? 2 : 3;
      for (let j = 0; j < widthN; j += step) {
        if (pileArr[j] > 0.15) {
          const sp = driftSpan(topY, j, widthN, pileArr[j], isDock);
          up.push({ x: x0 + j, y: sp.upperY });
          dn.push({ x: x0 + j, y: sp.lowerY });
        }
      }
      if (up.length < 3) return;
      ctx.save();
      ctx.shadowColor = 'rgba(0, 0, 0, 0.35)';
      ctx.shadowBlur = 4;
      ctx.shadowOffsetY = 1.5;
      ctx.fillStyle = 'rgba(248, 251, 255, 0.98)';
      ctx.beginPath();
      ctx.moveTo(up[0].x, up[0].y);
      for (let k = 1; k < up.length; k++) {
        const mx = (up[k - 1].x + up[k].x) / 2;
        const my = (up[k - 1].y + up[k].y) / 2;
        ctx.quadraticCurveTo(up[k - 1].x, up[k - 1].y, mx, my);
      }
      ctx.lineTo(up[up.length - 1].x, up[up.length - 1].y);
      for (let k = dn.length - 1; k >= 0; k--) {
        ctx.lineTo(dn[k].x, dn[k].y);
      }
      ctx.closePath();
      ctx.fill();
      ctx.restore();
    }

    function drawShovel(x, y, angle) {
      ctx.save();
      ctx.translate(x, y);
      ctx.rotate(-angle);
      ctx.scale(0.95, 0.95);

      ctx.strokeStyle = '#A66E3A';
      ctx.lineWidth = 3.4;
      ctx.lineCap = 'round';
      ctx.beginPath();
      ctx.moveTo(0, -6);
      ctx.lineTo(0, -29);
      ctx.stroke();

      ctx.strokeStyle = '#C9D6E8';
      ctx.lineWidth = 2.4;
      roundRectPath(-5, -35, 10, 7, 2.5);
      ctx.stroke();

      ctx.fillStyle = '#3B89E6';
      ctx.strokeStyle = '#184A8C';
      ctx.lineWidth = 1.3;
      ctx.beginPath();
      ctx.moveTo(-7, 2);
      ctx.lineTo(7, 2);
      ctx.lineTo(7, -6);
      ctx.quadraticCurveTo(7, -11, 2, -12);
      ctx.lineTo(-2, -12);
      ctx.quadraticCurveTo(-7, -11, -7, -6);
      ctx.closePath();
      ctx.fill();
      ctx.stroke();
      ctx.restore();
    }

    function drawSnowman(x, y) {
      ctx.save();
      ctx.translate(x, y);
      ctx.scale(0.95, 0.95);

      // Twig arms
      ctx.strokeStyle = '#734827';
      ctx.lineWidth = 1.8;
      ctx.lineCap = 'round';
      ctx.beginPath();
      ctx.moveTo(-5, -16); ctx.lineTo(-14, -22);
      ctx.moveTo(5, -16); ctx.lineTo(14, -21);
      ctx.stroke();

      // Three snowballs
      const balls = [
        [0, -6, 9, 7.8],
        [0, -17, 6.8, 6.2],
        [0, -26.5, 5.2, 4.9]
      ];
      ctx.fillStyle = '#FAFBFD';
      ctx.strokeStyle = '#B8CBE3';
      ctx.lineWidth = 1;
      for (const [bx, by, rx, ry] of balls) {
        ctx.beginPath();
        ctx.ellipse(bx, by, rx, ry, 0, 0, Math.PI * 2);
        ctx.fill();
        ctx.stroke();
      }

      // Red scarf
      ctx.fillStyle = '#D13B3D';
      roundRectPath(-5.8, -23.5, 11.6, 3.2, 1.5);
      ctx.fill();
      ctx.beginPath();
      ctx.moveTo(1.5, -21);
      ctx.lineTo(4.8, -14.8);
      ctx.lineTo(2.2, -14.4);
      ctx.lineTo(0.3, -20.8);
      ctx.closePath();
      ctx.fill();

      // Coal eyes & buttons
      ctx.fillStyle = '#1D222B';
      ctx.beginPath();
      ctx.arc(-2, -27.5, 1, 0, Math.PI * 2);
      ctx.arc(1.8, -27.5, 1, 0, Math.PI * 2);
      ctx.arc(0, -18, 1.1, 0, Math.PI * 2);
      ctx.arc(0, -14.5, 1.1, 0, Math.PI * 2);
      ctx.fill();

      // Carrot nose
      ctx.fillStyle = '#F58220';
      ctx.beginPath();
      ctx.moveTo(0.2, -26.8);
      ctx.lineTo(6.2, -25.8);
      ctx.lineTo(0.2, -25.0);
      ctx.closePath();
      ctx.fill();

      // Tiny top hat
      ctx.fillStyle = '#182438';
      roundRectPath(-6.2, -32.4, 12.4, 2.2, 1);
      ctx.fill();
      roundRectPath(-4.2, -38.2, 8.4, 6, 1.2);
      ctx.fill();
      ctx.fillStyle = '#4A96EB';
      ctx.fillRect(-4.2, -34, 8.4, 1.5);

      ctx.restore();
    }

    function renderSim() {
      // Desktop dark alpine wallpaper with subtle light cone
      const bg = ctx.createLinearGradient(0, 0, 0, H);
      bg.addColorStop(0, '#0E1522');
      bg.addColorStop(1, '#070A10');
      ctx.fillStyle = bg;
      ctx.fillRect(0, 0, W, H);

      const glow = ctx.createRadialGradient(W * 0.5, 40, 10, W * 0.5, 120, 520);
      glow.addColorStop(0, 'rgba(102, 194, 255, 0.12)');
      glow.addColorStop(1, 'rgba(102, 194, 255, 0)');
      ctx.fillStyle = glow;
      ctx.fillRect(0, 0, W, H);

      // macOS Dock capsule at bottom (hidden only when main window is fullscreen)
      if (mainWin.w < W * 0.96 || mainWin.alpha < 0.4) {
        ctx.save();
        ctx.shadowColor = 'rgba(0, 0, 0, 0.55)';
        ctx.shadowBlur = 20;
        ctx.shadowOffsetY = 6;
        ctx.fillStyle = 'rgba(24, 29, 39, 0.86)';
        ctx.strokeStyle = 'rgba(255, 255, 255, 0.16)';
        ctx.lineWidth = 1;
        roundRectPath(dock.x, dock.y, dock.w, dock.h, dock.r);
        ctx.fill();
        ctx.stroke();
        ctx.restore();

        const dockColors = ['#3B89E6', '#F4BF4F', '#29A9EA', '#1DB954', '#7C6CE0', '#E06C6C', '#62728A'];
        const startX = dock.x + 24;
        for (let i = 0; i < dockColors.length; i++) {
          const ix = startX + i * 60;
          const iy = dock.y + 10;
          ctx.fillStyle = dockColors[i];
          roundRectPath(ix, iy, 36, 36, 9);
          ctx.fill();
          ctx.fillStyle = 'rgba(255,255,255,0.22)';
          roundRectPath(ix + 6, iy + 6, 24, 10, 4);
          ctx.fill();
        }
      }

      // Main macOS Window
      if (mainWin.alpha > 0.03) {
        ctx.save();
        ctx.globalAlpha = Math.max(0, Math.min(1, mainWin.alpha));
        const rad = mainWin.y <= 2 ? 8 : 11;
        ctx.shadowColor = 'rgba(0, 0, 0, 0.58)';
        ctx.shadowBlur = 32;
        ctx.shadowOffsetY = 14;
        ctx.fillStyle = '#151820';
        ctx.strokeStyle = 'rgba(255, 255, 255, 0.14)';
        ctx.lineWidth = 1;
        roundRectPath(mainWin.x, mainWin.y, mainWin.w, mainWin.h, rad);
        ctx.fill();
        ctx.stroke();

        ctx.save();
        roundRectPath(mainWin.x, mainWin.y, mainWin.w, mainWin.h, rad);
        ctx.clip();
        ctx.fillStyle = '#1C202B';
        ctx.fillRect(mainWin.x, mainWin.y, mainWin.w, 38);
        ctx.fillStyle = 'rgba(255, 255, 255, 0.08)';
        ctx.fillRect(mainWin.x, mainWin.y + 38, mainWin.w, 1);

        const lights = [
          [mainWin.x + 20, '#ED6A5E'],
          [mainWin.x + 38, '#F4BF4F'],
          [mainWin.x + 56, '#61C554']
        ];
        for (const [lx, col] of lights) {
          ctx.fillStyle = col;
          ctx.beginPath();
          ctx.arc(lx, mainWin.y + 19, 5.5, 0, Math.PI * 2);
          ctx.fill();
        }

        ctx.fillStyle = '#E6ECF5';
        ctx.font = '600 13px -apple-system, BlinkMacSystemFont, sans-serif';
        const winTitle = mainWin.y <= 3
          ? 'Telegram: окно вплотную к строке меню (карниз 4 pt выше светофора, Dock очищен)'
          : 'Зимние заметки.md (потяните заголовок окна, лопатку или снеговичка)';
        ctx.fillText(winTitle, mainWin.x + 80, mainWin.y + 23);

        ctx.fillStyle = '#9BA5B5';
        ctx.font = '400 14px -apple-system, BlinkMacSystemFont, sans-serif';
        ctx.fillText('Снег копится на верхней грани и пропускает все клики сквозь себя.', mainWin.x + 26, mainWin.y + 76);
        ctx.fillStyle = 'rgba(255, 255, 255, 0.06)';
        roundRectPath(mainWin.x + 26, mainWin.y + 100, Math.min(420, mainWin.w - 60), 14, 7);
        ctx.fill();
        roundRectPath(mainWin.x + 26, mainWin.y + 126, Math.min(540, mainWin.w - 60), 14, 7);
        ctx.fill();
        roundRectPath(mainWin.x + 26, mainWin.y + 152, Math.min(340, mainWin.w - 60), 14, 7);
        ctx.fill();
        ctx.restore();
        ctx.restore();
      }

      if (state.snowEnabled) {
        // Figures & drifts behind excluded front window
        if (exclWin.alpha < 0.75) {
          if (state.showShovel && shovel.attached) drawShovel(shovel.x, shovel.y, shovel.angle);
          if (state.showSnowman) drawSnowman(snowman.x, snowman.y);

          if (mainWin.alpha > 0.35) {
            drawDriftPolygon(mainWin.x, mainWin.y, Math.round(mainWin.w), winPile, false);
          }
          if (dockPile.some((v) => v > 0.2)) {
            drawDriftPolygon(dock.x, dock.y, dock.w, dockPile, true);
          }

          if (state.showShovel && !shovel.attached) drawShovel(shovel.x, shovel.y, shovel.angle);
        }
      }

      // Excluded foreground window ("Dia Browser") masking everything behind it
      if (exclWin.alpha > 0.03) {
        ctx.save();
        ctx.globalAlpha = Math.max(0, Math.min(1, exclWin.alpha));
        ctx.shadowColor = 'rgba(0, 0, 0, 0.72)';
        ctx.shadowBlur = 40;
        ctx.shadowOffsetY = 16;
        ctx.fillStyle = '#10131A';
        ctx.strokeStyle = '#66C2FF';
        ctx.lineWidth = 1.4;
        roundRectPath(exclWin.x, exclWin.y, exclWin.w, exclWin.h, 12);
        ctx.fill();
        ctx.stroke();

        ctx.fillStyle = '#181D27';
        roundRectPath(exclWin.x + 1, exclWin.y + 1, exclWin.w - 2, 40, 11);
        ctx.fill();

        const lights = [
          [exclWin.x + 22, '#ED6A5E'],
          [exclWin.x + 40, '#F4BF4F'],
          [exclWin.x + 58, '#61C554']
        ];
        for (const [lx, col] of lights) {
          ctx.fillStyle = col;
          ctx.beginPath();
          ctx.arc(lx, exclWin.y + 20, 5.5, 0, Math.PI * 2);
          ctx.fill();
        }

        ctx.fillStyle = '#FFFFFF';
        ctx.font = '600 13.5px -apple-system, BlinkMacSystemFont, sans-serif';
        ctx.fillText('Dia Browser (добавлен в исключения Snowtop)', exclWin.x + 84, exclWin.y + 25);

        ctx.fillStyle = 'rgba(102, 194, 255, 0.14)';
        roundRectPath(exclWin.x + 34, exclWin.y + 72, 340, 32, 8);
        ctx.fill();
        ctx.fillStyle = '#BAE2FF';
        ctx.font = '600 12.5px -apple-system, BlinkMacSystemFont, sans-serif';
        ctx.fillText('Щит исключений активен: поверх окна 0 снежинок', exclWin.x + 48, exclWin.y + 92);

        ctx.fillStyle = '#A0A8B8';
        ctx.font = '400 14px -apple-system, BlinkMacSystemFont, sans-serif';
        ctx.fillText('Сугробы задних окон, снежинки и фигурки полностью скрыты поверх этого приложения.', exclWin.x + 34, exclWin.y + 134);
        ctx.restore();
      }

      // Falling snowflakes (masked over excluded window)
      if (state.snowEnabled) {
        ctx.fillStyle = 'rgba(255, 255, 255, 0.9)';
        for (const f of flakes) {
          if (exclWin.alpha > 0.5 && f.x >= exclWin.x - 2 && f.x <= exclWin.x + exclWin.w + 2 && f.y >= exclWin.y - 2 && f.y <= exclWin.y + exclWin.h + 2) {
            continue;
          }
          ctx.beginPath();
          ctx.arc(f.x, f.y, f.r, 0, Math.PI * 2);
          ctx.fill();
        }
      }
    }

    const fallbackImg = document.querySelector('.sim-lcp-fallback');
    if (fallbackImg) fallbackImg.style.opacity = '0';

    function simLoop() {
      stepSim();
      renderSim();
      requestAnimationFrame(simLoop);
    }
    renderSim();
    requestAnimationFrame(simLoop);
  }

  // Jump button from feature card to simulator scene
  document.querySelectorAll('[data-jump-scene]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const targetScene = btn.getAttribute('data-jump-scene');
      const simEl = document.getElementById('simulator');
      if (simEl) simEl.scrollIntoView({ behavior: reducedMotion ? 'auto' : 'smooth' });
      if (targetScene && typeof selectSimulatorScene === 'function') {
        selectSimulatorScene(targetScene);
      }
    });
  });

  // 6. Interactive 3D Keycap Onboarding (#setup)
  const stepData = [
    {
      tag: 'ШАГ 01 · УСТАНОВКА',
      title: 'Перенесите Snowtop.app в Программы или запустите одну команду',
      desc: 'Распакуйте скачанный архив и откройте Snowtop.app. В строке меню сразу появится снежинка, а поверх окон пойдёт мягкий снег. Если macOS при первом ручном запуске спросит подтверждение для инди-сборки, нажмите правым кликом по иконке и выберите «Открыть» (скрипт Терминала снимает карантин автоматически).',
      pills: ['macOS 13+', 'Universal (Apple Silicon и Intel)', '0 разрешений']
    },
    {
      tag: 'ШАГ 02 · ЛОПАТКА И СНЕГОВИК',
      title: 'Чистите сугробы мышью и убирайте фигурки в один клик',
      desc: 'Возьмите маленькую голубую лопатку мышью и проведите вдоль верхней кромки окна или панели Dock, чтобы счистить снег. Маленького снеговичка тоже можно переставить на любое место. Хотите чистый минимализм: нажмите правым кликом по снежинке в строке меню и снимите галочки «Показывать лопатку» или «Показывать снеговичка».',
      pills: ['Правый клик по снежинке', 'Точный захват по силуэту', 'Пропускает клики вокруг']
    },
    {
      tag: 'ШАГ 03 · СНЕГ НА ПАНЕЛИ DOCK',
      title: 'Обтекание закруглённых концов Dock и авто-очистка',
      desc: 'Когда вы скрываете открытые окна (Cmd+H или сворачивание), снег начинает укрывать стеклянную капсулу macOS Dock, плавно огибая её левый и правый торцы. Как только вы раскрываете любое приложение на весь рабочий экран, сугроб с Dock автоматически убирается.',
      pills: ['Скрытие окон: Cmd+H', 'Обтекание радиуса 20 pt', 'Чистится той же лопаткой']
    },
    {
      tag: 'ШАГ 04 · ИСКЛЮЧЕНИЯ И РЕПОРТ',
      title: 'Отключите снег для любого рабочего приложения за 2 секунды',
      desc: 'Откройте вкладку «Исключения» в меню снежинки и выберите любое запущенное приложение из списка Dock. Когда это приложение на переднем плане, поверх него скрываются и сугробы задних окон, и падающие снежинки, и фигурки. Во вкладке «Репорт» можно снять область экрана и отправить диагностику окна.',
      pills: ['Сохранение по Bundle ID', 'Строгий z-order щит', 'Скриншот в буфер (Cmd+V)']
    }
  ];

  const keycaps = Array.from(document.querySelectorAll('.mac-keycap[data-step]'));
  const visScenes = Array.from(document.querySelectorAll('#spc-visual-box .vis-scene'));
  const spcPanel = document.getElementById('step-stage-panel');
  const spcTag = document.getElementById('spc-step-tag');
  const spcTitle = document.getElementById('spc-title');
  const spcDesc = document.getElementById('spc-desc');
  const spcShortcuts = document.getElementById('spc-shortcuts');

  function activateStep(idx, focusKey) {
    const info = stepData[idx];
    if (!info) return;
    keycaps.forEach((k, i) => {
      const on = i === idx;
      k.classList.toggle('is-lit', on);
      k.setAttribute('aria-selected', String(on));
      k.tabIndex = on ? 0 : -1;
      if (on && spcPanel) spcPanel.setAttribute('aria-labelledby', k.id);
    });
    visScenes.forEach((sc, i) => {
      sc.hidden = i !== idx;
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
  }

  keycaps.forEach((btn, idx) => {
    btn.tabIndex = idx === 0 ? 0 : -1;
    btn.addEventListener('click', () => activateStep(idx, false));
    btn.addEventListener('keydown', (e) => {
      if (e.key === 'ArrowRight' || e.key === 'ArrowDown' || e.key === 'ArrowLeft' || e.key === 'ArrowUp') {
        e.preventDefault();
        const dir = (e.key === 'ArrowRight' || e.key === 'ArrowDown') ? 1 : -1;
        const next = (idx + dir + keycaps.length) % keycaps.length;
        activateStep(next, true);
      }
    });
  });

  // 7. Live Releases Feed with Filter, Loading, Empty, and Error states (R-27)
  const loadingBox = document.getElementById('releases-loading');
  const errorBox = document.getElementById('releases-error');
  const errorText = document.getElementById('releases-error-text');
  const emptyBox = document.getElementById('releases-empty');
  const emptyText = document.getElementById('releases-empty-text');
  const listEl = document.getElementById('release-list');
  const filterInput = document.getElementById('release-filter');
  const reloadBtn = document.getElementById('release-reload-btn');
  const retryBtn = document.getElementById('releases-retry-btn');
  const clearFilterBtn = document.getElementById('releases-clear-filter-btn');

  let allReleases = [];

  function formatDate(iso) {
    if (!iso) return '';
    const d = new Date(iso);
    if (Number.isNaN(d.getTime())) return '';
    return d.toLocaleDateString('ru-RU', { day: 'numeric', month: 'short', year: 'numeric' });
  }

  function renderReleases() {
    if (!listEl || !emptyBox) return;
    const q = (filterInput ? filterInput.value : '').trim().toLowerCase();
    const filtered = allReleases.filter((r) => {
      if (!q) return true;
      const hay = `${r.tag_name || ''} ${r.name || ''} ${r.body || ''}`.toLowerCase();
      return hay.includes(q);
    });

    listEl.innerHTML = '';
    if (filtered.length === 0) {
      listEl.hidden = true;
      emptyBox.hidden = false;
      if (emptyText) {
        emptyText.textContent = q
          ? `По запросу «${filterInput.value.trim()}» версии не найдены.`
          : 'Опубликованных релизов пока нет.';
      }
      return;
    }

    emptyBox.hidden = true;
    listEl.hidden = false;

    filtered.slice(0, 9).forEach((rel) => {
      const li = document.createElement('li');
      li.className = 'release-item';

      const top = document.createElement('div');
      top.className = 'release-top';

      const tag = document.createElement('span');
      tag.className = 'release-tag';
      tag.textContent = rel.tag_name || 'release';

      const date = document.createElement('span');
      date.className = 'release-date';
      date.textContent = formatDate(rel.published_at);

      top.append(tag, date);

      const notes = document.createElement('p');
      notes.className = 'release-notes';
      notes.textContent = (rel.body || 'Обновление Snowtop для macOS.').replace(/\u2014/g, ':').trim();

      const links = document.createElement('div');
      links.className = 'release-links';

      const assets = Array.isArray(rel.assets) ? rel.assets : [];
      const zipAsset = assets.find((a) => typeof a.browser_download_url === 'string' && a.browser_download_url.endsWith('.zip'));
      if (zipAsset) {
        const dl = document.createElement('a');
        dl.href = zipAsset.browser_download_url;
        dl.textContent = `Скачать ${zipAsset.name || '.zip'}`;
        links.appendChild(dl);
      }

      if (rel.html_url) {
        const gh = document.createElement('a');
        gh.href = rel.html_url;
        gh.target = '_blank';
        gh.rel = 'noopener noreferrer';
        gh.textContent = 'На странице GitHub';
        links.appendChild(gh);
      }

      li.append(top, notes, links);
      listEl.appendChild(li);
    });
  }

  async function loadReleases() {
    if (!loadingBox || !errorBox || !emptyBox || !listEl) return;
    loadingBox.hidden = false;
    errorBox.hidden = true;
    emptyBox.hidden = true;
    listEl.hidden = true;

    try {
      let localSnap = [];
      try {
        const snapRes = await fetch('/releases.json');
        if (snapRes.ok) {
          const parsed = await snapRes.json();
          if (Array.isArray(parsed)) localSnap = parsed;
        }
      } catch (_) {}

      let remote = null;
      try {
        const res = await fetch('https://api.github.com/repos/LookForExcuses/snowtop/releases?per_page=12', {
          headers: { Accept: 'application/vnd.github+json' }
        });
        if (res.ok) {
          const parsed = await res.json();
          if (Array.isArray(parsed)) remote = parsed;
        }
      } catch (_) {}

      if (remote && remote.length > 0) {
        const seen = new Set(remote.map((r) => r.tag_name));
        const merged = [...localSnap.filter((r) => !seen.has(r.tag_name)), ...remote];
        allReleases = merged;
      } else if (localSnap.length > 0) {
        allReleases = localSnap;
      } else {
        throw new Error('источник релизов недоступен');
      }

      loadingBox.hidden = true;
      renderReleases();
    } catch (err) {
      loadingBox.hidden = true;
      errorBox.hidden = false;
      if (errorText) {
        errorText.textContent = `Не удалось загрузить список версий (${err && err.message ? err.message : 'ошибка сети'}).`;
      }
    }
  }

  if (filterInput) {
    filterInput.addEventListener('input', () => {
      if (loadingBox && loadingBox.hidden && errorBox && errorBox.hidden) {
        renderReleases();
      }
    });
  }
  if (clearFilterBtn && filterInput) {
    clearFilterBtn.addEventListener('click', () => {
      filterInput.value = '';
      renderReleases();
      filterInput.focus();
    });
  }
  if (reloadBtn) reloadBtn.addEventListener('click', loadReleases);
  if (retryBtn) retryBtn.addEventListener('click', loadReleases);

  loadReleases();
})();
