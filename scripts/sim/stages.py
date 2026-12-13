"""30 皿と日替わりの皿を作り、自動の解き手で星 3 つが取れるかを確かめる。
取れた皿だけを使い、手順（解）を Swift のテストに書き出す。
python3 scripts/sim/stages.py [--daily N] [--write]"""
import json, math, random, sys, time, pathlib
import numpy as np
sys.path.insert(0, str(pathlib.Path(__file__).parent))
import physics as P

ROOT = pathlib.Path(__file__).resolve().parents[2]

NAMES = [
    ("はじめての寄せ鍋", "First Hot Pot"), ("肉だんご二つ", "Two Meatballs"), ("豆腐やわらか", "Soft Tofu Pot"),
    ("じゃまな肉だんご", "Meatball in the Way"), ("しいたけ登場", "Enter Shiitake"), ("ふちに注意", "Mind the Rim"),
    ("えびの曲がり道", "Shrimp Curve"), ("雪見鍋", "Snow-View Pot"), ("白菜ふたつ", "Double Cabbage"),
    ("四つの具", "Four of a Kind"), ("氷の柱", "Ice Pillar"), ("ねぎの行列", "Leek Parade"),
    ("きのこの森", "Mushroom Grove"), ("守りのしいたけ", "Shiitake Guard"), ("肉だんごで押す", "Meatball Push"),
    ("えびの二重奏", "Shrimp Duet"), ("豆腐ふたつ", "Twin Tofu"), ("もちが来た", "Here Comes Mochi"),
    ("二本の柱", "Twin Pillars"), ("小さな鍋", "Tiny Pot"), ("ちゃんこ三兄弟", "Sumo Stew Trio"),
    ("こげの帯", "Ring of Char"), ("えびとねぎ", "Shrimp & Leek"), ("もちつき鍋", "Mochi Pounding Pot"),
    ("曲げて入れる", "Curl It In"), ("満員の鍋", "Full House Pot"), ("氷の門", "Ice Gate"),
    ("しめの前に", "Before the Porridge"), ("鍋奉行の目", "The Pot Boss"), ("冬至の大鍋", "Solstice Grand Pot"),
]

POOL_AT = [(0, ["cabbage", "tofu", "meatball"]), (4, ["shiitake"]), (6, ["shrimp"]), (11, ["leek"]), (17, ["mochi"])]


def pool(i):
    out = []
    for at, ks in POOL_AT:
        if i >= at:
            out += ks
    return out


def make(i, seed, daily=False):
    rng = random.Random(seed)
    t = i / 29
    R = round(72 - 20 * t)
    cy = round(470 + 90 * t)
    off = round(rng.uniform(-1, 1) * 70 * t)
    cx = 180 + off
    cx = max(R + 8, min(360 - R - 8, cx))
    n = 3 + (i >= 8) + (i >= 20)
    pl = pool(i)
    # 新しく出た具は、その皿の注文に入れる
    newest = [ks for at, ks in POOL_AT if at == i]
    order = {}
    picks = (newest[0] if newest else []) + [rng.choice(pl) for _ in range(n)]
    for k in picks[:n]:
        order[k] = order.get(k, 0) + 1
    extras = 8 - n
    hand = []
    for k, c in order.items():
        hand += [k] * c
    for _ in range(extras):
        hand.append(rng.choice(pl))
    rng.shuffle(hand)
    strays = []
    nstray = 0 if i < 3 else (1 if i < 13 else 2)
    unordered = [k for k in pl if k not in order] or pl
    for s in range(nstray):
        k = rng.choice(unordered)
        if s == 0 and i >= 3:
            # 鍋の中のじゃまな具（はじき出す）
            a = rng.uniform(0, 2 * math.pi); rad = rng.uniform(0, 0.45) * R
            strays.append((k, round(cx + rad * math.cos(a)), round(cy + rad * math.sin(a))))
        else:
            # 鍋の手前の壁
            strays.append((k, round(cx + rng.uniform(-40, 40)), round(rng.uniform(260, cy - R - 30))))
    chunks = []
    nch = 0 if i < 10 else (1 if i < 18 else 2)
    for c in range(nch):
        side = rng.choice([-1, 1]) if c == 0 else -chunks[0][0] // abs(chunks[0][0] - 180 or 1)
        x = round(cx + side * rng.uniform(18, 55)) if c == 0 else round(cx - (chunks[0][0] - cx) * rng.uniform(0.6, 1.2))
        x = max(30, min(330, x))
        chunks.append((x, round(rng.uniform(230, cy - R - 40)), round(rng.uniform(15, 21))))
    return dict(id=i + 1, pot=(cx, cy, R), order=order, hand=hand, strays=strays, chunks=chunks)


