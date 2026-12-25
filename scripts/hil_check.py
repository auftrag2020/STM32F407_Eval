#!/usr/bin/env python3
"""Check an RTT capture against a spec's .hil.json (used by hil_test.sh).

  hil_check.py <spec.hil.json> <capture.txt> <report.txt>   exit 0 PASS, 1 FAIL, 2 setup error
  hil_check.py --capture-seconds <spec.hil.json>            print capture_s

The check types are the same as in hil_test.ps1, where they are documented.
"""
import json
import re
import sys


def setup_error(msg):
    print(f"HIL SETUP ERROR: {msg}", file=sys.stderr)
    sys.exit(2)


def load(path):
    try:
        with open(path, encoding="utf-8-sig") as f:
            cfg = json.load(f)
    except (OSError, ValueError) as e:
        setup_error(f"cannot read {path}: {e}")
    if not cfg.get("checks"):
        setup_error(f"{path} has no 'checks'")
    return cfg


def evaluate(c, lines):
    # The patterns are .NET regexes: named groups are (?<n>...) there, (?P<n>...) here.
    # re.ASCII/IGNORECASE stay off: hil_test.ps1 uses [regex], which is case-sensitive.
    rx = re.compile(re.sub(r"\(\?<(?=[A-Za-z_])", "(?P<", c["pattern"]))
    hits = [m for m in map(rx.search, lines) if m]
    kind = c["type"]
    if kind == "contains":
        return bool(hits), f"{len(hits)} matching lines"
    if kind == "absent":
        return not hits, f"first: {hits[0].string}" if hits else "none"
    if kind == "count":
        lo, hi = c.get("min", 0), c.get("max")
        ok = len(hits) >= lo and (hi is None or len(hits) <= hi)
        return ok, f"{len(hits)} lines " + (f"(need >= {lo})" if hi is None else f"(allowed {lo}..{hi})")
    if kind == "period":
        s = [(int(m["n"]), int(m["t"])) for m in hits]
        d = [b[1] - a[1] for a, b in zip(s, s[1:]) if b[0] == a[0] + 1]
        exp, tol, need = c["expected_ms"], c.get("tolerance_ms", 0), c.get("min_samples", 5)
        ok = len(d) >= need and all(abs(x - exp) <= tol for x in d)
        detail = (f"{len(d)} periods, min {min(d)} / avg {sum(d) / len(d):.1f} / max {max(d)} ms "
                  f"(want {exp} +- {tol})") if d else "no consecutive samples"
        return ok, detail + (f", need >= {need} samples" if len(d) < need else "")
    if kind == "max":
        v = [int(m["v"]) for m in hits]
        return bool(v) and max(v) <= c["max"], f"max seen {max(v)} (limit {c['max']})" if v else "no values captured"
    setup_error(f"unknown check type '{kind}'")


def main(argv):
    if len(argv) == 3 and argv[1] == "--capture-seconds":
        print(int(load(argv[2]).get("capture_s", 5)))
        return 0
    if len(argv) != 4:
        setup_error(__doc__)
    spec, capture, report = argv[1:]
    cfg = load(spec)
    with open(capture, encoding="utf-8", errors="replace") as f:
        lines = [x.rstrip() for x in f if x.strip()]
    print(f"Read {len(lines)} RTT lines from {capture}")
    failed, text = 0, []
    for c in cfg["checks"]:
        try:
            ok, detail = evaluate(c, lines)
        except (KeyError, IndexError, ValueError, re.error) as e:
            setup_error(f"bad check '{c.get('name')}' in {spec}: {e!r}")
        failed += not ok
        text.append(f"[{'PASS' if ok else 'FAIL'}] {c['name']}: {detail}")
    n = len(cfg["checks"])
    text.append(f"HIL FAIL: {failed} of {n} checks failed ({spec})" if failed
                else f"HIL PASS: all {n} checks passed ({spec})")
    print("\n".join(text))
    with open(report, "w", encoding="utf-8") as f:
        f.write("\n".join(text) + "\n")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
