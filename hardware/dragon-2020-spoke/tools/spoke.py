#!/usr/bin/env python3
"""Pixel Dragon 2020 spoke board generator.

Writes, from one geometry model:
  KiCad project (.kicad_pro, .kicad_pcb) + footprint library
  Gerbers for JLCPCB (top copper, top mask, top paste, top silk, outline)
  JLCPCB BOM and CPL (pick and place) files
  A clearance check report

Coordinates in the model: mm, origin at the board's bottom-left corner,
x along the spoke (hub end at x=0), y up.  KiCad uses y down, so it is
flipped when the .kicad_pcb is written.
"""
import math, os, sys, uuid, csv, zipfile, json, datetime

OUT = sys.argv[1] if len(sys.argv) > 1 else "out"

# ---------------------------------------------------------------- settings
N_LEDS      = 72        # LEDs per spoke
PITCH       = 2.5       # mm between LED centres (2.0 mm body + 0.4 mm gap + pad overhang)
BOARD_W     = 8.0       # board width, mm
EDGE_CLR    = 0.4       # copper to board edge (JLCPCB aluminium: >= 0.4)
LED1_X      = 9.0       # centre of LED 1 from the hub end
END_MARGIN  = 0.95      # last LED pad edge to board end
RAIL_INNER  = 1.30      # rail inner edge, distance from centre line
SIG_W       = 0.25      # data / clock track width
GND_W       = 0.25      # per-LED ground track (runs under the LED body)
VCC_W       = 0.35      # per-LED 5V stub
MIN_CLR     = 0.15      # clearance checked between different nets

# LED land pattern: Led-Color APA102-2020 SuperLED, LCSC C22439302 footprint
# (EasyEDA "LED-SMD_6P-L2.0-W2.0-APA102-2020-SUPERLED"), checked against the
# datasheet top view: inputs on the left, outputs on the right.
# (x, y) are KiCad-style local coords (y DOWN), so pin 1 is top-left.
PAD_W, PAD_H = 0.6, 0.4
LED_PADS = [  # num, name, x, y_down
    ("1", "SDI", -0.75, -0.85),
    ("2", "CKI", -0.75,  0.00),
    ("3", "GND", -0.75,  0.85),
    ("4", "VCC",  0.75,  0.85),
    ("5", "CKO",  0.75,  0.00),
    ("6", "SDO",  0.75, -0.85),
]
LCSC_PART = "C22439302"
MPN = "APA102-2020 SuperLED"

YC = BOARD_W / 2                     # LED centre line
BOARD_L = round(LED1_X + PITCH * (N_LEDS - 1) + 1.05 + END_MARGIN, 2)

def led_x(i):            # i = 1..N
    return LED1_X + PITCH * (i - 1)

def pad_xy(i, name):     # model coords (y up)
    for num, nm, px, py in LED_PADS:
        if nm == name:
            return (led_x(i) + px, YC - py)
    raise KeyError(name)

# ---------------------------------------------------------------- nets
nets = ["", "GND", "+5V", "DI", "CI"]
def net_id(name):
    if name not in nets:
        nets.append(name)
    return nets.index(name)

def led_pad_net(i, name):
    if name == "GND": return "GND"
    if name == "VCC": return "+5V"
    if name == "SDI": return "DI" if i == 1 else f"DAT{i-1}"
    if name == "CKI": return "CI" if i == 1 else f"CLK{i-1}"
    if name == "SDO": return f"DAT{i}" if i < N_LEDS else "DO_END"
    if name == "CKO": return f"CLK{i}" if i < N_LEDS else "CO_END"

# ---------------------------------------------------------------- geometry
# pads: dict(kind='rect', cx, cy, w, h, net, paste, mask, ref, num)
# tracks: dict(x1,y1,x2,y2,w,net)
pads, tracks, texts = [], [], []

# LEDs
for i in range(1, N_LEDS + 1):
    for num, nm, px, py in LED_PADS:
        x, y = pad_xy(i, nm)
        pads.append(dict(cx=x, cy=y, w=PAD_W, h=PAD_H, net=led_pad_net(i, nm),
                         paste=True, ref=f"D{i}", num=num))

