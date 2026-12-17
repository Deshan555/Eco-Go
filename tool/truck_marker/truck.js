// The collection truck: a rear-loading compactor on a cab-over chassis, built from code.
// Metres. The truck faces +X, Y is up, and the origin is the centre of its footprint on the ground.
import * as THREE from 'three';

const LEAF = 0x5cb31a; // AppColors.leaf
const W = 2.3; // overall width

// ---------- textures ----------

function canvasTexture(w, h, draw) {
  const c = document.createElement('canvas');
  c.width = w;
  c.height = h;
  draw(c.getContext('2d'), w, h);
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  t.anisotropy = 8;
  return t;
}

const hazard = (a, b) =>
  canvasTexture(256, 64, (g, w, h) => {
    g.fillStyle = a;
    g.fillRect(0, 0, w, h);
    g.fillStyle = b;
    for (let x = -h; x < w + h; x += 64) {
      g.beginPath();
      g.moveTo(x, h);
      g.lineTo(x + 32, h);
      g.lineTo(x + 32 + h, 0);
      g.lineTo(x + h, 0);
      g.fill();
    }
  });

const plateTexture = (bg, text) =>
  canvasTexture(256, 64, (g, w, h) => {
    g.fillStyle = bg;
    g.fillRect(0, 0, w, h);
    g.strokeStyle = '#111';
    g.lineWidth = 4;
    g.strokeRect(3, 3, w - 6, h - 6);
    g.fillStyle = '#111';
    g.font = '700 38px Helvetica, Arial, sans-serif';
    g.textAlign = 'center';
    g.textBaseline = 'middle';
    g.fillText(text, w / 2, h / 2 + 2);
  });

// The side of the body: a white band with the recycling mark, on clear.
const liveryTexture = () =>
  canvasTexture(1024, 256, (g, w, h) => {
    g.clearRect(0, 0, w, h);
    g.fillStyle = '#f4f6f2';
    g.fillRect(0, 150, w, 34);
    g.fillStyle = '#d9ef8a';
    g.fillRect(0, 192, w, 12);
    g.fillStyle = '#f4f6f2';
    g.beginPath();
    g.arc(170, 128, 104, 0, Math.PI * 2);
    g.fill();
    g.fillStyle = '#2f7d0f';
    g.font = '170px "Apple Symbols", "Segoe UI Symbol", sans-serif';
    g.textAlign = 'center';
    g.textBaseline = 'middle';
    g.fillText('♻', 170, 136);
  });

// Soft dark patch under the truck, where almost no light reaches the road.
const contactTexture = () =>
  canvasTexture(256, 128, (g, w, h) => {
    g.clearRect(0, 0, w, h);
    g.filter = 'blur(14px)';
    g.fillStyle = 'rgba(0,0,0,0.75)';
    g.beginPath();
    g.roundRect(34, 34, w - 68, h - 68, 16);
    g.fill();
  });

// Fine noise that breaks up large flat paint: road dust towards the bottom of the panel.
const grimeTexture = () =>
  canvasTexture(256, 256, (g, w, h) => {
    const grad = g.createLinearGradient(0, 0, 0, h);
    grad.addColorStop(0, '#ffffff');
    grad.addColorStop(0.7, '#f3f1ec');
    grad.addColorStop(1, '#cfc8ba');
    g.fillStyle = grad;
    g.fillRect(0, 0, w, h);
    let seed = 7;
    const rnd = () => ((seed = (seed * 16807) % 2147483647) - 1) / 2147483646; // the same dust on every run
    for (let i = 0; i < 2600; i++) {
      const y = h * Math.pow(rnd(), 0.45);
      g.fillStyle = `rgba(90,80,62,${0.012 + 0.03 * rnd() * (y / h)})`;
      g.fillRect(rnd() * w, y, 1 + rnd() * 2, 2 + rnd() * 10);
    }
  });

// ---------- materials ----------

