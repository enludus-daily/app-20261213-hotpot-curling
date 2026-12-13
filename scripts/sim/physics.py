"""なべカーリングの物理（App/Sources/Physics.swift と同じ式・同じ順番）。numpy で候補を並べて一度に動かす。"""
import numpy as np

W, H = 360.0, 640.0
LAUNCH = (180.0, 52.0)
DT = 1.0 / 60.0
CURL = 14.0
SWEEP_FRICTION = 0.86
SWEEP_CURL = 0.5
E = 0.85
E_FIXED = 0.6
WALL_E = 0.45
WALL_KEEP = 0.92
V_MIN, V_RANGE = 140.0, 200.0
MAX_T = 14.0

# 種類: r, m, mu, curl
KINDS = {
    "cabbage":  (15.0, 1.0, 60.0, 0.5),
    "tofu":     (14.0, 0.7, 80.0, 0.2),
    "meatball": (13.0, 1.6, 56.0, 0.35),
    "shrimp":   (13.0, 0.8, 62.0, 1.3),
    "shiitake": (14.0, 0.8, 70.0, 0.7),
    "leek":     (12.0, 0.9, 48.0, 0.5),
    "mochi":    (14.0, 1.2, 92.0, 0.3),
}
KIND_LIST = list(KINDS)


def throw_velocity(aim, power):
    """aim: 横の向き（-0.3〜0.3）、power: 0〜1"""
    v0 = V_MIN + V_RANGE * power
    n = np.sqrt(aim * aim + 1.0)
    return v0 * aim / n, v0 * 1.0 / n


class Batch:
    """N 個の候補 × B 個の具。fixed は氷のかたまり（動かない）"""

    def __init__(self, bodies, n):
        # bodies: list of dict(kind|None, x, y, r, fixed)
        B = len(bodies)
        self.n, self.B = n, B
        f = lambda v: np.full((n,), v, dtype=np.float64)
        self.x = np.stack([f(b["x"]) for b in bodies], 1) if B else np.zeros((n, 0))
        self.y = np.stack([f(b["y"]) for b in bodies], 1) if B else np.zeros((n, 0))
        self.vx = np.zeros((n, B)); self.vy = np.zeros((n, B))
        self.spin = np.zeros((n, B))
        self.alive = np.ones((n, B), dtype=bool)
        self.r = np.array([b["r"] for b in bodies], dtype=np.float64)
        self.m = np.array([b.get("m", 1.0) for b in bodies], dtype=np.float64)
        self.mu = np.array([b.get("mu", 0.0) for b in bodies], dtype=np.float64)
        self.curl = np.array([b.get("curl", 0.0) for b in bodies], dtype=np.float64)
        self.fixed = np.array([b.get("fixed", False) for b in bodies], dtype=bool)
        self.kinds = [b.get("kind") for b in bodies]

    def step(self, thrown, sweeping):
        """sweeping: (n,) bool"""
        x, y, vx, vy = self.x, self.y, self.vx, self.vy
        for i in range(self.B):
            if self.fixed[i]:
                continue
            sp = np.sqrt(vx[:, i] * vx[:, i] + vy[:, i] * vy[:, i])
            mv = (sp > 0) & self.alive[:, i]
            if not mv.any():
                continue
            sw = sweeping & mv if i == thrown else np.zeros_like(mv)
            spn = self.spin[:, i]
            cv = mv & (spn != 0)
            if cv.any():
                k = spn * self.curl[i] * CURL * np.where(sw, SWEEP_CURL, 1.0)
                spc = np.where(cv, sp, 1.0)
                dx = vx[:, i] / spc; dy = vy[:, i] / spc
                vx[:, i] = np.where(cv, vx[:, i] + dy * k * DT, vx[:, i])
                vy[:, i] = np.where(cv, vy[:, i] + (-dx) * k * DT, vy[:, i])
                sp = np.where(cv, np.sqrt(vx[:, i] * vx[:, i] + vy[:, i] * vy[:, i]), sp)
            dec = self.mu[i] * np.where(sw, SWEEP_FRICTION, 1.0) * DT
            stop = mv & (sp <= dec)
            go = mv & ~stop
            fct = np.where(go, (sp - dec) / np.where(go, sp, 1.0), 1.0)
            vx[:, i] = np.where(stop, 0.0, vx[:, i] * fct)
            vy[:, i] = np.where(stop, 0.0, vy[:, i] * fct)
            x[:, i] = np.where(mv, x[:, i] + vx[:, i] * DT, x[:, i])
            y[:, i] = np.where(mv, y[:, i] + vy[:, i] * DT, y[:, i])
            r = self.r[i]
            lo = mv & (x[:, i] < r)
            x[:, i] = np.where(lo, r, x[:, i]); vx[:, i] = np.where(lo, -vx[:, i] * WALL_E, vx[:, i]); vy[:, i] = np.where(lo, vy[:, i] * WALL_KEEP, vy[:, i])
            hi = mv & (x[:, i] > W - r)
            x[:, i] = np.where(hi, W - r, x[:, i]); vx[:, i] = np.where(hi, -vx[:, i] * WALL_E, vx[:, i]); vy[:, i] = np.where(hi, vy[:, i] * WALL_KEEP, vy[:, i])
            out = mv & ((y[:, i] > H + r) | (y[:, i] < -r))
            self.alive[:, i] &= ~out
            vx[:, i] = np.where(out, 0.0, vx[:, i]); vy[:, i] = np.where(out, 0.0, vy[:, i])
        for i in range(self.B):
            for j in range(i + 1, self.B):
                fi, fj = self.fixed[i], self.fixed[j]
                if fi and fj:
                    continue
                both = self.alive[:, i] & self.alive[:, j]
                dx = x[:, j] - x[:, i]; dy = y[:, j] - y[:, i]
                d2 = dx * dx + dy * dy
                rr = self.r[i] + self.r[j]
                hit = both & (d2 < rr * rr) & (d2 > 0)
                if not hit.any():
                    continue
                d = np.sqrt(np.where(hit, d2, 1.0))
                nx = dx / d; ny = dy / d
                rel = (vx[:, j] - vx[:, i]) * nx + (vy[:, j] - vy[:, i]) * ny
                if fi or fj:
                    # 動く側だけがはね返る（mv: 動く側の番号, sgn: 法線の向き）
                    mvb = j if fi else i
                    sgn = 1.0 if fi else -1.0
                    vn = (vx[:, mvb] * nx + vy[:, mvb] * ny) * sgn
                    app = hit & (vn < 0)
                    vx[:, mvb] = np.where(app, vx[:, mvb] - (1.0 + E_FIXED) * vn * nx * sgn, vx[:, mvb])
                    vy[:, mvb] = np.where(app, vy[:, mvb] - (1.0 + E_FIXED) * vn * ny * sgn, vy[:, mvb])
                    self.spin[:, mvb] = np.where(app, 0.0, self.spin[:, mvb])
                    ov = rr - d
                    x[:, mvb] = np.where(hit, x[:, mvb] + ov * nx * sgn, x[:, mvb])
                    y[:, mvb] = np.where(hit, y[:, mvb] + ov * ny * sgn, y[:, mvb])
                    continue
                invi = 1.0 / self.m[i]; invj = 1.0 / self.m[j]
                app = hit & (rel < 0)
                J = -(1.0 + E) * rel / (invi + invj)
                vx[:, i] = np.where(app, vx[:, i] - J * invi * nx, vx[:, i])
                vy[:, i] = np.where(app, vy[:, i] - J * invi * ny, vy[:, i])
                vx[:, j] = np.where(app, vx[:, j] + J * invj * nx, vx[:, j])
                vy[:, j] = np.where(app, vy[:, j] + J * invj * ny, vy[:, j])
                self.spin[:, i] = np.where(app, 0.0, self.spin[:, i])
                self.spin[:, j] = np.where(app, 0.0, self.spin[:, j])
                corr = (rr - d) / (invi + invj)
                x[:, i] = np.where(hit, x[:, i] - corr * invi * nx, x[:, i])
                y[:, i] = np.where(hit, y[:, i] - corr * invi * ny, y[:, i])
                x[:, j] = np.where(hit, x[:, j] + corr * invj * nx, x[:, j])
                y[:, j] = np.where(hit, y[:, j] + corr * invj * ny, y[:, j])

    def moving(self):
        return ((self.vx != 0) | (self.vy != 0)) & self.alive

    def run(self, thrown, sweep_all):
        t = 0.0
        while t < MAX_T:
            mv = self.moving()
            if not mv.any():
                break
            self.step(thrown, sweep_all)
            t += DT
        # 時間切れ：止める
        self.vx[:] = 0; self.vy[:] = 0


