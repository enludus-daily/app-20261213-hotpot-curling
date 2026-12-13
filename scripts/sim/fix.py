import sys, json, pathlib
from multiprocessing import Pool
sys.path.insert(0, str(pathlib.Path(__file__).parent))
import stages as S

def work(args):
    i, attempt = args
    seed = 1000 + i * 37 + attempt * 1001
    st = S.make(i, seed); st["seed"] = seed
    stars, pts, plan = S.solve(st)
    if stars == 3:
        st["plan"] = plan; st["attempts"] = attempt + 1
        return st
    return None

if __name__ == "__main__":
    p = pathlib.Path(__file__).with_name("stages.json")
    out = json.loads(p.read_text())
    with Pool(4) as pool:
        for i in [k for k, s in enumerate(out) if s is None]:
            for res in pool.imap(work, [(i, a) for a in range(12, 60)]):
                if res:
                    out[i] = res; print("fixed", i, res["attempts"], flush=True); break
            else:
                print("still failed", i)
    p.write_text(json.dumps(out, ensure_ascii=False))