function materials() {
  const grime = grimeTexture();
  grime.wrapS = THREE.RepeatWrapping;
  const paint = (color, extra = {}) =>
    new THREE.MeshPhysicalMaterial({ color, roughness: 0.42, metalness: 0.05, clearcoat: 0.6, clearcoatRoughness: 0.25, ...extra });
  return {
    cab: paint(0xf5f6f3, { roughness: 0.3, clearcoat: 1, clearcoatRoughness: 0.08 }),
    body: paint(LEAF, { map: grime }),
    bodyDark: paint(0x3d8a0e),
    tailgate: paint(0x3f8f10, { map: grime }),
    glass: new THREE.MeshPhysicalMaterial({ color: 0x0c1a20, roughness: 0.04, metalness: 0.2, clearcoat: 1, clearcoatRoughness: 0.02, envMapIntensity: 1.8 }),
    rubber: new THREE.MeshStandardMaterial({ color: 0x17181a, roughness: 0.92 }),
    trim: new THREE.MeshStandardMaterial({ color: 0x24272a, roughness: 0.65, metalness: 0.1 }),
    chassis: new THREE.MeshStandardMaterial({ color: 0x1c1e20, roughness: 0.6, metalness: 0.5 }),
    steel: new THREE.MeshStandardMaterial({ color: 0x8d9296, roughness: 0.45, metalness: 0.9 }),
    worn: new THREE.MeshStandardMaterial({ color: 0x565a5c, roughness: 0.6, metalness: 0.8 }),
    chrome: new THREE.MeshStandardMaterial({ color: 0xe8ecef, roughness: 0.12, metalness: 1 }),
    rim: new THREE.MeshStandardMaterial({ color: 0xd9dcdf, roughness: 0.35, metalness: 0.85 }),
    lamp: new THREE.MeshStandardMaterial({ color: 0xffffff, emissive: 0xfff4d6, emissiveIntensity: 0.9, roughness: 0.15 }),
    amber: new THREE.MeshStandardMaterial({ color: 0xff9a14, emissive: 0xff7a00, emissiveIntensity: 0.9, roughness: 0.25 }),
    red: new THREE.MeshStandardMaterial({ color: 0xd3160f, emissive: 0xb00a05, emissiveIntensity: 0.7, roughness: 0.25 }),
    yellow: paint(0xf2c21a),
    bagBlack: new THREE.MeshPhysicalMaterial({ color: 0x141516, roughness: 0.35, clearcoat: 0.5, clearcoatRoughness: 0.4 }),
    bagGreen: new THREE.MeshPhysicalMaterial({ color: 0x1f5a2c, roughness: 0.4, clearcoat: 0.4, clearcoatRoughness: 0.4 }),
  };
}

// ---------- geometry helpers ----------

const box = (m, sx, sy, sz, x, y, z) => {
  const mesh = new THREE.Mesh(new THREE.BoxGeometry(sx, sy, sz), m);
  mesh.position.set(x, y, z);
  return mesh;
};

// A cylinder between two points.
function rod(m, a, b, r, seg = 16) {
  const A = new THREE.Vector3(...a), B = new THREE.Vector3(...b);
  const mesh = new THREE.Mesh(new THREE.CylinderGeometry(r, r, A.distanceTo(B), seg), m);
  mesh.position.copy(A).add(B).multiplyScalar(0.5);
  mesh.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), B.clone().sub(A).normalize());
  return mesh;
}

// A side-view outline (x, y) extruded across the truck, centred on z = [zc], [width] wide in all.
function profile(m, shape, width, zc = 0, bevel = 0) {
  const geo = new THREE.ExtrudeGeometry(shape, {
    depth: width - 2 * bevel,
    bevelEnabled: bevel > 0,
    bevelThickness: bevel,
    bevelSize: bevel,
    bevelOffset: -bevel,
    bevelSegments: 4,
    curveSegments: 24,
  });
  geo.translate(0, 0, zc - width / 2 + bevel);
  return new THREE.Mesh(geo, m);
}

