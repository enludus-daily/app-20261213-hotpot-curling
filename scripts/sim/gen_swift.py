"""stages.json・daily.json から App/Sources/DishData.swift と Tests/Solutions.swift を書く"""
import json, pathlib, sys
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from stages import NAMES
here = pathlib.Path(__file__).parent
root = here.parents[1]
stages = json.loads((here / "stages.json").read_text())
daily = json.loads((here / "daily.json").read_text())
assert all(stages) and len(stages) == 30
daily = [d for d in daily if d]
JA = {"cabbage": "白菜", "tofu": "豆腐", "meatball": "肉だんご", "shrimp": "えび", "shiitake": "しいたけ", "leek": "ねぎ", "mochi": "もち"}
EN = {"cabbage": "Cabbage", "tofu": "Tofu", "meatball": "Meatball", "shrimp": "Shrimp", "shiitake": "Shiitake", "leek": "Leek", "mochi": "Mochi"}

def dish(i, s, ja, en):
    order = ", ".join(f".{k}: {v}" for k, v in s["order"].items())
    hand = ", ".join("." + k for k in s["hand"])
    strays = ", ".join(f"(.{k}, {x}, {y})" for k, x, y in s["strays"])
    chunks = ", ".join(f"({x}, {y}, {r})" for x, y, r in s["chunks"])
    cx, cy, R = s["pot"]
    return (f'        Dish(id: {i}, nameJA: "{ja}", nameEN: "{en}", pot: Pot(x: {cx}, y: {cy}, r: {R}),\n'
            f'             order: [{order}], hand: [{hand}],\n'
            f'             strays: [{strays}], chunks: [{chunks}]),\n')

out = ["// scripts/sim/gen_swift.py が書いた（手で直さない）。どの皿も、自動の解き手で星 3 つが取れることを確かめてある\n",
       "enum DishData {\n", "    static let dishes: [Dish] = [\n"]
for i, s in enumerate(stages):
    out.append(dish(i + 1, s, *NAMES[i]))
out += ["    ]\n\n", "    /// 今夜の一皿（日ごとに順に回る）\n", "    static let daily: [Dish] = [\n"]
for k, s in enumerate(daily):
    ks = list(s["order"])
    ja = "と".join(JA[x] for x in ks[:2]) + "の鍋"
    en = " & ".join(EN[x] for x in ks[:2]) + " Pot"
    out.append(dish(1000 + k, s, ja, en))
out += ["    ]\n", "}\n"]
(root / "App/Sources/DishData.swift").write_text("".join(out))

t = ["// scripts/sim/gen_swift.py が書いた。自動の解き手（scripts/sim/stages.py）が見つけた、星 3 つの投げ方\n",
     "@testable import HotPotCurling\n\n",
     "struct Shot { let kind: Kind; let aim: Double; let power: Double; let spin: Double; let sweep: Bool }\n\n",
     "enum Solutions {\n", "    static let stages: [Int: [Shot]] = [\n"]
for i, s in enumerate(stages):
    shots = ", ".join(f"Shot(kind: .{k}, aim: {a!r}, power: {p!r}, spin: {sp}, sweep: {str(w).lower()})" for k, a, p, sp, w in s["plan"])
    t.append(f"        {i + 1}: [{shots}],\n")
t += ["    ]\n", "}\n"]
(root / "Tests/Solutions.swift").write_text("".join(t))
print("dishes", len(stages), "daily", len(daily))
