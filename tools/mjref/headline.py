"""The reference comparison's headline rows (docs/notes/reference-engine.md "Headline
results"), from a `make mjref` run's report.json: ours ("mech") against MuJoCo's variants
(their range), so a run can be set beside the recorded figures.

  python3 tools/mjref/headline.py build/mjref [--json]
"""
import json
import os
import sys

VARS = ["ref", "dt2", "stiff", "soft"]


def mean(xs):
    xs = [x for x in xs if x is not None]
    return sum(xs) / len(xs) if xs else None


def pick(rows, scen, pred, metric):
    sel = [r for r in rows if r["scen"] == scen and pred(r)]
    ours = mean([r["res"].get("mech", {}).get(metric) for r in sel])
    mj = [mean([r["res"].get(v, {}).get(metric) for r in sel]) for v in VARS]
    mj = [m for m in mj if m is not None]
    return ours, (min(mj) if mj else None), (max(mj) if mj else None), len(sel)


def main():
    out = sys.argv[1]
    R = json.load(open(os.path.join(out, "report.json")))
    rows = R["rows"]
    th = {t["group"]: t for t in R.get("thresholds", [])} if isinstance(R.get("thresholds"), list) else R.get("thresholds", {})
    lines = []
    grass_low = lambda r: r["group"] == "grass" and r["params"].get("phi", 0) <= 60
    lines.append(("a baton landing at 0 to 60 degrees, grass: speed kept",) + pick(rows, "landing", grass_low, "speedKept"))
    lines.append(("the same: run on (m)",) + pick(rows, "landing", grass_low, "runOn"))
    lines.append(("an end-first landing (phi 90), grass: run on (m)",) +
                 pick(rows, "landing", lambda r: r["group"] == "grass" and r["params"].get("phi") == 90, "runOn"))
    lines.append(("broadside on a standing kubb: baton's rebound share",) + pick(rows, "broadside", lambda r: True, "batonBack"))
    lines.append(("Tyler's end-on case: kubb travel (m)",) + pick(rows, "endon", lambda r: True, "travel"))
    lines.append(("dominoes: second kubb toppled (share)",) + pick(rows, "domino", lambda r: True, "bToppled"))
    res = {}
    for label, o, lo, hi, n in lines:
        res[label] = {"ours": o, "mj": [lo, hi], "cases": n}
    for g in ("grass h 0.02", "grass h 0.04", "grass h 0.1", "snow h 0.04", "snow h 0.06"):
        t = th.get(g)
        if t:
            res["tip threshold J, " + g] = {"ours": t.get("mech", t.get("ours")), "mj": t.get("mj", t.get("ref")), "cases": 1}
    if "--json" in sys.argv:
        print(json.dumps(res))
        return
    for k, v in res.items():
        o = v["ours"]
        mj = v["mj"]
        if isinstance(mj, list):
            ms = "%.3f to %.3f" % (mj[0], mj[1]) if mj[0] is not None else "-"
        else:
            ms = str(mj)
        print("%-58s ours %s  MuJoCo %s  (%d cases)" % (k, "%.3f" % o if isinstance(o, (int, float)) else o, ms, v["cases"]))


if __name__ == "__main__":
    main()
