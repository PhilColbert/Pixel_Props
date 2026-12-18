"""Draft build guides for every prop in the LED props menu (except the dragon staff, which has its own full guide).
Everything here is a best guess, marked with orange [P to confirm] notes. Run from seo-site via build_guide.py.
Each guide also gets a fill-in sheet in ..\\build-guides\\<file>-build.md, written only if that sheet does not exist yet."""
import os, io, re

def make(ns):
    conf, render, shot, pin_table, bom_table, tools_grid, plain, FLASHER, E = (ns[k] for k in
        ['conf', 'render', 'shot', 'pin_table', 'bom_table', 'tools_grid', 'plain', 'FLASHER', 'E'])
    G = conf
    BANNER = ('<span class="tbc" style="display:inline-block;margin-bottom:8px;font-weight:700">Draft: best guesses, P to check</span><br>')
    TL = 'images/build/tools/'
    BASE_TOOLS = [('Soldering iron, solder and flux', TL + 'soldering-iron.jpg'), ('Wire strippers', TL + 'wire-strippers.jpg'),
                  ('Side cutters', TL + 'side-cutters.jpg'), ('Multimeter', TL + 'multimeter.jpg'),
                  ('Heat gun or lighter for heat shrink', TL + 'heat-gun.jpg'), ('USB data cable and a computer', TL + 'usb-cable-computer.jpg'),
                  ('Phone with the Pixel Props app', TL + 'phone-app.jpg')]

    def leds_row(p):
        if p.get('lasers'):
            return ('Laser modules', G('how many'), G('which lasers, power class and how they are switched'), G('shop'), G('cost'), 'images/build/parts/laser-module.jpg')
        dens = p.get('density', '144 LEDs per metre')
        return ('APA102 or HD107 LED strip', G(p['leds']), dens + '. APA102 or HD107 only.', G('shop'), G('cost'), 'images/build/parts/apa102-strip.jpg')

    def guide(p):
        k = p['file'][len('build-'):-len('.html')]
        S = f'images/build/{k}-'
        name, lname = p['name'], p['name'][0].lower() + p['name'][1:]
        elec = [('ESP32 board', '1', 'Any ESP32 board with 4, 8 or 16 MB flash, or the Pixel Props board (charger built in).', G('shop'), G('cost'), 'images/build/parts/esp32-board.jpg'),
                leds_row(p),
                ('Battery', G('how many'), G('cell type and size'), G('shop'), G('cost'), 'images/build/parts/battery.jpg'),
                ('Power switch', '1', G('type'), G('shop'), G('cost'), 'images/build/parts/power-switch.jpg'),
                ('Resistors for the battery level', '2', G('values'), G('shop'), G('cost'), 'images/build/parts/resistors.jpg')]
        if p.get('sensor'):
            elec.append(('MPU9250 motion sensor', '1', G('is one fitted on this prop?'), G('shop'), G('cost'), 'images/build/parts/mpu9250.jpg'))
        mats = [(m, G('qty'), G('notes'), G('shop'), G('cost'), f'images/build/parts/{k}-{re.sub("[^a-z0-9]+", "-", plain(m).lower()).strip("-")}.jpg') for m in p['materials']]
        tools = list(BASE_TOOLS) + ([('3D printer (or printed parts from the group)', TL + '3d-printer.jpg')] if p['print'] else []) + [(t, TL + re.sub('[^a-z0-9]+', '-', t.lower()).strip('-') + '.jpg') for t in p.get('tools', [])]
        pins = [('LED output 1 data / clock', 'GPIO 4 / GPIO 12', 'Green / yellow')]
        if p.get('outputs', 1) >= 3:
            pins += [('LED output 2 data / clock', 'GPIO 25 / GPIO 27', 'Green / yellow'), ('LED output 3 data / clock', 'GPIO 21 / GPIO 23', 'Green / yellow')]
        if p.get('sensor'):
            pins.append(('Motion sensor SDA / SCL', 'GPIO 5 / GPIO 18', 'Purple'))
        pins += [('Battery level', 'GPIO 34 (through the divider)', 'Light blue'), ('LED power', 'Battery + after the switch, and GND', 'Red / grey')]
        if p.get('lasers'):
            pins = [('Lasers', G('which pins drive the lasers'), '')] + pins[1:]
        build_steps = []
        for t, txt in p['steps']:
            build_steps.append(dict(title=t, photo=(G('photo: ' + t.lower()), f'{S}{re.sub("[^a-z0-9]+", "-", t.lower()).strip("-")}.jpg'), text=[txt + ' ' + G('guess: check how you do it')]))
        wire_txt = ('The LEDs connect with four wires: +, GND, data and clock. ' if not p.get('lasers') else '') + \
                   'Battery + goes through the switch to the board and the LED power. See our <a href="wire-apa102-hd107-leds-to-esp32.html">LED wiring guide</a> and <a href="led-prop-battery-and-power.html">battery and power guide</a>.'
        build_steps.append(dict(title='Wire it up', photo=(G('photo of the wiring'), f'{S}wiring.jpg'), text=[wire_txt, 'Cover every joint with heat shrink.'],
                                wide_html=pin_table(pins)))
        finish = [dict(title='Test before closing', photo=('The prop open on the bench, all LEDs lit', f'{S}test.jpg'),
                       text=['In the app\'s Prop settings, set the prop type to ' + E(lname) + ' and the LED count to ' + G(p['leds']) + ', then try a pattern and check every LED lights.'],
                       warn='Only close it up when everything works.'),
                  dict(title='Put it together', photo=(G('photo'), f'{S}assembly.jpg'), text=[G('how it closes up')])]
        if p.get('spin'):
            finish.append(dict(title='Check the balance', photo=('Checking the balance', f'{S}balance.jpg'),
                               text=['A spinning prop should be evenly balanced, or it wobbles. See our <a href="balance-a-spinning-led-prop.html">balancing guide</a>. ' + G('what to balance on this prop')]))
        finish += [dict(title='First light', photo=(f'The {lname} showing a pattern', f'{S}first-light.jpg'), text=['Send a pattern or picture from the app and try it out in a dark room.']),
                   dict(title='Updates over Wi-Fi', photo=('Screenshot: Install new prop software', 'images/build/app-wifi-update.png'),
                        text=['From now on, new firmware comes over Wi-Fi: in the app, open Install new prop software and enter your Wi-Fi details.'])]
        safety = ['Never short a lithium battery\'s + and -. Tape the ends while you work.',
                  'Use a battery with protection, charge it with a proper charger, and don\'t leave it charging unattended.',
                  'Solder in a ventilated room, and put the iron back in its stand every time.']
        if p.get('lasers'):
            safety.insert(0, 'Never point a laser at anyone\'s eyes, including your own, and check the laser rules where you perform ' + G('laser class and any local rules') + '.')
        if p.get('spin'):
            safety.append('Check for loose parts before spinning near people.')
        down = ['<a href="download-3d-print-files.html">3D print files</a> ' + G('add this prop to the downloads page')] if p['print'] else []
        down += ['The firmware: nothing to download, the <a href="install-firmware-and-app.html">web flasher</a> installs it', '<a href="led-prop-app.html">The Pixel Props app</a>']
        g = dict(noindex=True,
                 title=f'DIY {name}: How to Build It | Pixel Props', desc=f'Draft build guide for a DIY {lname} running the open-source Pixel Props ESP32 firmware and app.',
                 h1=f'DIY {lname}: how to build it', prop_name=name, prop_page=p['page'],
                 intro_html=BANNER + f'A step-by-step guide to building your own {lname}. Take your time, tick off each step as you go, and ask in the Facebook group whenever you get stuck: we are happy to help.',
                 skill=p['skill'],
                 badges_html=['Time: ' + G(p['time']), 'Soldering: yes', '3D printing: ' + ('yes ' if p['print'] else 'no ') + G('check')],
                 parts=[
                     dict(title='Before you start', steps=[
                         dict(title='What you will build', photo=(f'The finished {lname}', f'{S}finished.jpg'), text=[p['what'], G('check this description')]
                              + ([p['repeat']] if p.get('repeat') else [])),
                         dict(title='Skills you need', photo=('Hands soldering a wire onto an LED strip pad', 'images/build/skills-soldering.jpg'),
                              list=['Basic soldering: wires onto pads, then heat shrink'] + (['3D printing, or someone who can print the parts for you'] if p['print'] else []) + ['Using a phone app', 'No coding: the firmware is ready to install'],
                              tip='Skill level guess: ' + p['skill'] + ' ' + G('check')),
                         dict(title='How long it takes', photo=('The parts laid out on the bench', f'{S}parts-laid-out.jpg'), list=['Building: ' + G(p['time']), 'Installing the firmware: a few minutes']),
                         dict(title='How the build goes', photo=('The stages of the build', f'{S}overview.jpg'),
                              text=['First you install the firmware on the bare ESP32 board and check it appears in the app. Then ' + p['stages'] + ', test everything, and close it up. ' + G('check')])]),
                     dict(title='What you need (parts and tools)', steps=[
                         dict(title='Prop materials', photo=('All the prop materials together', f'images/build/parts/{k}-materials.jpg'), text=[G('one line about the materials')], wide_html=bom_table(mats)),
                         dict(title='Electronics', photo=('All the electronics together', f'images/build/parts/{k}-electronics.jpg'), text=['Use APA102 or HD107 LEDs only.' if not p.get('lasers') else G('one line')], wide_html=bom_table(elec)),
                         dict(title='Tools', photo=('The tools laid out', 'images/build/tools/tools-together.jpg'), text=['A basic soldering kit covers most of it.'], wide_html=tools_grid(tools)),
                         dict(title='Downloads', photo=('Screenshot: the downloads', 'images/build/downloads-page.png'), list=down)]),
                     dict(title='Flash the ESP32 first', intro='Do this before any soldering. If the bare board takes the firmware and shows up in the app, you know it is good.', steps=[
                         dict(title='Plug in the bare board', photo=('The bare ESP32 board plugged into a laptop by USB', 'images/build/flash-01-usb.jpg'), text=['Plug the bare ESP32 board into your computer with a USB data cable.']),
                         dict(title='Install with the web flasher', photo=('Screenshot: the web flasher installing', 'images/build/pixel-props-web-flasher.png'),
                              text=['Open the web flasher in Chrome or Edge. Press Connect, choose the board\'s USB port, then Install. Full instructions are on the <a href="install-firmware-and-app.html">install page</a>.'],
                              warn='Don\'t unplug the board while it is installing.', html=FLASHER),
                         dict(title='Check it shows up in the app', photo=('Screenshot: the board in the app', 'images/build/flash-02-app.png'), text=['Power the board again and check it appears in the Pixel Props app.'])]),
                     dict(title=f'Build the {lname}', intro=p.get('build_intro', ''), steps=build_steps),
                     dict(title='Finish and test', steps=finish)],
                 safety_intro='Lithium batteries and soldering irons both need a bit of care.', safety=safety,
                 mistakes=['Soldering before installing the firmware: if the board is faulty, everything has to come off again.'] + ([] if p.get('lasers') else
                          ['Using LEDs other than APA102 or HD107: they won\'t work properly with Pixel Props.', 'Strip the wrong way round: data must go in at the end the arrows point away from.',
                           'Data and clock swapped: the LEDs stay dark or flicker.']) + ['Closing it up before testing everything.'],
                 trouble=[('The web flasher can\'t find the board', 'Try another USB cable (some only charge), another USB port, and Chrome or Edge.'),
                          ('The board doesn\'t show up in the app', 'Check it is powered and the install finished. Close and reopen the app, and keep the phone close.'),
                          ('Only some LEDs light', 'Check the LED count in Prop settings, then the clock wire.'), (G('what you see'), G('what to try'))],
                 next_html=f'Share your {lname} in the gallery and the Facebook group, and try your own pictures from the app.',
                 next_links=[(p['page'], f'About the {lname}'), ('led-prop-app.html', 'The app'), ('led-prop-gallery.html', 'Gallery')])
        return g

    def sheet(g, p):
        out = os.path.join('..', 'build-guides', p['file'][:-5] + '.md')
        if os.path.exists(out):
            return
        L = [f'# {plain(g["h1"])}: fill-in sheet', '', 'Draft made from best guesses. Fix anything marked [P to confirm], then ask Claude to update the page.', '',
             f'Skill required: {p["skill"]} [P to confirm]', f'Build time: [P to confirm: {p["time"]}]', '']
        for pi, part in enumerate(g['parts'], 1):
            L += [f'## Part {pi}: {plain(part["title"])}', '']
            for si, s in enumerate(part['steps'], 1):
                L.append(f'### Step {pi}.{si}: {plain(s["title"])}')
                if s.get('photo'):
                    L.append(f'Photo: {s["photo"][1]}')
                for x in s.get('text', []):
                    L.append('Text: ' + plain(x))
                for x in s.get('list', []):
                    L.append('- ' + plain(x))
                for key in ('tip', 'warn'):
                    if s.get(key):
                        L.append(('Tip: ' if key == 'tip' else 'Warning: ') + plain(s[key]))
                L.append('')
            L += ['---', '']
        io.open(out, 'w', encoding='utf-8', newline='\r\n').write('\n'.join(L))
        print('wrote', out)

    for p in PROPS:
        g = guide(p)
        render(g, p['file'])
        sheet(g, p)


