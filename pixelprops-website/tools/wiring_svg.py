"""Draws seo-site/diagrams/led-dragon-staff-wiring.svg. GPIO numbers from pixelprops/main/main.cpp."""
import sys

W, H = 1200, 880
RED, BLK, DATA, CLK, I2C, SENSE = '#FF4D4D', '#8A96A8', '#3DDC84', '#FFC23D', '#B98CFF', '#40E0FF'
ORANGE = '#FF8A3D'
o = []
a = o.append


def wire(pts, col, w=4, dash=None):
    d = 'M' + ' L'.join(f'{x},{y}' for x, y in pts)
    extra = f' stroke-dasharray="{dash}"' if dash else ''
    a(f'<path d="{d}" fill="none" stroke="{col}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"{extra}/>')


def text(x, y, s, col='#E9EEF5', size=14, anchor='start', weight=600):
    a(f'<text x="{x}" y="{y}" fill="{col}" font-size="{size}" font-weight="{weight}" text-anchor="{anchor}">{s}</text>')


def box(x, y, w, h, fill='#151A21', stroke='#273140', r=12, dash=None):
    extra = f' stroke-dasharray="{dash}"' if dash else ''
    a(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{fill}" stroke="{stroke}" stroke-width="2"{extra}/>')


def dot(x, y, col):
    a(f'<circle cx="{x}" cy="{y}" r="6" fill="{col}" stroke="#0B0D10" stroke-width="2"/>')


a(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" role="img" aria-labelledby="t d" font-family="Inter, system-ui, sans-serif">')
a('<title id="t">LED dragon staff wiring diagram</title>')
a('<desc id="d">How the parts of a DIY LED pixel dragon staff connect. Battery, switch and charger power the ESP32 board and the LED power rail. '
  'Spoke 1 uses data GPIO 4 and clock GPIO 12, spoke 2 data GPIO 25 and clock GPIO 27, spoke 3 data GPIO 21 and clock GPIO 23, '
  'and an optional fourth spoke data GPIO 19 and clock GPIO 22. The MPU9250 motion sensor uses SDA GPIO 5 and SCL GPIO 18, '
  'and the battery level is read on GPIO 34 through a resistor divider.</desc>')
a(f'<rect width="{W}" height="{H}" rx="20" fill="#0B0D10"/>')
text(40, 52, 'LED dragon staff: how it all connects', size=28, weight=800)
text(40, 80, 'GPIO numbers are the ones the Pixel Props firmware uses. Each spoke is a 4-wire APA102 or HD107 strip: +, GND, data and clock.', col='#8A96A8', size=15, weight=500)

# ESP32 board
bx, by, bw, bh = 450, 200, 250, 430
box(bx, by, bw, bh, '#14324A', SENSE, 14)
box(bx + 65, by + 24, 120, 70, '#0B0D10', '#8A96A8', 6)
text(bx + 125, by + 56, 'ESP32', size=18, anchor='middle', weight=800)
text(bx + 125, by + 78, 'module', col='#8A96A8', size=12, anchor='middle', weight=500)
text(bx + 125, by + bh - 34, 'ESP32 board', size=16, anchor='middle', weight=700)
text(bx + 125, by + bh - 14, '4, 8 or 16 MB flash', col='#8A96A8', size=12, anchor='middle', weight=500)
box(bx + 100, by + bh - 4, 50, 22, '#273140', '#8A96A8', 4)
text(bx + 125, by + bh + 36, 'USB: first firmware flash', col='#8A96A8', size=12, anchor='middle', weight=500)

right = [('GPIO 4', DATA, 250), ('GPIO 12', CLK, 272), ('GPIO 25', DATA, 360), ('GPIO 27', CLK, 382),
         ('GPIO 21', DATA, 470), ('GPIO 23', CLK, 492), ('GPIO 19', DATA, 560), ('GPIO 22', CLK, 582)]
for n, c, y in right:
    dot(bx + bw, y, c)
    text(bx + bw - 14, y + 5, n, size=13, anchor='end')
left = [('5V / VIN', RED, 250), ('GND', BLK, 280), ('GPIO 34', SENSE, 420), ('3.3V', RED, 500),
        ('GND', BLK, 525), ('GPIO 5  SDA', I2C, 550), ('GPIO 18  SCL', I2C, 575)]
for n, c, y in left:
    dot(bx, y, c)
    text(bx + 14, y + 5, n, size=13)

# LED power rail (+ and GND to every spoke)
wire([(790, 130), (790, 600)], RED, 3)
wire([(780, 118), (780, 600)], BLK, 3)
text(786, 108, 'LED power rail', size=12, col='#8A96A8', anchor='middle', weight=500)

# spokes
colours = ['#FF4D4D', ORANGE, CLK, DATA, SENSE, '#6E7BFF', I2C]
spokes = [(170, 'Spoke 1', 250, 272, 4, 12, False), (290, 'Spoke 2', 360, 382, 25, 27, False),
          (410, 'Spoke 3', 470, 492, 21, 23, False), (530, 'Spoke 4 (four-spoke staff only)', 560, 582, 19, 22, True)]
for y, name, dp, cp, dn, cn, opt in spokes:
    sx, L = 840, 320
    dash = '8 7' if opt else None
    wire([(bx + bw, dp), (750, dp), (750, y + 12), (sx, y + 12)], DATA, dash=dash)
    wire([(bx + bw, cp), (735, cp), (735, y + 24), (sx, y + 24)], CLK, dash=dash)
    wire([(790, y - 2), (sx, y - 2)], RED, 3, dash)
    wire([(780, y + 36), (sx, y + 36)], BLK, 3, dash)
    box(sx, y - 14, L, 58, '#1C232D', '#3A4556' if opt else '#273140', 8, dash)
    for i in range(13):
        cx = sx + 30 + i * 22
        col = '#3A4556' if opt else colours[i % len(colours)]
        a(f'<rect x="{cx - 7}" y="{y + 8}" width="14" height="14" rx="3" fill="{col}"/>')
    text(sx, y - 24, name, size=15, weight=700, col='#8A96A8' if opt else '#E9EEF5')
    text(sx + L, y + 64, f'data GPIO {dn} · clock GPIO {cn}', size=12, anchor='end', col='#8A96A8', weight=500)
text(840, 640, 'Hub end of each spoke: + · GND · data · clock.', size=13, col='#8A96A8', weight=500)
text(840, 660, '[P to confirm: how the second end of the staff is wired]', size=13, col=ORANGE)

# battery, switch, charger
box(60, 140, 210, 96)
a('<rect x="80" y="154" width="140" height="50" rx="8" fill="#273140" stroke="#8A96A8" stroke-width="2"/>'
  '<rect x="220" y="169" width="10" height="20" rx="2" fill="#8A96A8"/>')
text(150, 185, 'Lithium battery', size=14, anchor='middle', weight=700)
text(165, 226, '[P to confirm: cell type and size]', size=11, anchor='middle', col=ORANGE)
box(310, 140, 100, 90)
a('<rect x="337" y="166" width="46" height="24" rx="12" fill="#273140" stroke="#8A96A8" stroke-width="2"/>'
  '<circle cx="371" cy="178" r="9" fill="#3DDC84"/>')
text(360, 214, 'Switch', size=14, anchor='middle', weight=700)
box(60, 310, 210, 100)
a('<rect x="80" y="330" width="70" height="40" rx="6" fill="#4A2266" stroke="#B98CFF" stroke-width="2"/>'
  '<rect x="150" y="341" width="20" height="18" rx="3" fill="#8A96A8"/>')
text(186, 355, 'USB', size=12, col='#8A96A8', weight=500)
text(165, 394, 'Charger', size=14, anchor='middle', weight=700)
wire([(230, 179), (250, 185), (250, 120), (360, 120), (360, 166)], RED)          # battery + to switch
wire([(383, 178), (420, 178), (420, 250), (bx, 250)], RED)                       # switch to 5V / VIN
wire([(420, 178), (420, 130), (790, 130)], RED, 3)                               # switch to LED rail
wire([(80, 194), (40, 194), (40, 280), (bx, 280)], BLK)                          # battery - to GND
wire([(40, 194), (40, 118), (780, 118)], BLK, 3)                                 # GND to LED rail
wire([(115, 236), (115, 310)], RED, 3, '6 6')                                    # charger to battery +
wire([(95, 236), (95, 310)], BLK, 3, '6 6')                                      # charger to battery -
text(124, 292, 'charge', size=11, col='#8A96A8', weight=500)

# battery level divider
box(100, 430, 250, 170)
text(225, 456, 'Battery level divider', size=14, anchor='middle', weight=700)
a('<rect x="150" y="474" width="60" height="22" rx="4" fill="#C8A870" stroke="#8A96A8"/>'
  '<rect x="150" y="534" width="60" height="22" rx="4" fill="#C8A870" stroke="#8A96A8"/>')
text(222, 490, '33 kΩ', size=13)
text(222, 550, '150 kΩ', size=13)
wire([(180, 464), (180, 474)], RED, 3)
wire([(180, 496), (180, 534)], SENSE, 3)
wire([(180, 556), (180, 572)], BLK, 3)
text(190, 470, 'battery +', size=11, col='#8A96A8', weight=500)
text(190, 584, 'GND', size=11, col='#8A96A8', weight=500)
wire([(180, 515), (320, 515), (320, 420), (bx, 420)], SENSE)
text(110, 622, 'Values worked out from the firmware sum (183 ÷ 150).', size=12, col='#8A96A8', weight=500)
text(110, 640, '[P to confirm: the resistors on your board]', size=12, col=ORANGE)

# motion sensor
box(100, 680, 250, 130)
a('<rect x="122" y="702" width="70" height="70" rx="6" fill="#123A2A" stroke="#3DDC84" stroke-width="2"/>'
  '<rect x="142" y="722" width="30" height="30" rx="3" fill="#0B0D10"/>')
text(206, 716, 'Motion sensor', size=14, weight=700)
text(206, 736, 'MPU9250', size=13, col='#8A96A8', weight=500)
text(206, 756, 'I2C address 0x68', size=12, col='#8A96A8', weight=500)
text(122, 796, 'VCC · GND · SDA · SCL', size=11, col='#8A96A8', weight=500)
wire([(350, 700), (380, 700), (380, 500), (bx, 500)], RED, 3)
wire([(350, 720), (395, 720), (395, 525), (bx, 525)], BLK, 3)
wire([(350, 740), (410, 740), (410, 550), (bx, 550)], I2C, 3)
wire([(350, 760), (425, 760), (425, 575), (bx, 575)], I2C, 3)

# legend
lx, ly = 520, 710
box(lx, ly - 32, 640, 150)
text(lx + 20, ly - 6, 'Wire colours', size=15, weight=700)
items = [(RED, '+ power (battery, 5V, 3.3V)'), (BLK, 'GND (ground)'), (DATA, 'LED data'), (CLK, 'LED clock'),
         (I2C, 'Motion sensor (I2C)'), (SENSE, 'Battery level')]
for i, (c, t) in enumerate(items):
    x = lx + 20 + (i % 2) * 310
    y = ly + 24 + (i // 2) * 28
    a(f'<line x1="{x}" y1="{y - 5}" x2="{x + 40}" y2="{y - 5}" stroke="{c}" stroke-width="5" stroke-linecap="round"/>')
    text(x + 52, y, t, size=13, weight=500)
text(lx + 20, ly + 108, 'Dashed lines: optional, or only on some boards.', size=12, col='#8A96A8', weight=500)
a('</svg>')

open(sys.argv[1], 'w', encoding='utf-8', newline='\n').write('\n'.join(o) + '\n')
print('written')
