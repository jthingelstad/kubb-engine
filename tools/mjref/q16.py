"""Kubb on kubb, the rows behind docs/reference/QUESTIONS.md Q16's third cause, from a
column run (export.lua <dir> --cases column, ours.lua, mjsim.py --variants ...): per
throw, a touching column of three struck clean by a baton (kubbs felled behind the front
one), a touching column of six (the share toppled) and the fence of four across the throw,
2 mm apart (the share toppled and the kubbs felled a throw), in ours ("mech" and "game")
and in each MuJoCo variant.

  python3 tools/mjref/q16.py build/mjcol [--json]
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from compare import Trace, load, toppled  # noqa: E402

ORDER = ["mech", "game", "ref", "dt2", "stiff", "soft", "hard"]
ROWS = [
    ("line of three touching, struck clean: felled behind the front", "col3-0 baton", "behind"),
    ("column of six touching, baton: share toppled", "col6-0 baton", "share"),
    ("column of six 2 mm, baton: share toppled", "col6-0.002 baton", "share"),
    ("fence of four across the throw: share toppled", "fence4", "share"),
    ("fence of four across the throw: felled a throw", "fence4", "count"),
]


def main():
    out = sys.argv[1]
    P = json.load(open(os.path.join(out, "params.json")))
    cases = json.load(open(os.path.join(out, "cases.json")))
    ours = load(os.path.join(out, "ours.jsonl"), "mode")
    mj = load(os.path.join(out, "mj.jsonl"), "variant")
    have = {v for (_, v) in mj} | {m for (_, m) in ours}
    cols = [c for c in ORDER if c in have]
    K = P["kinds"]["kubb"]
    res = {}
    for label, prefix, what in ROWS:
        res[label] = {}
        for col in cols:
            n = down = behind = size = 0
            for c in cases:
                if not c["id"].startswith("col-") or not c["group"].startswith(prefix):
                    continue
                rec = ours.get((c["id"], col)) or mj.get((c["id"], col))
                if rec is None or "error" in rec:
                    continue
                tr = Trace(rec, P)
                ids = rec["ids"]
                field = c["extra"]["field"]
                fell = [toppled(tr.body(ids.index(f)), K) for f in field]
                n += 1
                size += len(field)
                down += sum(fell)
                behind += sum(fell[1:])
            if n == 0:
                continue
            v = {"behind": behind / n, "share": down / size, "count": down / n}[what]
            res[label][col] = v
    if "--json" in sys.argv:
        print(json.dumps(res))
        return
    print("%-62s %s" % ("row", "  ".join("%6s" % c for c in cols)))
    for label, _, what in ROWS:
        print("%-62s %s" % (label, "  ".join("%6.2f" % res[label][c] if c in res[label] else "     -" for c in cols)))


if __name__ == "__main__":
    main()
