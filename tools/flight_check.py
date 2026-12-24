"""Same ball flight model as source/Flight.mc, checked against reference shots."""
import math, itertools

def carry(v, launch_deg, rpm, cd0, cd1, cl1, clmax, decay=25.0, dt=0.05):
    m, r = 0.04593, 0.02135
    k = 0.5 * 1.225 * math.pi * r * r / m
    a = math.radians(launch_deg)
    x, y, vx, vy = 0.0, 0.0, v * math.cos(a), v * math.sin(a)
    w, t = rpm * math.pi / 30, 0.0
    def acc(vx, vy, w):
        s = math.hypot(vx, vy)
        sr = w * r / s
        cd = cd0 + cd1 * sr
        cl = min(clmax, cl1 * sr)
        return (-k * s * (cd * vx + cl * vy), k * s * (cl * vx - cd * vy) - 9.81)
    while True:
        ax, ay = acc(vx, vy, w)
        mx, my = vx + ax * dt / 2, vy + ay * dt / 2
        ax, ay = acc(mx, my, w)
        px, py = x, y
        x, y = x + mx * dt, y + my * dt
        vx, vy = vx + ax * dt, vy + ay * dt
        t += dt
        w *= math.exp(-dt / decay)
        if y < 0 and vy < 0:
            return px + (x - px) * py / (py - y)

# (name, ball speed m/s, launch deg, spin rpm, reference carry m), approximate tour averages
SHOTS = [("Driver", 74.7, 10.9, 2690, 251), ("7 iron", 53.6, 16.3, 7100, 157), ("PW", 45.6, 24.2, 9300, 124)]

if __name__ == "__main__":
    grid = itertools.product([0.18, 0.20, 0.22, 0.24], [0.0, 0.1, 0.2, 0.3], [0.8, 1.0, 1.2, 1.5, 1.8], [0.24, 0.27, 0.30, 0.33])
    best = min(grid, key=lambda c: sum((carry(v, l, s, *c) / ref - 1) ** 2 for _, v, l, s, ref in SHOTS))
    print("cd0, cd1, cl1, clmax =", best)
    for name, v, l, s, ref in SHOTS:
        print(f"{name}: model {carry(v, l, s, *best):.0f} m, reference {ref} m")
