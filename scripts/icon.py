"""アイコン：夜の紺の地に、白く光る氷の卓と、奥の黒い土鍋（だしの黄金）、すべってくる肉だんご。python3 scripts/icon.py"""
from PIL import Image, ImageDraw, ImageFilter
import math, pathlib
S = 1024 * 2
img = Image.new("RGB", (S, S), (10, 17, 29))
d = ImageDraw.Draw(img)
# 地のあたたかさ
glow = Image.new("RGB", (S, S), (0, 0, 0))
gd = ImageDraw.Draw(glow)
gd.ellipse([S*0.15, S*0.0, S*0.85, S*0.6], fill=(120, 85, 30))
glow = glow.filter(ImageFilter.GaussianBlur(S*0.12))
img = Image.blend(img, Image.composite(glow, img, Image.new("L", (S, S), 255)), 0.45)
d = ImageDraw.Draw(img)
# 氷の卓（奥に向かって細くなる）
lane = [(S*0.30, S*0.12), (S*0.70, S*0.12), (S*0.98, S*1.0), (S*0.02, S*1.0)]
d.polygon(lane, fill=(222, 240, 250))
d.line([lane[0], lane[3]], fill=(92, 157, 199), width=int(S*0.012))
d.line([lane[1], lane[2]], fill=(92, 157, 199), width=int(S*0.012))
d.line([(S*0.5, S*0.12), (S*0.5, S*1.0)], fill=(160, 200, 225), width=int(S*0.006))
for y in [0.8]:
    w = 0.30 + (0.98 - 0.70) * (y - 0.12) / 0.88
    d.line([(S*(0.5-w+0.2), S*y), (S*(0.5+w-0.2), S*y)], fill=(92, 157, 199), width=int(S*0.008))
# 土鍋（楕円）
cx, cy, rx, ry = S*0.5, S*0.36, S*0.30, S*0.19
d.ellipse([cx-rx*1.18+S*0.01, cy-ry*1.18+S*0.03, cx+rx*1.18+S*0.01, cy+ry*1.18+S*0.03], fill=(120, 150, 170))
d.ellipse([cx-rx*1.18, cy-ry*1.18, cx+rx*1.18, cy+ry*1.18], fill=(29, 27, 32))
d.ellipse([cx-rx*1.12, cy-ry*1.14, cx+rx*1.1, cy+ry*1.0], outline=(70, 64, 78), width=int(S*0.01))
d.ellipse([cx-rx, cy-ry, cx+rx, cy+ry], fill=(196, 138, 42))
d.ellipse([cx-rx*0.8, cy-ry*0.8, cx+rx*0.8, cy+ry*0.8], fill=(233, 185, 73))
d.ellipse([cx-rx*0.4, cy-ry*0.4, cx+rx*0.4, cy+ry*0.4], fill=(248, 222, 149))
# 鍋の中の白菜と豆腐
d.rounded_rectangle([cx+rx*0.25, cy-ry*0.55, cx+rx*0.55, cy-ry*0.05], radius=int(S*0.015), fill=(252, 250, 242))
d.ellipse([cx-rx*0.6, cy-ry*0.2, cx-rx*0.25, cy+ry*0.35], fill=(243, 245, 220), outline=(125, 180, 81), width=int(S*0.012))
# 湯気
for k in range(3):
    x0 = cx + (k-1)*rx*0.45
    pts = [(x0 + math.sin(t*0.9 + k)*S*0.018, cy - ry*0.3 - t*S*0.03) for t in range(9)]
    d.line(pts, fill=(255, 255, 255), width=int(S*0.022), joint="curve")
# すべってくる肉だんご
mx, my, mr = S*0.5, S*0.78, S*0.085
d.ellipse([mx-mr*1.05, my-mr*0.75, mx+mr*1.05, my+mr*1.2], fill=(150, 185, 205))
d.ellipse([mx-mr, my-mr, mx+mr, my+mr], fill=(140, 82, 48))
d.ellipse([mx-mr*0.55, my-mr*0.6, mx-mr*0.05, my-mr*0.25], fill=(190, 130, 90))
for dx, dy in [(0.3, 0.2), (-0.35, 0.35), (0.1, -0.45), (0.5, -0.2)]:
    d.ellipse([mx+mr*dx-mr*0.1, my+mr*dy-mr*0.1, mx+mr*dx+mr*0.1, my+mr*dy+mr*0.1], fill=(78, 41, 21))
# すべった跡
for k in [-1, 1]:
    d.line([(mx + k*mr*0.5, my + mr*1.25), (mx + k*mr*0.5, S*1.0)], fill=(190, 220, 236), width=int(S*0.012))
img = img.resize((1024, 1024), Image.LANCZOS)
out = pathlib.Path(__file__).resolve().parents[1] / "App/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
img.save(out)
print("wrote", out)