# Rails (wide tracks), GND along the top edge, +5V along the bottom edge
rail_top = (YC + RAIL_INNER, BOARD_W - EDGE_CLR)
rail_bot = (EDGE_CLR, YC - RAIL_INNER)
rw = rail_top[1] - rail_top[0]
r = rw / 2
xa, xb = EDGE_CLR + r, BOARD_L - EDGE_CLR - r
tracks.append(dict(x1=xa, y1=(rail_top[0]+rail_top[1])/2, x2=xb, y2=(rail_top[0]+rail_top[1])/2, w=rw, net="GND"))
tracks.append(dict(x1=xa, y1=(rail_bot[0]+rail_bot[1])/2, x2=xb, y2=(rail_bot[0]+rail_bot[1])/2, w=rw, net="+5V"))

# Wire pads at the hub end (hand soldered: no paste)
WP_X0, WP_X1 = EDGE_CLR + 0.2, 4.6
pads.append(dict(cx=(WP_X0+WP_X1)/2, cy=sum(rail_top)/2, w=WP_X1-WP_X0, h=rw, net="GND", paste=False, ref="J1", num="1"))
pads.append(dict(cx=(WP_X0+WP_X1)/2, cy=sum(rail_bot)/2, w=WP_X1-WP_X0, h=rw, net="+5V", paste=False, ref="J1", num="2"))
SP_X1 = 3.6
pads.append(dict(cx=(WP_X0+SP_X1)/2, cy=YC + 0.65, w=SP_X1-WP_X0, h=0.8, net="DI", paste=False, ref="J1", num="3"))
pads.append(dict(cx=(WP_X0+SP_X1)/2, cy=YC - 0.65, w=SP_X1-WP_X0, h=0.8, net="CI", paste=False, ref="J1", num="4"))

# Data and clock in, from the wire pads to LED 1
sdi = pad_xy(1, "SDI"); cki = pad_xy(1, "CKI")
for path, net in (([(SP_X1-0.2, YC+0.65), (7.0, YC+0.65), (7.6, sdi[1]), sdi], "DI"),
                  ([(SP_X1-0.2, YC-0.65), (7.0, YC-0.65), (7.6, cki[1]), cki], "CI")):
    for a, b in zip(path, path[1:]):
        tracks.append(dict(x1=a[0], y1=a[1], x2=b[0], y2=b[1], w=SIG_W, net=net))

# LED to LED links, and each LED's power connections
for i in range(1, N_LEDS + 1):
    xc = led_x(i)
    if i < N_LEDS:
        for o, n in (("SDO", "SDI"), ("CKO", "CKI")):
            a, b = pad_xy(i, o), pad_xy(i + 1, n)
            tracks.append(dict(x1=a[0], y1=a[1], x2=b[0], y2=b[1], w=SIG_W, net=led_pad_net(i, o)))
    g = pad_xy(i, "GND")      # bottom-left pad -> centre gap -> up to GND rail
    tracks.append(dict(x1=g[0], y1=g[1], x2=xc, y2=g[1], w=GND_W, net="GND"))
    tracks.append(dict(x1=xc, y1=g[1], x2=xc, y2=rail_top[0] + 0.6, w=GND_W, net="GND"))
    v = pad_xy(i, "VCC")      # bottom-right pad -> straight down to 5V rail
    tracks.append(dict(x1=v[0], y1=v[1], x2=v[0], y2=rail_bot[1] - 0.6, w=VCC_W, net="+5V"))

# Silkscreen text (model coords, height mm)
texts += [
    dict(s="GND", x=5.0, y=sum(rail_top)/2, h=1.0),
    dict(s="+5V", x=5.0, y=sum(rail_bot)/2, h=1.0),
    dict(s="D",   x=4.0, y=YC + 0.65, h=0.9),
    dict(s="C",   x=4.0, y=YC - 0.65, h=0.9),
    dict(s="PIXEL DRAGON 2020 V1  72x APA102-2020", x=30.0, y=sum(rail_top)/2, h=1.0),
    dict(s=">>> LED 1 AT HUB END >>>", x=110.0, y=sum(rail_bot)/2, h=1.0),
]