# 解き手の格子
AIMS = np.linspace(-0.3, 0.3, 25)
POWERS = np.linspace(0.0, 1.0, 51)
SPINS = (-1.0, 1.0)
SWEEPS = (False, True)


def initial_bodies(st):
    b = [P.body(k, float(x), float(y)) for k, x, y in st["strays"]]
    b += [P.chunk(float(x), float(y), float(r)) for x, y, r in st["chunks"]]
    return b


def simulate(bodies, kind, aim, power, spin, sweep):
    """1 投（スカラー）。Swift のテストと同じ流れ"""
    tb = P.body(kind, *P.LAUNCH)
    bs = bodies + [tb]
    bt = P.Batch(bs, 1)
    vx, vy = P.throw_velocity(np.array([aim]), np.array([power]))
    k = len(bs) - 1
    bt.vx[:, k] = vx; bt.vy[:, k] = vy; bt.spin[:, k] = spin
    bt.run(k, np.array([sweep]))
    return state_from(bt, 0)


def state_from(bt, row):
    out = []
    for j in range(bt.B):
        if not bt.alive[row, j]:
            continue
        b = dict(x=float(bt.x[row, j]), y=float(bt.y[row, j]), r=float(bt.r[j]))
        if bt.fixed[j]:
            out.append(P.chunk(b["x"], b["y"], b["r"]))
        else:
            out.append(P.body(bt.kinds[j], b["x"], b["y"]))
    return out


def items_of(bodies):
    return [(b["kind"], b["x"], b["y"]) for b in bodies if b["kind"]]


def best_throw(bodies, hand, st):
    cand = []
    for kind in sorted(set(hand)):
        grid = [(a, p, s, w) for a in AIMS for p in POWERS for s in SPINS for w in SWEEPS]
        n = len(grid)
        tb = P.body(kind, *P.LAUNCH)
        bs = bodies + [tb]
        bt = P.Batch(bs, n)
        A = np.array([g[0] for g in grid]); Pw = np.array([g[1] for g in grid])
        vx, vy = P.throw_velocity(A, Pw)
        k = len(bs) - 1
        bt.vx[:, k] = vx; bt.vy[:, k] = vy; bt.spin[:, k] = np.array([g[2] for g in grid])
        bt.run(k, np.array([g[3] for g in grid]))
        cx, cy, R = st["pot"]
        for row in range(n):
            items = [(bt.kinds[j], bt.x[row, j], bt.y[row, j]) for j in range(bt.B) if bt.kinds[j] and bt.alive[row, j]]
            pts, comp, filled = P.score(items, st["pot"], st["order"])
            # 同点なら、中心に近いほう
            dsum = sum(math.hypot(x - cx, y - cy) for kk, x, y in items if kk in st["order"]) / R
            cand.append((pts + (100 if comp else 0) - 0.01 * dsum, kind) + grid[row])
    cand.sort(key=lambda c: -c[0])
    return cand[0]


def stars_of(pts, comp, filled, order):
    n = sum(order.values())
    mx = P.max_score(order)
    if comp and pts >= mx - n // 2:
        return 3
    if comp:
        return 2
    if filled * 2 >= n:
        return 1
    return 0


def solve(st, verbose=False):
    bodies = initial_bodies(st)
    hand = list(st["hand"])
    plan = []
    for _ in range(8):
        v, kind, a, p, s, w = best_throw(bodies, hand, st)
        bodies = simulate(bodies, kind, float(a), float(p), s, w)
        hand.remove(kind)
        plan.append((kind, float(a), float(p), int(s), bool(w)))
        pts, comp, filled = P.score(items_of(bodies), st["pot"], st["order"])
        if stars_of(pts, comp, filled, st["order"]) == 3 and comp:
            break
    pts, comp, filled = P.score(items_of(bodies), st["pot"], st["order"])
    return stars_of(pts, comp, filled, st["order"]), pts, plan


if __name__ == "__main__":
    t0 = time.time()
    st = make(0, 1000)
    print(st)
    print(solve(st), time.time() - t0)
