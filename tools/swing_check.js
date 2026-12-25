// Runs the rules in source/Swing.mc on made-up wrist movements: node tools/swing_check.js
const fs = require('fs'), path = require('path');
const src = fs.readFileSync(path.join(__dirname, '../source/Swing.mc'), 'utf8');
const body = src.slice(src.indexOf('module Swing {') + 14, src.lastIndexOf('}'))
    .replace(/const /g, 'var ').replace(/:(\w+) =>/g, '$1:').replace(/\.toFloat\(\)/g, '')
    .replace(/(\w+)\.format\("%d"\)/g, 'Math.floor($1)')
    .replace(/Math\.PI/g, 'Math.PI');
const judge = new Function(body + '; return judge;')();

const RATE = 100;
const DOWN = [-1000, 0, 0]; // accelerometer at rest, forearm (x) hanging down
const OUT = [0, 1000, 0];   // forearm horizontal

// parts: [seconds, degrees, axis]. axis 'side' is across the arm, 'room' is the room's vertical.
function move(parts, start, flip) {
    let g = start.slice();
    const out = { size: [], x: [], y: [], z: [], acc: [[], [], []] };
    for (const [secs, deg, axis] of parts.concat([[0.3, 0, 'side']])) {
        const n = Math.round(secs * RATE);
        for (let i = 0; i < n; i++) {
            const speed = deg * Math.PI / (2 * secs) * Math.sin(Math.PI * (i + 0.5) / n);
            const unit = axis === 'side' ? [0, 0, 1] : g.map(v => v / 1000);
            const w = unit.map(u => u * speed);
            // a direction fixed in the room turns the opposite way in the watch's frame
            const a = -speed * Math.PI / 180 / RATE, c = Math.cos(a), s = Math.sin(a);
            const k = unit, dot = (k[0] * g[0] + k[1] * g[1] + k[2] * g[2]) * (1 - c);
            g = [g[0] * c + (k[1] * g[2] - k[2] * g[1]) * s + k[0] * dot,
                 g[1] * c + (k[2] * g[0] - k[0] * g[2]) * s + k[1] * dot,
                 g[2] * c + (k[0] * g[1] - k[1] * g[0]) * s + k[2] * dot];
            const f = flip ? -1 : 1;
            out.x.push(f * w[0]); out.y.push(f * w[1]); out.z.push(f * w[2]);
            out.size.push(Math.abs(speed));
            g.forEach((v, j) => out.acc[j].push(v));
        }
    }
    return out;
}

// like the app: try each fast moment in turn, as the data comes in
function run(d, soft) {
    let judged = -1, why = 'too slow';
    for (let end = RATE; end <= d.size.length; end += RATE / 10) {
        if (judged + 1 >= end) continue;
        let best = judged + 1;
        for (let i = best; i < end; i++) if (d.size[i] > d.size[best]) best = i;
        const after = end - 1 - best;
        if (d.size[best] < (soft ? 350 : 600) || !(after >= 15 && d.size[end - 1] < 0.7 * d.size[best] || after >= 50)) continue;
        const r = judge(d.size, d.x, d.y, d.z, d.acc, best, RATE, soft);
        if (r.ok) return { ok: true, why: 'arm ' + Math.round(r.arm) };
        judged = best; why = r.hint;
    }
    return { ok: false, why };
}

const still = [1, 0, 'side'];
const waves = (secs, deg, n) => Array(n).fill([[secs, -deg, 'side'], [secs, deg, 'side']]).flat();
const CASES = [
    ['golf swing', [still, [0.9, -200, 'side'], [0.45, 320, 'side']], DOWN, false, true],
    ['golf half swing, wedge', [still, [0.6, -90, 'side'], [0.3, 130, 'side']], DOWN, true, true],
    ['racket swing, arm starts down', [[1, 0, 'side'], [0.5, 90, 'side'], [0.7, -150, 'room'], [0.35, 260, 'room']], DOWN, false, false],
    ['racket swing, arm starts out', [still, [0.9, -150, 'room'], [0.45, 280, 'room']], OUT, false, false],
    ['waving', [still, ...waves(0.2, 80, 6)], DOWN, false, false],
    ['hard waving, wedge', [still, ...waves(0.2, 90, 6)], DOWN, true, false],
    ['quick flick', [still, [0.15, -40, 'side'], [0.15, 90, 'side']], DOWN, false, false],
];

let failed = 0;
for (const flip of [false, true]) {
    console.log(flip ? 'gyroscope signs reversed:' : 'normal gyroscope signs:');
    for (const [name, parts, start, soft, want] of CASES) {
        const r = run(move(parts, start, flip), soft);
        if (r.ok !== want) failed++;
        console.log(`  ${r.ok === want ? 'PASS' : 'FAIL'}  ${name}: ${r.ok ? 'counted' : 'ignored'} (${r.why})`);
    }
}
process.exit(failed ? 1 : 0);