# ---------------------------------------------------------------- clearance check
def seg_seg_dist(p1, p2, q1, q2):
    def d_pt_seg(p, a, b):
        ax, ay = a; bx, by = b; px, py = p
        dx, dy = bx-ax, by-ay
        L = dx*dx + dy*dy
        t = 0 if L == 0 else max(0, min(1, ((px-ax)*dx + (py-ay)*dy) / L))
        return math.hypot(px-(ax+t*dx), py-(ay+t*dy))
    def inter(a, b, c, d):
        def ccw(p, q, r): return (r[1]-p[1])*(q[0]-p[0]) - (q[1]-p[1])*(r[0]-p[0])
        d1, d2, d3, d4 = ccw(c, d, a), ccw(c, d, b), ccw(a, b, c), ccw(a, b, d)
        return (d1*d2 < 0) and (d3*d4 < 0)
    if inter(p1, p2, q1, q2): return 0.0
    return min(d_pt_seg(p1, q1, q2), d_pt_seg(p2, q1, q2), d_pt_seg(q1, p1, p2), d_pt_seg(q2, p1, p2))

def rect_edges(p):
    x0, x1 = p['cx']-p['w']/2, p['cx']+p['w']/2
    y0, y1 = p['cy']-p['h']/2, p['cy']+p['h']/2
    c = [(x0,y0),(x1,y0),(x1,y1),(x0,y1)]
    return c, list(zip(c, c[1:]+c[:1])), (x0,y0,x1,y1)

def inside(pt, box):
    return box[0] <= pt[0] <= box[2] and box[1] <= pt[1] <= box[3]

def dist(a, b):
    """Edge-to-edge copper distance between two shapes (0 if touching)."""
    if 'w' in a and 'cx' in a and 'cx' in b:   # rect-rect
        _, ea, ba = rect_edges(a); _, eb, bb = rect_edges(b)
        if ba[0] <= bb[2] and bb[0] <= ba[2] and ba[1] <= bb[3] and bb[1] <= ba[3]: return 0.0
        return min(seg_seg_dist(p, q, r, s) for p, q in ea for r, s in eb)
    if 'cx' in a: a, b = b, a
    if 'cx' in b:                               # track-rect
        _, eb, bb = rect_edges(b)
        s = ((a['x1'],a['y1']),(a['x2'],a['y2']))
        if inside(s[0], bb) or inside(s[1], bb): return 0.0
        return max(0.0, min(seg_seg_dist(s[0], s[1], r, t) for r, t in eb) - a['w']/2)
    return max(0.0, seg_seg_dist((a['x1'],a['y1']),(a['x2'],a['y2']),(b['x1'],b['y1']),(b['x2'],b['y2'])) - a['w']/2 - b['w']/2)

def bbox(s):
    if 'cx' in s: return (s['cx']-s['w']/2, s['cy']-s['h']/2, s['cx']+s['w']/2, s['cy']+s['h']/2)
    r = s['w']/2
    return (min(s['x1'],s['x2'])-r, min(s['y1'],s['y2'])-r, max(s['x1'],s['x2'])+r, max(s['y1'],s['y2'])+r)

def check():
    shapes = pads + tracks
    problems, worst = [], (9e9, None)
    bbs = [bbox(s) for s in shapes]
    for i in range(len(shapes)):
        for j in range(i+1, len(shapes)):
            a, b = shapes[i], shapes[j]
            if a['net'] == b['net']: continue
            A, B = bbs[i], bbs[j]
            if A[0]-1 > B[2] or B[0]-1 > A[2] or A[1]-1 > B[3] or B[1]-1 > A[3]: continue
            d = dist(a, b)
            if d < worst[0]: worst = (d, (a['net'], b['net'], round(A[0],2), round(A[1],2)))
            if d < MIN_CLR - 1e-6:
                problems.append((round(d,3), a['net'], b['net'], [round(v,2) for v in A]))
    edge = []
    for s, B in zip(shapes, bbs):
        m = min(B[0], B[1], BOARD_L-B[2], BOARD_W-B[3])
        if m < EDGE_CLR - 1e-6: edge.append((round(m,3), s['net'], [round(v,2) for v in B]))
    # connectivity: every net with >1 item must be one connected group
    from collections import defaultdict
    groups = defaultdict(list)
    for k, s in enumerate(shapes): groups[s['net']].append(k)
    split = []
    for n, idx in groups.items():
        if len(idx) < 2: continue
        seen, stack = {idx[0]}, [idx[0]]
        while stack:
            k = stack.pop()
            for m in idx:
                if m not in seen and dist(shapes[k], shapes[m]) <= 1e-6:
                    seen.add(m); stack.append(m)
        if len(seen) != len(idx): split.append((n, len(seen), len(idx)))
    return problems, edge, worst, split