def body(kind, x, y):
    r, m, mu, curl = KINDS[kind]
    return dict(kind=kind, x=x, y=y, r=r, m=m, mu=mu, curl=curl, fixed=False)


def chunk(x, y, r):
    return dict(kind=None, x=x, y=y, r=r, m=1.0, mu=0.0, curl=0.0, fixed=True)


# --- 点数（App/Sources/Scoring.swift と同じ） ---
CENTER_ZONE = 0.4
MIDDLE_ZONE = 0.8
ORDER_BONUS = 4


def zone(dist, R):
    if dist > R:
        return None
    if dist <= R * CENTER_ZONE:
        return "center"
    if dist <= R * MIDDLE_ZONE:
        return "middle"
    return "rim"


def score(items, pot, order):
    """items: list of (kind, x, y)。pot: (cx, cy, R)。order: dict kind->count。
    返り値: (点, 注文がそろったか, 注文の具で鍋に入った数)"""
    cx, cy, R = pot
    inpot = []
    for kind, x, y in items:
        d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
        z = zone(d, R)
        if z is not None:
            inpot.append((d, kind, z))
    inpot.sort()  # 中心に近い順に注文に数える
    need = dict(order)
    pts = 0
    filled = 0
    for d, kind, z in inpot:
        if z == "rim":
            pts -= 1
            continue
        if need.get(kind, 0) > 0:
            need[kind] -= 1
            filled += 1
            pts += 3 if z == "center" else 2
        else:
            pts -= 1
    complete = all(v == 0 for v in need.values())
    if complete:
        pts += ORDER_BONUS
    return pts, complete, filled


def max_score(order):
    return sum(order.values()) * 3 + ORDER_BONUS


def stars(pts, complete, filled, order):
    total = sum(order.values())
    if complete and pts >= max_score(order) - total:  # 半分以上が中心
        return 3
    if complete:
        return 2
    if filled * 2 >= total:
        return 1
    return 0
