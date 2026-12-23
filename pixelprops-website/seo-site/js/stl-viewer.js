// Pixel Props 3D viewer: turns every <div class="viewer" data-model="models/....stl"> into a 3D view you can turn and zoom.
// three.js is only loaded when a viewer scrolls into view, and only if its STL file is really there.
// If the file is missing, or the browser can't do WebGL, the box keeps its photo and "3D model coming soon".
// Anything with data-dl-for="<same model path>" (the Download button) is shown once the file is found,
// and anything with data-dl-wait="<same model path>" ("file coming soon") is hidden.

const BG = 0x0B0D10;          // site background
const COLOUR = 0x40E0FF;      // site blue for the printed part
let three = null;

// The full prop view: <div class="viewer" data-pieces="dragon-3-spoke"> shows each piece of that model in its own colour.
// The pieces are split out of the one complete STL, where everything is already in its real place. Nothing is moved or added.
// The colour key is <ul data-pieces-key="dragon-3-spoke" hidden><li data-piece="hub">name</li>...</ul>: shown once the 3D has loaded.
// If the STL is ever replaced by one that doesn't split the same way, the viewer goes back to one colour.
const PIECES = {
  'dragon-3-spoke': {
    look: {
      hub: { color: 0xFF8A3D },
      lid: { color: 0x40E0FF },
      tubes: { color: 0xC9D6E6, clear: true },
      inside: { color: 0x3DDC84 },
    },
    // Fusion marks the spoke tubes with their own colour in the STL; the hub and lid meet at z = -17.5 mm.
    split: (tri) => (tri.colour === 0x77BD ? 'tubes' : !tri.main ? 'inside' : tri.z < -17.5 - 1e-3 || (tri.z < -17.5 + 1e-3 && tri.nz > 0) ? 'lid' : 'hub'),
  },
};

async function loadThree() {
  if (!three) {
    three = Promise.all([
      import('./three/three.module.js'),
      import('./three/STLLoader.js'),
      import('./three/OrbitControls.js'),
    ]).then(([T, S, O]) => ({ T, STLLoader: S.STLLoader, OrbitControls: O.OrbitControls }))
      .catch((e) => { three = null; throw e; });   // a failed download can be tried again later
  }
  return three;
}

function webglOK() {
  try {
    const c = document.createElement('canvas');
    return !!(window.WebGLRenderingContext && (c.getContext('webgl2') || c.getContext('webgl')));
  } catch (e) { return false; }
}

function fileFound(src) {
  document.querySelectorAll('[data-dl-for]').forEach((a) => { if (a.getAttribute('data-dl-for') === src) a.hidden = false; });
  document.querySelectorAll('[data-dl-wait]').forEach((s) => { if (s.getAttribute('data-dl-wait') === src) s.hidden = true; });
}

// Sort the triangles of a binary STL into the pieces of a prop. Returns { name: positions } or null if a piece is missing.
function splitPieces(buf, spec) {
  const d = new DataView(buf), n = d.getUint32(80, true);
  if (buf.byteLength !== 84 + 50 * n) return null;
  const tris = [], ids = new Map(), parent = [], count = new Map();
  const find = (a) => { while (parent[a] !== a) { parent[a] = parent[parent[a]]; a = parent[a]; } return a; };
  for (let i = 0; i < n; i++) {
    const o = 84 + 50 * i, v = [];
    for (let k = 0; k < 9; k++) v.push(d.getFloat32(o + 12 + 4 * k, true));
    const c = [0, 3, 6].map((k) => {
      const key = v[k].toFixed(4) + ',' + v[k + 1].toFixed(4) + ',' + v[k + 2].toFixed(4);
      if (!ids.has(key)) { ids.set(key, parent.length); parent.push(parent.length); }
      return ids.get(key);
    });
    parent[find(c[1])] = find(c[0]); parent[find(c[2])] = find(c[0]);
    tris.push({ v, id: c[0], z: (v[2] + v[5] + v[8]) / 3, colour: d.getUint16(o + 48, true),
      nz: (v[3] - v[0]) * (v[7] - v[1]) - (v[4] - v[1]) * (v[6] - v[0]) });
  }
  tris.forEach((t) => { t.id = find(t.id); count.set(t.id, (count.get(t.id) || 0) + 1); });
  const main = [...count].sort((a, b) => b[1] - a[1])[0][0];   // the biggest joined-up body: hub, lid and two of the tubes
  const out = {};
  Object.keys(spec.look).forEach((k) => { out[k] = []; });
  tris.forEach((t) => { t.main = t.id === main; out[spec.split(t)].push(...t.v); });
  return Object.values(out).every((a) => a.length) ? out : null;
}