# ---------------------------------------------------------------- KiCad output
def U(): return str(uuid.uuid4())
OX, OY = 100.0, 100.0
def kx(x): return round(OX + x, 4)
def ky(y): return round(OY + (BOARD_W - y), 4)

def footprint_body(ref, at=None, nets_for=None, lib=False):
    L = []
    hdr = f'(footprint "PixelDragon:APA102-2020_SuperLED" (layer "F.Cu")'
    if lib: hdr = '(footprint "APA102-2020_SuperLED" (version 20221018) (generator pcbnew) (layer "F.Cu")'
    L.append(hdr)
    if not lib: L.append(f'  (tstamp "{U()}") (at {at[0]} {at[1]})')
    L.append('  (descr "Led-Color APA102-2020 SuperLED, LCSC C22439302. Inputs left (SDI, CKI, GND), outputs right (SDO, CKO, VCC). Pads from the LCSC/EasyEDA footprint.")')
    L.append('  (attr smd)')
    L.append(f'  (fp_text reference "{ref}" (at 0 -1.5) (layer "F.Fab") (effects (font (size 0.4 0.4) (thickness 0.06))) (tstamp "{U()}"))')
    L.append(f'  (fp_text value "APA102-2020" (at 0 1.5) (layer "F.Fab") hide (effects (font (size 0.4 0.4) (thickness 0.06))) (tstamp "{U()}"))')
    L.append(f'  (fp_rect (start -1 -1) (end 1 1) (stroke (width 0.05) (type solid)) (fill none) (layer "F.Fab") (tstamp "{U()}"))')
    L.append(f'  (fp_line (start -1 -0.6) (end -0.6 -1) (stroke (width 0.05) (type solid)) (layer "F.Fab") (tstamp "{U()}"))')
    L.append(f'  (fp_rect (start -1.15 -1.15) (end 1.15 1.15) (stroke (width 0.05) (type solid)) (fill none) (layer "F.CrtYd") (tstamp "{U()}"))')
    for num, nm, px, py in LED_PADS:
        netpart = ""
        if nets_for:
            n = nets_for(nm); netpart = f' (net {net_id(n)} "{n}")'
        L.append(f'  (pad "{num}" smd rect (at {px} {py}) (size {PAD_W} {PAD_H}) (layers "F.Cu" "F.Paste" "F.Mask"){netpart} (pinfunction "{nm}") (pintype "passive") (tstamp "{U()}"))')
    L.append(')')
    return "\n".join(L)

