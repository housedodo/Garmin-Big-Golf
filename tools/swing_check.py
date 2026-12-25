"""Runs the rules in source/Swing.mc (translated) on made-up wrist movements."""
import math, os, re

RATE = 100

def load():
    src = open(os.path.join(os.path.dirname(__file__), "..", "source", "Swing.mc")).read()
    src = re.sub(r"\bfrom\b", "lo", src)  # reserved in Python
    body = src[src.index("module Swing {") + 14:src.rindex("}")]
    out, depth = [], 0
    for line in body.split("\n"):
        t = line.split("//")[0].strip()
        if not t:
            continue
        if t.startswith("}"):
            depth -= 1
            t = t[1:].strip()
            if not t:
                continue
        inline = re.match(r"if \((.*)\) \{ (.*); \}$", t)
        loop = re.match(r"for \(var i = (\w+); (.*); i(\+\+|--)\) \{$", t)
        if inline:
            t = f"if {inline[1]}: {inline[2]}"
        elif loop:
            var, cond, step = loop[1], loop[2], 1 if loop[3] == "++" else -1
            out.append("    " * depth + f"i = {var}")
            t = f"while {cond}:"
        elif t.startswith("function"):
            t = "def " + t[9:-2] + ":"
        elif t.startswith("if"):
            t = "if " + t[4:-3] + ":"
        t = t.replace("var ", "").replace("const ", "").rstrip(";")
        t = t.replace("||", "or").replace("!moved", "not moved").replace("&&", "and").replace("true", "True").replace("false", "False")
        t = re.sub(r":(ok|hint|tempo) =>", r"'\1':", t).replace("Math.sqrt", "math.sqrt")
        t = t.replace("(top - start).toFloat()", "float(top - start)").replace("rate * 6 / 10", "rate * 6 // 10")
        t = t.replace("rate / 10", "rate // 10").replace("rate * 3 / 10", "rate * 3 // 10")
        t = re.sub(r"soft \? ([\d.]+) : ([\d.]+)", r"\1 if soft else \2", t)
        t = re.sub(r"size\[i\] < STILL \? quiet \+ 1 : 0", "quiet + 1 if size[i] < STILL else 0", t)
        out.append("    " * depth + t)
        if loop:
            out.append("    " * (depth + 1) + f"__step = {step}")
        if line.split("//")[0].rstrip().endswith("{"):
            depth += 1
    code = "\n".join(out)
    # move each loop's step to the end of its body
    lines, pending, result = code.split("\n"), [], []
    for line in lines:
        ind = len(line) - len(line.lstrip())
        while pending and ind <= pending[-1][0]:
            d, s = pending.pop()
            result.append(" " * (d + 4) + f"i += {s}")
        if "__step" in line:
            pending.append((ind - 4, int(line.split("=")[1])))
            continue
        result.append(line)
    env = {"math": math}
    exec("\n".join(result), env)
    return env

def move(parts):
    """parts: (seconds, degrees turned about one axis); each is a smooth pulse."""
    z = []
    for secs, deg in parts:
        n = int(secs * RATE)
        for i in range(n):
            z.append(deg * math.pi / (2 * secs) * math.sin(math.pi * (i + .5) / n))
    return z

CASES = {
    "full swing": ([(1, 0), (0.9, -200), (0.45, 320)], False, True),
    "half swing, wedge": ([(1, 0), (0.6, -90), (0.3, 130)], True, True),
    "waving": ([(1, 0)] + [(0.2, -80), (0.2, 80)] * 6, False, False),
    "hard waving, wedge": ([(1, 0)] + [(0.2, -90), (0.2, 90)] * 6, True, False),
    "slow waving": ([(1, 0)] + [(0.45, -140), (0.45, 140)] * 4, False, False),
    "quick flick": ([(1, 0), (0.15, -40), (0.15, 90)], False, False),
}

if __name__ == "__main__":
    env = load()
    for name, (parts, soft, want) in CASES.items():
        z = move(parts) + [0] * 30
        size = [abs(v) for v in z]
        zero = [0] * len(z)
        limit = 350 if soft else 600
        ok, judged, why = False, -1, "too slow"
        # like the app: try each fast moment in turn, as the data comes in
        for end in range(RATE, len(z) + 1, RATE // 10):
            if judged + 1 >= end:
                continue
            best = max(range(judged + 1, end), key=size.__getitem__)
            after = end - 1 - best
            if size[best] < limit or not (after >= 15 and size[end - 1] < .7 * size[best] or after >= 50):
                continue
            r = env["judge"](size, zero, zero, z, best, RATE, soft)
            if r["ok"]:
                ok = True
                break
            judged, why = best, r["hint"]
        print(f"{'PASS' if ok == want else 'FAIL'}  {name}: {'counted' if ok else 'ignored (' + why + ')'}")
