(() => {
  'use strict';

  // 1. Theme switcher (Day / Night)
  const htmlEl = document.documentElement;
  const themeBtn = document.getElementById('theme-toggle');
  const themeLabel = document.getElementById('theme-label');

  function applyTheme(theme) {
    const next = theme === 'day' ? 'day' : 'night';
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

  let initialTheme = 'night';
  try {
    const saved = localStorage.getItem('snowtop-theme');
    if (saved === 'day' || saved === 'night') initialTheme = saved;
  } catch (_) {}
  applyTheme(initialTheme);

  if (themeBtn) {
    themeBtn.addEventListener('click', () => {
      const cur = htmlEl.getAttribute('data-theme');
      applyTheme(cur === 'day' ? 'night' : 'day');
    });
  }

  // 2. Mobile navigation drawer (Escape & click handling)
  const mobileBtn = document.getElementById('mobile-menu-btn');
  const mobileDrawer = document.getElementById('mobile-drawer');

  function setMobileMenu(open) {
    if (!mobileBtn || !mobileDrawer) return;
    mobileBtn.setAttribute('aria-expanded', String(open));
    mobileDrawer.hidden = !open;
  }

  if (mobileBtn && mobileDrawer) {
    mobileBtn.addEventListener('click', () => {
      const open = mobileBtn.getAttribute('aria-expanded') === 'true';
      setMobileMenu(!open);
    });
    mobileDrawer.querySelectorAll('a').forEach((link) => {
      link.addEventListener('click', () => setMobileMenu(false));
    });
    document.addEventListener('keydown', (e) => {
      if (e.key === 'Escape' && !mobileDrawer.hidden) {
        setMobileMenu(false);
        mobileBtn.focus();
      }
    });
  }

  // 3. Install command copy button (uses current Vercel domain when hosted over https)
  const cmdEl = document.getElementById('install-cmd-text');
  const copyBtn = document.getElementById('copy-cmd-btn');
  if (cmdEl && window.location.protocol.startsWith('http') && !window.location.hostname.includes('localhost') && !window.location.hostname.includes('127.0.0.1')) {
    cmdEl.textContent = `curl -fsSL ${window.location.origin}/install.sh | sh`;
  }

  if (copyBtn && cmdEl) {
    copyBtn.addEventListener('click', async () => {
      const text = cmdEl.textContent || '';
      try {
        await navigator.clipboard.writeText(text);
        copyBtn.textContent = 'Скопировано в буфер';
      } catch (_) {
        const area = document.createElement('textarea');
        area.value = text;
        document.body.appendChild(area);
        area.select();
        document.execCommand('copy');
        area.remove();
        copyBtn.textContent = 'Скопировано в буфер';
      }
      setTimeout(() => {
        copyBtn.textContent = 'Скопировать команду';
      }, 2200);
    });
  }

  // 4. Interactive macOS Snowtop Canvas Stage
  const canvas = document.getElementById('snow-stage');
  const hintEl = document.getElementById('stage-status-hint');
  const snapBtn = document.getElementById('btn-snap-toggle');
  const sweepBtn = document.getElementById('btn-shovel-sweep');
  const pauseBtn = document.getElementById('btn-pause-snow');
  const intensityInput = document.getElementById('demo-intensity');
  const intensityVal = document.getElementById('demo-intensity-val');
  const driftInput = document.getElementById('demo-drift');
  const driftVal = document.getElementById('demo-drift-val');
  const windInput = document.getElementById('demo-wind');
  const windVal = document.getElementById('demo-wind-val');

  if (canvas && canvas.getContext) {
    const ctx = canvas.getContext('2d');
    const W = 760;
    const H = 440;
    const menuBarH = 28;
    const cornerR = 11;

    const reducedMotion = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    let paused = reducedMotion;

    const win = { x: 106, y: 118, w: 548, h: 256 };
    let pile = new Float32Array(win.w);
    let maxPile = 11;
    let flakeLimit = 220;
    let wind = 0;

    const shovel = {
      x: win.x + Math.round(win.w * 0.68),
      y: win.y + 2,
      attached: true,
      attachDX: Math.round(win.w * 0.68),
      angle: -0.28,
      sweeping: false,
      sweepX: 0
    };

    function driftProfile(j) {
      const n = 0.54 + 0.24 * Math.sin(j / 41 + 1.7) + 0.14 * Math.sin(j / 16 + 3.4) + 0.08 * Math.sin(j / 83 + 5.1);
      return Math.max(0.28, Math.min(1, n * 1.1));
    }

    function seedInitialSnow(amountFactor) {
      const edge = 24;
      for (let j = 1; j < win.w - 1; j++) {
        const taper = Math.min(1, Math.min(j, win.w - j) / edge);
        pile[j] = maxPile * amountFactor * driftProfile(j) * taper;
      }
    }
    seedInitialSnow(0.65);

    const flakes = [];
    function spawnFlake(randomY) {
      const r = 1.2 + Math.random() * 2.3;
      const pad = Math.abs(wind) * 120;
      flakes.push({
        x: -pad + Math.random() * (W + pad * 2),
        y: randomY ? menuBarH + Math.random() * (H - menuBarH) : menuBarH - 4,
        r,
        vy: 0.55 + r * 0.34,
        ph: Math.random() * 6.28,
        sw: 0.18 + Math.random() * 0.45
      });
    }
    for (let i = 0; i < 110; i++) spawnFlake(true);

    function cornerInset(ix, n) {
      const d = Math.min(ix, n - ix);
      if (d >= cornerR) return 0;
      const t = cornerR - d;
      return cornerR - Math.sqrt(Math.max(0, cornerR * cornerR - t * t));
    }

    function driftSpan(windowTop, ix, n, h) {
      const c = cornerInset(ix, n);
      const edgeY = windowTop + c;
      const headroom = Math.max(0, edgeY - menuBarH);
      const upH = Math.min(h, headroom);
      const squeezed = Math.max(0, h - upH);
      const edgeFade = Math.min(1, Math.min(ix, n - ix) / 14);
      const downH = (1.8 + 0.26 * squeezed) * edgeFade;
      return { upperY: edgeY - upH, lowerY: edgeY + downH };
    }

    function updatePauseUI() {
      if (!pauseBtn) return;
      pauseBtn.setAttribute('aria-pressed', String(paused));
      pauseBtn.textContent = paused ? 'Пуск снега' : 'Пауза снега';
    }
    updatePauseUI();

    function updateSnapUI() {
      if (!snapBtn) return;
      const isDocked = win.y <= menuBarH + 2;
      snapBtn.textContent = isDocked ? 'Опустить окно' : 'Прижать к меню';
    }
    updateSnapUI();

    if (pauseBtn) {
      pauseBtn.addEventListener('click', () => {
        paused = !paused;
        updatePauseUI();
        drawStage();
      });
    }

    if (snapBtn) {
      snapBtn.addEventListener('click', () => {
        const isDocked = win.y <= menuBarH + 2;
        win.y = isDocked ? 118 : menuBarH;
        if (shovel.attached) {
          shovel.x = win.x + shovel.attachDX;
          shovel.y = win.y + 2.5;
        }
        if (hintEl) {
          hintEl.textContent = isDocked
            ? 'Окно опущено: сугроб снова растёт вверх над крышей окна'
            : 'Окно у строки меню: сугроб сжался в 4 pt карниз выше кнопок светофора';
        }
        updateSnapUI();
        drawStage();
      });
    }

    if (sweepBtn) {
      sweepBtn.addEventListener('click', () => {
        shovel.sweeping = true;
        shovel.attached = false;
        shovel.sweepX = 12;
        shovel.angle = 0.12;
        if (paused) {
          for (let j = 0; j < pile.length; j++) pile[j] = 0;
          shovel.sweeping = false;
          shovel.attached = true;
          shovel.angle = -0.28;
          drawStage();
        }
      });
    }

    if (intensityInput && intensityVal) {
      intensityInput.addEventListener('input', () => {
        flakeLimit = Number(intensityInput.value);
        intensityVal.textContent = flakeLimit < 140 ? 'Тихий' : flakeLimit < 300 ? 'Умеренный' : 'Метель';
      });
    }
    if (driftInput && driftVal) {
      driftInput.addEventListener('input', () => {
        maxPile = Number(driftInput.value);
        driftVal.textContent = `${maxPile} pt`;
        drawStage();
      });
    }
    if (windInput && windVal) {
      windInput.addEventListener('input', () => {
        wind = Number(windInput.value);
        windVal.textContent = Math.abs(wind) < 0.05 ? 'Штиль' : wind > 0 ? `Вправо (${wind.toFixed(1)})` : `Влево (${wind.toFixed(1)})`;
      });
    }

    // Pointer dragging for window & shovel
    let dragMode = null;
    let dragDX = 0;
    let dragDY = 0;

    function canvasPoint(evt) {
      const rect = canvas.getBoundingClientRect();
      return {
        x: ((evt.clientX - rect.left) / rect.width) * W,
        y: ((evt.clientY - rect.top) / rect.height) * H
      };
    }

    function hitShovel(pt) {
      const dx = pt.x - shovel.x;
      const dy = pt.y - (shovel.y - 12);
      return dx * dx + dy * dy <= 24 * 24;
    }

    function hitWindowHeader(pt) {
      return pt.x >= win.x && pt.x <= win.x + win.w && pt.y >= win.y - 8 && pt.y <= win.y + 42;
    }

    canvas.addEventListener('pointerdown', (evt) => {
      const pt = canvasPoint(evt);
      if (hitShovel(pt)) {
        dragMode = 'shovel';
        shovel.attached = false;
        shovel.sweeping = false;
        shovel.angle = 0;
        dragDX = pt.x - shovel.x;
        dragDY = pt.y - shovel.y;
        canvas.setPointerCapture(evt.pointerId);
        if (hintEl) hintEl.textContent = 'Проведите лопаткой вдоль крыши окна, чтобы счистить снег';
      } else if (hitWindowHeader(pt)) {
        dragMode = 'window';
        dragDX = pt.x - win.x;
        dragDY = pt.y - win.y;
        canvas.setPointerCapture(evt.pointerId);
      }
    });

    canvas.addEventListener('pointermove', (evt) => {
      const pt = canvasPoint(evt);
      if (!dragMode) {
        canvas.style.cursor = (hitShovel(pt) || hitWindowHeader(pt)) ? 'grab' : 'default';
        return;
      }
      canvas.style.cursor = 'grabbing';
      if (dragMode === 'window') {
        win.x = Math.max(20, Math.min(W - win.w - 20, Math.round(pt.x - dragDX)));
        win.y = Math.max(menuBarH, Math.min(H - 130, Math.round(pt.y - dragDY)));
        if (shovel.attached) {
          shovel.x = win.x + shovel.attachDX;
          shovel.y = win.y + 2.5;
        }
        updateSnapUI();
        drawStage();
      } else if (dragMode === 'shovel') {
        const prevX = shovel.x;
        shovel.x = Math.max(16, Math.min(W - 16, pt.x - dragDX));
        shovel.y = Math.max(menuBarH + 2, Math.min(H - 20, pt.y - dragDY));
        if (shovel.y >= win.y - maxPile - 22 && shovel.y <= win.y + 24) {
          const x0 = Math.min(prevX, shovel.x) - 10;
          const x1 = Math.max(prevX, shovel.x) + 10;
          const keep = Math.max(0, win.y - shovel.y);
          for (let j = 0; j < win.w; j++) {
            const gx = win.x + j;
            if (gx >= x0 && gx <= x1 && pile[j] > keep) {
              pile[j] = keep;
            }
          }
        }
        drawStage();
      }
    });

    function endDrag() {
      if (dragMode === 'shovel') {
        const ix = Math.round(shovel.x - win.x);
        if (ix >= 8 && ix <= win.w - 8 && shovel.y >= win.y - maxPile - 24 && shovel.y <= win.y + 24) {
          shovel.attached = true;
          shovel.attachDX = ix;
          shovel.x = win.x + ix;
          shovel.y = win.y + 2.5;
          shovel.angle = -0.28;
          if (hintEl) hintEl.textContent = 'Лопатка воткнута в сугроб и движется вместе с окном';
        }
        drawStage();
      }
      dragMode = null;
      canvas.style.cursor = 'default';
    }

    canvas.addEventListener('pointerup', endDrag);
    canvas.addEventListener('pointercancel', endDrag);

    function stepPhysics() {
      if (shovel.sweeping) {
        shovel.sweepX += 9;
        shovel.x = win.x + shovel.sweepX;
        shovel.y = win.y + 1;
        for (let d = -12; d <= 12; d++) {
          const idx = Math.round(shovel.sweepX + d);
          if (idx >= 0 && idx < win.w) pile[idx] = 0;
        }
        if (shovel.sweepX >= win.w - 24) {
          shovel.sweeping = false;
          shovel.attached = true;
          shovel.attachDX = Math.round(win.w * 0.68);
          shovel.x = win.x + shovel.attachDX;
          shovel.y = win.y + 2.5;
          shovel.angle = -0.28;
        }
      }

      if (paused) return;

      if (flakes.length < flakeLimit && Math.random() < 0.75) {
        spawnFlake(false);
      }

      const edge = 24;
      for (let i = flakes.length - 1; i >= 0; i--) {
        const f = flakes[i];
        const py = f.y;
        f.ph += 0.03;
        f.x += Math.sin(f.ph) * f.sw + wind;
        f.y += f.vy;

        if (f.y > H + 6) {
          flakes.splice(i, 1);
          continue;
        }

        const ix = Math.floor(f.x - win.x);
        if (ix > 2 && ix < win.w - 2) {
          const sp = driftSpan(win.y, ix, win.w, pile[ix]);
          const surf = Math.max(menuBarH, sp.upperY);
          if (py <= surf && f.y >= surf) {
            const inc = f.r * 0.22;
            for (let d = -14; d <= 14; d++) {
              const j = ix + d;
              if (j >= 1 && j < win.w - 1) {
                const cap = maxPile * driftProfile(j) * Math.min(1, Math.min(j, win.w - j) / edge);
                if (pile[j] < cap) {
                  pile[j] = Math.min(cap, pile[j] + inc * Math.exp(-(d * d) / 56));
                }
              }
            }
            flakes.splice(i, 1);
            continue;
          }
          if (f.y > win.y + 4 && f.y < win.y + win.h) {
            flakes.splice(i, 1);
            continue;
          }
        }
      }

      if (shovel.attached) {
        const c = shovel.attachDX;
        for (let j = Math.max(1, c - 12); j < Math.min(win.w - 1, c + 13); j++) {
          const mound = 3.2 * Math.exp(-((j - c) * (j - c)) / 28);
          if (pile[j] < mound) pile[j] = mound;
        }
      }

      for (let j = 1; j < win.w - 1; j++) {
        const s = pile[j] * 0.92 + (pile[j - 1] + pile[j + 1]) * 0.04;
        pile[j] = s > maxPile * 1.15 ? s * 0.985 : s;
      }
    }

    function drawRoundedRect(x, y, w, h, r) {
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

    function drawShovelSprite() {
      ctx.save();
      ctx.translate(shovel.x, shovel.y);
      ctx.rotate(-shovel.angle);
      ctx.scale(0.85, 0.85);

      ctx.strokeStyle = '#A36D3A';
      ctx.lineWidth = 3.4;
      ctx.lineCap = 'round';
      ctx.beginPath();
      ctx.moveTo(0, -6);
      ctx.lineTo(0, -29);
      ctx.stroke();

      ctx.strokeStyle = '#C9D6E8';
      ctx.lineWidth = 2.4;
      drawRoundedRect(-5, -35, 10, 7, 2.5);
      ctx.stroke();

      ctx.fillStyle = '#3B89E6';
      ctx.strokeStyle = '#194B8E';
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

    function drawStage() {
      const grad = ctx.createLinearGradient(0, 0, 0, H);
      grad.addColorStop(0, '#162942');
      grad.addColorStop(1, '#0A1320');
      ctx.fillStyle = grad;
      ctx.fillRect(0, 0, W, H);

      // macOS Menu Bar
      ctx.fillStyle = 'rgba(7, 13, 22, 0.86)';
      ctx.fillRect(0, 0, W, menuBarH);
      ctx.fillStyle = '#F4F7FB';
      ctx.font = '600 12px -apple-system, BlinkMacSystemFont, sans-serif';
      ctx.fillText('Notes', 18, 18);
      ctx.fillStyle = '#A8B9CE';
      ctx.font = '400 12px -apple-system, BlinkMacSystemFont, sans-serif';
      ctx.fillText('File    Edit    View    Window', 68, 18);
      ctx.fillStyle = '#F4F7FB';
      ctx.fillText('Snowtop  19:58', W - 108, 18);

      // Simulated App Window
      ctx.save();
      ctx.shadowColor = 'rgba(0, 0, 0, 0.42)';
      ctx.shadowBlur = 24;
      ctx.shadowOffsetY = 10;
      ctx.fillStyle = '#F5F3EE';
      drawRoundedRect(win.x, win.y, win.w, win.h, cornerR);
      ctx.fill();
      ctx.restore();

      ctx.save();
      drawRoundedRect(win.x, win.y, win.w, win.h, cornerR);
      ctx.clip();
      ctx.fillStyle = '#EAE7DF';
      ctx.fillRect(win.x, win.y, win.w, 36);
      ctx.fillStyle = '#D5D1C7';
      ctx.fillRect(win.x, win.y + 36, win.w, 1);

      const lights = [
        [win.x + 20, '#ED6A5E'],
        [win.x + 38, '#F4BF4F'],
        [win.x + 56, '#61C554']
      ];
      for (const [lx, col] of lights) {
        ctx.fillStyle = col;
        ctx.beginPath();
        ctx.arc(lx, win.y + 18, 5.5, 0, Math.PI * 2);
        ctx.fill();
      }

      ctx.fillStyle = '#2B3748';
      ctx.font = '600 12.5px -apple-system, BlinkMacSystemFont, sans-serif';
      ctx.fillText('Зимние заметки.md (перетащите заголовок)', win.x + 80, win.y + 22);

      ctx.fillStyle = '#3E5066';
      ctx.font = '400 13px -apple-system, BlinkMacSystemFont, sans-serif';
      ctx.fillText('Прижмите окно вверх к строке меню или опустите вниз:', win.x + 24, win.y + 70);
      ctx.fillText('снежная шапка меняет форму и не перекрывает кнопки управления.', win.x + 24, win.y + 92);
      ctx.fillStyle = '#DEDAD0';
      drawRoundedRect(win.x + 24, win.y + 114, 290, 12, 6);
      ctx.fill();
      drawRoundedRect(win.x + 24, win.y + 136, 380, 12, 6);
      ctx.fill();
      ctx.restore();

      // Clip snow & flakes strictly below menu bar (y >= menuBarH)
      ctx.save();
      ctx.beginPath();
      ctx.rect(0, menuBarH, W, H - menuBarH);
      ctx.clip();

      // Draw shovel behind snow lip when planted
      if (shovel.attached) drawShovelSprite();

      // Draw continuous snow drift along window roof
      const upPts = [];
      const dnPts = [];
      for (let j = 0; j < win.w; j += 3) {
        if (pile[j] > 0.12) {
          const sp = driftSpan(win.y, j, win.w, pile[j]);
          upPts.push({ x: win.x + j, y: sp.upperY });
          dnPts.push({ x: win.x + j, y: sp.lowerY });
        }
      }
      if (upPts.length > 2) {
        ctx.save();
        ctx.shadowColor = 'rgba(10, 20, 35, 0.25)';
        ctx.shadowBlur = 3;
        ctx.shadowOffsetY = 1;
        ctx.fillStyle = 'rgba(249, 251, 255, 0.98)';
        ctx.beginPath();
        ctx.moveTo(upPts[0].x, upPts[0].y);
        for (let k = 1; k < upPts.length; k++) {
          const mx = (upPts[k - 1].x + upPts[k].x) / 2;
          const my = (upPts[k - 1].y + upPts[k].y) / 2;
          ctx.quadraticCurveTo(upPts[k - 1].x, upPts[k - 1].y, mx, my);
        }
        const lastUp = upPts[upPts.length - 1];
        ctx.lineTo(lastUp.x, lastUp.y);
        for (let k = dnPts.length - 1; k >= 0; k--) {
          ctx.lineTo(dnPts[k].x, dnPts[k].y);
        }
        ctx.closePath();
        ctx.fill();
        ctx.restore();
      }

      if (!shovel.attached) drawShovelSprite();

      // Falling flakes
      ctx.fillStyle = 'rgba(255, 255, 255, 0.9)';
      for (const f of flakes) {
        ctx.beginPath();
        ctx.arc(f.x, f.y, f.r, 0, Math.PI * 2);
        ctx.fill();
      }
      ctx.restore();
    }

    const fallbackImg = document.querySelector('.stage-fallback');
    if (fallbackImg) fallbackImg.style.opacity = '0';

    function loop() {
      stepPhysics();
      drawStage();
      requestAnimationFrame(loop);
    }
    drawStage();
    requestAnimationFrame(loop);
  }

  // 5. Interactive Seam Geometry Inspector
  const btnFree = document.getElementById('seam-btn-free');
  const btnDocked = document.getElementById('seam-btn-docked');
  const winGroup = document.getElementById('seam-window-group');
  const snowPath = document.getElementById('seam-snow-path');
  const measureLine = document.getElementById('seam-Measure-line');
  const measureText = document.getElementById('seam-measure-text');
  const seamCaption = document.getElementById('seam-caption');

  function setSeamMode(docked) {
    if (!btnFree || !btnDocked || !winGroup || !snowPath || !seamCaption) return;
    btnFree.classList.toggle('is-active', !docked);
    btnFree.setAttribute('aria-pressed', String(!docked));
    btnDocked.classList.toggle('is-active', docked);
    btnDocked.setAttribute('aria-pressed', String(docked));

    if (docked) {
      winGroup.setAttribute('transform', 'translate(0, 0)');
      snowPath.setAttribute('d', 'M48 44 L512 44 L512 52 C425 56, 330 50, 240 55 C155 59, 86 52, 48 50 Z');
      if (measureLine) {
        measureLine.setAttribute('y1', '44');
        measureLine.setAttribute('y2', '56');
      }
      if (measureText) {
        measureText.setAttribute('y', '60');
        measureText.textContent = 'Тонкий карниз 2..4.4 pt (выше светофора на 38.5 pt)';
      }
      seamCaption.textContent = 'Когда окно упирается в строку меню (y = 33 pt), рост вверх останавливается на границе меню, а вдоль стыка появляется волнистый карниз до 4.4 pt, не задевая кнопки управления.';
    } else {
      winGroup.setAttribute('transform', 'translate(0, 52)');
      snowPath.setAttribute('d', 'M48 48 C72 22, 145 18, 235 24 C325 30, 415 16, 512 46 L512 49 C395 48, 165 48, 48 49 Z');
      if (measureLine) {
        measureLine.setAttribute('y1', '74');
        measureLine.setAttribute('y2', '96');
      }
      if (measureText) {
        measureText.setAttribute('y', '88');
        measureText.textContent = 'Сугроб растёт вверх до 10-18 pt над окном';
      }
      seamCaption.textContent = 'Над свободным окном снег копится вверх над крышей и повторяет радиус скругления углов (10 pt), заходя на кромку лишь на 1.8 pt для плотного контакта.';
    }
  }

  if (btnFree && btnDocked) {
    btnFree.addEventListener('click', () => setSeamMode(false));
    btnDocked.addEventListener('click', () => setSeamMode(true));
  }

  // 6. Interactive Popover Mock (Tabs + Keyboard Arrow navigation + Power switch)
  const powerSwitch = document.getElementById('mock-power-switch');
  const mockStatus = document.getElementById('mock-sub-status');
  if (powerSwitch && mockStatus) {
    powerSwitch.addEventListener('click', () => {
      const on = powerSwitch.getAttribute('aria-checked') !== 'true';
      powerSwitch.setAttribute('aria-checked', String(on));
      powerSwitch.classList.toggle('is-on', on);
      mockStatus.textContent = on ? 'Снег идёт поверх окон' : 'Снегопад на паузе';
    });
  }

  const tabs = Array.from(document.querySelectorAll('.mock-seg-btn[role="tab"]'));
  function activateTab(nextTab, moveFocus) {
    tabs.forEach((btn) => {
      const active = btn === nextTab;
      btn.classList.toggle('is-selected', active);
      btn.setAttribute('aria-selected', String(active));
      btn.tabIndex = active ? 0 : -1;
      const panelId = btn.getAttribute('aria-controls');
      const panel = panelId ? document.getElementById(panelId) : null;
      if (panel) panel.hidden = !active;
    });
    if (moveFocus) nextTab.focus();
  }

  tabs.forEach((btn, idx) => {
    btn.tabIndex = idx === 0 ? 0 : -1;
    btn.addEventListener('click', () => activateTab(btn, false));
    btn.addEventListener('keydown', (e) => {
      if (e.key === 'ArrowRight' || e.key === 'ArrowLeft') {
        e.preventDefault();
        const dir = e.key === 'ArrowRight' ? 1 : -1;
        const nextIdx = (idx + dir + tabs.length) % tabs.length;
        activateTab(tabs[nextIdx], true);
      }
    });
  });

  // 7. Live GitHub Releases Changelog with Loading, Empty, and Error states (R-27)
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
          ? `По запросу «${filterInput.value.trim()}» подходящих релизов не найдено.`
          : 'В репозитории пока нет опубликованных релизов.';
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
      const cleanBody = (rel.body || 'Релиз Snowtop для macOS.').replace(/\u2014/g, ':').trim();
      notes.textContent = cleanBody;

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
        gh.textContent = 'Описание на GitHub';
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
      let data = null;
      try {
        const res = await fetch('https://api.github.com/repos/LookForExcuses/snowtop/releases?per_page=12', {
          headers: { Accept: 'application/vnd.github+json' }
        });
        if (res.ok) {
          data = await res.json();
        }
      } catch (_) {}

      if (!Array.isArray(data)) {
        const fallbackRes = await fetch('/releases.json');
        if (!fallbackRes.ok) {
          throw new Error(`HTTP ${fallbackRes.status}`);
        }
        data = await fallbackRes.json();
      }

      allReleases = Array.isArray(data) ? data : [];
      loadingBox.hidden = true;
      renderReleases();
    } catch (err) {
      loadingBox.hidden = true;
      errorBox.hidden = false;
      if (errorText) {
        errorText.textContent = `Не удалось загрузить релизы из GitHub API (${err && err.message ? err.message : 'ошибка сети'}). Проверьте соединение или откройте страницу релизов напрямую.`;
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
