"""遊びの緊張の数字：みがくと伸びる割合、鍋に入る強さの幅、ねらいがぶれたときに外す割合"""
import sys, json, random, pathlib
import numpy as np
sys.path.insert(0, str(pathlib.Path(__file__).parent))
import physics as P, stages as S

def one(kind, aim, power, spin, sweep, bodies=()):
    st = S.simulate(list(bodies), kind, aim, power, spin, sweep)
    return st[-1]

print("sweep stretch (straight-ish travel distance)")
for k in P.KINDS:
    a = one(k, 0.0, 0.4, 1, False); b = one(k, 0.0, 0.4, 1, True)
    da = a["y"] - P.LAUNCH[1]; db = b["y"] - P.LAUNCH[1]
    print(f"  {k:9s} {da:6.1f} -> {db:6.1f}  +{(db/da-1)*100:.1f}%")

stg = json.loads((pathlib.Path(__file__).with_name("stages.json")).read_text())
def window(st, kind):
    pot = st["pot"]; cx, cy, R = pot
    ps = np.linspace(0, 1, 101); aims = np.linspace(-0.3, 0.3, 61)
    hits = 0
    for p in ps:
        grid=[(a,s) for a in aims for s in (-1.0,1.0)]
        bt = P.Batch([P.body(kind,*P.LAUNCH)], len(grid))
        A=np.array([g[0] for g in grid]); vx,vy=P.throw_velocity(A, np.full(len(grid),p))
        bt.vx[:,0]=vx; bt.vy[:,0]=vy; bt.spin[:,0]=[g[1] for g in grid]
        bt.run(0, np.zeros(len(grid),dtype=bool))
        d=np.hypot(bt.x[:,0]-cx, bt.y[:,0]-cy)
        if ((d<=R*P.MIDDLE_ZONE)&bt.alive[:,0]).any(): hits+=1
    return hits/len(ps)
for i in [0, 9, 19, 29]:
    print("power window stage", i+1, {k: round(window(stg[i], k),2) for k in ["cabbage","tofu","meatball"]})

# ぶれ：ねらいの解から 強さ σ0.04・向き σ0.015 ぶれたとき、1 投目を外す割合
rng = random.Random(3)
for i in [0, 9, 19, 29]:
    st = stg[i]; k,a,p,s,w = st["plan"][0]
    bodies = S.initial_bodies(st)
    miss=0; N=150
    for _ in range(N):
        b = S.simulate(bodies, k, a + rng.gauss(0,0.015), min(1,max(0,p + rng.gauss(0,0.04))), s, w)
        pts, comp, filled = P.score(S.items_of(b), st["pot"], st["order"])
        if filled == 0: miss+=1
    print("miss rate first throw stage", i+1, round(miss/N,2))