def write_kicad(d):
    name = "dragon-2020-spoke"
    # make sure every net exists before writing the net table
    for p in pads: net_id(p['net'])
    for t in tracks: net_id(t['net'])
    L = ['(kicad_pcb (version 20221018) (generator pcbnew)',
         '  (general (thickness 1.0))',
         '  (paper "A3")',
         '  (title_block (title "Pixel Dragon 2020 spoke") (rev "1") (date "%s") (comment 1 "72 x APA102-2020, 2.5 mm pitch, single-sided aluminium, 1 oz"))' % datetime.date.today().isoformat(),
         '  (layers']
    layers = [(0,"F.Cu","signal"),(31,"B.Cu","signal"),(32,"B.Adhes","user","B.Adhesive"),(33,"F.Adhes","user","F.Adhesive"),
              (34,"B.Paste","user"),(35,"F.Paste","user"),(36,"B.SilkS","user","B.Silkscreen"),(37,"F.SilkS","user","F.Silkscreen"),
              (38,"B.Mask","user"),(39,"F.Mask","user"),(40,"Dwgs.User","user","User.Drawings"),(41,"Cmts.User","user","User.Comments"),
              (42,"Eco1.User","user","User.Eco1"),(43,"Eco2.User","user","User.Eco2"),(44,"Edge.Cuts","user"),(45,"Margin","user"),
              (46,"B.CrtYd","user","B.Courtyard"),(47,"F.CrtYd","user","F.Courtyard"),(48,"B.Fab","user"),(49,"F.Fab","user")]
    for l in layers:
        L.append('    (%d "%s" %s%s)' % (l[0], l[1], l[2], (' "%s"' % l[3]) if len(l) > 3 else ""))
    L.append('  )')
    L.append('  (setup (pad_to_mask_clearance 0) (allow_soldermask_bridges_in_footprints no))')
    for k, n in enumerate(nets): L.append(f'  (net {k} "{n}")')
    # LED footprints
    for i in range(1, N_LEDS + 1):
        L.append(footprint_body(f"D{i}", at=(kx(led_x(i)), ky(YC)), nets_for=lambda nm, i=i: led_pad_net(i, nm)))
    # wire pads footprint J1 (pads are relative to its origin)
    jx, jy = 0.0, YC
    L.append(f'(footprint "PixelDragon:SpokeWirePads" (layer "F.Cu") (tstamp "{U()}") (at {kx(jx)} {ky(jy)})')
    L.append('  (descr "Hand-solder wire pads: 1 GND, 2 +5V, 3 DI, 4 CI. No paste.") (attr smd exclude_from_pos_files exclude_from_bom)')
    L.append(f'  (fp_text reference "J1" (at 2.6 0) (layer "F.Fab") (effects (font (size 0.5 0.5) (thickness 0.08))) (tstamp "{U()}"))')
    L.append(f'  (fp_text value "WirePads" (at 2.6 0.5) (layer "F.Fab") hide (effects (font (size 0.5 0.5) (thickness 0.08))) (tstamp "{U()}"))')
    for p in pads:
        if p['ref'] != "J1": continue
        L.append(f'  (pad "{p["num"]}" smd rect (at {round(p["cx"]-jx,4)} {round(-(p["cy"]-jy),4)}) (size {round(p["w"],4)} {round(p["h"],4)}) (layers "F.Cu" "F.Mask") (net {net_id(p["net"])} "{p["net"]}") (tstamp "{U()}"))')
    L.append(')')
    for t in tracks:
        L.append(f'  (segment (start {kx(t["x1"])} {ky(t["y1"])}) (end {kx(t["x2"])} {ky(t["y2"])}) (width {round(t["w"],4)}) (layer "F.Cu") (net {net_id(t["net"])}) (tstamp "{U()}"))')
    L.append(f'  (gr_rect (start {kx(0)} {ky(BOARD_W)}) (end {kx(BOARD_L)} {ky(0)}) (stroke (width 0.1) (type solid)) (fill none) (layer "Edge.Cuts") (tstamp "{U()}"))')
    for t in texts:
        L.append(f'  (gr_text "{t["s"]}" (at {kx(t["x"])} {ky(t["y"])}) (layer "F.SilkS") (tstamp "{U()}") (effects (font (size {t["h"]} {t["h"]}) (thickness 0.15)) (justify left)))')
    L.append(')')
    open(os.path.join(d, name + ".kicad_pcb"), "w").write("\n".join(L) + "\n")
    pro = {"board": {"design_settings": {"defaults": {}, "rules": {
                "min_clearance": MIN_CLR, "min_track_width": 0.15, "min_copper_edge_clearance": EDGE_CLR,
                "min_hole_clearance": 0.25, "min_through_hole_diameter": 0.3, "min_via_diameter": 0.5}}},
           "meta": {"filename": name + ".kicad_pro", "version": 1},
           "net_settings": {"classes": [{"name": "Default", "clearance": MIN_CLR, "track_width": SIG_W}], "meta": {"version": 3}}}
    open(os.path.join(d, name + ".kicad_pro"), "w").write(json.dumps(pro, indent=2) + "\n")
    lib = os.path.join(d, "PixelDragon.pretty"); os.makedirs(lib, exist_ok=True)
    open(os.path.join(lib, "APA102-2020_SuperLED.kicad_mod"), "w").write(footprint_body("REF**", lib=True) + "\n")
    open(os.path.join(d, "fp-lib-table"), "w").write('(fp_lib_table\n  (version 7)\n  (lib (name "PixelDragon")(type "KiCad")(uri "${KIPRJMOD}/PixelDragon.pretty")(options "")(descr "Pixel Props parts"))\n)\n')