// Smooth the curves but keep the real edges sharp: share a normal only between faces that meet at less than about 35 degrees.
function smoothNormals(T, geo) {
  const p = geo.attributes.position.array, face = [], at = new Map(), out = new Float32Array(p.length);
  for (let i = 0; i < p.length; i += 9) {
    const ax = p[i + 3] - p[i], ay = p[i + 4] - p[i + 1], az = p[i + 5] - p[i + 2];
    const bx = p[i + 6] - p[i], by = p[i + 7] - p[i + 1], bz = p[i + 8] - p[i + 2];
    const x = ay * bz - az * by, y = az * bx - ax * bz, z = ax * by - ay * bx, l = Math.hypot(x, y, z) || 1;
    face.push([x / l, y / l, z / l, l]);
    for (let k = 0; k < 9; k += 3) {
      const key = p[i + k].toFixed(3) + ',' + p[i + k + 1].toFixed(3) + ',' + p[i + k + 2].toFixed(3);
      if (!at.has(key)) at.set(key, []);
      at.get(key).push([i / 9, i + k]);
    }
  }
  at.forEach((list) => list.forEach(([f, o]) => {
    const a = face[f];
    let x = 0, y = 0, z = 0;
    list.forEach(([g]) => { const b = face[g]; if (a[0] * b[0] + a[1] * b[1] + a[2] * b[2] > 0.82) { x += b[0] * b[3]; y += b[1] * b[3]; z += b[2] * b[3]; } });
    const l = Math.hypot(x, y, z);
    out.set(l ? [x / l, y / l, z / l] : a.slice(0, 3), o);
  }));
  geo.setAttribute('normal', new T.BufferAttribute(out, 3));
}

// A small photo studio: soft light panels to reflect, one lamp that casts a shadow, and a floor that fades out.
function studio(T, ren, scene, r, floorY) {
  const room = new T.Scene();
  room.background = new T.Color(0x1b2430);
  [[0, 6, 0, 7, 7, 5], [-6, 2, 3, 4, 6, 2.5], [6, 1, 4, 2, 7, 3.5], [0, 1, -7, 9, 2, 2], [0, -6, 0, 8, 8, 1.6]].forEach(([x, y, z, w, h, s]) => {
    const m = new T.Mesh(new T.PlaneGeometry(w, h), new T.MeshBasicMaterial({ color: new T.Color(s, s, s), side: T.DoubleSide }));
    m.position.set(x, y, z); m.lookAt(0, 0, 0); room.add(m);
  });
  const pm = new T.PMREMGenerator(ren);
  scene.environment = pm.fromScene(room, 0.03).texture;
  scene.environmentIntensity = 0.55;
  pm.dispose();
  ren.toneMapping = T.NeutralToneMapping;
  ren.shadowMap.enabled = true;

  scene.add(new T.HemisphereLight(0xffffff, 0xb8c8dc, 0.7));   // some light from below, so the underside isn't black
  const lamp = new T.DirectionalLight(0xffffff, 2);
  lamp.position.set(r * 0.9, r * 2.2, r * 0.8);
  lamp.castShadow = true;
  lamp.shadow.mapSize.set(1024, 1024);
  lamp.shadow.radius = 5;
  lamp.shadow.bias = -0.0005;
  lamp.shadow.normalBias = r * 0.003;
  Object.assign(lamp.shadow.camera, { left: -r * 1.2, right: r * 1.2, top: r * 1.2, bottom: -r * 1.2, near: r * 0.5, far: r * 5 });
  scene.add(lamp);

  const c = document.createElement('canvas'); c.width = c.height = 256;
  const g = c.getContext('2d'), fade = g.createRadialGradient(128, 128, 0, 128, 128, 128);
  fade.addColorStop(0, '#fff'); fade.addColorStop(0.45, '#999'); fade.addColorStop(1, '#000');
  g.fillStyle = fade; g.fillRect(0, 0, 256, 256);
  const floor = new T.Mesh(new T.CircleGeometry(r * 2.2, 64),
    new T.MeshStandardMaterial({ color: 0x2A3442, roughness: 0.95, envMapIntensity: 0.4, alphaMap: new T.CanvasTexture(c), transparent: true, depthWrite: false }));
  floor.rotation.x = -Math.PI / 2; floor.position.y = floorY; floor.receiveShadow = true; floor.renderOrder = -1;
  scene.add(floor);
}