// Lays a texture over a part by position: once every 2 m along the truck, bottom to top by height.
function dustUv(mesh, y0, y1) {
  const p = mesh.geometry.attributes.position, uv = mesh.geometry.attributes.uv;
  for (let i = 0; i < p.count; i++) uv.setXY(i, p.getX(i) / 2, (p.getY(i) - y0) / (y1 - y0));
  return mesh;
}

const poly = (pts) => new THREE.Shape(pts.map(([x, y]) => new THREE.Vector2(x, y)));

// A rounded rectangle in the z-y plane (seen from the front), extruded along x from [x0] to [x1].
function section(m, x0, x1, y0, y1, width, r) {
  const s = new THREE.Shape();
  const h = width / 2;
  s.moveTo(-h, y0);
  s.lineTo(h, y0);
  s.lineTo(h, y1 - r);
  s.quadraticCurveTo(h, y1, h - r, y1);
  s.lineTo(-h + r, y1);
  s.quadraticCurveTo(-h, y1, -h, y1 - r);
  s.closePath();
  const geo = new THREE.ExtrudeGeometry(s, { depth: x1 - x0, bevelEnabled: false, curveSegments: 12 });
  geo.rotateY(Math.PI / 2); // shape x (across) -> -z, extrusion -> +x
  geo.translate(x0, 0, 0);
  return new THREE.Mesh(geo, m);
}

// ---------- parts ----------

function wheel(M, twin) {
  const g = new THREE.Group();
  const R = 0.48, half = 0.15;
  const tyre = new THREE.LatheGeometry(
    [[0.29, -half], [0.42, -half], [0.47, -half + 0.03], [R, -half + 0.08], [R, half - 0.08], [0.47, half - 0.03], [0.42, half], [0.29, half]].map(
      ([r, y]) => new THREE.Vector2(r, y),
    ),
    48,
  );
  const one = (z) => {
    const w = new THREE.Group();
    w.add(new THREE.Mesh(tyre, M.rubber));
    // Tread blocks around the tyre.
    for (let i = 0; i < 40; i++) {
      const a = (i / 40) * Math.PI * 2;
      const b = box(M.rubber, 0.03, 0.24, 0.05, Math.cos(a) * (R + 0.004), 0, Math.sin(a) * (R + 0.004));
      b.rotation.y = -a;
      w.add(b);
    }
    const rim = new THREE.Mesh(new THREE.CylinderGeometry(0.3, 0.3, 0.2, 40), M.rim);
    w.add(rim);
    const dish = new THREE.Mesh(new THREE.CylinderGeometry(0.2, 0.27, 0.06, 40), M.rim);
    dish.position.y = 0.1;
    w.add(dish);
    const hub = new THREE.Mesh(new THREE.CylinderGeometry(0.09, 0.11, 0.12, 24), M.worn);
    hub.position.y = 0.15;
    w.add(hub);
    for (let i = 0; i < 8; i++) {
      const a = (i / 8) * Math.PI * 2;
      const nut = new THREE.Mesh(new THREE.CylinderGeometry(0.018, 0.018, 0.04, 6), M.chrome);
      nut.position.set(Math.cos(a) * 0.16, 0.14, Math.sin(a) * 0.16);
      w.add(nut);
    }
    w.rotation.x = Math.PI / 2; // axle along z, outer face towards +z
    w.position.z = z;
    return w;
  };
  g.add(one(0));
  if (twin) g.add(one(-0.33));
  return g;
}