# ---------------------------------------------------------------- Gerber output
def g_header(f, func, pol="Positive"):
    f.write("%TF.GenerationSoftware,PixelProps,spoke.py,1*%\n")
    f.write(f"%TF.FileFunction,{func}*%\n%TF.FilePolarity,{pol}*%\n%FSLAX46Y46*%\n%MOMM*%\n%LPD*%\n")

def c(v): return int(round(v * 1e6))

class Ap:
    def __init__(s): s.d, s.n = {}, 10
    def get(s, key, defn):
        if key not in s.d: s.d[key] = (s.n, defn); s.n += 1
        return s.d[key][0]

def rect_region(f, x0, y0, x1, y1):
    f.write("G36*\n")
    f.write(f"X{c(x0)}Y{c(y0)}D02*\nX{c(x1)}Y{c(y0)}D01*\nX{c(x1)}Y{c(y1)}D01*\nX{c(x0)}Y{c(y1)}D01*\nX{c(x0)}Y{c(y0)}D01*\n")
    f.write("G37*\n")

def write_layer(path, func, items, pol="Positive"):
    """items: ('rect', cx,cy,w,h, grow) or ('track', x1,y1,x2,y2,w) or ('poly', [pts], dark)"""
    ap = Ap(); body = []
    cur = None
    for it in items:
        if it[0] == 'rect':
            _, cx, cy, w, h, g = it
            w, h = w + 2*g, h + 2*g
            k = ap.get(('R', round(w,4), round(h,4)), f"R,{w:.4f}X{h:.4f}")
            if k != cur: body.append(f"D{k}*"); cur = k
            body.append(f"X{c(cx)}Y{c(cy)}D03*")
        elif it[0] == 'track':
            _, x1, y1, x2, y2, w = it
            k = ap.get(('C', round(w,4)), f"C,{w:.4f}")
            if k != cur: body.append(f"D{k}*"); cur = k
            body.append(f"X{c(x1)}Y{c(y1)}D02*"); body.append(f"X{c(x2)}Y{c(y2)}D01*")
        elif it[0] == 'poly':
            _, pts, dark = it
            body.append("%LPD*%" if dark else "%LPC*%")
            body.append("G36*")
            body.append(f"X{c(pts[0][0])}Y{c(pts[0][1])}D02*")
            for x, y in pts[1:] + [pts[0]]: body.append(f"X{c(x)}Y{c(y)}D01*")
            body.append("G37*")
            body.append("%LPD*%")
            cur = cur  # aperture unchanged
    with open(path, "w") as f:
        g_header(f, func, pol)
        for key, (k, defn) in ap.d.items(): f.write(f"%ADD{k}{defn}*%\n")
        f.write("G01*\n")
        f.write("\n".join(body) + "\nM02*\n")

def text_polys(t):
    """Silkscreen text as filled outlines (dark outer / clear holes)."""
    from matplotlib.textpath import TextPath
    from matplotlib.font_manager import FontProperties
    tp = TextPath((0, 0), t['s'], size=1.0, prop=FontProperties(family="DejaVu Sans", weight="bold"))
    ext = tp.get_extents()
    sc = t['h'] / 0.73      # cap height of DejaVu ~0.73 em
    out = []
    for poly in tp.to_polygons():
        pts = [(t['x'] + (x - ext.x0) * sc, t['y'] + (y - 0.365) * sc) for x, y in poly]
        a = sum(pts[k][0]*pts[(k+1)%len(pts)][1] - pts[(k+1)%len(pts)][0]*pts[k][1] for k in range(len(pts)))
        out.append((pts, a))
    # a contour inside another contour is a hole (the counter of A, D, O ...)
    def pip(pt, poly):
        x, y = pt; inside = False
        for k in range(len(poly)):
            (x1, y1), (x2, y2) = poly[k], poly[(k+1) % len(poly)]
            if (y1 > y) != (y2 > y) and x < (x2-x1)*(y-y1)/(y2-y1) + x1: inside = not inside
        return inside
    holes = [any(j != k and pip(out[k][0][0], out[j][0]) for j in range(len(out))) for k in range(len(out))]
    return [('poly', p, True) for (p, a), h in zip(out, holes) if not h] + \
           [('poly', p, False) for (p, a), h in zip(out, holes) if h]