async function start(box) {
  const src = box.getAttribute('data-model');
  if (!src || box.dataset.started) return;
  box.dataset.started = '1';
  let buf;
  try {
    const r = await fetch(src);
    if (!r.ok) return;                       // no file yet: keep the photo
    buf = await r.arrayBuffer();
  } catch (e) { return; }
  fileFound(src);
  if (!webglOK()) return;
  let lib;
  try { lib = await loadThree(); } catch (e) {
    try { lib = await loadThree(); } catch (e2) { return; }   // one retry, then keep the photo
  }
  const { T, STLLoader, OrbitControls } = lib;

  let geo;
  try { geo = new STLLoader().parse(buf); } catch (e) { return; }
  geo.computeVertexNormals();
  geo.computeBoundingBox();
  const mid = geo.boundingBox.getCenter(new T.Vector3());   // before centring: the pieces need the same move
  geo.center();
  geo.computeBoundingBox();
  geo.computeBoundingSphere();
  const r = geo.boundingSphere.radius || 1;

  const scene = new T.Scene();
  scene.background = new T.Color(BG);
  const spec = PIECES[box.dataset.pieces];
  const pieces = spec ? splitPieces(buf, spec) : null;   // null: one colour, as for a single part
  if (pieces) {
    const prop = new T.Group();
    Object.keys(pieces).forEach((name) => {
      const look = spec.look[name], g = new T.BufferGeometry();
      g.setAttribute('position', new T.BufferAttribute(new Float32Array(pieces[name]), 3));
      g.translate(-mid.x, -mid.y, -mid.z);
      smoothNormals(T, g);
      const m = new T.Mesh(g, look.clear
        ? new T.MeshPhysicalMaterial({ color: look.color, roughness: 0.12, transparent: true, opacity: 0.38, depthWrite: false })
        : new T.MeshPhysicalMaterial({ color: look.color, roughness: 0.42, clearcoat: 0.35, clearcoatRoughness: 0.35 }));
      m.castShadow = true;
      m.receiveShadow = !look.clear;
      prop.add(m);
    });
    prop.rotation.x = -Math.PI / 2;
    scene.add(prop);
    const key = document.querySelector(`[data-pieces-key="${box.dataset.pieces}"]`);
    if (key) {
      key.querySelectorAll('[data-piece]').forEach((li) => {
        const look = spec.look[li.dataset.piece], dot = document.createElement('span');
        if (!look) return;
        dot.setAttribute('aria-hidden', 'true');
        dot.style.cssText = `flex:none;width:14px;height:14px;border-radius:50%;background:#${look.color.toString(16).padStart(6, '0')}`;
        li.prepend(dot);
      });
      key.style.display = 'flex';
      key.hidden = false;
    }
  } else {
    scene.add(new T.HemisphereLight(0xffffff, 0x223344, 1.6));
    const key = new T.DirectionalLight(0xffffff, 1.8); key.position.set(1, 1.4, 1.2); scene.add(key);
    const rim = new T.DirectionalLight(0x88ccff, 0.6); rim.position.set(-1.2, -0.4, -1); scene.add(rim);

    const mesh = new T.Mesh(geo, new T.MeshStandardMaterial({ color: COLOUR, roughness: 0.55, metalness: 0.05 }));
    mesh.rotation.x = -Math.PI / 2;            // most CAD exports are Z-up; three.js is Y-up
    scene.add(mesh);
  }

  const w = box.clientWidth || 400, h = box.clientHeight || w * 0.75;   // a "solo" box has no height until it is live
  const cam = new T.PerspectiveCamera(35, w / h, r / 100, r * 100);
  const fit = pieces ? (w < h ? 1.1 * h / w : 0.84) : 1.15;   // the full prop fills the box, and still fits on a phone
  const dist = r / Math.sin((35 * Math.PI) / 360) * fit;
  cam.position.set(dist * 0.6, dist * 0.45, dist * 0.65);

  const ren = new T.WebGLRenderer({ antialias: true });
  ren.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
  ren.setSize(w, h);
  ren.domElement.style.cssText = 'display:block;width:100%;height:100%;touch-action:none';
  ren.domElement.setAttribute('aria-hidden', 'true');
  if (pieces) studio(T, ren, scene, r, geo.boundingBox.min.z - r * 0.01);

  const ctl = new OrbitControls(cam, ren.domElement);
  ctl.enableDamping = true;
  ctl.enablePan = false;
  ctl.minDistance = r * 0.6;
  ctl.maxDistance = dist * 4;
  ctl.autoRotate = true;
  ctl.autoRotateSpeed = 1.2;
  ctl.addEventListener('start', () => { ctl.autoRotate = false; });

  box.textContent = '';
  box.appendChild(ren.domElement);
  if (box.classList.contains('big') && box.requestFullscreen) {   // the big view on a part's own page can go full screen
    const fs = document.createElement('button');
    fs.type = 'button';
    fs.className = 'vfull';
    fs.textContent = 'Full screen';
    fs.addEventListener('click', () => {
      if (document.fullscreenElement) document.exitFullscreen(); else box.requestFullscreen().catch(() => {});
    });
    document.addEventListener('fullscreenchange', () => { fs.textContent = document.fullscreenElement === box ? 'Close full screen' : 'Full screen'; });
    box.appendChild(fs);
  }
  const tip = document.createElement('span');
  tip.className = 'vnote';
  tip.textContent = 'Drag to turn it, scroll or pinch to zoom.';
  box.appendChild(tip);
  box.classList.add('live');

  let stale = true;                          // the full prop view only draws when something has moved
  ctl.addEventListener('change', () => { stale = true; });
  new ResizeObserver(() => {
    const W = box.clientWidth, H = box.clientHeight;
    if (!W || !H) return;
    cam.aspect = W / H; cam.updateProjectionMatrix(); ren.setSize(W, H);
    stale = true;
  }).observe(box);

  box.ppDraw = () => { ctl.update(); ren.render(scene, cam); };   // draw one frame (used for testing)
  let visible = true;
  new IntersectionObserver((es) => { visible = es[0].isIntersecting; }).observe(box);
  (function loop() {
    requestAnimationFrame(loop);
    if (!visible || box.offsetParent === null) return;   // off screen or in a hidden panel: don't draw
    ctl.update();
    if (pieces && !stale) return;
    stale = false;
    ren.render(scene, cam);
  })();
}

const boxes = document.querySelectorAll('.viewer[data-model]:not([data-model=""])');
if ('IntersectionObserver' in window) {
  const io = new IntersectionObserver((es) => {
    es.forEach((e) => { if (e.isIntersecting) { io.unobserve(e.target); start(e.target); } });
  }, { rootMargin: '200px' });
  boxes.forEach((b) => io.observe(b));
} else {
  boxes.forEach(start);
}
