// Pixel Props 3D viewer: turns every <div class="viewer" data-model="models/....stl"> into a 3D view you can turn and zoom.
// three.js is only loaded when a viewer scrolls into view, and only if its STL file is really there.
// If the file is missing, or the browser can't do WebGL, the box keeps its photo and "3D model coming soon".
// Anything with data-dl-for="<same model path>" (the Download button) is shown once the file is found,
// and anything with data-dl-wait="<same model path>" ("file coming soon") is hidden.

const BG = 0x0B0D10;          // site background
const COLOUR = 0x40E0FF;      // site blue for the printed part
let three = null;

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
  geo.center();
  geo.computeBoundingSphere();
  const r = geo.boundingSphere.radius || 1;

  const scene = new T.Scene();
  scene.background = new T.Color(BG);
  scene.add(new T.HemisphereLight(0xffffff, 0x223344, 1.6));
  const key = new T.DirectionalLight(0xffffff, 1.8); key.position.set(1, 1.4, 1.2); scene.add(key);
  const rim = new T.DirectionalLight(0x88ccff, 0.6); rim.position.set(-1.2, -0.4, -1); scene.add(rim);

  const mesh = new T.Mesh(geo, new T.MeshStandardMaterial({ color: COLOUR, roughness: 0.55, metalness: 0.05 }));
  mesh.rotation.x = -Math.PI / 2;            // most CAD exports are Z-up; three.js is Y-up
  scene.add(mesh);

  const w = box.clientWidth || 400, h = box.clientHeight || w * 0.75;   // a "solo" box has no height until it is live
  const cam = new T.PerspectiveCamera(35, w / h, r / 100, r * 100);
  const dist = r / Math.sin((35 * Math.PI) / 360) * 1.15;
  cam.position.set(dist * 0.6, dist * 0.45, dist * 0.65);

  const ren = new T.WebGLRenderer({ antialias: true });
  ren.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
  ren.setSize(w, h);
  ren.domElement.style.cssText = 'display:block;width:100%;height:100%;touch-action:none';
  ren.domElement.setAttribute('aria-hidden', 'true');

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

  new ResizeObserver(() => {
    const W = box.clientWidth, H = box.clientHeight;
    if (!W || !H) return;
    cam.aspect = W / H; cam.updateProjectionMatrix(); ren.setSize(W, H);
  }).observe(box);

  box.ppDraw = () => { ctl.update(); ren.render(scene, cam); };   // draw one frame (used for testing)
  let visible = true;
  new IntersectionObserver((es) => { visible = es[0].isIntersecting; }).observe(box);
  (function loop() {
    requestAnimationFrame(loop);
    if (!visible || box.offsetParent === null) return;   // off screen or in a hidden panel: don't draw
    ctl.update();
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