function chassis(M) {
  const g = new THREE.Group();
  for (const z of [-0.42, 0.42]) g.add(box(M.chassis, 5.0, 0.2, 0.09, -0.2, 0.8, z));
  for (const x of [-2.5, -1.2, 0.1, 1.4]) g.add(box(M.chassis, 0.1, 0.14, 0.84, x, 0.8, 0));
  g.add(box(M.chassis, 4.5, 0.1, 0.95, -0.3, 0.95, 0)); // subframe under the body
  // Axles and springs.
  g.add(rod(M.chassis, [2.55, 0.48, -0.95], [2.55, 0.48, 0.95], 0.07));
  g.add(rod(M.chassis, [-1.75, 0.48, -1.0], [-1.75, 0.48, 1.0], 0.09));
  const diff = new THREE.Mesh(new THREE.SphereGeometry(0.2, 20, 14), M.chassis);
  diff.position.set(-1.75, 0.48, 0);
  g.add(diff);
  g.add(rod(M.worn, [-1.6, 0.5, 0], [1.6, 0.62, 0], 0.045)); // drive shaft
  // Fuel tank with straps, on the driver's side; air tanks and battery box on the other.
  const tank = rod(M.steel, [0.05, 0.62, 0.84], [1.15, 0.62, 0.84], 0.27, 28);
  g.add(tank);
  for (const x of [0.3, 0.9]) g.add(rod(M.chassis, [x - 0.03, 0.62, 0.84], [x + 0.03, 0.62, 0.84], 0.278, 28));
  g.add(rod(M.chrome, [0.6, 0.9, 0.84], [0.6, 0.86, 0.84], 0.05));
  g.add(box(M.trim, 0.7, 0.42, 0.44, 0.75, 0.62, -0.86));
  g.add(rod(M.worn, [-0.5, 0.6, -0.8], [0.2, 0.6, -0.8], 0.11));
  g.add(rod(M.worn, [-0.5, 0.6, -1.0], [0.2, 0.6, -1.0], 0.11));
  // Silencer under the frame and a vertical stack behind the cab.
  g.add(rod(M.worn, [1.3, 0.55, -0.15], [1.95, 0.55, -0.15], 0.13));
  g.add(rod(M.chrome, [2.0, 0.9, -0.92], [2.0, 3.0, -0.92], 0.055));
  g.add(rod(M.worn, [2.0, 1.5, -0.92], [2.0, 2.5, -0.92], 0.085, 20));
  g.add(rod(M.chassis, [2.0, 3.0, -0.92], [1.93, 3.1, -0.92], 0.055));
  // Mudguards over the rear wheels, mud flaps behind every wheel.
  for (const s of [-1, 1]) {
    const arc = new THREE.Shape();
    arc.absarc(-1.75, 0.48, 0.6, Math.PI * 0.04, Math.PI * 0.96, false);
    arc.absarc(-1.75, 0.48, 0.56, Math.PI * 0.96, Math.PI * 0.04, true);
    g.add(profile(M.trim, arc, 0.66, s * 0.81));
    g.add(box(M.rubber, 0.02, 0.45, 0.62, -2.38, 0.42, s * 0.81));
    g.add(box(M.rubber, 0.02, 0.4, 0.34, 1.93, 0.45, s * 0.97));
  }
  // Side under-run rails.
  for (const s of [-1, 1]) {
    g.add(box(M.cab, 1.5, 0.06, 0.03, -0.25, 0.62, s * 1.12));
    g.add(box(M.cab, 1.5, 0.06, 0.03, -0.25, 0.42, s * 1.12));
    for (const x of [-0.9, 0.4]) g.add(box(M.chassis, 0.05, 0.5, 0.03, x, 0.6, s * 1.1));
  }
  return g;
}

