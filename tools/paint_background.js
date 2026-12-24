// Paints resources/background.png: the sky, mountains and far forest behind the course.
// Run with: node tools/paint_background.js   (needs Playwright)
const fs = require('fs'), path = require('path');
const { chromium } = require('playwright');

function paint() {
  const W = 454, H = 205, c = document.querySelector('canvas').getContext('2d');
  let seed = 7;
  const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
  const grad = (y1, y2, stops) => {
    const g = c.createLinearGradient(0, y1, 0, y2);
    stops.forEach(s => g.addColorStop(s[0], s[1]));
    return g;
  };
  const blob = (x, y, r, rgb, a) => {
    const g = c.createRadialGradient(x, y, 0, x, y, r);
    g.addColorStop(0, `rgba(${rgb},${a})`);
    g.addColorStop(1, `rgba(${rgb},0)`);
    c.fillStyle = g;
    c.fillRect(x - r, y - r, r * 2, r * 2);
  };

  c.fillStyle = grad(0, H, [[0, '#10275c'], [0.45, '#4a7fc0'], [0.8, '#bcd6ea'], [1, '#f3d9b0']]);
  c.fillRect(0, 0, W, H);

  blob(345, 92, 90, '255,222,150', 0.75);
  blob(345, 92, 26, '255,250,225', 1);
  c.fillStyle = '#fffbe8';
  c.beginPath(); c.arc(345, 92, 15, 0, 7); c.fill();

  // clouds: many soft puffs, shaded below and lit on top
  for (const [cx, cy, size] of [[105, 78, 55], [250, 48, 40], [395, 130, 34], [40, 128, 30], [215, 112, 24]]) {
    for (let i = 0; i < 45; i++) {
      const x = cx + (rnd() - 0.5) * size * 2.2, y = cy + (rnd() - 0.5) * size * 0.45;
      const r = size * (0.16 + rnd() * 0.22);
      blob(x, y + r * 0.45, r, '110,135,180', 0.28);
      blob(x, y - r * 0.15, r, '255,246,235', 0.55);
    }
  }

  // a ridge line made by repeatedly splitting segments
  function ridge(points, rough) {
    for (let pass = 0; pass < 6; pass++, rough *= 0.52) {
      const next = [points[0]];
      for (let i = 1; i < points.length; i++) {
        const a = points[i - 1], b = points[i];
        next.push([(a[0] + b[0]) / 2, (a[1] + b[1]) / 2 + (rnd() - 0.5) * rough], b);
      }
      points = next;
    }
    return points;
  }
  const fill = (pts, style) => {
    c.fillStyle = style;
    c.beginPath(); c.moveTo(0, H);
    pts.forEach(p => c.lineTo(p[0], p[1]));
    c.lineTo(W, H); c.fill();
  };

  function range(peaks, rough, top, bottom, snow) {
    const pts = ridge(peaks, rough);
    fill(pts, grad(100, H, [[0, top], [1, bottom]]));
    c.save();
    c.beginPath(); c.moveTo(0, H); pts.forEach(p => c.lineTo(p[0], p[1])); c.lineTo(W, H); c.clip();
    // shaded gullies running down from the ridge, and snow near the summits
    for (let i = 1; i < pts.length - 1; i += 2) {
      const [x, y] = pts[i];
      c.strokeStyle = 'rgba(20,30,60,0.18)';
      c.lineWidth = 1 + rnd() * 3;
      c.beginPath(); c.moveTo(x, y + 2); c.lineTo(x + 8 + rnd() * 14, y + 25 + rnd() * 30); c.stroke();
      if (snow && y < snow) {
        c.strokeStyle = 'rgba(255,240,232,0.85)';
        c.lineWidth = 2 + rnd() * 3;
        c.beginPath(); c.moveTo(x, y); c.lineTo(x - 3 - rnd() * 9, y + (snow - y) * (0.4 + rnd() * 0.6)); c.stroke();
      }
    }
    c.restore();
  }

  range([[0, 160], [60, 122], [120, 158], [190, 112], [262, 160], [330, 138], [392, 118], [454, 150]], 34, '#6c84b4', '#b7cbe0', 140);
  range([[0, 170], [80, 152], [150, 178], [240, 156], [320, 180], [400, 158], [454, 172]], 24, '#47708a', '#8fb0b8', 0);
  range([[0, 186], [110, 174], [220, 192], [330, 176], [454, 188]], 14, '#2f5d4e', '#4d7c62', 0);

  // far forest along the horizon
  for (const [base, tall, color] of [[198, 13, '#2b5a45'], [205, 15, '#1d4a30']]) {
    c.fillStyle = color;
    for (let x = -4; x < W + 4; x += 3 + rnd() * 4) {
      const h = tall * (0.5 + rnd() * 0.8), w = 3 + rnd() * 2.5;
      c.beginPath(); c.moveTo(x - w, base); c.lineTo(x, base - h); c.lineTo(x + w, base); c.fill();
    }
    c.fillRect(0, base - 2, W, 8);
  }
}

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage();
  await page.setContent('<canvas width="454" height="205"></canvas>');
  await page.evaluate(paint);
  const data = await page.evaluate(() => document.querySelector('canvas').toDataURL());
  fs.writeFileSync(path.join(__dirname, '../resources/background.png'), Buffer.from(data.split(',')[1], 'base64'));
  await browser.close();
})();
