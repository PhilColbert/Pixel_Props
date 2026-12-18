"""One-off: gives each prop that only had a section on led-pixel-props.html its own page, modelled on led-pixel-fans.html.
Content comes only from that prop's section on led-pixel-props.html. Run from seo-site."""
import io, re, html, json

PAGES = [  # section id, new file, display name, kicker, build guide, title, description
    ('contact', 'led-contact-poi.html', 'LED contact poi', 'LED contact props', 'build-pixel-contact-poi.html',
     'LED Contact Poi – Pixel Contact Poi | Pixel Props',
     'Pixel Props LED contact poi: pixel contact poi built from the poi design, with the same patterns and app control as the other Pixel Props.'),
    ('grenades', 'led-pixel-grenades.html', 'LED pixel grenades', 'LED grenade props', 'build-pixel-grenades.html',
     'LED Pixel Grenades – Twist-Lock LED Grenades | Pixel Props',
     'Pixel Props LED pixel grenades: pixel grenades with a twist-lock base, running the open-source Pixel Props firmware and app.'),
    ('handles', 'led-pixel-handles.html', 'LED pixel handles', 'LED handle props', 'build-pixel-handles.html',
     'LED Pixel Handles | Pixel Props',
     'Pixel Props LED pixel handles: handles with pixels, with their own prop type in the firmware and the same app and patterns as the other props.'),
    ('sword', 'led-pixel-sword.html', 'LED pixel sword', 'LED sword props', 'build-pixel-sword.html',
     'LED Pixel Sword – Patterns Along the Blade | Pixel Props',
     'The Pixel Props LED pixel sword shows patterns and pictures along its blade, with its own prop type in the open-source firmware.'),
    ('ropedart', 'led-pixel-rope-dart.html', 'LED pixel rope dart', 'LED rope dart props', 'build-pixel-rope-dart.html',
     'LED Pixel Rope Dart | Pixel Props',
     'The Pixel Props LED pixel rope dart, running the same open-source ESP32 firmware and app as every Pixel Prop.'),
    ('levi', 'led-levi-wand.html', 'LED pixel levi wand', 'LED levi wand props', 'build-pixel-levi-wand.html',
     'LED Pixel Levi Wand | Pixel Props',
     'The Pixel Props LED pixel levi wand prototype, running the same open-source ESP32 firmware and app as every Pixel Prop.'),
    ('laser', 'laser-poi.html', 'Laser poi', 'Laser props', 'build-laser-poi.html',
     'Laser Poi | Pixel Props',
     'Pixel Props laser poi: poi with lasers, running the same open-source ESP32 firmware and app as every Pixel Prop.'),
    ('laserhoop', 'laser-hoop.html', 'Laser hoop', 'Laser props', 'build-laser-hoop.html',
     'Laser Hoop | Pixel Props',
     'The Pixel Props laser hoop, running the same open-source ESP32 firmware and app as every Pixel Prop.'),
]
SITE = 'https://www.pixelprops.co.uk/'
A = lambda s: html.escape(s, quote=True)