def write_gerbers(d):
    name = "dragon-2020-spoke"
    g = os.path.join(d, "gerbers"); os.makedirs(g, exist_ok=True)
    cu = [('track', t['x1'], t['y1'], t['x2'], t['y2'], t['w']) for t in tracks] + \
         [('rect', p['cx'], p['cy'], p['w'], p['h'], 0) for p in pads]
    mask = [('rect', p['cx'], p['cy'], p['w'], p['h'], 0.05) for p in pads]
    paste = [('rect', p['cx'], p['cy'], p['w'], p['h'], 0) for p in pads if p['paste']]
    silk = []
    for t in texts: silk += text_polys(t)
    files = {
        f"{name}-F_Cu.gtl": ("Copper,L1,Top", cu, "Positive"),
        f"{name}-F_Mask.gts": ("Soldermask,Top", mask, "Negative"),
        f"{name}-F_Paste.gtp": ("Paste,Top", paste, "Positive"),
        f"{name}-F_Silkscreen.gto": ("Legend,Top", silk, "Positive"),
    }
    for fn, (func, items, pol) in files.items():
        write_layer(os.path.join(g, fn), func, items, pol)
    with open(os.path.join(g, f"{name}-Edge_Cuts.gm1"), "w") as f:
        g_header(f, "Profile,NP")
        f.write("%ADD10C,0.1000*%\nG01*\nD10*\n")
        pts = [(0,0),(BOARD_L,0),(BOARD_L,BOARD_W),(0,BOARD_W),(0,0)]
        f.write(f"X{c(0)}Y{c(0)}D02*\n" + "".join(f"X{c(x)}Y{c(y)}D01*\n" for x, y in pts[1:]) + "M02*\n")
    z = os.path.join(d, f"{name}-gerbers-JLCPCB.zip")
    with zipfile.ZipFile(z, "w", zipfile.ZIP_DEFLATED) as zf:
        for fn in sorted(os.listdir(g)): zf.write(os.path.join(g, fn), fn)
    return g, z

# ---------------------------------------------------------------- BOM / CPL
def write_bom_cpl(d):
    name = "dragon-2020-spoke"
    with open(os.path.join(d, f"{name}-BOM-JLCPCB.csv"), "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["Comment", "Designator", "Footprint", "LCSC Part #"])
        w.writerow([MPN, ",".join(f"D{i}" for i in range(1, N_LEDS + 1)), "LED-SMD_6P-L2.0-W2.0-APA102-2020-SUPERLED", LCSC_PART])
    with open(os.path.join(d, f"{name}-CPL-JLCPCB.csv"), "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["Designator", "Mid X", "Mid Y", "Layer", "Rotation"])
        for i in range(1, N_LEDS + 1):
            w.writerow([f"D{i}", f"{led_x(i):.3f}mm", f"{YC:.3f}mm", "Top", "0"])

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    problems, edge, worst, split = check()
    write_kicad(OUT)
    g, z = write_gerbers(OUT)
    write_bom_cpl(OUT)
    rep = [f"Board {BOARD_L} x {BOARD_W} mm, {N_LEDS} LEDs at {PITCH} mm (LED 1 at x={LED1_X}, last at x={led_x(N_LEDS)})",
           f"Nets: {len(nets)-1}",
           f"Smallest gap between different nets: {worst[0]:.3f} mm {worst[1]}",
           f"Clearance problems (< {MIN_CLR} mm): {len(problems)}"] + [f"  {p}" for p in problems[:20]] + \
          [f"Copper too close to edge (< {EDGE_CLR} mm): {len(edge)}"] + [f"  {e}" for e in edge[:20]] + \
          [f"Nets split into pieces: {len(split)}"] + [f"  {s}" for s in split[:20]]
    open(os.path.join(OUT, "check-report.txt"), "w").write("\n".join(rep) + "\n")
    print("\n".join(rep))
