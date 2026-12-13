import sys, json, pathlib, time
from multiprocessing import Pool
sys.path.insert(0, str(pathlib.Path(__file__).parent))
import stages as S

def work(args):
    i, daily = args
    for attempt in range(12):
        seed = (5000 if daily else 1000) + i * 37 + attempt * 1001
        lvl = i if not daily else 6 + (i * 7) % 15
        st = S.make(lvl, seed)
        st["seed"] = seed
        stars, pts, plan = S.solve(st)
        if stars == 3:
            st["plan"] = plan; st["attempts"] = attempt + 1
            if daily: st["level"] = lvl
            return i, st
    return i, None

if __name__ == "__main__":
    daily = "--daily" in sys.argv
    n = int(sys.argv[sys.argv.index("--daily") + 1]) if daily else 30
    t0 = time.time()
    with Pool(4) as p:
        res = sorted(p.map(work, [(i, daily) for i in range(n)]), key=lambda r: r[0])
    out = [r[1] for r in res]
    bad = [i for i, s in out and enumerate(out) if s is None]
    print("failed:", bad, "time", round(time.time() - t0))
    name = "daily.json" if daily else "stages.json"
    pathlib.Path(__file__).with_name(name).write_text(json.dumps(out, ensure_ascii=False))
    for s in out:
        if s: print(s["id"] if not daily else s["level"], s["pot"], s["order"], len(s["strays"]), len(s["chunks"]), "throws", len(s["plan"]), "att", s["attempts"])
