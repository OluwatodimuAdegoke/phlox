"""Makes Phlox's launcher icon from the design's full-size AppIcon: a graph
of grey dots on thin lines, a tangerine centre, and a dotted thread (dash 2,
gap 4, round caps) along M30 34 C50 20,70 22,80 32 S70 70,54 52 S24 70,32 76.
Android vectors can't dash, so each dash is worked out here."""
import math, sys
from PIL import Image, ImageDraw

RES = sys.argv[1]
SCALE = 0.9  # keeps the outer dots inside round launcher masks

def cubic(p0, p1, p2, p3, t):
    u = 1 - t
    return tuple(u*u*u*a + 3*u*u*t*b + 3*u*t*t*c + t*t*t*d for a, b, c, d in zip(p0, p1, p2, p3))

def refl(p, about):
    return (2*about[0] - p[0], 2*about[1] - p[1])

segs = [((30, 34), (50, 20), (70, 22), (80, 32))]
segs.append((segs[-1][3], refl(segs[-1][2], segs[-1][3]), (70, 70), (54, 52)))
segs.append((segs[-1][3], refl(segs[-1][2], segs[-1][3]), (24, 70), (32, 76)))

pts = []
for s in segs:
    for i in range(2000):
        pts.append(cubic(*s, i / 2000))
pts.append(segs[-1][3])
# Walk the curve by length: 2 on, 4 off.
dashes, cur, acc, on, period = [], None, 0.0, True, [2.0, 4.0]
left = period[0]
cur = [pts[0]]
for a, b in zip(pts, pts[1:]):
    d = math.dist(a, b)
    while d > 0:
        step = min(d, left)
        f = step / math.dist(a, b) if math.dist(a, b) else 0
        p = (a[0] + (b[0]-a[0]) * f, a[1] + (b[1]-a[1]) * f)
        if on: cur.append(p)
        a, d, left = p, d - step, left - step
        if left <= 1e-9:
            if on: dashes.append(cur)
            on = not on
            left = period[0] if on else period[1]
            cur = [a]
if on and len(cur) > 1: dashes.append(cur)

def dash_path():
    return " ".join("M%.2f,%.2f L%.2f,%.2f" % (d[0][0], d[0][1], d[-1][0], d[-1][1]) for d in dashes)

LINES = "M54,52 L30,34 M54,52 L80,32 M54,52 L32,76 M54,52 L78,74"
def circle(cx, cy, r):
    return f"M{cx},{cy}m-{r},0a{r},{r} 0,1 1,{2*r},0a{r},{r} 0,1 1,-{2*r},0"
DOTS = " ".join(circle(*c) for c in [(30, 34, 4.5), (80, 32, 4.5), (32, 76, 5.5), (78, 74, 4.5)])
CENTRE = circle(54, 52, 10)

def vector(comment, lines, dots, thread, centre, line_w):
    return f'''<?xml version="1.0" encoding="utf-8"?>
<!-- {comment}
     Made by tools/make_icon.py from the design's full-size icon. -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="108"
    android:viewportHeight="108">
    <group
        android:pivotX="54"
        android:pivotY="54"
        android:scaleX="{SCALE}"
        android:scaleY="{SCALE}">
        <path
            android:pathData="{LINES}"
            android:strokeWidth="{line_w}"
            android:strokeColor="{lines}" />
        <path
            android:pathData="{dash_path()}"
            android:strokeWidth="2"
            android:strokeLineCap="round"
            android:strokeColor="{thread}" />
        <path
            android:fillColor="{dots}"
            android:pathData="{DOTS}" />
        <path
            android:fillColor="{centre}"
            android:pathData="{CENTRE}" />
    </group>
</vector>
'''

open(f"{RES}/drawable/ic_launcher_foreground.xml", "w").write(vector(
    "Phlox's icon: a small graph of photos, its centre in tangerine, and the\n     dotted thread through them. Shrunk to 90% around the centre so the outer\n     dots stay inside round launcher masks.",
    "#55575E", "#8B8D94", "#E3E3E0", "#FF7A45", 1.6))
open(f"{RES}/drawable/ic_launcher_monochrome.xml", "w").write(vector(
    "For Android's themed icons and the notification icon: one colour, tinted\n     by the launcher.",
    "#FFFFFFFF", "#FFFFFFFF", "#FFFFFFFF", "#FFFFFFFF", 2.2))

# Old-style PNG icons (before Android 8): the rounded square as designed.
for folder, px in [("mdpi", 48), ("hdpi", 72), ("xhdpi", 96), ("xxhdpi", 144), ("xxxhdpi", 192)]:
    k = 8 * px / 108
    big = Image.new("RGBA", (px * 8, px * 8), (0, 0, 0, 0))
    g = ImageDraw.Draw(big)
    g.rounded_rectangle([0, 0, px * 8 - 1, px * 8 - 1], radius=30 * k, fill="#121212")
    P = lambda x, y: (x * k, y * k)
    for x, y in [(30, 34), (80, 32), (32, 76), (78, 74)]:
        g.line([P(54, 52), P(x, y)], fill="#55575E", width=max(1, round(1.6 * k)))
    for d in dashes:
        a, b = P(*d[0]), P(*d[-1])
        g.line([a, b], fill="#E3E3E0", width=round(2 * k))
        for c in (a, b):
            g.ellipse([c[0] - k, c[1] - k, c[0] + k, c[1] + k], fill="#E3E3E0")
    for x, y, r in [(30, 34, 4.5), (80, 32, 4.5), (32, 76, 5.5), (78, 74, 4.5), (54, 52, 10)]:
        g.ellipse([(x - r) * k, (y - r) * k, (x + r) * k, (y + r) * k], fill="#FF7A45" if r == 10 else "#8B8D94")
    big.resize((px, px), Image.LANCZOS).save(f"{RES}/mipmap-{folder}/ic_launcher.png")
    if px == 192:
        big.resize((512, 512), Image.LANCZOS).save(sys.argv[2])
print(len(dashes), "dashes")