def main():
    tpl = io.open('led-pixel-fans.html', encoding='utf-8', newline='').read()
    props = io.open('led-pixel-props.html', encoding='utf-8', newline='').read()
    nl = '\r\n' if '\r\n' in tpl else '\n'
    for sid, fn, name, kicker, guide, title, desc in PAGES:
        i = props.index(f'<section id="{sid}"'); blk = props[i:props.index('</section>', i)]
        img = re.search(r'<img [^>]*>', blk)
        badge = re.search(r'<span style="[^"]*border-radius: 999px[^"]*">([^<]*)</span>', blk)
        p = re.search(r'</h2>\s*<p style="[^"]*">(.*?)</p>', blk, re.S).group(1)
        ul = re.search(r'<ul .*?</ul>', blk, re.S).group(0)
        t = tpl
        old_title = re.search(r'<title>(.*?)</title>', t).group(1)
        old_desc = re.search(r'<meta name="description" content="([^"]*)"', t).group(1)
        t = t.replace(old_title, A(title)).replace(old_desc, A(desc)).replace(SITE + 'led-pixel-fans.html', SITE + fn)
        # product data
        prod = re.search(r'<script type="application/ld\+json">(\{"@context": "https://schema.org", "@type": "Product".*?)</script>', t).group(1)
        pd = json.loads(prod); pd.update(name='Pixel Props ' + name, description=html.unescape(re.sub('<[^>]+>', '', desc)), url=SITE + fn)
        if img:
            pd['image'] = SITE + re.search(r'src="([^"]+)"', img.group(0)).group(1)
        else:
            pd.pop('image', None)
        t = t.replace(prod, json.dumps(pd, ensure_ascii=False))
        t = t.replace('"position": 3, "name": "LED pixel fans"', f'"position": 3, "name": "{name}"')
        # menu: current page
        t = t.replace('<a href="led-pixel-fans.html" aria-current="page">', '<a href="led-pixel-fans.html">')
        # hero + main section
        h0 = t.index('<section style="max-width: 1200px; margin: 0 auto; padding: 64px')
        h1 = t.index('<section style="background: #151A21', h0)  # the "Same firmware" section
        badge_html = ''
        if badge:
            col = '#3DFF8A' if 'Ready' in badge.group(1) else '#40E0FF'
            badge_html = f'<span style="align-self: flex-start; font-size: 13px; font-weight: 600; color: {col}; border: 1px solid {col}; border-radius: 999px; padding: 2px 10px">{badge.group(1)}</span>{nl}'
        if img:
            im = img.group(0)
            im = re.sub(r'style="[^"]*"', 'style="flex: 1 1 360px; min-width: 0; width: 100%; border-radius: 16px; border: 1px solid #273140; background: #1C232D"', im)
            im = im.replace(' loading="lazy"', '').replace(' decoding="async"', '')
        else:
            im = ('<div role="img" aria-label="Photo coming soon" style="flex: 1 1 360px; min-width: 0; aspect-ratio: 4 / 3; border-radius: 16px; border: 1px dashed #273140; '
                  'background: #151A21; display: flex; align-items: center; justify-content: center; color: #8A96A8; font-weight: 600">Photo coming soon</div>')
        hero = (f'<section style="max-width: 1200px; margin: 0 auto; padding: 64px 24px 40px; display: flex; flex-direction: column; gap: 18px">{nl}'
                f'<nav aria-label="Breadcrumb" style="font-size: 14px; color: #8A96A8"><a href="/">Home</a> / <a href="led-pixel-props.html">LED Pixel Props</a> / <span aria-current="page">{name}</span></nav>{nl}'
                f'<span style="font-family: \'Exo 2\', sans-serif; font-weight: 600; color: #40E0FF; font-size: 15px; letter-spacing: 1.5px; text-transform: uppercase">{kicker}</span>{nl}'
                f'<h1 style="margin: 0; font-family: \'Exo 2\', sans-serif; font-weight: 800; font-size: clamp(36px, 5vw, 56px); line-height: 1.05">{name}</h1>{nl}'
                f'<p style="margin: 0; font-size: 19px; color: #8A96A8; max-width: 760px">{p}</p>{nl}{badge_html}</section>{nl}'
                f'<section style="background: #0B0D10; border-top: 1px solid #273140">{nl}'
                f'<div style="max-width: 1200px; margin: 0 auto; padding: 48px 24px; display: flex; flex-wrap: wrap; gap: 40px; align-items: center">{nl}{im}{nl}'
                f'<div style="flex: 999 1 460px; min-width: 0; display: flex; flex-direction: column; gap: 14px">{nl}'
                f'<h2 style="margin: 0; font-family: \'Exo 2\', sans-serif; font-weight: 700; font-size: 30px; line-height: 1.2">About the {name if name.startswith("LED") else name[0].lower() + name[1:]}</h2>{nl}'
                f'{ul}{nl}</div>{nl}</div>{nl}</section>{nl}')
        # keep the template's build section wherever it is, then build_first() puts it after the opening
        bi = t.index('<section id="build-your-own"'); bj = t.index('</section>', bi) + len('</section>')
        blk = t[bi:bj]
        t = t[:bi] + t[bj:]
        h0 = t.index('<section style="max-width: 1200px; margin: 0 auto; padding: 64px')
        h1 = t.index('<section style="background: #151A21', h0)
        t = t[:h0] + hero + t[h1:]
        end = t.index('<footer')
        t = t[:end] + blk + nl + t[end:]
        t = t.replace('Build your own LED pixel fans', 'Build your own ' + name[0].lower() + name[1:] if not name.startswith('LED') else 'Build your own ' + name)
        t = t.replace('href="build-led-pixel-fans.html"', f'href="{guide}"')
        t = build_first(t)
        io.open(fn, 'w', encoding='utf-8', newline='').write(t)
        print('wrote', fn)


def build_first(t):
    """Put the "Build your own" section straight after the page's opening (title and intro): it's the most important thing on a prop page."""
    key = '<section id="build-your-own"'
    if key not in t:
        return t
    i = t.index(key); j = t.index('</section>', i) + len('</section>')
    if t[j:j + 1] == '\n':
        j += 1
    blk = t[i:j]
    t = t[:i] + t[j:]
    h = t.index('<section style="max-width: 1200px; margin: 0 auto; padding: 64px')
    k = t.index('</section>', h) + len('</section>')
    if t[k:k + 1] == '\n':
        k += 1
    return t[:k] + blk + t[k:]


if __name__ == '__main__':
    main()
