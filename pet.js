// A random animal instead of the mouse pointer. The pictures come from the Cat Cursor app; the behaviour follows its Mind.swift.
(() => {
  const $ = id => document.getElementById(id), root = document.documentElement, pet = $('pet'), dot = $('dot'), pen = pet.getContext('2d');
  const called = { black: 'a black cat', orange: 'an orange cat', tabby: 'a grey tabby', blue: 'a Russian blue', white: 'a white cat', siamese: 'a Siamese cat', tuxedo: 'a tuxedo cat', calico: 'a calico cat', leopard: 'a leopard', tiger: 'a tiger', ginger: 'a ginger tabby', ragdoll: 'a ragdoll', brown: 'a brown tabby', golden: 'a golden cat', cocoa: 'a cocoa tuxedo', masked: 'a masked calico', fox: 'a fox', shiba: 'a shiba', bunny: 'a bunny', panda: 'a panda', bear: 'a honey bear', redpanda: 'a red panda', raccoon: 'a raccoon', mouse: 'a mouse', pig: 'a pig', koala: 'a koala', dragon: 'a little dragon', reindeer: 'a reindeer', cheshire: 'the Cheshire Cat', whiterabbit: 'the White Rabbit', monkeyking: 'the Monkey King', ninetails: 'a nine-tailed fox', puss: 'Puss in Boots' };
  const touch = !matchMedia('(any-hover: hover) and (any-pointer: fine)').matches, calm = matchMedia('(prefers-reduced-motion: reduce)').matches;
  const drawn = 1.5, size = 1.15, reach = 26, flat = 0.55, W = 340, H = 300, X = 170, Y = 200, PI = Math.PI, side = [-PI / 4, PI / 4];
  let clips = {}, who = [], key = '', sheet = null, table = null, on = !calm, wanted = 0, shown = '';

  // ---- behaviour
  let x = 0, y = 0, dx = 0, dy = 0, dotAt = -9, heading = PI / 4, name = 'sit', clip, phase = 0, laps = 0, speed = 0, still = [0, 0], was = 0, idle = 0, next = 7, drowsy = false, running = false, up = false, kneadUntil = 0, queue = [], turnX = 0, going = 0, turns = [], met = false;
  const ahead = h => [Math.sin(h) * reach * size, Math.cos(h) * reach * size * 0.407], bend = d => Math.atan2(Math.sin(d), Math.cos(d)), near = h => Math.abs(Math.sin(h)) < 0.12 ? (heading < 0 ? side[0] : side[1]) : Math.sin(h) < 0 ? side[0] : side[1];
  const begin = (n, l = 0) => { clip = clips[n]; name = n; phase = 0; laps = l; };
  const goal = () => { const a = ahead(heading); return [Math.min(innerWidth, Math.max(0, dx - a[0])), Math.min(innerHeight + 30, Math.max(0, dy - a[1]))]; };
  const stuck = () => name === 'dizzy' || name === 'batR' || name === 'knead';
  function point(px, py, now) {
    dx = px; dy = py; dotAt = now; const d = px - turnX;                          // a hard shake: five turns within a second
    if (going === 0 || d * going > 0) { if (Math.abs(d) > 60 || going) { going = d === 0 ? going : Math.sign(d); turnX = px; } }
    else if (Math.abs(d) > 60) { going = -going; turnX = px; turns = turns.filter(t => now - t <= 1).concat(now); if (turns.length >= 5 && name !== 'dizzy') { turns = []; queue = []; up = false; begin('dizzy'); } }
  }
  function press() { idle = 0; next = 7; queue = []; if (name === 'dizzy') return; up = false; begin('batR'); }
  function knead(now) { if (name === 'dizzy') return; kneadUntil = now + 0.55; idle = 0; if (name !== 'knead' && !up) { queue = []; begin('knead'); } }
  function after() {
    if (queue.length) { const q = queue.shift(); begin(q[0], q[1]); return; }
    if (name === 'lie') begin('curl'); else if (name === 'curl') begin('sleep', 1e9); else if (name === 'down' && drowsy) { drowsy = false; begin('wake'); } else begin('sit', 1e9);
  }
  function step(now) {
    const dt = Math.min(0.1, Math.max(0.001, now - was)); was = now; idle += dt;
    if (Math.hypot(dx - still[0], dy - still[1]) > 9 + 6 * size) { idle = 0; next = 7; if (!up && !stuck()) { if (name === 'sleep' || name === 'curl') drowsy = true; queue = []; up = true; } }
    if (up) { // look where it runs
      const vx = dx - x, vy = (dy - y) / flat, d = Math.hypot(vx, vy); let h = d > reach * size * 1.15 ? Math.atan2(vx, vy) : near(heading); const g = goal(); if (now - dotAt > 0.1 && Math.hypot(g[0] - x, g[1] - y) < 3 * size) h = near(heading);
      const most = 16 * dt; heading = bend(heading + Math.max(-most, Math.min(most, bend(h - heading) * (1 - Math.exp(-dt / 0.055)))));
    }
    const ox = x, oy = y; let g = goal();
    if ((up || stuck()) && Math.hypot(g[0] - x, g[1] - y) > 0.3) {
      const e = Math.exp(-dt / (stuck() ? 0.05 : 0.115)); x = g[0] + (x - g[0]) * e; y = g[1] + (y - g[1]) * e; const d = Math.hypot(x - g[0], y - g[1]), most = (met ? 55 : 1e4) + 25 * size, last = 34 * size * dt;
      if (d <= last) { x = g[0]; y = g[1]; } else { const to = Math.min(most, d - last) / d; x = g[0] + (x - g[0]) * to; y = g[1] + (y - g[1]) * to; }
    }
    const went = Math.hypot(x - ox, (y - oy) / flat); speed += (went / dt - speed) * (1 - Math.exp(-dt / 0.07)); g = goal(); const off = Math.hypot(g[0] - x, g[1] - y), moving = went > 0.05 || off > 0.6; if (off < 40) met = true;
    if (stuck()) still = [dx, dy];
    if (up) {
      const v = speed / size, turn = Math.abs(bend(near(heading) - heading)); running = running ? v > 95 : v > 130; const n = running ? 'run' : 'walk'; if (n !== name) { const p = phase; begin(n); phase = p; }
      phase += dt * (running ? Math.min(4.6, Math.max(2.1, v / 100)) : Math.min(3.4, Math.max(v / 34, turn > 0.03 ? 1.3 : 0.5))); phase %= 1;
      if (!moving && now - dotAt > 0.12 && turn < 0.09) { heading = near(heading); up = false; still = [dx, dy]; idle = 0; speed = 0; begin('down'); }
    } else {
      phase += dt / clip.seconds; if (name === 'knead' && now > kneadUntil) begin('sit', 1e9);
      if (clip.loops) { if (phase >= 1) { laps--; phase %= 1; if (laps <= 0 && name !== 'knead' && name !== 'sit') after(); } } else if (phase >= 1) { after(); phase = 0; }
      if (idle > next && !queue.length && name === 'sit') { if (idle > 24) { begin('lie'); next = 1e9; } else { begin('wash'); next = Math.min(24.5, idle + 6 + Math.random() * 4); } }
    }
  }
  function draw() {
    const k = clip.headings, turn = Math.abs(bend(heading)), i = k > 1 ? Math.min(k - 1, Math.round(turn / (PI / (k - 1)))) : 0, f = Math.min(clip.frames - 1, clip.loops ? Math.floor(phase * clip.frames) : Math.round(phase * (clip.frames - 1)));
    const left = heading < 0, n = (clip.start + i * clip.frames + f) * 6, now = n + (left ? 'l' : 'r') + key;
    pet.style.transform = `translate3d(${(x - X).toFixed(1)}px,${(y - Y).toFixed(1)}px,0)`; if (now === shown) return; shown = now;
    const [sx, sy, w, h, ox, oy] = table.slice(n, n + 6), s = size / drawn, r = Math.min(3, devicePixelRatio || 1); if (pet.width !== Math.round(W * r)) { pet.width = Math.round(W * r); pet.height = Math.round(H * r); }
    pen.setTransform(1, 0, 0, 1, 0, 0); pen.clearRect(0, 0, pet.width, pet.height); pen.imageSmoothingQuality = 'high'; pen.setTransform(left ? -r : r, 0, 0, r, X * r, Y * r); pen.drawImage(sheet, sx, sy, w, h, ox * s, oy * s, w * s, h * s);
  }
  function frame(t) { requestAnimationFrame(frame); if (!sheet || !on) return; step(t / 1000); draw(); }

  // ---- the page
  const seconds = () => performance.now() / 1000, saved = v => { try { return v === undefined ? localStorage.getItem('animal') : localStorage.setItem('animal', v); } catch { return null; } };
  function say() {
    $('lead').textContent = !on ? 'Your pointer could be' : touch ? 'Tap anywhere for' : 'Your pointer is'; $('name').textContent = called[key] + '.'; $('toggle').textContent = on ? (touch ? 'Hide the animal' : 'Normal pointer') : 'Show the animal';
    if (touch) $('how').textContent = 'It runs to where you tap. Scroll and it kneads. Leave it alone and it washes, then falls asleep. On a computer, it takes the place of your mouse pointer.';
    for (const b of $('faces').children) b.setAttribute('aria-pressed', b.dataset.key === key);
    pet.hidden = !on || !sheet; dot.hidden = !on || !sheet || dotAt < 0; root.classList.toggle('swapped', on && !!sheet && !touch && dotAt >= 0);
  }
  async function choose(k) {
    const mine = ++wanted; key = k; saved(k); say();
    try {
      const img = new Image(); img.src = `animals/${k}.webp`; const [places] = await Promise.all([fetch(`animals/${k}.json`).then(r => r.json()), img.decode()]); if (mine !== wanted) return;
      const first = !sheet; sheet = img; table = places; shown = ''; if (first) { was = seconds(); begin('sit', 1e9); if (dotAt < 0) home(); }
    } catch { if (mine === wanted) $('how').textContent = 'The pictures did not load. Reload the page to try again.'; }
    say();
  }
  function home() { x = innerWidth * (innerWidth < 700 ? 0.78 : 0.84); y = Math.min(innerHeight - 40, innerWidth < 700 ? innerHeight * 0.62 : innerHeight * 0.42); heading = side[0]; const a = ahead(heading); dx = x + a[0]; dy = y + a[1]; still = [dx, dy]; }
  const random = () => { const last = key || saved(), others = who.filter(w => w.key !== last); choose(others[Math.floor(Math.random() * others.length)].key); };

  function moved(e) {
    if (!sheet || !on) return; const now = seconds(), first = dotAt < 0; if (first) turnX = e.clientX; point(e.clientX, e.clientY, now); dot.style.transform = `translate3d(${e.clientX}px,${e.clientY}px,0)`;
    dot.classList.toggle('over', !touch && !!(e.target.closest && e.target.closest('a,button'))); if (first) say(); else dot.hidden = false;
  }
  addEventListener('pointermove', e => { if (e.pointerType !== 'touch') moved(e); }, { passive: true });
  addEventListener('pointerdown', e => { if (!sheet || !on) return; moved(e); if (e.pointerType !== 'touch') press(); }, { passive: true });
  addEventListener('scroll', () => { if (sheet && on) knead(seconds()); }, { passive: true });
  root.addEventListener('pointerleave', e => { if (e.pointerType !== 'touch') dot.hidden = true; });
  document.addEventListener('visibilitychange', () => { was = seconds(); });
  addEventListener('resize', () => { if (sheet && dotAt < 0) home(); });
  addEventListener('hashchange', () => { const k = location.hash.slice(1); if (called[k]) { on = true; choose(k); } });
  $('another').onclick = () => { on = true; random(); };
  $('toggle').onclick = () => { on = !on; was = seconds(); say(); };

  fetch('animals/who.json').then(r => r.json()).then(d => {
    let at = 0; for (const c of d.clips) { clips[c.name] = { ...c, start: at }; at += c.headings * c.frames; } who = d.who; clip = clips.sit;
    who.forEach((w, i) => { const b = document.createElement('button'), pic = document.createElement('i'); b.type = 'button'; b.dataset.key = w.key; pic.style.backgroundPositionX = `${-72 * i}px`; b.append(pic, w.name); b.onclick = () => { on = true; choose(w.key); }; $('faces').append(b); });
    const asked = location.hash.slice(1); called[asked] ? choose(asked) : random(); requestAnimationFrame(frame);
  });
})();