# ---------------------------------------------------------------- the props (all guesses except where noted)
PROPS = [
    dict(name='Pixel hoop', file='build-led-hoop.html', page='led-hoop.html', skill='Intermediate', time='about 6 hours', print=True, spin=True,
         leds='330 to 370', what='A smart LED hula hoop: 330 to 370 LEDs (500+ on the top-spec hoop) in 19 mm tubing, with an internal power switch, hidden bolt closure and foam inserts that cut vibration.',
         stages='you cut the tubing, fit the LED strip inside, fit the electronics and battery, add the foam inserts',
         materials=['19 mm hoop tubing', 'Printed hoop ends', 'Foam inserts', 'Bolt for the closure'],
         steps=[('Cut the tubing', 'Cut the tubing to length for your hoop size.'), ('Fit the LED strip', 'Slide the LED strip into the tubing, LEDs facing out.'),
                ('Fit the electronics and battery', 'The board, switch and battery sit inside the tubing at the join.'), ('Add the foam inserts', 'The foam inserts hold everything still and cut vibration.')]),
    dict(name='Pixel poi', file='build-led-pixel-poi.html', page='led-pixel-poi.html', skill='Beginner', time='about 2 hours per poi', print=True, spin=True, sensor=False,
         leds='36 or 72 (the long poi is 72 pixels)', what='A pixel poi head: Poi 36 or Poi 72, the long poi being 72 pixels. Basic poi are quick and simple to build.',
         repeat='<b>This guide builds one poi.</b> Repeat it for the second one.',
         stages='you print the head, cut and solder the LED strip, fit the electronics and battery in the handle end, and add the tether',
         materials=['Printed poi head parts', 'Clear tube for the LEDs', 'Tether and handle'],
         steps=[('Print the head', 'Print the poi head parts.'), ('Prepare the LED strip', 'Cut the strip to 36 or 72 LEDs and tin the four pads at the input end.'),
                ('Fit the strip in the tube', 'Slide the strip into the clear tube, LED 1 nearest the electronics.'), ('Fit the electronics and battery', 'The board, switch and battery go in the end of the poi.'),
                ('Add the tether', 'Fix the tether and handle to the poi head.')]),
    dict(name='Pixel contact poi', file='build-pixel-contact-poi.html', page='led-contact-poi.html', skill='Beginner', time='about 2 hours per poi', print=True, spin=True,
         leds='how many', what='Pixel contact poi for contact work, built from the poi design, with its own prop type in the firmware.',
         repeat='<b>This guide builds one contact poi.</b> Repeat it for the second one.',
         stages='you print the parts, fit the LED strip, fit the electronics and battery, and close it up',
         materials=['Printed contact poi parts', 'Clear tube for the LEDs', 'Contact ball or grip'],
         steps=[('Print the parts', 'Print the contact poi parts.'), ('Prepare the LED strip', 'Cut the strip to length and tin the four pads at the input end.'),
                ('Fit the strip', 'Fit the strip in its tube, LED 1 nearest the electronics.'), ('Fit the electronics and battery', 'The board, switch and battery go inside the body.')]),
    dict(name='Pixel fans', file='build-led-pixel-fans.html', page='led-pixel-fans.html', skill='Intermediate', time='about 4 hours per fan', print=True, spin=True, sensor=True, outputs=3,
         leds='30 per spoke', what='Three-spoke LED fans, sharing the dragon staff\'s three-output firmware.',
         repeat='<b>This guide builds one fan.</b> Repeat it for the second one.',
         stages='you print the hub, make the three LED spokes, wire them to the three LED outputs, fit the battery',
         materials=['Printed fan hub and handle', 'Spoke tubes', 'Spoke end caps'],
         steps=[('Print the hub', 'Print the fan hub and handle.'), ('Prepare the LED spokes', 'Cut three lengths of LED strip and tin the four pads at the hub end of each.'),
                ('Fit the spokes', 'Fit each strip in its spoke tube and the tubes into the hub.'), ('Fit the electronics and battery', 'The board, sensor, switch and battery sit in the hub or handle.')]),
    dict(name='Pixel grenades', file='build-pixel-grenades.html', page='led-pixel-grenades.html', skill='Beginner', time='about 2 hours each', print=True, spin=False,
         leds='how many', what='Pixel grenades with a twist-lock base.',
         stages='you print the body and twist-lock base, fit the LEDs, fit the electronics and battery',
         materials=['Printed grenade body', 'Printed twist-lock base', 'Clear or diffuser shell'],
         steps=[('Print the body and base', 'Print the grenade body and the twist-lock base.'), ('Fit the LEDs', 'Fit the LED strip inside the body.'),
                ('Fit the electronics and battery', 'The board, switch and battery sit in the base.'), ('Close the twist-lock', 'Twist the base on to close it.')]),
    dict(name='Pixel handles', file='build-pixel-handles.html', page='led-pixel-handles.html', skill='Beginner', time='about 2 hours per handle', print=True, spin=True,
         leds='how many', what='LED pixel handles, with their own prop type in the firmware and the same app and patterns as the other props.',
         repeat='<b>This guide builds one handle.</b> Repeat it for the second one.',
         stages='you print the handle, fit the LED strip, fit the electronics and battery',
         materials=['Printed handle parts', 'Clear tube for the LEDs', 'Grip tape'],
         steps=[('Print the handle', 'Print the handle parts.'), ('Fit the LED strip', 'Fit the strip in the clear tube.'), ('Fit the electronics and battery', 'The board, switch and battery go inside the handle.')]),
    dict(name='Pixel sword', file='build-pixel-sword.html', page='led-pixel-sword.html', skill='Intermediate', time='about 4 hours', print=True, spin=True,
         leds='how many', what='The Pixel Sword shows patterns and pictures along its blade, with its own prop type in the firmware.',
         stages='you print the hilt, fit the LED strip in the blade, fit the electronics and battery in the hilt',
         materials=['Blade tube', 'Printed hilt parts', 'Blade tip cap'],
         steps=[('Print the hilt', 'Print the hilt parts.'), ('Prepare the blade', 'Cut the LED strip to the blade length and fit it in the blade tube.'),
                ('Fit the electronics and battery', 'The board, switch and battery go in the hilt.'), ('Fix the blade to the hilt', 'Fix the blade firmly into the hilt.')]),
    dict(name='Pixel rope dart', file='build-pixel-rope-dart.html', page='led-pixel-rope-dart.html', skill='Intermediate', time='about 3 hours', print=True, spin=True,
         leds='how many', what='A pixel rope dart.',
         stages='you print the dart body, fit the LEDs, fit the electronics and battery, and attach the rope',
         materials=['Printed dart body', 'Clear section for the LEDs', 'Rope'],
         steps=[('Print the dart', 'Print the dart body.'), ('Fit the LEDs', 'Fit the LED strip in the clear section.'), ('Fit the electronics and battery', 'The board, switch and battery go inside the dart.'),
                ('Attach the rope', 'Fix the rope firmly to the dart.')]),
    dict(name='Pixel levi wand', file='build-pixel-levi-wand.html', page='led-levi-wand.html', skill='Intermediate', time='about 3 hours', print=True, spin=True,
         leds='how many', what='A pixel levi wand.',
         stages='you make the wand tube, fit the LED strip, fit the electronics and battery, and add the end caps',
         materials=['Wand tube', 'Printed end caps', 'Levi string'],
         steps=[('Prepare the tube', 'Cut the wand tube to length.'), ('Fit the LED strip', 'Slide the LED strip into the tube.'), ('Fit the electronics and battery', 'The board, switch and battery go in one end.'),
                ('Fit the end caps', 'Fit the end caps.')]),
    dict(name='Laser poi', file='build-laser-poi.html', page='laser-poi.html', skill='Advanced', time='about 3 hours per poi', print=True, spin=True, lasers=True,
         leds='how many lasers', what='Poi with lasers.', repeat='<b>This guide builds one poi.</b> Repeat it for the second one.',
         stages='you print the head, fit and wire the laser modules, fit the electronics and battery',
         materials=['Printed poi head parts', 'Tether and handle'],
         steps=[('Print the head', 'Print the poi head parts.'), ('Fit the lasers', 'Fit the laser modules in the head.'), ('Fit the electronics and battery', 'The board, switch and battery go in the head.')]),
    dict(name='Laser hoop', file='build-laser-hoop.html', page='laser-hoop.html', skill='Advanced', time='about 6 hours', print=True, spin=True, lasers=True,
         leds='how many lasers', what='A hoop with lasers.',
         stages='you cut the tubing, fit and wire the lasers, fit the electronics and battery',
         materials=['Hoop tubing', 'Printed hoop ends'],
         steps=[('Cut the tubing', 'Cut the tubing to length.'), ('Fit the lasers', 'Fit the laser modules around the hoop.'), ('Fit the electronics and battery', 'The board, switch and battery go inside the tubing.')]),
]
