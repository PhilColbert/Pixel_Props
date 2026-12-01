#!/usr/bin/env python3
"""Minimal reader for the Gerber subset spoke.py writes (rect/circle apertures,
D01/D02/D03, G36/G37 regions, LPD/LPC). Draws the layers so the files
themselves are checked, not the model they came from."""
import re, sys, os
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle, Polygon
from matplotlib.collections import LineCollection

def read(path):
    aps, cur, x, y, dark = {}, None, 0, 0, True
    rects, lines, polys = [], [], []
    region, pts = False, []
    for raw in open(path).read().replace("\n", "").split("*"):
        s = raw.strip("%")
        if not s: continue
        m = re.match(r"ADD(\d+)([RC]),([\d.]+)(?:X([\d.]+))?", s)
        if m: aps[int(m.group(1))] = (m.group(2), float(m.group(3)), float(m.group(4) or 0)); continue
        if s == "LPD": dark = True; continue
        if s == "LPC": dark = False; continue
        if s == "G36": region, pts = True, []; continue
        if s == "G37": region = False; polys.append((pts, dark)); continue
        m = re.match(r"^D(\d+)$", s)
        if m and int(m.group(1)) >= 10: cur = int(m.group(1)); continue
        m = re.match(r"X(-?\d+)Y(-?\d+)D0([123])", s)
        if m:
            nx, ny, op = int(m.group(1))/1e6, int(m.group(2))/1e6, m.group(3)
            if region:
                pts.append((nx, ny))
            elif op == "1":
                lines.append(((x, y), (nx, ny), aps[cur][1]))
            elif op == "3":
                t, w, h = aps[cur]; rects.append((nx, ny, w, h))
            x, y = nx, ny
    return rects, lines, polys

def draw(ax, path, color, lw_scale):
    rects, lines, polys = read(path)
    for cx, cy, w, h in rects:
        ax.add_patch(Rectangle((cx-w/2, cy-h/2), w, h, color=color, lw=0))
    import math
    from matplotlib.patches import Circle
    for a, b, w in lines:
        dx, dy = b[0]-a[0], b[1]-a[1]; L = math.hypot(dx, dy) or 1e-9
        nx, ny = -dy/L*w/2, dx/L*w/2
        ax.add_patch(Polygon([(a[0]+nx,a[1]+ny),(b[0]+nx,b[1]+ny),(b[0]-nx,b[1]-ny),(a[0]-nx,a[1]-ny)], color=color, lw=0))
        ax.add_patch(Circle(a, w/2, color=color, lw=0)); ax.add_patch(Circle(b, w/2, color=color, lw=0))
    for pts, dark in polys:
        ax.add_patch(Polygon(pts, closed=True, color=color if dark else "#1b5e20", lw=0))
    return len(rects), len(lines), len(polys)

if __name__ == "__main__":
    gdir, out, x0, x1 = sys.argv[1], sys.argv[2], float(sys.argv[3]), float(sys.argv[4])
    name = "dragon-2020-spoke"
    W = x1 - x0
    fig, ax = plt.subplots(figsize=(min(40, max(8, W*0.75)), 4.0), dpi=110)
    ax.set_facecolor("#1b5e20")
    ppm = fig.dpi * fig.get_size_inches()[0] / W * 0.72   # points per mm (approx, for track widths)
    stats = {}
    stats['cu'] = draw(ax, f"{gdir}/{name}-F_Cu.gtl", "#c8a040", ppm)
    stats['mask'] = draw(ax, f"{gdir}/{name}-F_Mask.gts", "#e8e8e8", ppm)
    stats['silk'] = draw(ax, f"{gdir}/{name}-F_Silkscreen.gto", "white", ppm)
    _, edge, _ = read(f"{gdir}/{name}-Edge_Cuts.gm1")
    for a, b, w in edge: ax.plot([a[0], b[0]], [a[1], b[1]], color="yellow", lw=1)
    ax.set_xlim(x0, x1); ax.set_ylim(-0.5, 8.5); ax.set_aspect("equal")
    ax.set_xlabel("mm from hub end"); ax.set_title(f"{name}: copper (gold), exposed pads (light grey), silkscreen (white), outline (yellow)")
    fig.tight_layout(); fig.savefig(out)
    print(out, stats)