function cab(M) {
  const g = new THREE.Group();
  const cw = 2.24;
  // Side outline with the wheel arch cut from the floor.
  const s = new THREE.Shape();
  s.moveTo(2.1, 0.82);
  s.lineTo(2.55 - 0.6, 0.82);
  s.absarc(2.55, 0.5, 0.6, Math.PI - 0.56, 0.56, true);
  s.lineTo(3.7, 0.82);
  s.quadraticCurveTo(3.8, 0.82, 3.8, 0.95);
  s.lineTo(3.8, 1.62);
  s.quadraticCurveTo(3.8, 1.72, 3.77, 1.8);
  s.lineTo(3.56, 2.62);
  s.quadraticCurveTo(3.52, 2.8, 3.36, 2.8);
  s.lineTo(2.24, 2.8);
  s.quadraticCurveTo(2.1, 2.8, 2.1, 2.66);
  s.closePath();
  g.add(profile(M.cab, s, cw, 0, 0.11));
  // Black flare around each front arch.
  for (const side of [-1, 1]) {
    const flare = new THREE.Shape();
    flare.absarc(2.55, 0.5, 0.66, 0.5, Math.PI - 0.5, false);
    flare.absarc(2.55, 0.5, 0.59, Math.PI - 0.5, 0.5, true);
    g.add(profile(M.trim, flare, 0.1, side * (cw / 2 - 0.03)));
  }

  // Windscreen: a glass sheet with a rubber surround, laid on the raked front.
  const a = [3.775, 1.8], b = [3.565, 2.6];
  const len = Math.hypot(b[0] - a[0], b[1] - a[1]);
  const tilt = Math.atan2(a[0] - b[0], b[1] - a[1]); // lean back from vertical
  const screen = new THREE.Group();
  screen.position.set((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 0);
  screen.rotation.z = tilt;
  screen.add(box(M.rubber, 0.03, len + 0.02, 2.02, 0.0, 0, 0));
  screen.add(box(M.glass, 0.03, len - 0.08, 1.92, 0.012, 0, 0));
  for (const z of [-0.45, 0.5]) {
    const wiper = box(M.rubber, 0.02, 0.02, 0.7, 0.035, -len / 2 + 0.12, z);
    wiper.rotation.x = 0.16;
    screen.add(wiper);
  }
  g.add(screen);
  const visor = box(M.trim, 0.3, 0.04, 2.0, 3.62, 2.74, 0);
  visor.rotation.z = -0.3;
  g.add(visor);

  for (const side of [-1, 1]) {
    const z = side * (cw / 2 + 0.002);
    // Door glass and rear quarter glass.
    const door = poly([[2.84, 1.74], [3.7, 1.74], [3.51, 2.52], [2.84, 2.52]]);
    const quarter = poly([[2.3, 1.9], [2.72, 1.9], [2.72, 2.52], [2.3, 2.52]]);
    for (const [shape, inset] of [[door, 0], [quarter, 0]]) {
      g.add(profile(M.rubber, shape, 0.02, z));
      const glass = profile(M.glass, shape, 0.02, z + side * 0.006);
      glass.scale.set(0.97, 0.955, 1);
      const c = new THREE.Box3().setFromObject(glass).getCenter(new THREE.Vector3());
      const c0 = new THREE.Box3().setFromObject(profile(M.glass, shape, 0.02, z)).getCenter(new THREE.Vector3());
      glass.position.set(c0.x - c.x, c0.y - c.y, inset);
      g.add(glass);
    }
    // Door shut lines, handle, step.
    g.add(box(M.trim, 0.012, 1.55, 0.012, 2.78, 1.72, z));
    g.add(box(M.trim, 0.012, 0.76, 0.012, 3.74, 1.34, z));
    g.add(box(M.trim, 0.96, 0.012, 0.012, 3.26, 0.96, z));
    g.add(box(M.trim, 0.14, 0.035, 0.03, 2.93, 1.6, z + side * 0.01));
    g.add(box(M.trim, 0.5, 0.05, 0.2, 3.35, 0.62, side * 1.02));
    g.add(box(M.cab, 0.55, 0.25, 0.04, 3.35, 0.72, side * 1.1));
    // Mirror on two arms.
    const mz = side * 1.36;
    g.add(rod(M.trim, [3.68, 2.45, side * 1.1], [3.82, 2.4, mz], 0.014));
    g.add(rod(M.trim, [3.72, 1.8, side * 1.1], [3.82, 1.9, mz], 0.014));
    g.add(rod(M.trim, [3.82, 1.86, mz], [3.82, 2.44, mz], 0.016));
    g.add(box(M.trim, 0.07, 0.44, 0.2, 3.82, 2.15, mz));
    g.add(box(M.chrome, 0.01, 0.4, 0.17, 3.782, 2.15, mz));
    // Headlamp, indicator, corner marker.
    g.add(box(M.chrome, 0.04, 0.2, 0.44, 3.8, 1.08, side * 0.8));
    g.add(box(M.lamp, 0.04, 0.16, 0.3, 3.815, 1.08, side * 0.75));
    g.add(box(M.amber, 0.04, 0.16, 0.1, 3.815, 1.08, side * 0.96));
    g.add(box(M.amber, 0.03, 0.05, 0.12, 3.47, 2.83, side * 0.9));
    g.add(box(M.lamp, 0.03, 0.09, 0.16, 3.92, 0.68, side * 0.82)); // fog lamp
  }
  // Grille, badge bar, bumper, plate.
  g.add(box(M.trim, 0.03, 0.42, 1.12, 3.8, 1.3, 0));
  for (const y of [1.18, 1.3, 1.42]) g.add(box(M.chrome, 0.035, 0.03, 1.04, 3.805, y, 0));
  g.add(box(M.trim, 0.2, 0.3, W, 3.82, 0.68, 0));
  g.add(box(M.chassis, 0.06, 0.1, 1.5, 3.9, 0.56, 0));
  const plate = box(new THREE.MeshStandardMaterial({ map: plateTexture('#f7f7f4', 'WP LK-4821'), roughness: 0.5 }), 0.012, 0.13, 0.5, 3.925, 0.7, 0);
  g.add(plate);
  // Roof: pressed ribs, a vent hatch and the amber light bar.
  for (const z of [-0.6, -0.2, 0.2, 0.6]) g.add(box(M.cab, 0.95, 0.025, 0.12, 2.82, 2.805, z));
  g.add(box(M.trim, 0.42, 0.04, 0.5, 2.42, 2.82, 0));
  g.add(box(M.trim, 0.2, 0.04, 1.1, 3.12, 2.82, 0));
  g.add(box(M.amber, 0.16, 0.11, 0.42, 3.12, 2.9, -0.3));
  g.add(box(M.amber, 0.16, 0.11, 0.42, 3.12, 2.9, 0.3));
  g.add(box(M.chrome, 0.17, 0.115, 0.14, 3.12, 2.9, 0));
  return g;
}

function compactor(M) {
  const g = new THREE.Group();
  const x0 = -2.55, x1 = 1.95, y0 = 1.0, y1 = 3.05;
  g.add(dustUv(section(M.body, x0, x1, y0, y1, W - 0.08, 0.22), y0, y1));
  // Hoops around the shell and rails along it.
  for (const x of [-2.5, -1.75, -1.0, -0.25, 0.5, 1.25, 1.9]) g.add(section(M.bodyDark, x - 0.045, x + 0.045, y0 - 0.02, y1 + 0.04, W, 0.24));
  for (const s of [-1, 1]) {
    g.add(box(M.bodyDark, x1 - x0, 0.12, 0.05, (x0 + x1) / 2, y0 + 0.04, s * (W / 2 - 0.02)));
    g.add(box(M.bodyDark, x1 - x0, 0.07, 0.05, (x0 + x1) / 2, 2.72, s * (W / 2 - 0.02)));
  }
  g.add(box(M.bodyDark, x1 - x0, 0.05, 0.09, (x0 + x1) / 2, y1 + 0.015, 0)); // roof spine
  // Livery on both sides.
  const livery = new THREE.MeshPhysicalMaterial({ map: liveryTexture(), transparent: true, roughness: 0.4, clearcoat: 0.5, polygonOffset: true, polygonOffsetFactor: -2 });
  for (const s of [-1, 1]) {
    const p = new THREE.Mesh(new THREE.PlaneGeometry(4.3, 1.075), livery);
    p.position.set(-0.3, 1.86, s * (W / 2 - 0.036));
    if (s < 0) p.rotation.y = Math.PI;
    p.castShadow = false;
    g.add(p);
  }
  // Front bulkhead: hydraulic oil tank and hoses between cab and body.
  g.add(box(M.trim, 0.12, 0.7, 0.9, 2.0, 1.5, 0.3));
  g.add(rod(M.chrome, [2.0, 1.88, 0.3], [2.0, 1.94, 0.3], 0.05));
  g.add(rod(M.rubber, [2.0, 1.2, 0.0], [2.0, 2.9, 0.1], 0.025));
  // Roof ladder rungs up the front, driver's side.
  for (let i = 0; i < 5; i++) g.add(box(M.yellow, 0.04, 0.03, 0.34, 1.99, 1.4 + i * 0.36, -0.55));
  return g;
}

function tailgate(M) {
  const g = new THREE.Group();
  const outline = [[-2.55, 3.05], [-3.05, 3.1], [-3.7, 2.55], [-3.8, 1.9], [-3.82, 1.16], [-3.5, 0.8], [-2.9, 0.72], [-2.55, 0.86]];
  // Side plates.
  for (const s of [-1, 1]) {
    g.add(dustUv(profile(M.tailgate, poly(outline), 0.09, s * (W / 2 - 0.045), 0.012), 0.72, 3.1));
    // Edge stiffeners.
    g.add(rod(M.bodyDark, [-3.05, 3.1, s * 1.14], [-3.7, 2.55, s * 1.14], 0.035, 8));
    g.add(rod(M.bodyDark, [-3.7, 2.55, s * 1.14], [-3.8, 1.9, s * 1.14], 0.035, 8));
    g.add(rod(M.bodyDark, [-3.8, 1.9, s * 1.14], [-3.82, 1.16, s * 1.14], 0.035, 8));
    // Packer ram: barrel and polished rod.
    g.add(rod(M.trim, [-2.75, 2.85, s * 1.2], [-3.2, 2.1, s * 1.2], 0.07));
    g.add(rod(M.chrome, [-3.2, 2.1, s * 1.2], [-3.48, 1.62, s * 1.2], 0.035));
    g.add(rod(M.worn, [-3.48, 1.62, s * 1.14], [-3.48, 1.62, s * 1.26], 0.06));
    g.add(rod(M.worn, [-2.75, 2.85, s * 1.14], [-2.75, 2.85, s * 1.26], 0.06));
    // Lamp cluster, grab handle, riding step.
    g.add(box(M.trim, 0.05, 0.56, 0.16, -3.83, 1.62, s * 1.02));
    g.add(box(M.red, 0.05, 0.2, 0.12, -3.85, 1.8, s * 1.02));
    g.add(box(M.amber, 0.05, 0.14, 0.12, -3.85, 1.6, s * 1.02));
    g.add(box(M.lamp, 0.05, 0.1, 0.12, -3.85, 1.45, s * 1.02));
    g.add(box(M.red, 0.04, 0.06, 0.14, -3.6, 2.68, s * 0.95));
    g.add(rod(M.yellow, [-3.9, 1.95, s * 1.1], [-3.9, 2.5, s * 1.1], 0.02));
    g.add(rod(M.yellow, [-3.9, 1.95, s * 1.1], [-3.8, 1.95, s * 1.1], 0.02));
    g.add(rod(M.yellow, [-3.9, 2.5, s * 1.1], [-3.72, 2.5, s * 1.1], 0.02));
    g.add(box(M.worn, 0.26, 0.04, 0.42, -3.93, 0.5, s * 0.88));
    g.add(box(M.chassis, 0.04, 0.3, 0.04, -3.82, 0.65, s * 0.7));
    g.add(box(M.chassis, 0.04, 0.3, 0.04, -3.82, 0.65, s * 1.06));
  }
  // Upper housing over the packer.
  const upper = poly([[-2.55, 3.05], [-3.05, 3.1], [-3.7, 2.55], [-3.74, 2.3], [-2.55, 2.3]]);
  g.add(dustUv(profile(M.tailgate, upper, W - 0.16, 0), 0.72, 3.1));
  g.add(box(new THREE.MeshStandardMaterial({ map: hazard('#f2c21a', '#17181a'), roughness: 0.5 }), 0.03, 0.16, W - 0.2, -3.735, 2.38, 0));
  g.add(box(M.amber, 0.14, 0.1, 0.3, -3.2, 3.06, 0)); // rear beacon
  g.add(box(M.bodyDark, 0.06, 0.06, W, -2.6, 3.1, 0)); // hinge tube
  // Hopper trough.
  const trough = new THREE.Shape();
  const c = [-3.12, 1.45], R = 0.68, a0 = (200 * Math.PI) / 180, a1 = (325 * Math.PI) / 180;
  trough.absarc(c[0], c[1], R, a0, a1, false);
  trough.absarc(c[0], c[1], R - 0.05, a1, a0, true);
  g.add(profile(M.worn, trough, W - 0.16, 0));
  // Loading sill with hazard stripes.
  g.add(box(new THREE.MeshStandardMaterial({ map: hazard('#d3160f', '#f4f6f2'), roughness: 0.5 }), 0.1, 0.15, W, -3.8, 1.2, 0));
  // Packer blade and carriage inside the hopper.
  const blade = box(M.steel, 0.06, 0.95, W - 0.24, -3.08, 1.95, 0);
  blade.rotation.z = -0.55;
  g.add(blade);
  g.add(box(M.worn, 0.5, 0.1, W - 0.3, -2.86, 2.28, 0));
  g.add(box(M.chassis, 0.04, 1.3, W - 0.2, -2.57, 1.55, 0)); // dark throat into the body
  // Waste already tipped in.
  const bags = [
    [-3.35, 0.98, -0.55, 0.3, M.bagBlack], [-3.2, 0.95, 0.1, 0.34, M.bagBlack], [-3.4, 1.0, 0.62, 0.27, M.bagGreen],
    [-3.0, 0.95, -0.2, 0.3, M.bagGreen], [-2.95, 1.0, 0.5, 0.28, M.bagBlack], [-3.5, 1.12, 0.2, 0.22, M.bagBlack],
    [-3.05, 1.02, -0.72, 0.25, M.bagBlack],
  ];
  for (const [x, y, z, r, m] of bags) {
    const bag = new THREE.Mesh(new THREE.IcosahedronGeometry(r, 2), m);
    const p = bag.geometry.attributes.position;
    for (let i = 0; i < p.count; i++) {
      const k = 1 + 0.12 * Math.sin(p.getX(i) * 31 + p.getY(i) * 17 + p.getZ(i) * 23);
      p.setXYZ(i, p.getX(i) * k, p.getY(i) * k * 0.8, p.getZ(i) * k);
    }
    bag.geometry.computeVertexNormals();
    bag.position.set(x, y, z);
    g.add(bag);
  }
  // Rear plate, under-run bar.
  g.add(box(new THREE.MeshStandardMaterial({ map: plateTexture('#f2c21a', 'WP LK-4821'), roughness: 0.5 }), 0.012, 0.13, 0.5, -3.56, 0.72, 0));
  g.add(box(M.chassis, 0.08, 0.1, W - 0.1, -3.78, 0.5, 0));
  return g;
}

export function buildTruck() {
  const M = materials();
  const truck = new THREE.Group();
  truck.add(chassis(M), cab(M), compactor(M), tailgate(M));
  for (const side of [-1, 1]) {
    const front = wheel(M, false);
    front.position.set(2.55, 0.48, 0.97);
    const rear = wheel(M, true);
    rear.position.set(-1.75, 0.48, 0.98);
    const pair = new THREE.Group();
    pair.add(front, rear);
    if (side < 0) pair.rotation.y = Math.PI; // mirror to the other side
    if (side < 0) {
      front.position.x = -2.55;
      rear.position.x = 1.75;
    }
    truck.add(pair);
  }
  truck.traverse((o) => {
    if (o.isMesh && o.castShadow !== false) o.castShadow = true;
    if (o.isMesh) o.receiveShadow = true;
  });
  // Fix the planes that asked not to cast.
  truck.traverse((o) => {
    if (o.isMesh && o.geometry.type === 'PlaneGeometry') o.castShadow = false;
  });
  const contact = new THREE.Mesh(
    new THREE.PlaneGeometry(9.6, 4.2),
    new THREE.MeshBasicMaterial({ map: contactTexture(), transparent: true, depthWrite: false }),
  );
  contact.rotation.x = -Math.PI / 2;
  contact.position.y = 0.012;
  truck.add(contact);
  return truck;
}
