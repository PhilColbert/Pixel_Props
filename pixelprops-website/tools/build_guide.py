"""Makes seo-site/build-led-dragon-staff.html, build-template.html and bom/led-dragon-staff-bom.csv.
Header, footer and styles come from led-dragon-staff.html so the menu matches. Run from seo-site.
Layout: Contents box, Parts (H2) with numbered Steps (H3, anchor ids, photo slot, short text,
optional Tip / Warning, and a "Done?" tick saved in the browser), then Safety, Common mistakes,
Troubleshooting and Next steps.
"""
import os
import csv, html, io, json, re

NL = '\r\n'
src = io.open('led-dragon-staff.html', encoding='utf-8', newline='').read()
HEAD = src[:src.index('</header>') + len('</header>')]
FOOT = src[src.index('<footer'):]
E = html.escape
from urllib.parse import quote as _q

# True: draft and coming-soon pages are open to Google and listed in sitemap.xml (P, 2026-12-18).
# Set to False to hide them again.
DRAFTS_IN_GOOGLE = True
URLQ = lambda p: _q(p, safe='/')


def plain(s):
    return re.sub(r'<[^>]+>', '', s).replace('&amp;', '&')


def conf(s):
    return f'<span class="tbc">[P to confirm: {E(s)}]</span>'


CSS = """
.bg{max-width:860px;margin:0 auto;padding:0 20px}
.tbc{color:#FF8A3D;font-weight:600}
.bg h2{margin:0;font-family:'Exo 2',sans-serif;font-weight:800;font-size:clamp(26px,4vw,34px);line-height:1.15}
.bg h3{margin:0;font-family:'Exo 2',sans-serif;font-weight:700;font-size:21px;line-height:1.25}
.bg p,.bg li{color:#B8C2D0;font-size:17px;line-height:1.6}
.bg p{margin:0}
.bg ul,.bg ol{margin:0;padding-left:22px;display:flex;flex-direction:column;gap:4px}
.part{padding:44px 0;border-top:1px solid #273140;display:flex;flex-direction:column;gap:22px;scroll-margin-top:16px}
details.fold{padding:0;gap:0;scroll-margin-top:70px}
details.fold>summary{list-style:none;cursor:pointer;display:flex;align-items:center;gap:14px;padding:20px 4px;min-height:44px;border-radius:10px}
details.fold>summary::-webkit-details-marker{display:none}
details.fold>summary:hover .ft{color:#40E0FF}
details.fold>summary:focus-visible{outline:2px solid #40E0FF;outline-offset:2px}
.fh{flex:1;min-width:0;display:flex;flex-direction:column;gap:2px}
.fh .ft{font-family:'Exo 2',sans-serif;font-weight:800;font-size:clamp(21px,3.4vw,28px);line-height:1.2;color:#E9EEF5}
.fold .pc{font-size:14px;white-space:nowrap}
.fold .pc.all{color:#0B0D10;background:#3DDC84;border-radius:999px;padding:2px 10px}
.arrow{flex:none;width:40px;height:40px;border-radius:50%;border:1px solid #273140;background:#151A21;display:flex;align-items:center;justify-content:center;color:#40E0FF;transition:transform .2s}
.arrow::before{content:'';width:10px;height:10px;border-right:3px solid currentColor;border-bottom:3px solid currentColor;transform:translateY(-3px) rotate(45deg)}
details[open]>summary .arrow{transform:rotate(180deg)}
.fbody{display:flex;flex-direction:column;gap:22px;padding:4px 0 40px}
.topbar{position:sticky;top:0;z-index:20;background:rgba(11,13,16,.94);backdrop-filter:blur(6px);border-bottom:1px solid #273140;margin:0 -20px;padding:8px 20px}
.topbar .row{justify-content:space-between;gap:12px;flex-wrap:nowrap}
.topbar b{font-family:'Exo 2',sans-serif;font-size:14px;color:#E9EEF5;white-space:nowrap}
.topbar .bar{flex:1;height:10px}
.topbar a{font-size:14px;color:#40E0FF;white-space:nowrap}
.skill{display:flex;align-items:center;gap:12px;flex-wrap:wrap}
.skill-k{font-family:'Exo 2',sans-serif;font-weight:700;font-size:14px;letter-spacing:1px;text-transform:uppercase;color:#8A96A8}
.skill-bar{display:flex;gap:5px}
.skill-bar i{width:44px;height:12px;border-radius:4px;background:#0B0D10;border:1.5px solid #40E0FF}
.skill-bar i.on{background:#40E0FF;box-shadow:0 0 8px rgba(64,224,255,.45)}
.skill-v{font-family:'Exo 2',sans-serif;font-weight:700;font-size:16px;color:#E9EEF5}
@media (max-width:500px){.skill{gap:8px}.skill-k{font-size:12px}.skill-bar i{width:26px}}
.plink{flex:none;width:36px;height:36px;border-radius:50%;display:flex;align-items:center;justify-content:center;color:#8A96A8;text-decoration:none;position:relative}
.plink:hover,.plink:focus-visible{color:#40E0FF;background:#151A21}
.plink::before{content:'';width:14px;height:8px;border:2px solid currentColor;border-radius:5px;transform:rotate(-45deg) translate(-3px,0)}
.plink::after{content:'';position:absolute;width:14px;height:8px;border:2px solid currentColor;border-radius:5px;transform:rotate(-45deg) translate(3px,0)}
.plink.copied::before,.plink.copied::after{border-color:#3DDC84}
.copied-tip{position:absolute;right:0;top:-30px;background:#3DDC84;color:#0B0D10;font-size:13px;font-weight:700;padding:3px 8px;border-radius:6px;white-space:nowrap}
.foldall{display:flex;gap:16px;justify-content:flex-end;margin-top:8px}
.part-k{font-family:'Exo 2',sans-serif;font-weight:700;color:#40E0FF;font-size:14px;letter-spacing:1.5px;text-transform:uppercase}
.contents{background:#151A21;border:1px solid #273140;border-radius:14px;padding:18px 20px}
.contents h2{font-size:20px}
.contents ol{list-style:none;padding:0;margin:10px 0 0;gap:6px}
.contents ol ol{padding-left:16px;margin:4px 0 6px;gap:2px}
.contents a{color:#E9EEF5;text-decoration:none}.contents a:hover{color:#40E0FF}
.contents ol ol a{color:#8A96A8;font-size:15px}
.contents .prog{color:#8A96A8;font-size:14px;margin-top:10px}
.step{background:#151A21;border:1px solid #273140;border-radius:14px;padding:18px;display:grid;grid-template-columns:minmax(0,5fr) minmax(0,6fr);gap:18px;scroll-margin-top:60px}
.step.done{border-color:#3DDC84}
.step-body{display:flex;flex-direction:column;gap:10px}
.step h3 a{color:inherit;text-decoration:none}.step h3 a:hover{color:#40E0FF}
.step-n{color:#FF8A3D}
.bg pre{background:#0B0D10;border:1px solid #273140;border-radius:8px;padding:12px;overflow-x:auto;color:#E9EEF5;font-size:14px;line-height:1.5;margin:0}
.bg code{color:#40E0FF}
.shot{border:2px dashed #3A4556;border-radius:10px;background:#0B0D10;aspect-ratio:4/3;display:flex;flex-direction:column;justify-content:center;gap:6px;padding:12px;color:#8A96A8;font-size:14px;text-align:center}
.shot b{color:#E9EEF5;font-family:'Exo 2',sans-serif}
.shot code{color:#40E0FF;font-size:11px;word-break:break-all}
.step.nophoto{grid-template-columns:minmax(0,1fr)}
.viewer.big{aspect-ratio:auto;height:min(72vh,720px);min-height:300px}
@media (max-width:700px){.viewer.big{height:62vh}}
.vmore{display:inline-flex;align-items:center;gap:6px;margin-top:10px;min-height:44px;padding:8px 16px;border-radius:999px;border:1.5px solid #40E0FF;color:#40E0FF;font-weight:600;text-decoration:none}
.vmore:hover,.vmore:focus-visible{background:#40E0FF;color:#0B0D10}
.vfull{position:absolute;top:8px;right:8px;z-index:2;display:inline-flex;align-items:center;gap:4px;min-height:36px;padding:6px 12px;border-radius:999px;border:1.5px solid #40E0FF;background:rgba(11,13,16,.85);color:#40E0FF;font-weight:600;font-size:14px;font-family:inherit;line-height:1;text-decoration:none;cursor:pointer}
.vfull:hover,.vfull:focus-visible{background:#40E0FF;color:#0B0D10}
.viewer:fullscreen{border-radius:0;aspect-ratio:auto}
.viewer.solo:not(.live){height:0;aspect-ratio:auto;border:0;visibility:hidden}.photo .viewer.solo.live{margin-bottom:10px}
.viewer{position:relative;border:1px solid #273140;border-radius:12px;background:#0B0D10;aspect-ratio:4/3;overflow:hidden;display:flex;align-items:center;justify-content:center}
.viewer img{width:100%;height:100%;object-fit:cover;opacity:.55}
.viewer .vnote{position:absolute;left:12px;right:12px;bottom:12px;text-align:center;font-size:14px;color:#E9EEF5;background:rgba(11,13,16,.8);border-radius:8px;padding:8px}
.viewer.big{aspect-ratio:16/9}
.viewer.live{cursor:grab}.viewer.live .vnote{bottom:8px;font-size:12px;opacity:.8;pointer-events:none}
.plist{display:flex;flex-wrap:wrap;gap:8px;margin:0;padding:0;list-style:none}
.plist a{display:inline-flex;align-items:center;min-height:40px;padding:0 14px;border:1px solid #273140;border-radius:8px;background:#151A21;color:#E9EEF5;text-decoration:none;font-weight:600}
.plist a[aria-current=true]{border-color:#40E0FF;color:#40E0FF;background:#0E3A44}
.ppart{display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1fr);gap:20px;align-items:start;background:#151A21;border:1px solid #273140;border-radius:12px;padding:18px;scroll-margin-top:70px}
.ppart h3{margin:0 0 6px;font-family:'Exo 2',sans-serif}
.howprint{background:#0B0D10;border:1px solid #273140;border-radius:10px;padding:12px 14px}
.howprint ul{margin:6px 0 0;padding-left:18px}
@media (max-width:700px){.ppart{grid-template-columns:1fr}}
.photo img{width:100%;height:auto;border-radius:10px;border:1px solid #273140;display:block}
.tip,.warn{border-radius:10px;padding:10px 14px;font-size:16px;line-height:1.5}
.tip{background:#0E3A44;border-left:4px solid #40E0FF;color:#D7F6FF}
.warn{background:#3A1F12;border-left:4px solid #FF8A3D;color:#FFE3D1}
.tip b,.warn b{font-family:'Exo 2',sans-serif}
.done-box{display:flex;align-items:center;gap:10px;margin-top:4px;color:#8A96A8;font-size:15px;cursor:pointer;min-height:44px;user-select:none}
.done-box input{width:22px;height:22px;accent-color:#3DDC84;cursor:pointer}
.wide{grid-column:1/-1}
.tbl{overflow-x:auto;border:1px solid #273140;border-radius:10px}
.tbl table{width:100%;border-collapse:collapse;font-size:15px}
.tbl th,.tbl td{text-align:left;vertical-align:top;padding:9px 11px;border-bottom:1px solid #273140;color:#B8C2D0}
.tbl th{font-family:'Exo 2',sans-serif;color:#40E0FF;font-size:13px;text-transform:uppercase;letter-spacing:.5px}
.pic{width:64px;height:64px;border:2px dashed #3A4556;border-radius:8px;display:flex;align-items:center;justify-content:center;text-align:center;font-size:10px;line-height:1.2;color:#8A96A8}
.tools{display:grid;grid-template-columns:repeat(auto-fill,minmax(150px,1fr));gap:12px}
.tools .shot{aspect-ratio:1/1;font-size:12px}
.badges{display:flex;gap:8px;flex-wrap:wrap}
.badges span{font-size:14px;font-weight:600;color:#E9EEF5;border:1px solid #273140;background:#151A21;border-radius:999px;padding:4px 12px}
.btn{min-height:44px;display:inline-flex;align-items:center;padding:0 20px;border-radius:8px;background:#FF8A3D;color:#0B0D10;font-weight:700;text-decoration:none;font-family:'Exo 2',sans-serif;font-size:16px}
.btn2{min-height:44px;display:inline-flex;align-items:center;padding:0 20px;border-radius:8px;border:1px solid #273140;background:#151A21;color:#E9EEF5;font-weight:600;text-decoration:none;font-family:'Exo 2',sans-serif;font-size:16px}
.btn[aria-disabled=true]{opacity:.5;cursor:not-allowed}
.row{display:flex;gap:10px;flex-wrap:wrap;align-items:center}
.progress-card{background:#151A21;border:1px solid #273140;border-radius:14px;padding:16px 18px;display:flex;flex-direction:column;gap:12px}
.bar{height:12px;border-radius:999px;background:#0B0D10;border:1.5px solid #40E0FF;box-shadow:0 0 6px rgba(64,224,255,.25);overflow:hidden}
.bar span{display:block;height:100%;width:0;background:linear-gradient(90deg,#40E0FF,#3DDC84);transition:width .3s}
.linkbtn{background:none;border:0;padding:6px 0;color:#40E0FF;text-decoration:underline;font:inherit;cursor:pointer;min-height:36px}
.confirm{display:flex;gap:10px;flex-wrap:wrap;align-items:center;color:#E9EEF5}
.linkout{width:100%;min-height:40px;background:#0B0D10;color:#E9EEF5;border:1px solid #273140;border-radius:8px;padding:6px 10px;font-size:14px}
.pc{color:#3DDC84;font-size:13px;font-weight:600}
[hidden]{display:none!important}
@media (max-width:700px){.step{grid-template-columns:1fr}}
"""

JS = """<script>
(function(){
var key='pp-build:'+location.pathname, saved={};
try{saved=JSON.parse(localStorage.getItem(key)||'{}')||{};}catch(e){}
var boxes=[].slice.call(document.querySelectorAll('.done-box input'));
var ids=boxes.map(function(b){return b.getAttribute('data-step');});
// progress carried over in a link: #done=1-1.1-2.3-1
var m=location.hash.match(/^#done=([0-9.-]*)$/);
if(m){m[1].split('.').forEach(function(id){if(ids.indexOf('step-'+id)>=0)saved['step-'+id]=true;});
 store();history.replaceState(null,'',location.pathname+location.search);}
function store(){try{localStorage.setItem(key,JSON.stringify(saved));}catch(e){}}
function update(){
 var n=0;boxes.forEach(function(b){var on=!!saved[b.getAttribute('data-step')];b.checked=on;b.closest('.step').classList.toggle('done',on);if(on)n++;});
 var pct=boxes.length?Math.round(100*n/boxes.length):0;
 document.querySelectorAll('[data-prog-text]').forEach(function(el){el.textContent=n+' of '+boxes.length+' steps done';});
 document.querySelectorAll('[data-bar]').forEach(function(bar){bar.style.width=pct+'%';bar.parentNode.setAttribute('aria-valuenow',pct);});
 document.querySelectorAll('[data-part-count]').forEach(function(el){var p=el.getAttribute('data-part-count');
  var all=boxes.filter(function(b){return b.getAttribute('data-step').indexOf('step-'+p+'-')===0;});
  var d=all.filter(function(b){return saved[b.getAttribute('data-step')];}).length;
  var full=d===all.length&&d>0;el.textContent=full?'All done ✓':d+' of '+all.length+' done';el.classList.toggle('all',full);});
 var next=ids.filter(function(id){return !saved[id];})[0];
 var c=document.getElementById('prog-continue');
 if(c){if(n===0){c.textContent=c.getAttribute('data-start')||'Start';c.href='#'+ids[0];}else if(next){c.textContent='Continue where you left off';c.href='#'+next;}else{c.textContent='All done! Next steps';c.href='#next';}}
 var tc=document.getElementById('top-continue');if(tc&&c){tc.href=c.href;tc.textContent=n===0?'Start':(next?'Continue':'Next steps');}
 return next;
}
boxes.forEach(function(b){b.addEventListener('change',function(){var id=b.getAttribute('data-step');if(b.checked)saved[id]=true;else delete saved[id];store();update();});});
var rs=document.getElementById('prog-reset'),rc=document.getElementById('prog-reset-confirm');
if(rs&&rc){rs.addEventListener('click',function(){rc.hidden=false;rs.setAttribute('aria-expanded','true');rc.querySelector('button').focus();});
 rc.querySelector('[data-yes]').addEventListener('click',function(){saved={};store();update();rc.hidden=true;rs.setAttribute('aria-expanded','false');say('Progress reset.');});
 rc.querySelector('[data-no]').addEventListener('click',function(){rc.hidden=true;rs.setAttribute('aria-expanded','false');rs.focus();});}
var cp=document.getElementById('prog-copy'),out=document.getElementById('prog-link');
function say(s){var el=document.getElementById('prog-msg');if(el){el.textContent=s;setTimeout(function(){el.textContent='';},4000);}}
if(cp){cp.addEventListener('click',function(){
 var done=ids.filter(function(id){return saved[id];}).map(function(id){return id.replace('step-','');});
 var url=location.origin+location.pathname+'#done='+done.join('.');
 if(navigator.clipboard&&window.isSecureContext){navigator.clipboard.writeText(url).then(function(){say('Link copied. Open it on another device to carry on there.');},function(){show();});}else show();
 function show(){out.hidden=false;out.value=url;out.focus();out.select();say('Copy this link to carry on on another device.');}
});}
var first=update();
// fold-out parts: open the right one for links, the Continue button and the address bar
var folds=[].slice.call(document.querySelectorAll('details.fold'));
function go(id,push){var el=document.getElementById(id);if(!el)return false;var d=el.closest('details');if(d)d.open=true;
 if(push)history.pushState(null,'','#'+id);setTimeout(function(){el.scrollIntoView({block:'start'});},0);return true;}
document.addEventListener('click',function(e){var pl=e.target.closest('.plink');if(pl){e.preventDefault();e.stopPropagation();
 var url=location.origin+location.pathname+pl.getAttribute('href');
 function ok(){pl.classList.add('copied');var tip=document.createElement('span');tip.className='copied-tip';tip.textContent='Link copied';pl.appendChild(tip);
  setTimeout(function(){pl.classList.remove('copied');tip.remove();},1800);}
 function old(){var ta=document.createElement('textarea');ta.value=url;ta.setAttribute('readonly','');ta.style.position='fixed';ta.style.opacity='0';document.body.appendChild(ta);ta.select();
  var done=false;try{done=document.execCommand('copy');}catch(x){}ta.remove();if(done)ok();else{history.replaceState(null,'',pl.getAttribute('href'));}}
 if(navigator.clipboard&&window.isSecureContext){navigator.clipboard.writeText(url).then(ok,old);}else old();
 return;}
 var a=e.target.closest('a[href^="#"]');if(!a)return;var id=a.getAttribute('href').slice(1);
 if(!id||id.indexOf('done=')===0)return;var el=document.getElementById(id);if(el&&el.closest('details')){e.preventDefault();go(id,true);}});
window.addEventListener('hashchange',function(){go(location.hash.slice(1),false);});
if(location.hash.length>1&&!go(location.hash.slice(1),false)){}
else if(location.hash.length<2&&first&&Object.keys(saved).length){var fe=document.getElementById(first);if(fe&&fe.closest('details'))fe.closest('details').open=true;}
var oa=document.getElementById('open-all'),ca=document.getElementById('close-all');
if(oa)oa.addEventListener('click',function(){folds.forEach(function(d){d.open=true;});});
if(ca)ca.addEventListener('click',function(){folds.forEach(function(d){d.open=false;});});
})();
</script>"""


def H(s):
    """Escape text, but keep the orange [P to confirm] notes made by conf() as HTML."""
    return s if 'class="tbc"' in s else E(s)


def shot(desc, fname):
    return (f'<div class="shot" role="img" aria-label="Photo to come: {E(plain(desc))}"><b>Photo to come</b>'
            f'<span>{desc}</span><code>{E(fname)}</code></div>')


SKILLS = ['Beginner', 'Intermediate', 'Advanced']


def skill_bar(level):
    # level: 'Beginner', 'Intermediate' or 'Advanced' (None = no bar, e.g. the install page)
    if not level:
        return ''
    n = SKILLS.index(level) + 1
    segs = ''.join(f'<i class="on"></i>' if i < n else '<i></i>' for i in range(3))
    return (f'<div class="skill" role="img" aria-label="Skill required: {level} ({n} of 3)"><span class="skill-k">Skill required</span>'
            f'<span class="skill-bar skill-{n}" aria-hidden="true">{segs}</span><span class="skill-v" aria-hidden="true">{level}</span></div>')


def render(g, out):
    t = HEAD
    url = 'https://www.pixelprops.co.uk/' + out
    t = re.sub(r'<title>.*?</title>', f'<title>{E(g["title"])}</title>', t)
    for pat, val in [(r'(<meta name="description" content=")[^"]*', g['desc']), (r'(<meta property="og:description" content=")[^"]*', g['desc']),
                     (r'(<meta property="og:title" content=")[^"]*', g['title']), (r'(<link rel="canonical" href=")[^"]*', url),
                     (r'(<meta property="og:url" content=")[^"]*', url)]:
        t = re.sub(pat, lambda m, v=val: m.group(1) + E(v), t)
    if g.get('noindex') == 'always' or (g.get('noindex') and not DRAFTS_IN_GOOGLE):
        t = t.replace('<meta name="viewport"', '<meta name="robots" content="noindex">' + NL + '<meta name="viewport"', 1)
    t = t.replace('</style>', CSS.strip().replace('\n', NL) + NL + '</style>', 1)
    t = re.sub(r'<script type="application/ld\+json">.*?</script>\s*', '', t, flags=re.S)
    mid = g.get('crumbs', [('LED Pixel Props', 'led-pixel-props.html'), (g.get('prop_name'), g.get('prop_page'))])
    last = g.get('crumb', 'Build guide')
    crumbs = [('Home', 'https://www.pixelprops.co.uk/')] + [(n, 'https://www.pixelprops.co.uk/' + h) for n, h in mid] + [(last, url)]
    ld = {"@context": "https://schema.org", "@type": "BreadcrumbList", "itemListElement": [
        {"@type": "ListItem", "position": i + 1, "name": n, "item": u} for i, (n, u) in enumerate(crumbs)]}
    t = t.replace('</head>', '<script type="application/ld+json">' + json.dumps(ld, ensure_ascii=False) + '</script>' + NL + '</head>', 1)
    t = t.replace('<a href="led-dragon-staff.html" aria-current="page">', '<a href="led-dragon-staff.html">')
    if out == 'build-your-first-led-prop.html':   # mark "Start here" in the menu as the current page
        t = t.replace('<a href="build-your-first-led-prop.html" style="min-height: 40px; display: inline-flex; align-items: center; padding: 0 10px; border-radius: 8px; text-decoration: none; font-family: \'Exo 2\', sans-serif; font-weight: 600; font-size: 15px; color: #E9EEF5">',
                      '<a href="build-your-first-led-prop.html" aria-current="page" style="min-height: 40px; display: inline-flex; align-items: center; padding: 0 10px; border-radius: 8px; text-decoration: none; font-family: \'Exo 2\', sans-serif; font-weight: 600; font-size: 15px; color: #40E0FF; background: #0E3A44">', 1)
    if g.get('not_prop'):
        t = t.replace('font-size: 15px; color: #40E0FF; background: #0E3A44">LED Pixel Props</a>', 'font-size: 15px; color: #E9EEF5">LED Pixel Props</a>')
        t = t.replace('aria-label="Show the LED Pixel Props menu" style="color: #40E0FF">', 'aria-label="Show the LED Pixel Props menu">')

    # contents
    toc = []
    for pi, part in enumerate(g['parts'], 1):
        sub = ''.join(f'<li><a href="#step-{pi}-{si}">Step {pi}.{si}: {H(s["title"])}</a></li>' for si, s in enumerate(part['steps'], 1))
        toc.append(f'<li><a href="#part-{pi}"><b>Part {pi}: {H(part["title"])}</b></a> <span class="pc" data-part-count="{pi}"></span><ol>{sub}</ol></li>')
    for sid, name in [('safety', 'Stay safe'), ('mistakes', 'Common mistakes'), ('troubleshooting', 'Troubleshooting'), ('next', 'Next steps')]:
        toc.append(f'<li><a href="#{sid}"><b>{name}</b></a></li>')

    o = [f'<main class="bg">',
         '<div class="topbar"><div class="row"><b data-prog-text aria-live="off">0 steps done</b>'
         '<div class="bar" role="progressbar" aria-label="Steps done" aria-valuemin="0" aria-valuemax="100" aria-valuenow="0"><span data-bar></span></div>'
         '<a id="top-continue" href="#part-1">Start</a></div></div>',
         f'<div style="padding: 48px 0 28px; display: flex; flex-direction: column; gap: 16px">',
         '<nav aria-label="Breadcrumb" style="font-size: 14px; color: #8A96A8"><a href="/">Home</a> / '
         + ''.join(f'<a href="{h}">{E(n)}</a> / ' for n, h in mid) + f'<span aria-current="page">{E(last)}</span></nav>',
         f'<span class="part-k">{E(g.get("kicker", "Build guide"))}</span>',
         f'<h1 style="margin: 0; font-family: \'Exo 2\', sans-serif; font-weight: 800; font-size: clamp(30px, 5vw, 46px); line-height: 1.1">{E(g["h1"])}</h1>',
         skill_bar(g.get('skill')),
         f'<p>{g["intro_html"]}</p>',
         '' if not g['badges_html'] else '<div class="badges">' + ''.join(f'<span>{x}</span>' for x in g['badges_html']) + '</div>',
         '<div class="progress-card"><div class="row" style="justify-content: space-between"><b data-prog-text aria-live="polite">0 steps done</b>'
         f'<a class="btn" id="prog-continue" href="#part-1" data-start="{E(g.get("start", "Start the build"))}">{E(g.get("start", "Start the build"))}</a></div>'
         '<div class="bar" role="progressbar" aria-label="Build progress" aria-valuemin="0" aria-valuemax="100" aria-valuenow="0"><span data-bar></span></div>'
         '<div class="row" style="font-size: 15px"><button type="button" class="linkbtn" id="prog-copy">Copy my progress link</button>'
         '<button type="button" class="linkbtn" id="prog-reset" aria-expanded="false" aria-controls="prog-reset-confirm">Reset progress</button>'
         '<span id="prog-msg" role="status" style="color: #3DDC84"></span></div>'
         '<div id="prog-reset-confirm" class="confirm" hidden><span>Untick every step on this guide?</span>'
         '<button type="button" class="btn2" data-yes>Yes, reset</button><button type="button" class="btn2" data-no>Cancel</button></div>'
         '<input id="prog-link" type="text" readonly hidden aria-label="Your progress link" class="linkout">'
         '<p class="prog">Your ticks are saved only in this browser, on this device. No account, nothing sent anywhere.</p></div>',
         '</div>',
         '<div class="foldall"><button type="button" class="linkbtn" id="open-all">Open all parts</button><button type="button" class="linkbtn" id="close-all">Close all</button></div>']
    simple = g.get('simple')  # short topic pages: no ticks, no progress bar, sections always open
    if simple:
        o = [x for x in o if not x.startswith(('<div class="topbar"', '<div class="progress-card"', '<div class="foldall"'))]

    for pi, part in enumerate(g['parts'], 1):
        if simple:
            o.append(f'<section class="part" id="{part.get("id", f"part-{pi}")}"><h2>{H(part["title"])}</h2>')
        else:
          o.append(f'<details class="part fold" id="part-{pi}"><summary><span class="fh"><span class="part-k">Part {pi}</span>'
                 f'<h2 class="ft">{H(part["title"])}</h2></span><span class="pc" data-part-count="{pi}"></span>'
                 f'<a class="plink" href="#part-{pi}" title="Copy a link to Part {pi}" aria-label="Copy a link to Part {pi}"></a><span class="arrow" aria-hidden="true"></span></summary>'
                 '<div class="fbody">')
        if part.get('intro'):
            o.append(f'<p>{part["intro"]}</p>')
        for si, s in enumerate(part['steps'], 1):
            sid = f'step-{pi}-{si}'
            body = ''.join(f'<p>{x}</p>' for x in s.get('text', []))
            if s.get('list'):
                body += '<ul>' + ''.join(f'<li>{x}</li>' for x in s['list']) + '</ul>'
            if s.get('tip'):
                body += f'<div class="tip"><b>Tip:</b> {s["tip"]}</div>'
            if s.get('warn'):
                body += f'<div class="warn"><b>Warning:</b> {s["warn"]}</div>'
            if s.get('html'):
                body += s['html']
            if not simple:
                body += (f'<label class="done-box"><input type="checkbox" data-step="{sid}"> Done? Tick when this step is finished</label>')
            photo = '' if s.get('nophoto') else f'<div class="photo">{s.get("img_html") or shot(s["photo"][0], s["photo"][1])}</div>'
            wide = s.get('wide_html', '')
            o.append(f'<article class="step{" nophoto" if s.get("nophoto") else ""}" id="{sid}">{photo}<div class="step-body">'
                     + ('' if simple and not s['title'] else f'<h3><a href="#{sid}">{H(s["title"])}</a></h3>' if simple else f'<h3><a href="#{sid}"><span class="step-n">Step {pi}.{si}:</span> {H(s["title"])}</a></h3>') + f'{body}</div>'
                     + (f'<div class="wide">{wide}</div>' if wide else '') + '</article>')
        o.append('</section>' if simple else '</div></details>')

    def listsec(sid, title, intro, items):
        return (f'<details class="part fold" id="{sid}"><summary><span class="fh"><h2 class="ft">{E(title)}</h2></span>'
                '<span class="arrow" aria-hidden="true"></span></summary><div class="fbody">' + (f'<p>{intro}</p>' if intro else '')
                + '<ul>' + ''.join(f'<li>{x}</li>' for x in items) + '</ul></div></details>')
    if g.get('safety'):
        o.append(listsec('safety', 'Stay safe', g.get('safety_intro', ''), g['safety']))
    if g.get('mistakes'):
        o.append(listsec('mistakes', 'Common mistakes', '', g['mistakes']))
    if g.get('trouble'):
      o.append('<details class="part fold" id="troubleshooting"><summary><span class="fh"><h2 class="ft">Troubleshooting</h2></span>'
             '<span class="arrow" aria-hidden="true"></span></summary><div class="fbody"><div class="tbl"><table><thead><tr><th scope="col">What you see</th>'
             '<th scope="col">What to try</th></tr></thead><tbody>' + ''.join(f'<tr><td>{a}</td><td>{b}</td></tr>' for a, b in g['trouble'])
             + '</tbody></table></div></div></details>')
    if 'next_html' in g:   # leave next_html out for a page with no "Next steps" box
      o.append(f'<section class="part" id="next"><h2>Next steps</h2><p>{g["next_html"]}</p><div class="row">'
             '<a class="btn" href="https://www.facebook.com/groups/701839046932081">Ask in the Facebook group</a>'
             + ''.join(f'<a class="btn2" href="{h}">{E(n)}</a>' for h, n in g['next_links']) + '</div></section>')
    o.append('</main>')
    page = t + NL + NL.join(o) + NL + JS + NL + FOOT
    io.open(out, 'w', encoding='utf-8', newline='').write(page)
    print('wrote', out)


# Guides not finished yet: the full guide goes to ..\drafts\ and the live page shows "coming soon".
# When a guide is finished, set it to True here, run this script, and add the page back to sitemap.xml.
READY = {'build-led-dragon-staff.html': True, 'install-firmware-and-app.html': True}
DRAFTS = os.path.join('..', 'drafts')


def coming_soon(g, out, text, back):
    t = HEAD
    url = 'https://www.pixelprops.co.uk/' + out
    t = re.sub(r'<title>.*?</title>', f'<title>{E(g["title"])}</title>', t)
    for pat, val in [(r'(<meta name="description" content=")[^"]*', g['desc']), (r'(<meta property="og:description" content=")[^"]*', g['desc']),
                     (r'(<meta property="og:title" content=")[^"]*', g['title']), (r'(<link rel="canonical" href=")[^"]*', url),
                     (r'(<meta property="og:url" content=")[^"]*', url)]:
        t = re.sub(pat, lambda m, v=val: m.group(1) + E(v), t)
    if not DRAFTS_IN_GOOGLE:
        t = t.replace('<meta name="viewport"', '<meta name="robots" content="noindex">' + NL + '<meta name="viewport"', 1)
    t = t.replace('</style>', CSS.strip().replace('\n', NL) + NL + '</style>', 1)
    t = re.sub(r'<script type="application/ld\+json">.*?</script>\s*', '', t, flags=re.S)
    t = t.replace('<a href="led-dragon-staff.html" aria-current="page">', '<a href="led-dragon-staff.html">')
    o = ['<main class="bg">',
         '<section style="padding: 72px 0 80px; display: flex; flex-direction: column; gap: 18px; align-items: flex-start">',
         '<span class="part-k">Coming soon</span>',
         f'<h1 style="margin: 0; font-family: \'Exo 2\', sans-serif; font-weight: 800; font-size: clamp(30px, 5vw, 46px); line-height: 1.1">{E(g["h1"])}</h1>',
         f'<p style="max-width: 680px; font-size: 18px">{text}</p>',
         '<div class="row"><a class="btn" href="https://www.facebook.com/groups/701839046932081">Join the Facebook group</a>'
         + ''.join(f'<a class="btn2" href="{h}">{E(n)}</a>' for h, n in back) + '</div>',
         '</section>', '</main>']
    io.open(out, 'w', encoding='utf-8', newline='').write(t + NL + NL.join(o) + NL + FOOT)
    print('wrote', out, '(coming soon)')


def bom_table(groups):
    rows = []
    for part, qty, notes, where, cost, img in groups:
        rows.append(f'<tr><td><div class="pic" role="img" aria-label="Photo to come: {E(plain(part))}" title="{E(img)}">Photo to come</div></td>'
                    f'<td><b style="color:#E9EEF5">{part}</b></td><td>{qty}</td><td>{notes}</td><td>{where}</td><td>{cost}</td></tr>')
    return ('<div class="tbl"><table><thead><tr><th scope="col">Picture</th><th scope="col">Part</th><th scope="col">Qty</th><th scope="col">Notes</th>'
            '<th scope="col">Where to buy</th><th scope="col">Rough cost</th></tr></thead><tbody>' + ''.join(rows) + '</tbody></table></div>')


def tools_grid(tools):
    return '<div class="tools">' + ''.join(shot(H(n), f) for n, f in tools) + '</div>'


def pin_table(pins):
    return ('<div class="tbl"><table><thead><tr><th scope="col">Connects</th><th scope="col">ESP32 pin</th><th scope="col">Wire colour</th></tr></thead><tbody>'
            + ''.join(f'<tr><td>{a}</td><td>{b}</td><td>{c}</td></tr>' for a, b, c in pins) + '</tbody></table></div>')


# ================================================================ dragon staff data
P_ = 'images/build/parts/'
MATERIALS = [
    ('Staff tube', '1', conf('material, length, diameter'), conf('shop'), conf('cost'), P_ + 'led-dragon-staff-tube.jpg'),
    ('Spoke tubes or rails', '6 or 8', 'One per spoke: 3 or 4 at each end. ' + conf('what and how long'), conf('shop'), conf('cost'), P_ + 'led-dragon-staff-spoke-tube.jpg'),
    ('Battery cap', '1', conf('is this the lid above, or a separate part? Threaded or snap-fit; the notes say a snap-fit is being tried'), conf('STL'), conf('cost'), P_ + 'led-dragon-staff-battery-cap.jpg'),
    ('Lead, for the balance weights', conf('how much'), 'You make the balance weights from this in Part 4. ' + conf('what form: rod, sheet or offcuts'), conf('shop'), conf('cost'), P_ + 'led-dragon-staff-lead.jpg'),
    ('Balance weights', conf('how many'), 'Small weights for evening out the spokes: made in Part 4, used in Part 5. ' + conf('the notes mention M3 lead slugs'), conf('shop'), conf('cost'), P_ + 'led-dragon-staff-weights.jpg')]
ELECTRONICS = [
    ('ESP32 board', '1', 'Any ESP32 board with 4, 8 or 16 MB flash, or the Pixel Props board (charger built in, micro USB). It must bring out GPIO 4, 12, 25, 27, 21, 23, 5, 18 and 34 (and 19 and 22 for four spokes).', conf('shop'), conf('cost'), P_ + 'esp32-board.jpg'),
    ('APA102 or HD107 LED strip, 144 LEDs/m', '3 spokes per end: 180 LEDs (1.25 m). 4 spokes per end: 232 LEDs (1.61 m)', '30 LEDs per spoke on a three-spoke staff, 29 on a four-spoke staff. APA102 or HD107 only. 144/m is 6.94 mm spacing, which the firmware\'s dragon picture maths is set up for.', conf('shop'), conf('cost'), P_ + 'apa102-led-strip-144.jpg'),
    ('MPU9250 motion sensor breakout', '1', 'Keeps the picture still and upright. Without it the dragon still runs, using the speed slider.', conf('shop'), conf('cost'), P_ + 'mpu9250-motion-sensor.jpg'),
    ('Lithium battery', conf('how many'), conf('cell type and size; the notes mention a 14500 cell'), conf('shop'), conf('cost'), P_ + 'lithium-battery.jpg'),
    ('On/off switch', '1', conf('type'), conf('shop'), conf('cost'), P_ + 'switch.jpg'),
    ('USB charger board', '1', 'Not needed with the Pixel Props board. ' + conf('which charger'), conf('shop'), conf('cost'), P_ + 'usb-charger-board.jpg'),
    ('Resistor 33 kΩ', '1', 'Battery level divider (top). Worked out from the firmware; ' + conf('check'), conf('shop'), conf('cost'), P_ + 'resistor-33k.jpg'),
    ('Resistor 150 kΩ', '1', 'Battery level divider (bottom). ' + conf('check'), conf('shop'), conf('cost'), P_ + 'resistor-150k.jpg'),
    ('Silicone wire for power', conf('length'), conf('gauge'), conf('shop'), conf('cost'), P_ + 'silicone-wire.jpg'),
    ('Thin wire for data and clock', conf('length'), conf('gauge'), conf('shop'), conf('cost'), P_ + 'thin-wire.jpg'),
    ('Connectors', conf('which and how many'), 'So the ends can come off for repairs. ' + conf('check'), conf('shop'), conf('cost'), P_ + 'connectors.jpg'),
    ('Heat shrink', 'A few pieces', 'Covers every joint.', conf('shop'), conf('cost'), P_ + 'heat-shrink.jpg')]
TOOLS = [('Soldering iron, solder and flux', 'images/build/tools/soldering-iron.jpg'), ('Wire strippers', 'images/build/tools/wire-strippers.jpg'),
         ('Side cutters', 'images/build/tools/side-cutters.jpg'), ('Multimeter', 'images/build/tools/multimeter.jpg'),
         ('Heat gun or lighter for heat shrink', 'images/build/tools/heat-gun.jpg'), ('3D printer (or printed parts from the group)', 'images/build/tools/3d-printer.jpg'),
         ('USB data cable and a computer', 'images/build/tools/usb-cable-computer.jpg'), ('Phone with the Pixel Props app', 'images/build/tools/phone-app.jpg'),
         ('Small digital scale (0.1 g), for balancing the spokes', 'images/build/tools/digital-scale.jpg'),
         ('Drill (a drill press makes it easier)', 'images/build/tools/drill.jpg'),
         ('2.5 mm drill bit (for M3 threads)', 'images/build/tools/drill-bit-2-5mm.jpg'), ('3.3 mm drill bit (for M4 threads)', 'images/build/tools/drill-bit-3-3mm.jpg'),
         ('M3 tap and M4 tap, with a tap wrench', 'images/build/tools/m3-m4-taps.jpg'),
         ('Disposable gloves, for handling lead', 'images/build/tools/gloves.jpg'),
         ('Safety glasses', 'images/build/tools/safety-glasses.jpg'), ('Flame torch', 'images/build/tools/flame-torch.jpg'),
         ('Lead cutter (strong scissors will do)', 'images/build/tools/lead-cutter.jpg')]
DIAGRAM = ('<figure style="margin: 0; display: flex; flex-direction: column; gap: 6px"><a href="diagrams/led-dragon-staff-wiring.svg">'
           '<img src="diagrams/led-dragon-staff-wiring.svg" width="1200" height="880" loading="lazy" '
           'alt="LED dragon staff wiring diagram: battery, switch and charger, ESP32 board, three APA102 LED spokes on GPIO 4/12, 25/27 and 21/23, MPU9250 motion sensor on GPIO 5 and 18, battery level on GPIO 34" '
           'style="width: 100%; height: auto; border-radius: 12px; border: 1px solid #273140"></a>'
           '<figcaption style="color: #8A96A8; font-size: 14px">Tap to open full size. Orange notes are still being checked.</figcaption></figure>')
FLASHER = '<div class="row"><a class="btn" href="web-flasher.html">Open the web flasher</a></div>'
ST = 'images/build/led-dragon-staff-'

# ---------------------------------------------------------------- 3D viewer areas
# Each viewer is a <div class="viewer" data-model="..."> box. While data-model is empty it shows the poster photo and
# "3D model coming soon". To switch on real 3D later: put the exported model file (e.g. models/dragon/staff-end.stl or .glb)
# in data-model and add one viewer script that finds .viewer[data-model] boxes and draws the model in them.
def viewer(poster, alt, model='', note='3D model coming soon: you\'ll be able to turn it and zoom in.', big=False, solo=False, link='', link_text='', pieces=''):
    # solo: hidden until the 3D model has loaded (used where a photo already sits underneath)
    # link: the page with the large model and details, shown as a link under the view. Without one (the page itself), a "Full screen" button appears once the 3D has loaded.
    # pieces: show each piece in its own colour. The name must be listed in PIECES in js/stl-viewer.js; put a pieces_key() under the view.
    return (f'<div class="viewer{" big" if big else ""}{" solo" if solo else ""}" data-model="{E(URLQ(model))}"{" data-pieces=" + pieces if pieces else ""} role="group" aria-label="{E(alt)}">'
            f'<img src="{E(poster)}" alt="" loading="lazy"><span class="vnote">{note}</span></div>' + (vmore(link, link_text) if link else ''))


def pieces_key(pieces, names):
    """The colour key under a full prop view. Hidden until the 3D has loaded; js/stl-viewer.js adds the coloured dots."""
    return (f'<ul data-pieces-key="{pieces}" aria-label="What each colour is" hidden style="flex-flow: row wrap; gap: 8px 20px; margin: 12px 0 0; padding: 0; list-style: none">'
            + ''.join(f'<li data-piece="{k}" style="display: flex; align-items: center; gap: 8px; margin: 0">{n}</li>' for k, n in names) + '</ul>')


VIEW_PART = 'View larger, with full details'
VIEW_STAFF = 'View the full 3D model and parts'


def vmore(link, text):
    """The link under a 3D view, to the page with the large model and all the details."""
    return f'<div><a class="vmore" href="{E(link)}">{E(text)} <span aria-hidden="true">&rarr;</span></a></div>'

# The dragon staff's printed parts. One entry per part: edit here, and the 3D model page and the 3D print files page both update.
# file: the STL under seo-site/. The same file is shown in the 3D viewer and downloaded by the Download button.
# Until the file is there, the viewer shows the photo with "3D model coming soon" and Download says "file coming soon".
DRAGON_POSTER = 'images/led-dragon-staff-3-spoke-head.jpg'
STL = 'led-props-stl/pixel-dragon-staff/3-spoke/'
DRAGON_MODEL = STL + 'COMPLETE-pixel-dragon-3-spoke.stl'   # one whole end of the staff, put together
DRAGON_PARTS = [
    dict(id='pebble-hub', name='Pebble hub', what='The hub at the end of the staff that the spokes fit into. ' + conf('check: what it holds'),
         per=conf('how many'), both=conf('how many'), file=STL + 'Pebble-hub.stl'),
    dict(id='lid', name='Lid', what='The lid that closes the hub. ' + conf('check'), per=conf('how many'), both=conf('how many'), file=STL + 'Lid.stl'),
    dict(id='spoke-bolt-cutter', name='Spoke bolt cutter (20 mm)', what=conf('what it is: a guide for cutting the spoke bolts to 20 mm?'),
         per=conf('how many'), both=conf('how many'), file=STL + 'spoke bolt cutter 20m,m.stl'),
    dict(id='end-cap', name='End cap (20 mm tube)', what='A cap for the end of a 20 mm tube. ' + conf('check: which tube, and where it goes'),
         per=conf('how many'), both=conf('how many'), file=STL + 'End cap (20 mm tube).stl'),
]
_listed = {p['file'] for p in DRAGON_PARTS} | {DRAGON_MODEL}
for _f in sorted(os.listdir(STL)) if os.path.isdir(STL) else []:
    if _f.lower().endswith('.stl') and STL + _f not in _listed:
        print('NOTE: not on the site yet, add it to DRAGON_PARTS:', STL + _f)
for _p in DRAGON_PARTS:
    if not os.path.exists(_p['file']):
        print('NOTE: file missing, shows as coming soon:', _p['file'])
VIEWER_JS = '<script type="module" src="js/stl-viewer.js"></script>'
PRINT_SETTINGS = ['Material: ' + conf('e.g. PETG or PLA'), 'Layer height: ' + conf('e.g. 0.2 mm'), 'Infill: ' + conf('%'),
                  'Walls: ' + conf('how many'), 'Supports: ' + conf('yes/no, where'), 'Which way up to print it: ' + conf('orientation')]
PART_PAGE = lambda p: f'led-dragon-staff-part-{p["id"]}.html'   # each printed part has its own page with its 3D model
MATERIALS[:0] = [(f'<a href="{PART_PAGE(p)}">3D printed: {H(p["name"])}</a>', p['per'], p['what'] + ' <a href="' + PART_PAGE(p) + '">See it in 3D</a>.',
                  'Print it yourself: <a href="' + PART_PAGE(p) + '">download</a>', conf('cost of filament'), P_ + f'led-dragon-staff-{p["id"]}.jpg') for p in DRAGON_PARTS]

dragon = dict(noindex=True,  # hidden from Google until the guide is finished
    title='DIY LED Dragon Staff: How to Build a Pixel Dragon Staff',
    desc='How to build an LED pixel dragon staff with three or four spokes, step by step: parts list, tools, firmware, wiring diagram with ESP32 pins.',
    h1='DIY LED dragon staff: how to build an LED pixel dragon staff',
    prop_name='LED dragon staff', prop_page='led-dragon-staff.html',
    intro_html=('A step-by-step guide to building your own LED pixel dragon staff, from the parts list to your first picture in the air. '
                'Take your time, tick off each step as you go, and ask in the Facebook group whenever you get stuck: we are happy to help.'),
    skill='Intermediate',
    badges_html=['Time: about 4 hours per side', 'Soldering: yes', '3D printing: yes'],
    parts=[
        dict(title='Before you start', steps=[
            dict(title='What you will build',
                 img_html=viewer(DRAGON_POSTER, '3D model of one end of the LED dragon staff', DRAGON_MODEL, solo=True)
                          + '<img src="images/led-dragon-staff-3-spoke-head.jpg" alt="Three-spoke LED pixel dragon staff head with clear LED spoke tubes and 3D printed hub" width="1600" height="1200" loading="lazy">' + vmore('led-dragon-staff-3d-model.html', VIEW_STAFF),
                 text=['A dragon staff with three or four LED spokes at each end. The spokes share one picture: each draws its own slice, and the motion sensor keeps it steady and upright.',
                       'It plays patterns, sequences, your own pictures and animated GIFs from the app. After the first install, updates come over Wi-Fi.',
                       '<b>This guide builds one side (one end) of the staff.</b> Both ends are identical, so when you have finished one, repeat the steps for the other.'],
                 tip='You could print the second end in a different colour, for show or just to make the staff your own.'),
            dict(title='Skills you need', photo=('Hands soldering a wire onto an LED strip pad', ST + 'skills-soldering.jpg'),
                 list=['Basic soldering: wires onto pads, then heat shrink', '3D printing, or someone who can print the parts for you',
                       'Using a phone app', 'No coding: the firmware is ready to install'],
                 tip='New to soldering? Practise on a spare bit of LED strip first.'),
            dict(title='How long it takes', photo=('The parts laid out on the bench before starting', ST + 'time-parts-laid-out.jpg'),
                 list=['Printing: ' + conf('hours'), 'Building: about 4 hours per side (about 8 hours for both ends)', 'Installing the firmware: a few minutes']),
            dict(title='How the build goes', photo=('The four stages: board, spokes, wiring, finished staff', ST + 'overview.jpg'),
                 text=['First you install the firmware on the bare ESP32 board and check it appears in the app. Then you print the ends, wire the spokes, sensor and power, test everything, and close it up.'],
                 tip='Decide on three or four spokes per end before you buy: it changes how many LED strips and spoke tubes you need. You choose it in the app\'s Prop settings.')]),
        dict(title='What you need (parts and tools)', steps=[
            dict(title='Prop materials', img_html=viewer(DRAGON_POSTER, '3D model of the LED dragon staff', DRAGON_MODEL, link='led-dragon-staff-3d-model.html', link_text=VIEW_STAFF),
                 text=['The physical parts of the staff, for one end. Click a printed part\'s name to open its own page, with the part in 3D, the download and how to print it.', 'Want to see how it all fits together? Use the link under the 3D view to see the whole staff full size, and every printed part on its own.'],
                 wide_html=bom_table(MATERIALS) + VIEWER_JS),
            dict(title='Electronics', photo=('All the electronics together', P_ + 'led-dragon-staff-electronics.jpg'),
                 text=['Everything for one dragon staff. Prices and shops are only a guide.'],
                 tip='Buy one spare ESP32 board: they are cheap, and handy if one turns out faulty.',
                 warn='Use APA102 or HD107 LEDs only. Other LEDs such as SK9822 look similar but won\'t work properly with Pixel Props.',
                 html='<div class="row"><a class="btn2" href="bom/led-dragon-staff-bom.csv" download>Download the parts list (CSV)</a></div>',
                 wide_html=bom_table(ELECTRONICS)),
            dict(title='Tools', photo=('The tools laid out', 'images/build/tools/tools-together.jpg'),
                 text=['Nothing special: a basic soldering kit covers most of it.'], wide_html=tools_grid(TOOLS)),
            dict(title='Downloads', photo=('Screenshot: the 3D print files download page', 'images/build/downloads-page.png'),
                 text=['Everything you need is a click away, no sign-up or special software:'],
                 list=['<a href="download-3d-print-files.html#dragon-staff">3D print files for the dragon staff</a>',
                       'The firmware: nothing to download, the <a href="install-firmware-and-app.html">web flasher</a> installs it straight from your browser in Part 3',
                       '<a href="led-prop-app.html">The Pixel Props app</a>', '<a href="diagrams/led-dragon-staff-wiring.svg">Wiring diagram</a>',
                       '<a href="bom/led-dragon-staff-bom.csv" download>Parts list (CSV)</a>'])]),
        dict(title='Flash the ESP32 first', intro='Do this before any soldering. If the bare board takes the firmware and shows up in the app, you know it is good, and you won\'t have to unsolder anything if it isn\'t.', steps=[
            dict(title='Plug in the bare board', photo=('The bare ESP32 board plugged into a laptop by USB', ST + 'flash-01-usb.jpg'),
                 text=['Plug the ESP32 board into your computer with a USB cable. Nothing else connected to it yet.'],
                 tip='Some USB cables only charge. If nothing happens, try another cable.'),
            dict(title='Install with the web flasher', photo=('Screenshot: the web flasher installing', 'images/build/pixel-props-web-flasher.png'),
                 text=['Open the web flasher in Chrome or Edge on the computer. Press Connect, choose the board\'s USB port, then Install.',
                       'Full step-by-step instructions are on the <a href="install-firmware-and-app.html">install page</a>. Or ask in the group and we\'ll help.'],
                 warn='Don\'t unplug the board while it is installing.', html=FLASHER),
            dict(title='Check it shows up in the app', photo=('Screenshot: the new board in the app\'s list of props nearby', ST + 'flash-02-app.png'),
                 text=['Power the board again, open the Pixel Props app on your phone, and look in the list of props nearby. If your board is there, it is ready to build with.'])]),
        dict(title='Making the lead weights', intro='Small lead weights are what you use to balance the spokes. You make them from lead, then drill and tap a thread so they screw firmly into place.', steps=[
            dict(title='What the weights are', photo=('A few finished lead weights next to a spoke tip', ST + 'weights-finished.jpg'),
                 text=['Each weight is a small piece of lead with a threaded hole, so it can be screwed into place and won\'t move when the staff spins. ' + conf('where they fit, which thread (M3 or M4) goes where, and their size and weight')],
                 warn='Lead is toxic. Wear disposable gloves and safety glasses, don\'t eat, drink or smoke while you work, wash your hands afterwards, keep it away from children and pets, and sweep up the shavings.'),
            dict(title='Cut the lead', photo=('Lead being cut into short pieces', ST + 'weights-cut.jpg'),
                 text=['Cut the lead into short pieces with a lead cutter, or strong scissors ' + conf('what lead you start from, e.g. rod or sheet, and how long each piece is') + '.',
                       'The flame torch is used ' + conf('what for: e.g. melting or shaping the lead') + '.'],
                 warn='With the flame torch: work on a heat-proof surface with nothing flammable nearby, wear safety glasses, don\'t breathe the fumes, keep water well away from hot lead, and let the lead cool before you touch it.',
                 tip='Make a few spares: you will want some lighter and heavier ones when balancing.'),
            dict(title='Drill the hole', photo=('Drilling the centre of a lead weight', ST + 'weights-drill.jpg'),
                 text=['Drill the hole for the thread: 2.5 mm for an M3 thread, 3.3 mm for an M4 thread. These are the standard tap drill sizes.',
                       'Hold the lead in a vice or clamp and drill slowly and straight. Lead is soft and grabs the bit if you push too hard.']),
            dict(title='Tap the thread', photo=('Tapping an M3 thread into a lead weight with a tap wrench', ST + 'weights-tap.jpg'),
                 text=['Put the tap in the tap wrench and turn it in gently and straight. Lead is soft, so no cutting fluid is needed. Turn it back a little every turn or two to clear the shavings.'],
                 tip='Go gently so you don\'t strip the thread.'),
            dict(title='Check and trim', photo=('A lead weight on the digital scale', ST + 'weights-weigh.jpg'),
                 text=['Screw a weight onto its screw to check the thread, then weigh it. File a little off to make lighter ones for fine-tuning ' + conf('target weights') + '.'])]),
        dict(title='Build the dragon staff', intro='<b>These steps build one end of the staff.</b> When it is done, repeat them for the other end: both ends are identical.', steps=[
            dict(title='Print the parts', photo=('The printed staff ends, battery cap and spoke holders laid out', ST + 'step-4-1-printed-parts.jpg'),
                 text=['Print the two staff ends and the battery cap ' + conf('settings: material, infill, supports') + '.',
                       'Get the files from our <a href="download-3d-print-files.html#dragon-staff">3D print files page</a>: one click on each part downloads it.',
                       'Check the spoke tubes or rails fit snugly before going further.'],
                 tip='Both ends are the same part, so you can print them in different colours for show, or to personalise your staff.'),
            dict(title='Prepare the LED spokes', photo=('The LED spokes cut and tinned, arrows pointing outwards', ST + 'step-4-2-led-spokes.jpg'),
                 text=['For this end, cut three lengths of 30 LEDs for a three-spoke staff, or four lengths of 29 LEDs for a four-spoke staff (so six or eight in total for both ends). Cut across the copper pads. Tin the four pads (+, GND, data, clock) at the hub end of each.',
                       'Fit each strip into its spoke tube or rail ' + conf('how it is held') + '.'],
                 tip='The arrows on the strip point away from the hub. LED 1 sits nearest the staff.'),
            dict(title='Why balance matters', photo=('An unbalanced staff wobbling as it spins', ST + 'balance-why.jpg'),
                 text=['Now the spokes are made, balance them before wiring. A dragon staff spins fast, so if one spoke is heavier than the others, the staff pulls to that side as it spins: it wobbles, tires your wrists and the picture smears.',
                       'So the spokes on each end should match each other, and later the two ends should match too. There is more on this in our <a href="balance-a-spinning-led-prop.html">guide to balancing a spinning LED prop</a>.']),
            dict(title='Weigh every spoke', photo=('A finished spoke with its end cap on a small digital scale', ST + 'balance-weigh.jpg'),
                 text=['Put each finished spoke on a 0.1 g scale, complete with its LED strip, tube and end cap. Write the weights down and find the heaviest one.'],
                 tip='Number the spokes with a bit of tape so you don\'t mix them up.'),
            dict(title='Even them out (static balance)', photo=('Adding a small weight inside a spoke\'s end cap', ST + 'balance-add-weight.jpg'),
                 text=['What has to match is each spoke\'s weight multiplied by its distance from the centre. Weight near the tip counts for much more than weight near the hub, so a little goes a long way out there.',
                       'Add weight to each lighter spoke until it matches the heaviest ' + conf('how close: within how many grams') + '. Use the lead weights from Part 4, or washers, ' + conf('slug weight, and how much difference each mm of position makes') + ', fixed in place ' + conf('how: glue, tape or a screw') + '.'],
                 tip='Add it a little at a time and weigh again.'),
            dict(title='Line them up (dynamic balance)', photo=('The spokes evenly spaced around the hub, weights at the same height', ST + 'balance-spacing.jpg'),
                 text=['Even with matching weights, a staff can still wobble if the spokes are not even. Check that:'],
                 list=['the weights sit at the same distance along every spoke',
                       'the spokes are square to the staff and evenly spaced: 120° apart on a three-spoke end, 90° apart on a four-spoke end']),
            dict(title='Wire the spoke strips', photo=('Close-up of a spoke\'s four hub-end wires', ST + 'step-4-3-spoke-wires.jpg'),
                 text=['Each spoke has its own data and clock pins; all spokes share + and GND. Spoke 1 goes to GPIO 4 (data) and 12 (clock), spoke 2 to 25 and 27, spoke 3 to 21 and 23. Four-spoke staff: spoke 4 to GPIO 19 (data) and 22 (clock).',
                       'Second end of the staff: ' + conf('how it is wired') + '.',
                       'New to clocked LED strips? Our <a href="wire-apa102-hd107-leds-to-esp32.html">guide to wiring APA102 and HD107 LEDs to an ESP32</a> covers the basics.'],
                 tip='Spokes 2 and 3 swapped? No need to re-solder: type <code>*dpins</code> in the app\'s diagnostics screen.',
                 wide_html=DIAGRAM + '<div style="height:12px"></div>' + pin_table([
                     ('Spoke 1 data / clock', 'GPIO 4 / GPIO 12', 'Green / yellow'), ('Spoke 2 data / clock', 'GPIO 25 / GPIO 27', 'Green / yellow'),
                     ('Spoke 3 data / clock', 'GPIO 21 / GPIO 23', 'Green / yellow'), ('Spoke 4 data / clock (4-spoke dragon only)', 'GPIO 19 / GPIO 22', 'Green / yellow, dashed'),
                     ('Motion sensor SDA / SCL', 'GPIO 5 / GPIO 18', 'Purple'), ('Motion sensor power', '3.3V and GND', 'Red / grey'),
                     ('Battery level', 'GPIO 34 (through the divider)', 'Light blue'), ('LED power', 'Battery + after the switch, and GND', 'Red / grey'),
                     ('Second end of the staff', conf('how it is wired'), '')])),
            dict(title='Wire the motion sensor', photo=('The MPU9250 board wired to the ESP32 with four wires', ST + 'step-4-4-motion-sensor.jpg'),
                 text=['Four wires: 3.3V, GND, SDA to GPIO 5 and SCL to GPIO 18.'],
                 warn='Use 3.3V, not 5V ' + conf('check your breakout') + '.'),
            dict(title='Wire power, switch and battery level', photo=('The battery, switch and divider resistors wired up', ST + 'step-4-5-power.jpg'),
                 text=['Battery + goes through the switch to the board and the LED power rail. The two resistors make the battery level divider into GPIO 34. More on this in our <a href="led-prop-battery-and-power.html">battery and power guide</a>.',
                       'Cover every joint with heat shrink.'],
                 warn='Fit the switch before connecting the battery, and never let + and - touch.')]),
        dict(title='Finish and test', steps=[
            dict(title='Test before closing', photo=('The staff open on the bench, all spokes lit with a test pattern', ST + 'step-5-1-test.jpg'),
                 text=['Hold the staff still while it switches on: the motion sensor measures its still reading at start-up.',
                       'In the app\'s Prop settings, set the prop type to dragon staff, the LED count to 30 and 3 spokes (or 29 and 4 spokes for a four-spoke staff). Save, then check every spoke lights the right way round and the battery level shows.'],
                 warn='Only close the staff up when everything works.'),
            dict(title='Put it together', photo=('The electronics sliding into the staff tube', ST + 'step-5-2-assembly.jpg'),
                 text=['Fit the electronics and battery into the staff ' + conf('where each part goes') + '. Fit the spokes into the ends, the ends onto the staff, and the battery cap.']),
            dict(title='Match the two ends', photo=('Both staff ends with their spokes fitted, on the scale', ST + 'balance-ends.jpg'),
                 text=['Once both ends are built, weigh each complete end with its spokes fitted. If one end is heavier, add weight to the lighter end ' + conf('where on the end') + ' until they match.']),
            dict(title='Check the whole staff balances', photo=('Balancing the finished staff on a finger at the centre', ST + 'step-5-3-balance.jpg'),
                 text=['Rest the finished staff on one finger at its middle. It should sit level. If one end drops, that end is heavier: add a little weight to the other end, as in "Match the two ends" above.']),
            dict(title='First spin', photo=('The dragon staff spinning, one picture across all its spokes (long exposure)', ST + 'step-5-4-first-spin.jpg'),
                 text=['Send a picture from the app and spin it in a dark room. If the picture smears or turns, see Troubleshooting.'],
                 tip='Bold, simple pictures with a few bright colours look best.'),
            dict(title='Test spin and look for wobble', photo=('A slow-motion phone video of the staff spinning', ST + 'balance-slow-motion.jpg'),
                 text=['Spin it gently and feel for any pull. Then film it spinning in slow motion on your phone: a balanced staff turns smoothly around its centre. If one side swings out, that side is heavy.']),
            dict(title='Updates over Wi-Fi', photo=('Screenshot: Install new prop software in the app', ST + 'step-5-5-wifi-update.png'),
                 text=['From now on, new firmware comes over Wi-Fi: in the app, open Install new prop software and enter your Wi-Fi details.'])])],
    safety_intro='Lithium batteries and soldering irons both need a bit of care.',
    safety=['Never short a lithium battery\'s + and -. Tape the ends while you work.',
            'Lead is toxic: wear gloves when making the weights, wash your hands afterwards, don\'t eat or drink while working, and keep lead and its shavings away from children and pets.',
            'Using the flame torch: heat-proof surface, nothing flammable nearby, safety glasses on, keep water away from hot lead, and let it cool before handling.',
            'Use a battery with protection, charge it with a proper charger, and don\'t leave it charging unattended.',
            'Don\'t use a battery that is swollen, dented or gets hot.',
            'Solder in a ventilated room, and put the iron back in its stand every time.',
            'LEDs at full white get hot and draw a lot of current: keep the brightness sensible.',
            'Check the staff for loose parts before spinning near people.'],
    mistakes=['Soldering before installing the firmware: if the board is faulty, everything has to come off again.',
              'Use APA102 or HD107 LEDs only. Other LEDs such as SK9822 look similar but won\'t work properly with Pixel Props.',
              'Setting 3 spokes in the app on a four-spoke staff (or 4 on a three-spoke one): the picture comes out wrong.',
              'Strip the wrong way round: LED 1 must be at the hub end, arrows pointing outwards.',
              'Data and clock swapped on a spoke: that spoke stays dark or flickers.',
              'SDA and SCL swapped on the motion sensor: the prop can\'t find the sensor.',
              'Closing the staff before testing every spoke.',
              'Moving the staff while it switches on, so the motion sensor learns a wrong still reading.'],
    trouble=[('The web flasher can\'t find the board', 'Try another USB cable (some only charge), another USB port, and Chrome or Edge. ' + conf('driver note for some boards')),
             ('The board doesn\'t show up in the app', 'Check it is powered and the install finished. Close and reopen the app, and keep the phone close.'),
             ('One spoke stays dark', 'Check its + and GND, then data and clock. Make sure LED 1 is at the hub end.'),
             ('Spokes 2 and 3 are swapped', 'Type <code>*dpins</code> in the app\'s diagnostics screen. It is saved and used from the next start-up.'),
             ('The picture smears or turns instead of standing still', 'Switch off and on while holding the staff still. ' + conf('app setting for spin direction / axis')),
             ('No motion sensor found', 'Check 3.3V, GND, and that SDA and SCL aren\'t swapped. The dragon still works with the speed slider.'),
             ('Battery level looks wrong', 'Check the two divider resistors and the wire to GPIO 34. ' + conf('how to calibrate'))],
    next_html='Share your build in the gallery and the Facebook group, try the image editor, and follow the HD dragon staff as it comes together.',
    next_links=[('led-dragon-staff.html', 'About the LED dragon staff'), ('led-prop-app.html', 'The app'),
                ('esp32-led-prop-firmware.html', 'The firmware'), ('led-prop-gallery.html', 'Gallery')])

# ================================================================ template
C = conf
K = '[prop-keyword]'
template = dict(
    title='DIY [Prop name]: How to Build It | Pixel Props', noindex='always',
    desc='Template for Pixel Props build guides. Copy this page for each new prop.',
    h1='DIY [prop name]: how to build an LED [prop name]', prop_name='[Prop name]', prop_page='led-pixel-props.html',
    intro_html=C('one friendly paragraph: what this guide builds, and that the group is there to help'),
    skill='Beginner',  # set to Beginner, Intermediate or Advanced
    badges_html=['Time: ' + C('time'), 'Soldering: ' + C('yes/no'), '3D printing: ' + C('yes/no')],
    parts=[
        dict(title='Before you start', steps=[
            dict(title='What you will build', photo=('Photo of the finished prop', f'images/{K}.jpg'), text=[C('two sentences')]),
            dict(title='Skills you need', photo=(C('photo'), f'images/build/{K}-skills.jpg'), list=[C('skill')]),
            dict(title='How long it takes', photo=(C('photo'), f'images/build/{K}-time.jpg'), list=[C('time per stage')]),
            dict(title='How the build goes', photo=(C('photo'), f'images/build/{K}-overview.jpg'), text=['Install the firmware first, then ' + C('the main stages') + ', then test before closing.'])]),
        dict(title='What you need (parts and tools)', steps=[
            dict(title='Prop materials', photo=(C('photo of the materials'), f'images/build/parts/{K}-materials.jpg'), text=[C('one line')],
                 wide_html=bom_table([(C('part'), C('qty'), C('notes'), C('shop'), C('cost'), 'images/build/parts/[part-keyword].jpg')])),
            dict(title='Electronics', photo=(C('photo of the electronics'), f'images/build/parts/{K}-electronics.jpg'), text=[C('one line')],
                 html=f'<div class="row"><span class="btn2">Download the parts list (CSV)</span> <code>bom/{K}-bom.csv</code></div>',
                 wide_html=bom_table([('ESP32 board', '1', '4, 8 or 16 MB flash', C('shop'), C('cost'), 'images/build/parts/esp32-board.jpg'),
                                      (C('part'), C('qty'), C('notes'), C('shop'), C('cost'), 'images/build/parts/[part-keyword].jpg')])),
            dict(title='Tools', photo=(C('photo of the tools'), 'images/build/tools/tools-together.jpg'), text=[C('one line')],
                 wide_html=tools_grid([('Soldering iron, solder and flux', 'images/build/tools/soldering-iron.jpg'), ('USB data cable and a computer', 'images/build/tools/usb-cable-computer.jpg'),
                                       (C('tool'), 'images/build/tools/[tool-keyword].jpg')])),
            dict(title='Downloads', photo=(C('screenshot'), 'images/build/downloads-page.png'),
                 list=['<a href="download-3d-print-files.html">3D print files</a> ' + C('add this prop\'s section to the downloads page'),
                       'The firmware: installed by the <a href="install-firmware-and-app.html">web flasher</a>, nothing to download', '<a href="led-prop-app.html">The Pixel Props app</a>'])]),
        dict(title='Flash the ESP32 first', intro='Do this before any soldering, so you know the board is good.', steps=[
            dict(title='Plug in the bare board', photo=('The bare ESP32 board plugged in by USB', f'images/build/{K}-flash-01-usb.jpg'), text=['Plug the bare ESP32 board into your computer with a USB data cable.']),
            dict(title='Install with the web flasher', photo=('Screenshot: the web flasher', 'images/build/pixel-props-web-flasher.png'),
                 text=['Open the web flasher in Chrome or Edge, press Connect, choose the board, then Install.'], html=FLASHER),
            dict(title='Check it shows up in the app', photo=('Screenshot: the board in the app', f'images/build/{K}-flash-02-app.png'), text=['Power the board again and check it appears in the Pixel Props app.'])]),
        dict(title='Build the [prop name]', steps=[
            dict(title=C('step title'), photo=(C('photo description'), f'images/build/{K}-step-4-1-[what].jpg'), text=[C('2 to 4 short sentences')], tip=C('optional tip')),
            dict(title='Wire it up', photo=(C('photo of the wiring'), f'images/build/{K}-step-4-2-wiring.jpg'), text=[C('the connections')], warn=C('optional warning'),
                 wide_html=shot('Wiring diagram', f'diagrams/{K}-wiring.svg') + '<div style="height:12px"></div>' + pin_table([
                     ('LED output 1 data / clock', 'GPIO 4 / GPIO 12', 'Green / yellow'), ('Motion sensor SDA / SCL (if fitted)', 'GPIO 5 / GPIO 18', 'Purple'),
                     ('Battery level', 'GPIO 34', 'Light blue'), (C('other'), C('pin'), '')]))]),
        dict(title='Finish and test', steps=[
            dict(title='Test before closing', photo=('The prop open on the bench, all LEDs lit', f'images/build/{K}-step-5-1-test.jpg'),
                 text=['In the app, set the prop type and LED count, then test every LED output.'], warn='Only close it up when everything works.'),
            dict(title='Put it together', photo=(C('photo'), f'images/build/{K}-step-5-2-assembly.jpg'), text=[C('how')]),
            dict(title='Updates over Wi-Fi', photo=('Screenshot: Install new prop software', 'images/build/app-wifi-update.png'),
                 text=['From now on, new firmware comes over Wi-Fi from the app.'])])],
    safety_intro='Lithium batteries and soldering irons both need a bit of care.',
    safety=['Never short a lithium battery\'s + and -.', 'Charge with a proper charger, and don\'t leave it charging unattended.', 'Solder in a ventilated room.', C('anything special for this prop')],
    mistakes=['Soldering before installing the firmware.', C('mistake')], trouble=[(C('what you see'), C('what to try'))],
    next_html=C('where to go next'),
    next_links=[('led-prop-app.html', 'The app'), ('esp32-led-prop-firmware.html', 'The firmware'), ('led-prop-gallery.html', 'Gallery')])

# ================================================================ install page (firmware + app)
INS = 'images/install/'
ADV = ('<details style="background:#0B0D10;border:1px solid #273140;border-radius:10px;padding:10px 14px"><summary style="cursor:pointer;color:#E9EEF5;font-weight:600">Show the commands (advanced, ESP-IDF 6.1.1)</summary>'
       '<div style="display:flex;flex-direction:column;gap:10px;margin-top:10px">'
       '<p>Get the code (FastLED comes as a Git submodule):</p>'
       '<pre>git clone --recursive https://github.com/PhilColbert/Pixel_Props.git</pre>'
       '<p>1. Bootloader, partition table and the Wi-Fi updater (change COM5 to your board\'s port):</p>'
       '<pre>cd Pixel_Props/updateoldprop\nidf.py -p COM5 flash</pre>'
       '<p>2. The main firmware into its own slot:</p>'
       '<pre>cd ../pixelprops\nidf.py build\npython -m esptool --port COM5 write-flash 0xA0000 build/pixel_props.bin</pre>'
       '<p>3. Press reset or switch the board off and on.</p>'
       '<div class="warn"><b>Warning:</b> don\'t use <code>idf.py flash</code> in the main firmware folder on a board that has the updater. It writes the old partition table, and the next update then clears the saved patterns.</div>'
       '</div></details>')
install = dict(
    title='Install Pixel Props: ESP32 Firmware and the Phone App',
    desc='How to install the Pixel Props firmware on an ESP32 by USB, get the phone app, connect your LED prop, and update it over Wi-Fi.',
    h1='Install the firmware and the app', kicker='Install guide', start='Start', not_prop=True, crumb='Install the firmware and app',
    crumbs=[('Firmware', 'esp32-led-prop-firmware.html')],
    intro_html=('Everything you need to get a Pixel Prop going: install the firmware on the ESP32 board once by USB, get the app on your phone, '
                'and connect. After that, updates come over Wi-Fi. Tick off each step as you go, and ask in the Facebook group if you get stuck.'),
    badges_html=['Time: about 15 minutes ' + conf('check'), 'No soldering', 'Works for every prop'],
    parts=[
        dict(title='What you need', steps=[
            dict(title='An ESP32 board', photo=('A bare ESP32 board', INS + 'esp32-board.jpg'),
                 text=['Any ESP32 board with 4, 8 or 16 MB of flash, or the Pixel Props board. If it is already in a prop, that is fine too.'],
                 tip='Install the firmware before you solder anything to a new board. Then you know the board is good.'),
            dict(title='A USB data cable and a computer', photo=('A USB cable plugged into a laptop', INS + 'usb-cable-laptop.jpg'),
                 text=['A computer with Chrome or Edge for the web flasher, and a USB cable that carries data.'],
                 warn='Some USB cables only charge. If the computer doesn\'t see the board, try another cable first.'),
            dict(title='A phone', photo=('A phone showing the Pixel Props app', INS + 'phone-app.jpg'),
                 text=['An Android phone or an iPhone with Bluetooth, for the Pixel Props app.'])]),
        dict(title='Install the firmware (USB, first time only)', intro='You only do this once per board. Every later update comes over Wi-Fi from the app.', steps=[
            dict(title='Plug in the board', photo=('The ESP32 board plugged into a laptop by USB', INS + 'flash-01-plug-in.jpg'),
                 text=['Plug the ESP32 board into the computer with the USB cable.']),
            dict(title='Open the web flasher', photo=('Screenshot: the Pixel Props web flasher', INS + 'web-flasher-connect.png'),
                 text=['Open the Pixel Props web flasher in Chrome or Edge, press Connect and choose the board\'s USB port.', 'Want to see what the board is saying? Open the serial monitor afterwards.'],
                 warn='never plug the ESP32 into a computer with more than 30 LEDs connected. Install with the LEDs unplugged, or with only a few connected. With more LEDs, power it from a power bank or a good USB plug.',
                 html=FLASHER.replace('</div>', '<a class="btn2" href="esp32-serial-monitor.html">View console (serial monitor)</a></div>')),
            dict(title='Install and wait', photo=('Screenshot: the web flasher installing, with its progress bar', INS + 'web-flasher-installing.png'),
                 text=['Press Install and wait until it says it has finished. Then press the board\'s reset button, or unplug it and plug it back in.'],
                 warn='Don\'t unplug the board while it is installing.'),
            dict(title='Or: install with ESP-IDF (advanced)', photo=('Screenshot: a terminal running the install commands', INS + 'esp-idf-terminal.png'),
                 text=['If you prefer, you can install from the source code with ESP-IDF 6.1.1. It takes two steps: first the small Wi-Fi updater, then the main firmware.',
                       'Not comfortable with the command line? Ask in the Facebook group and we\'ll help.'],
                 html=ADV)]),
        dict(title='Install the app', steps=[
            dict(title='Android', photo=('Screenshot: the Pixel Props app on an Android phone', INS + 'app-android.png'),
                 text=['Get the Pixel Props app for Android: ' + conf('link: Google Play or APK') + '.']),
            dict(title='iPhone', photo=('Screenshot: the Pixel Props app on an iPhone', INS + 'app-iphone.png'),
                 text=['Get the Pixel Props app for iPhone: ' + conf('link: App Store or TestFlight') + '.']),
            dict(title='Allow Bluetooth', photo=('Screenshot: the phone asking to allow Bluetooth', INS + 'app-bluetooth-permission.png'),
                 text=['When the app asks, allow Bluetooth so it can find your props. ' + conf('any other permissions the app asks for')],
                 tip='You can use the app without a prop too: browse patterns and draw pictures in the image editor.')]),
        dict(title='Connect your prop', steps=[
            dict(title='Find it in the app', photo=('Screenshot: Pixel Props nearby, listing a prop', INS + 'app-props-nearby.png'),
                 text=['Switch the prop or board on and open the app. It scans all the time and lists every prop in range, with an icon for its type and a signal reading. Tap yours to connect.']),
            dict(title='Set it up in Prop settings', photo=('Screenshot: Prop settings with name, prop type and LED count', INS + 'app-prop-settings.png'),
                 text=['In Prop settings, give it a name and set the prop type and LED count. For a dragon staff, also choose 3 or 4 spokes. Save: the prop remembers these, even when switched off.']),
            dict(title='Try a pattern', photo=('Photo: the prop lit up with a rainbow pattern', INS + 'first-pattern.jpg'),
                 text=['Pick a pattern to check everything works. If some LEDs stay dark, check the LED count.'])]),
        dict(title='Updates over Wi-Fi', steps=[
            dict(title='Install new prop software', photo=('Screenshot: Install new prop software in the app', INS + 'app-wifi-update.png'),
                 text=['In the app, open Install new prop software and enter your Wi-Fi details. The app shows the percent, speed and time left.']),
            dict(title='What the LEDs show', photo=('Photo: the green progress bar on the LEDs during an update', INS + 'ota-green-bar.jpg'),
                 list=['Green bar: downloading the new firmware', 'White flash: done, new firmware started',
                       'Red flash three times: the download kept failing, so the prop went back to the firmware it already had. Nothing is lost; try again.'])])],
    safety_intro='',
    safety=['If the board is in a prop, switch the prop\'s battery off before plugging in USB ' + conf('check'),
            'Don\'t unplug the board while the firmware is installing.'],
    mistakes=['Using a charge-only USB cable.', 'Using a browser other than Chrome or Edge for the web flasher.',
              'Setting the wrong LED count in Prop settings: some LEDs stay dark.',
              'Running <code>idf.py flash</code> in the main firmware folder on a board that has the updater.'],
    trouble=[('The computer doesn\'t see the board', 'Try another USB cable (some only charge) and another USB port. ' + conf('USB driver note for your board, if any')),
             ('The app can\'t find the prop', 'Check it is switched on and Bluetooth is allowed for the app. Close and reopen the app, and keep the phone close.'),
             ('Some LEDs stay dark', 'Check the LED count and prop type in Prop settings.'),
             ('A Wi-Fi update keeps failing (red flash three times)', 'Check the Wi-Fi name and password, and move closer to the router. The prop keeps its old firmware, so just try again.')],
    next_html='Your prop is ready. Find patterns, build a sequence, or draw your own pictures in the app.',
    next_links=[('led-prop-app.html', 'About the app'), ('esp32-led-prop-firmware.html', 'About the firmware'), ('build-led-dragon-staff.html', 'Dragon staff build guide')])
render(install, 'install-firmware-and-app.html')
# ================================================================ shared topic pages (short, no ticks)
TOPIC_LINKS = [('build-led-dragon-staff.html', 'Dragon staff build guide'), ('install-firmware-and-app.html', 'Install the firmware and app')]
wiring = dict(simple=True, noindex=True,
    title='How to Wire APA102 and HD107 LEDs to an ESP32 | Pixel Props',
    desc='Wiring APA102 or HD107 LED strips to an ESP32 for an LED prop: the four wires, which GPIO pins the Pixel Props firmware uses, power and ground.',
    h1='Wiring APA102 and HD107 LEDs to an ESP32', kicker='How-to', crumb='Wiring LEDs to an ESP32', not_prop=True,
    crumbs=[('Hardware', 'diy-led-pixel-prop-hardware.html')],
    intro_html='Every Pixel Prop uses the same kind of LED strip and the same few ESP32 pins. Here is how they connect, so you can wire any prop with confidence.',
    badges_html=['APA102 or HD107 only', '144 LEDs per metre'],
    parts=[
        dict(title='The LEDs', steps=[
            dict(title='Four wires: +, GND, data and clock', photo=('Close-up of an APA102 strip showing the four pads', 'images/build/apa102-pads.jpg'),
                 text=['APA102 and HD107 strips have four pads at each end: + (power), GND, data (DI) and clock (CI). Pixel Props uses 144 LEDs per metre strip on every prop except the HD poi.',
                       'The little arrows on the strip show which way the data flows. Always solder to the end where the arrows point away from you.'],
                 warn='Use APA102 or HD107 LEDs only. Other LEDs such as SK9822 look similar but won\'t work properly with Pixel Props.')]),
        dict(title='Which ESP32 pins', steps=[
            dict(title='The pins the firmware uses', photo=('The ESP32 board with the LED pins marked', 'images/build/esp32-led-pins.jpg'),
                 text=['These are the pins the Pixel Props firmware drives. Every prop uses LED output 1. Spoked props (fans and the dragon staff) use outputs 2 and 3 as well, and a four-spoke dragon staff uses output 4.'],
                 wide_html=pin_table([('LED output 1 (every prop)', 'Data GPIO 4 / clock GPIO 12', 'Green / yellow'),
                                      ('LED output 2 (spoked props)', 'Data GPIO 25 / clock GPIO 27', 'Green / yellow'),
                                      ('LED output 3 (spoked props)', 'Data GPIO 21 / clock GPIO 23', 'Green / yellow'),
                                      ('LED output 4 (four-spoke dragon staff)', 'Data GPIO 19 / clock GPIO 22', 'Green / yellow')]))]),
        dict(title='Power and ground', steps=[
            dict(title='Power the strip from the battery', photo=('The LED + and GND wires going to the power rail', 'images/build/led-power-wires.jpg'),
                 text=['The strip\'s + and GND come from the battery after the power switch, not from the ESP32 pins. ' + conf('battery voltage, and whether the LEDs run straight from the cell'),
                       'The strip\'s GND and the ESP32\'s GND must be joined, or the data won\'t get through.'],
                 tip='Use thicker wire for + and GND than for data and clock ' + conf('wire size') + '.')]),
        dict(title='Data and clock', steps=[
            dict(title='Short and neat', photo=('Data and clock wires soldered to the strip input', 'images/build/led-data-clock.jpg'),
                 text=['Run data to DI and clock to CI at the input end of the strip. Keep the wires short and cover each joint with heat shrink.']),
            dict(title='Check it in the app', photo=('Screenshot: Prop settings with the LED count', 'images/install/app-prop-settings.png'),
                 text=['Set the LED count in the app\'s Prop settings to match your strip, then try a pattern. If only the first few LEDs light, check the count and the clock wire.'])])],
    next_html='Ready to build? Pick a prop and follow its guide.', next_links=TOPIC_LINKS)
render(wiring, 'wire-apa102-hd107-leds-to-esp32.html')

# Beginner's page: P's own words, with the how-to filled in on the page itself (no "we'll show you" promises).
# Shop links are plain links with the tracking codes taken off.
UL = lambda items, tag='ul': f'<{tag}>' + ''.join(f'<li>{x}</li>' for x in items) + f'</{tag}>'
TXT = lambda *ps: ''.join(f'<p>{p}</p>' for p in ps)
H3 = lambda s: f'<h3 style="margin: 18px 0 6px; font-family: \'Exo 2\', sans-serif; font-size: 20px">{s}</h3>'
ESP_LINK = 'https://www.ebay.co.uk/sch/i.html?_nkw=esp32-s3+mini'
LED_LINK = 'https://www.aliexpress.com/item/1005003298918471.html'
beginner = dict(simple=True, not_prop=True,
    title='Build Your First LED Prop: A Complete Beginner\'s Guide | Pixel Props',
    desc='Never soldered or programmed anything? Build your first LED prop for around £25 plus tools, with an ESP32, an APA102 LED strip and the PixelProps web flasher. Step by step, no experience needed.',
    h1='From Complete Beginner to Your First LED Prop', kicker='Get started', crumb='Your first LED prop', crumbs=[],
    intro_html='Never soldered anything? Never worked with electronics? Never programmed anything before? No problem!</p><p>'
               'Getting started with PixelProps really is much easier and cheaper than you might think.</p><p>'
               'There\'s a common misconception that making LED props involves complicated electronics, specialist equipment and lots of technical knowledge. It doesn\'t have to!</p><p>'
               'You can get started for around £25, plus tools.</p><p style="font-size: 14px; color: #8A96A8">'
               'Please note: we are not responsible for any issues or problems. You do this at your own risk.',
    badges_html=[],
    parts=[
        dict(title='1. What do you need to buy?', id='what-you-need', steps=[dict(title='', nophoto=True, html=
            TXT('You only need a few inexpensive bits to get started.')
            + UL([f'ESP32 development board: an ESP32-S3 mini is ideal. <a href="{ESP_LINK}" target="_blank" rel="nofollow noopener">Find one on eBay</a>. Some come with the header pins loose in the bag: that\'s fine, you can solder the wires straight into the holes.',
                  f'APA102 LED strip, 144 LEDs per metre. <a href="{LED_LINK}" target="_blank" rel="nofollow noopener">This one on AliExpress</a> works well. HD107 strip works too; other kinds such as SK9822 or WS2812 won\'t.',
                  'Four connecting wires: thin silicone wire, about 10 to 20 cm each. Red, black, green and yellow make it easy to follow the picture below.',
                  'A few bits of heat shrink, to cover the joints.',
                  'USB-C cable – to connect and power the ESP32. It must be a data cable, not a charge-only one.',
                  'A little solder and a soldering iron – if needed for your connections.',
                  'A power bank or a good USB phone charger, to run the LEDs. Don\'t run more than 30 LEDs from a computer.'])
            + TXT('Tools: a soldering iron, wire strippers (or side cutters) and something to hold the work still, like a bit of Blu Tack. These aren\'t in the £25.'))]),
        dict(title='2. A little soldering help', id='soldering', steps=[dict(title='', nophoto=True, html=
            TXT('Never used a soldering iron? Don\'t worry! You don\'t need to become an expert. Just enough to make a couple of simple connections.')
            + H3('Choosing an inexpensive iron')
            + TXT('A small USB soldering iron is fine for this, or any cheap iron with a fine tip and a stand. Get thin rosin-core solder (0.5 to 0.8 mm) and a damp sponge or some brass wool to wipe the tip.')
            + H3('How to hold and use the iron')
            + UL(['Hold it like a pen, by the grip. The metal part gets very hot, so never touch it.',
                  'If your iron has a temperature setting, around 330 °C is a good start.',
                  'Always put it back in its stand, and work somewhere with a bit of fresh air.',
                  'Wash your hands when you\'ve finished: most cheap solder contains lead. Lead-free solder is fine too, it just needs a little more heat.',
                  'Wipe the tip on the sponge, then melt a little solder onto it so it\'s shiny. A shiny tip passes heat much better.'])
            + H3('How to tin wires')
            + UL(['Strip about 3 mm of insulation off the end of the wire and twist the strands together.',
                  'Hold the iron against the bare wire for a second or two.',
                  'Touch the solder to the wire (not to the iron). When the wire is hot enough the solder flows into it.',
                  'Do the same to the pads on the end of the LED strip: a small blob on each pad.'])
            + H3('How to make a simple solder joint')
            + UL(['Lay the tinned wire on the tinned pad.', 'Press the iron on top for two or three seconds until both blobs melt together.',
                  'Take the iron away and hold the wire still for a few seconds while it sets.'])
            + H3('How to recognise a good solder joint')
            + UL(['Good: shiny and smooth, a small neat cone, and the wire doesn\'t move when you give it a gentle tug.',
                  'Not good: dull and lumpy, a ball sitting on top of the pad, or a wire that wiggles. Heat it again and add a touch of fresh solder.'])
            + H3('Common mistakes and how to avoid them')
            + UL(['Too much heat: holding the iron on for ages can lift the pad off the strip. A few seconds is enough.',
                  'Moving the wire before the solder sets. Keep it still until it goes solid.',
                  'Solder joining two pads together. Use a little less solder, and if it happens, drag the hot tip between the pads to split them.',
                  'Forgetting heat shrink. Slide it onto the wire before you solder, then shrink it over the joint afterwards.']))]),
        dict(title='3. Install the software (before connecting the LEDs)', id='flash', steps=[dict(title='', nophoto=True, html=
            '<p class="tip"><b>Do this first, with no LEDs connected.</b> Install the software on the ESP32 on its own, then connect the LEDs afterwards.</p>'
            + TXT('Plug your ESP32 into your computer using the USB cable.', 'Open the PixelProps website and go to the <a href="web-flasher.html">web flasher</a>. Use Chrome or Edge on a computer: other browsers and phones can\'t talk to USB boards.')
            + UL(['Connect your ESP32: press <b>Connect</b> and pick your board from the list that pops up.',
                  'Select your device: choose your board and the firmware to install.', 'Install the PixelProps software: press <b>Install</b> and wait a minute or two until it says it has finished.'], 'ol')
            + TXT('No programming experience or complicated software installation needed.',
                  'If the board doesn\'t show up, try another USB cable. If it still won\'t connect, hold the board\'s BOOT button while you press Connect, and let go once it starts.',
                  'You can also view the ESP32\'s serial/console output directly through the website if you need to check what\'s happening or diagnose a problem: open the <a href="esp32-serial-monitor.html">serial monitor</a>.'))]),
        dict(title='4. Connect the LEDs', id='connect', steps=[dict(title='', nophoto=True, html=
            '<p class="warn"><b>Unplug the ESP32 from your computer first.</b> Never connect more than 30 LEDs while it\'s plugged into a computer: a strip of LEDs can draw more power than a computer\'s USB port should give, and you could damage your PC. With more than 30 LEDs, only ever power it from a power bank or a good USB plug (like a phone charger).</p>'
            + TXT('Now the software is installed, here\'s exactly how to connect the ESP32 to your LED strip.')
            + '<a href="images/esp32-s3-mini-apa102-led-strip-wiring.svg" title="Open the picture full size"><img src="images/esp32-s3-mini-apa102-led-strip-wiring.svg" alt="ESP32-S3 mini wired to an APA102 LED strip: 5V, GND, data and clock" width="640" height="470" loading="lazy" style="width: 100%; max-width: 640px; height: auto; display: block; margin: 12px 0 4px; border-radius: 12px; border: 1px solid #273140"></a>'
            + '<p style="margin: 0 0 12px; font-size: 14px; color: #8A96A8">Tap the picture to see it full size.</p>'
            + '<div class="shot" role="img" aria-label="Photo coming soon: a real ESP32-S3 mini wired to an APA102 LED strip" style="max-width: 640px; aspect-ratio: 16/9; margin: 0 0 12px"><b>Photo coming soon</b><span>A real ESP32-S3 mini wired to an APA102 strip</span><code>images/esp32-s3-mini-apa102-wired-photo.jpg</code></div>'
            + '<div class="tbl"><table><thead><tr><th scope="col">LED strip pad</th><th scope="col">ESP32 pin</th></tr></thead><tbody>'
              '<tr><td>+ or 5V</td><td>5V</td></tr><tr><td>GND</td><td>GND</td></tr>'
              '<tr><td>DI (data)</td><td>GPIO 4</td></tr><tr><td>CI (clock)</td><td>GPIO 12</td></tr></tbody></table></div>'
            + TXT('"GPIO 4" just means the pin labelled 4 (sometimes IO4 or G4) on your board. The strip\'s pads may be labelled a little differently: 5V or VCC, DI or DAT or SDI, CI or CLK or CKI.',
                  'On the ESP32, push each wire through its pin hole and solder it on the back. If your board already has pins fitted, you can use jumper wires with sockets instead.',
                  'Lots of strips come with wires or a plug already fitted to the input end. If yours has, you can connect to those and skip soldering the strip.')
            + H3('Which way do the arrows go?')
            + TXT('Look closely at the strip and you\'ll see small arrows printed along it. They show which way the data travels. Solder your wires to the end where the arrows point away from the wires (away from the ESP32). If you connect to the other end, the LEDs won\'t light: just swap to the other end.')
            + '<a href="images/apa102-led-strip-arrow-direction.svg" title="Open the picture full size"><img src="images/apa102-led-strip-arrow-direction.svg" alt="Which end of an APA102 LED strip to connect: the arrows must point away from the wires" width="640" height="380" loading="lazy" style="width: 100%; max-width: 640px; height: auto; display: block; margin: 12px 0; border-radius: 12px; border: 1px solid #273140"></a>'
            + '<p class="warn"><b>Power bank, not your PC.</b> Once the LEDs are connected, run it from a power bank or a good USB plug. Don\'t plug it into your computer with more than 30 LEDs connected.</p>'
            + TXT('A full metre (144 LEDs) is fine on a power bank or a good USB plug.',
                  'No complicated electronics diagrams or technical knowledge required. If you want more detail, see the <a href="wire-apa102-hd107-leds-to-esp32.html">wiring diagram</a>.'))]),
        dict(title='5. Watch your LEDs come to life!', id='first-light', steps=[dict(title='', nophoto=True, html=
            TXT('Plug the ESP32 into a power bank or a good USB phone charger (not your computer).',
                'The LEDs will just flash. That shows it\'s working!'))]),
        dict(title='6. Install the app and have a play', id='app', steps=[dict(title='', nophoto=True, html=
            TXT('Now install the Pixel Props app on your phone: <a href="led-prop-app.html">get the app here</a>. Keep the ESP32 near your phone and it will appear in the app\'s list of props.',
                'Connect to your LEDs and have a play. Pick some patterns and colours in the app and watch the LEDs change.',
                'Then move the strip slightly, waving it gently from side to side, and you\'ll start to see the POV. POV means persistence of vision: as the LEDs move, your eyes blend the flashes together and the picture appears in the air.',
                'That\'s it. You\'ve just built and programmed your first PixelProps LED setup!'))]),
        dict(title='7. What if something doesn\'t work?', id='help', steps=[dict(title='', nophoto=True, html=
            TXT('Don\'t panic! There are a few simple things to check:')
            + UL(['Is everything connected correctly?', 'Are the power and ground wires connected?', 'Is the LED data direction correct?',
                  'Is your USB cable suitable for data as well as charging?', 'Does the LED strip match the supported hardware?'])
            + '<div class="tbl"><table><thead><tr><th scope="col">What you see</th><th scope="col">What to try</th></tr></thead><tbody>'
              '<tr><td>No LEDs light at all</td><td>Check + and GND first, then check you soldered to the end where the arrows point away from the wires.</td></tr>'
              '<tr><td>Wrong colours, flickering or only the first LED lights</td><td>Data and clock may be swapped (DI goes to GPIO 4, CI to GPIO 12). Check each joint is shiny and solid.</td></tr>'
              '<tr><td>The computer can\'t find the board</td><td>Try another USB cable, close anything else using the board, and use Chrome or Edge. The board may need the driver for its USB chip (often CP210x or CH340).</td></tr>'
              '<tr><td>The computer complains, or the board keeps restarting with the LEDs on</td><td>Too many LEDs for the computer\'s USB. Unplug it. With more than 30 LEDs connected, only use a power bank or a good USB plug.</td></tr>'
              '<tr><td>It installed but nothing happens</td><td>Unplug the USB cable and plug it back in so the board restarts.</td></tr>'
              '</tbody></table></div>'
            + TXT('And if you\'re still stuck, <a href="mailto:contact@pixelprops.co.uk">just email us</a>. If it helps, send a photograph of your wiring or a copy of the ESP32 console output (copy it from the <a href="esp32-serial-monitor.html">serial monitor</a>) and we\'ll try to help.'))]),
        dict(title='Ready to have a go?', id='ready', steps=[dict(title='', nophoto=True, html=
            TXT('You don\'t need expensive equipment, years of experience or a degree in electronics.',
                'Just a few inexpensive parts, a computer and a willingness to try something new.',
                'Everyone starts somewhere. Why not start here?')
            + '<div class="row" style="margin-top: 8px"><a class="btn" href="led-pixel-poi.html">Next: LED pixel poi</a><a class="btn2" href="build-led-dragon-staff.html">Dragon staff build guide</a>'
              '<a class="btn2" href="https://www.facebook.com/groups/701839046932081">Ask in the Facebook group</a></div>'
            + '<p style="margin-top: 18px; font-size: 14px; color: #8A96A8">Please take care: soldering irons get very hot. We are not responsible for any issues or problems. You do this at your own risk.</p>')]),
    ])
render(beginner, 'build-your-first-led-prop.html')

CONSOLE_HTML = r"""<div id="sc" class="sc">
<div class="row sc-bar">
<button type="button" class="btn" id="sc-connect">Connect</button>
<button type="button" class="btn2" id="sc-disconnect" disabled>Disconnect</button>
<label class="sc-baud">Speed <select id="sc-baud"><option>9600</option><option>57600</option><option selected>115200</option><option>230400</option><option>460800</option><option>921600</option></select></label>
<button type="button" class="btn2" id="sc-reset" disabled title="Restarts the board so you can see it start up">Restart board</button>
</div>
<div class="row sc-bar">
<button type="button" class="btn2" id="sc-copy">Copy all</button>
<button type="button" class="btn2" id="sc-save">Save as a file</button>
<button type="button" class="btn2" id="sc-clear">Clear</button>
<label class="sc-chk"><input type="checkbox" id="sc-auto" checked> Keep scrolling to the newest</label>
<label class="sc-chk"><input type="checkbox" id="sc-time"> Show the time</label>
<span id="sc-msg" role="status" class="sc-msg"></span>
</div>
<pre id="sc-out" class="sc-out" tabindex="0" aria-label="Serial output" aria-live="off">Press Connect and pick your board to start.</pre>
<p id="sc-nows" class="warn" hidden><b>This browser can't talk to USB boards.</b> Use Chrome or Edge on a Windows, Mac, Linux or ChromeOS computer. Safari, Firefox and phones don't support it.</p>
</div>
<style>
.sc-bar{gap:8px;margin:0 0 10px;align-items:center}.sc-baud,.sc-chk{display:inline-flex;align-items:center;gap:6px;font-size:15px;color:#C9D1DA}
.sc-baud select{min-height:40px;background:#151A21;color:#E9EEF5;border:1px solid #273140;border-radius:8px;padding:0 8px;font:inherit}
.sc-out{margin:0;height:min(60vh,560px);overflow:auto;background:#05070A;color:#D7F5DD;border:1px solid #273140;border-radius:12px;padding:12px;font:13px/1.45 ui-monospace,Consolas,Menlo,monospace;white-space:pre-wrap;word-break:break-word;user-select:text}
.sc-msg{color:#3DDC84;font-size:14px}
</style>
<script>
(function(){
var $=function(i){return document.getElementById(i)};
var out=$('sc-out'),msg=$('sc-msg'),port=null,reader=null,keep=false,lines=[],part='',started=false,MAX=5000;
if(!('serial' in navigator)){$('sc-nows').hidden=false;$('sc-connect').disabled=true;}
function say(t){msg.textContent=t;clearTimeout(say.t);say.t=setTimeout(function(){msg.textContent=''},3000)}
function stamp(){var d=new Date();return d.toTimeString().slice(0,8)+'.'+String(d.getMilliseconds()).padStart(3,'0')+'  '}
function draw(){var atEnd=out.scrollTop+out.clientHeight>=out.scrollHeight-30;out.textContent=lines.join('\n')+(part?'\n'+part:'');if($('sc-auto').checked||atEnd)out.scrollTop=out.scrollHeight}
var pend=false;function later(){if(!pend){pend=true;requestAnimationFrame(function(){pend=false;draw()})}}
function add(text){
  if(!started){lines=[];started=true}
  text=text.replace(/\x1b\[[0-9;]*[A-Za-z]/g,'').replace(/\r/g,'');   // drop colour codes from the ESP32 logs
  var bits=(part+text).split('\n');part=bits.pop();
  bits.forEach(function(l){lines.push(($('sc-time').checked?stamp():'')+l)});
  if(lines.length>MAX)lines.splice(0,lines.length-MAX);
  later();
}
function setUI(on){$('sc-connect').disabled=on||!('serial' in navigator);$('sc-disconnect').disabled=!on;$('sc-reset').disabled=!on;$('sc-baud').disabled=on}
async function readLoop(){
  var dec=new TextDecoder();
  while(port&&port.readable&&keep){
    reader=port.readable.getReader();
    try{for(;;){var r=await reader.read();if(r.done)break;add(dec.decode(r.value,{stream:true}))}}
    catch(e){add('\n[Lost the connection: '+e.message+']\n');keep=false}
    finally{try{reader.releaseLock()}catch(e){}reader=null}
  }
}
$('sc-connect').addEventListener('click',async function(){
  try{
    port=await navigator.serial.requestPort();
    await port.open({baudRate:parseInt($('sc-baud').value,10)});
    keep=true;setUI(true);add('[Connected. Press Restart board to see it start up.]\n');readLoop();
  }catch(e){if(e.name!=='NotFoundError')add('\n[Could not connect: '+e.message+'. Close the web flasher or anything else using the board, then try again.]\n');port=null}
});
async function close(){keep=false;try{if(reader)await reader.cancel()}catch(e){}try{if(port)await port.close()}catch(e){}port=null;setUI(false)}
$('sc-disconnect').addEventListener('click',async function(){await close();add('[Disconnected]\n')});
$('sc-reset').addEventListener('click',async function(){
  if(!port)return;
  try{await port.setSignals({dataTerminalReady:false,requestToSend:true});await new Promise(function(r){setTimeout(r,120)});await port.setSignals({dataTerminalReady:false,requestToSend:false});say('Restarting the board')}
  catch(e){say('This board can’t be restarted from here: press its RST button')}
});
$('sc-clear').addEventListener('click',function(){lines=[];part='';started=true;draw()});
$('sc-copy').addEventListener('click',function(){
  var txt=lines.join('\n')+(part?'\n'+part:'');
  function fallback(){var a=document.createElement('textarea');a.value=txt;a.style.position='fixed';a.style.opacity='0';document.body.appendChild(a);a.select();try{document.execCommand('copy');say('Copied')}catch(e){say('Select the text and copy it')}a.remove()}
  if(navigator.clipboard&&navigator.clipboard.writeText)navigator.clipboard.writeText(txt).then(function(){say('Copied')},fallback);else fallback();
});
$('sc-save').addEventListener('click',function(){
  var b=new Blob([lines.join('\n')+(part?'\n'+part:'')],{type:'text/plain'}),a=document.createElement('a');
  a.href=URL.createObjectURL(b);a.download='pixel-props-console-'+new Date().toISOString().slice(0,19).replace(/[:T]/g,'-')+'.txt';
  document.body.appendChild(a);a.click();setTimeout(function(){URL.revokeObjectURL(a.href);a.remove()},500);say('Saved');
});
if('serial' in navigator)navigator.serial.addEventListener('disconnect',function(e){if(port&&e.target===port){keep=false;port=null;setUI(false);add('\n[The board was unplugged]\n')}});
window.addEventListener('beforeunload',function(){if(port)close()});
})();
</script>"""
console = dict(simple=True, not_prop=True,
    title='ESP32 Serial Monitor in Your Browser: View, Copy and Save the Output | Pixel Props',
    desc='A free ESP32 serial monitor in your web browser: see your board\'s serial console output straight from your web browser, then copy or save it to share when you ask for help. Nothing to install.',
    h1='ESP32 serial monitor', kicker='Firmware', crumb='Serial monitor', crumbs=[('Firmware', 'esp32-led-prop-firmware.html')],
    intro_html='Plug your ESP32 into a computer with a USB data cable and see what it\'s saying, right here in your browser. You can copy all the output, or save it as a file, to send with a question when you need help.',
    badges_html=['Nothing to install', 'Chrome or Edge on a computer'],
    parts=[
        dict(title='The serial monitor', id='monitor', steps=[dict(title='', nophoto=True,
            text=['Press <b>Connect</b> and pick your board from the list. Then press <b>Restart board</b> to see it start up from the beginning.'],
            html=CONSOLE_HTML)]),
        dict(title='If it doesn\'t work', id='help', steps=[dict(title='', nophoto=True, html=
            UL(['With more than 30 LEDs connected, don\'t plug the board into your computer. Unplug the LEDs first, or use fewer than 30 while you look at the output.',
                'Only one page or program can use the board at a time. Close the web flasher, the Arduino IDE or any other serial monitor first.',
                'Try another USB cable: some only charge and don\'t carry data.',
                'If your board isn\'t in the list, the computer may need the driver for its USB chip (often CP210x or CH340, printed on the chip next to the USB socket).',
                'If the text is garbled, change the speed. 115200 is right for Pixel Props.',
                'Restart board doesn\'t work on every board. If nothing happens, press the RST (or EN) button on the board instead.'])
            + TXT('Still stuck? Copy the output and <a href="mailto:contact@pixelprops.co.uk">email it to us</a>, or post it in the Facebook group.'))]),
    ],
    next_html='Need to install or update the firmware first?',
    next_links=[('web-flasher.html', 'Open the web flasher'), ('build-your-first-led-prop.html', 'Your first LED prop')])
render(console, 'esp32-serial-monitor.html')

power = dict(simple=True, noindex=True,
    title='LED Prop Battery, Charging and Power Switch | Pixel Props',
    desc='Battery, charging, power switch and battery level for a DIY ESP32 LED prop, as used by Pixel Props, with safety tips for lithium cells.',
    h1='Battery, charging and power for your LED prop', kicker='How-to', crumb='Battery and power', not_prop=True,
    crumbs=[('Hardware', 'diy-led-pixel-prop-hardware.html')],
    intro_html='How the power side of a Pixel Prop fits together: the battery, charging, the switch and the battery level the app shows.',
    badges_html=['Lithium battery care'],
    parts=[
        dict(title='The battery', steps=[
            dict(title='Which battery', photo=('The battery used in a Pixel Prop', 'images/build/battery.jpg'),
                 text=['Pixel Props run from a rechargeable lithium battery ' + conf('cell type and size, e.g. 18650, and capacity') + '.'],
                 warn='Use a battery with protection built in.')]),
        dict(title='Charging', steps=[
            dict(title='Charging the battery', photo=('A prop charging from USB', 'images/build/charging.jpg'),
                 text=['The Pixel Props board has a charger built in, with a micro USB socket. ' + conf('how charging works on a strip build without the custom board') + '.'],
                 tip='Don\'t leave a lithium battery charging unattended.')]),
        dict(title='The power switch', steps=[
            dict(title='Wiring the switch', photo=('The power switch wired between the battery and the board', 'images/build/power-switch.jpg'),
                 text=['Battery + goes through the switch, then on to the ESP32 board and the LED power rail. Switching it off cuts power to everything.',
                       'Switch the battery off before you plug in USB ' + conf('check') + '.'])]),
        dict(title='Battery level in the app', steps=[
            dict(title='The battery level divider', photo=('The two divider resistors on the board', 'images/build/battery-divider.jpg'),
                 text=['The ESP32 reads the battery level on GPIO 34 through two resistors (a divider) that bring the voltage down to a level the pin can read ' + conf('33k and 150k') + '. The app then shows the battery level.'])])],
    safety_intro='Lithium batteries are safe when they are treated with a bit of care.',
    safety=['Never short a lithium battery\'s + and -. Tape the ends while you work.',
            'Use a battery with protection, charge it with a proper charger, and don\'t leave it charging unattended.',
            'Stop using a battery that is swollen, damaged or gets hot.'],
    next_html='Building a prop? The build guides show exactly where everything goes.', next_links=TOPIC_LINKS)
render(power, 'led-prop-battery-and-power.html')

balance = dict(simple=True, noindex=True,
    title='How to Balance a Spinning LED Prop | Pixel Props',
    desc='How to balance a spinning LED prop such as a dragon staff: static balance with a scale, dynamic balance, and checking for wobble in slow motion.',
    h1='How to balance a spinning LED prop', kicker='How-to', crumb='Balancing a spinning prop', not_prop=True,
    crumbs=[('LED Pixel Props', 'led-pixel-props.html')],
    intro_html='A prop that spins smoothly is easier on your wrists and shows a sharper picture. Balancing takes a scale, a few small weights and a bit of patience.',
    badges_html=['Scale: 0.1 g', 'Small weights'],
    parts=[
        dict(title='Why balance matters', steps=[
            dict(title='Wobble you can feel and see', photo=('An unbalanced prop wobbling as it spins', 'images/build/balance-wobble.jpg'),
                 text=['If one side of a spinning prop is heavier, it pulls to that side every turn. You feel it as a wobble in your hands, and the picture smears.'])]),
        dict(title='Static balance', steps=[
            dict(title='Weight times distance', photo=('A spoke on a small digital scale', 'images/build/balance-scale.jpg'),
                 text=['What has to match is each part\'s weight multiplied by its distance from the centre. Weight near the tip counts for much more than weight near the middle.',
                       'Weigh each spoke or end, find the heaviest, and add small weights to the others until they match ' + conf('weights used and how close they need to be') + '.'],
                 tip='Add weight a little at a time, as far out as you can, and weigh again.')]),
        dict(title='Dynamic balance', steps=[
            dict(title='Even spacing and matching positions', photo=('Spokes evenly spaced around a hub', 'images/build/balance-spacing.jpg'),
                 text=['Matching weights is not quite enough on its own. The weights should sit at the same distance along every spoke, and the spokes should be square and evenly spaced: 120° apart for three spokes, 90° for four.'])]),
        dict(title='Check it', steps=[
            dict(title='Balance point and slow motion', photo=('A slow-motion phone video of a prop spinning', 'images/build/balance-slow-motion.jpg'),
                 text=['For a staff, rest it on one finger at its middle: it should sit level.',
                       'Then spin it gently and film it in slow motion on your phone. A balanced prop turns smoothly around its centre; if one side swings out, that side is heavy.'])])],
    next_html='Building a dragon staff? Its guide has a full part on balancing the spokes.', next_links=TOPIC_LINKS)
render(balance, 'balance-a-spinning-led-prop.html')
# ================================================================ 3D print files download page
# One row per printed part. When a file is in the repo, put its path in the last column, e.g. 'hardware/3d-print/dragon/staff-end.stl',
# and the page shows a one-click Download button (straight from the repo's raw file link). Empty = "File coming soon".
RAW = 'https://github.com/PhilColbert/Pixel_Props/raw/main/'
PRINTS = {
    'dragon-staff': ('LED dragon staff', 'build-led-dragon-staff.html',
                     [(p['name'], p['what'], p['per'], p['both'], p['file'], PART_PAGE(p)) for p in DRAGON_PARTS] + [(conf('any other printed parts'), '', '', '', '')]),
}


def print_table(rows):
    h = ('<div class="tbl"><table><thead><tr><th scope="col">Part</th><th scope="col">What it is</th><th scope="col">Per end</th>'
         '<th scope="col">Both ends</th><th scope="col">File</th></tr></thead><tbody>')
    for name, what, per, both, path, *pg in rows:
        fname = path.rsplit('/', 1)[-1]
        local = path.startswith(('models/', 'led-props-stl/'))
        url = URLQ(path) if local else RAW + path
        have = path and (os.path.exists(path) if local else True)
        cell = (f'<a class="btn2" href="{url}" download>Download <span style="opacity:.7">{E(fname)}</span></a>' if have
                else '<span style="color: #8A96A8">File coming soon</span>')
        if pg and pg[0]:
            cell += f' <a href="{pg[0]}" style="white-space:nowrap">Open this part\'s page</a>'
        nm = f'<a href="{pg[0]}">{H(name)}</a>' if pg and pg[0] else H(name)
        h += f'<tr><td><b>{nm}</b></td><td>{what}</td><td>{per}</td><td>{both}</td><td>{cell}</td></tr>'
    return h + '</tbody></table></div>'


dl_parts = [dict(title='How to print them', id='how-to-print', steps=[
    dict(title='Download, slice, print', photo=('A printed staff end coming off the printer', 'images/build/3d-print-slicer.jpg'),
         text=['Click Download next to each part. Open the file in your slicer (Cura, PrusaSlicer, Bambu Studio or any other), then print.',
               'Settings that work well: ' + conf('material e.g. PETG or PLA, layer height, infill, walls, supports') + '.'],
         tip='No 3D printer? Ask in the Facebook group: someone nearby may print them for you, or use a local print service.')])]
for key, (name, guide, rows) in PRINTS.items():
    dl_parts.append(dict(title=name, id=key, steps=[
        dict(title=f'{name}: parts to print', photo=(f'The printed parts for the {name} laid out', f'images/build/{key}-printed-parts.jpg'),
             text=[f'The table says how many of each part one end needs, and how many for the whole staff. Follow the <a href="{guide}">build guide</a> once they are printed.',
                   'You can print the two ends in different colours, for show or to make yours your own.']
                  + (['Want to see each part in 3D first? <a href="led-dragon-staff-3d-model.html">Open the dragon staff 3D model and parts</a>.'] if key == 'dragon-staff' else []),
             wide_html=print_table(rows))]))
downloads = dict(simple=True, noindex=True,
    title='Download the 3D Print Files for LED Props | Pixel Props',
    desc='Free 3D print files for Pixel Props LED props such as the LED dragon staff: one-click downloads, how many of each part, and print settings.',
    h1='3D print files', kicker='Downloads', crumb='3D print files', not_prop=True,
    crumbs=[('LED Pixel Props', 'led-pixel-props.html')],
    intro_html='All the printed parts for each prop, free to download. Click Download and the file saves straight to your computer, ready for your slicer.',
    badges_html=['Free', 'One click per part', 'STL files ' + conf('STL or 3MF?')],
    parts=dl_parts,
    next_html='Printed your parts? The build guide takes you through the rest.',
    next_links=[('build-led-dragon-staff.html', 'Dragon staff build guide'), ('install-firmware-and-app.html', 'Install the firmware and app')])
render(downloads, 'download-3d-print-files.html')
# ================================================================ dragon staff 3D model and parts page
def part_dl(p):
    have = os.path.exists(p['file'])
    q = E(URLQ(p['file']))
    return (f'<a class="btn" href="{q}" download data-dl-for="{q}"{"" if have else " hidden"}>Download {E(p["file"].rsplit("/", 1)[-1])}</a>'
            f'<span class="btn2" aria-disabled="true" data-dl-wait="{q}"{" hidden" if have else ""}>Download: file coming soon</span>')

HOWPRINT = ('<div class="howprint"><b>How to print it</b><ul>' + ''.join(f'<li>{s}</li>' for s in PRINT_SETTINGS) + '</ul>'
            '<p style="margin:8px 0 0;font-size:14px">Open the file in any slicer (Cura, PrusaSlicer, Bambu Studio...), check the settings above, then print. You can print the two ends in different colours.</p></div>')


def part_panel(p):
    dl = part_dl(p)   # the "View larger, with full details" link sits under the 3D view
    return (f'<section class="ppart" id="part-{p["id"]}" data-part><div>{viewer(DRAGON_POSTER, "3D model of the " + plain(p["name"]).lower(), p["file"], "3D model of this part coming soon.", link=PART_PAGE(p), link_text=VIEW_PART)}</div>'
            f'<div style="display:flex;flex-direction:column;gap:12px"><div><h3>{H(p["name"])}</h3><p style="margin:0">{p["what"]}</p></div>'
            f'<p style="margin:0">Print <b>{p["per"]}</b> for one end, <b>{p["both"]}</b> for the whole staff.</p>'
            f'<div class="row">{dl}</div>'
            + HOWPRINT + '</div></section>')

PARTS_JS = """<script>(function(){var ps=[].slice.call(document.querySelectorAll('[data-part]')),ls=[].slice.call(document.querySelectorAll('.plist a'));if(!ps.length)return;
function show(id){var hit=ps.some(function(p){return p.id===id});if(!hit)id=ps[0].id;ps.forEach(function(p){p.hidden=p.id!==id});ls.forEach(function(a){a.setAttribute('aria-current',a.getAttribute('href')==='#'+id?'true':'false')});}
ls.forEach(function(a){a.addEventListener('click',function(e){e.preventDefault();var id=a.getAttribute('href').slice(1);show(id);history.replaceState(null,'','#'+id);document.getElementById('parts').scrollIntoView({behavior:'smooth',block:'start'});});});
show(location.hash.slice(1));window.addEventListener('hashchange',function(){show(location.hash.slice(1));});})();</script>"""

model_page = dict(simple=True, noindex=True,
    title='LED Dragon Staff 3D Model and Printed Parts | Pixel Props',
    desc='See the LED dragon staff in 3D, then click each printed part to view it, download the file and see how to print it.',
    h1='LED dragon staff: 3D model and parts', kicker='3D model', crumb='3D model and parts',
    prop_name='LED dragon staff', prop_page='led-dragon-staff.html',
    intro_html='Turn the staff around to see how it fits together, then pick a printed part below to see it on its own, download it and find out how to print it.',
    badges_html=['Free downloads', 'Print settings for each part'],
    parts=[
        dict(title='The whole staff', id='model', steps=[
            dict(title='The LED dragon staff in 3D', nophoto=True,
                 text=['Drag to turn it, scroll or pinch to zoom. This is one end of the three-spoke staff. Building one? Follow the <a href="build-led-dragon-staff.html">dragon staff build guide</a>.'],
                 html=viewer(DRAGON_POSTER, '3D model of the LED dragon staff', DRAGON_MODEL, note='3D model coming soon: you\'ll be able to turn the staff and zoom in.', big=True, pieces='dragon-3-spoke')
                      + pieces_key('dragon-3-spoke', [(k, f'<a href="{PART_PAGE(p)}">{H(p["name"])}</a>') for k, p in (('hub', DRAGON_PARTS[0]), ('lid', DRAGON_PARTS[1]))]
                                   + [('tubes', 'Spoke tubes'), ('inside', 'Inside the spoke and hub')]))]),
        dict(title='The printed parts', id='parts', steps=[
            dict(title='Pick a part', img_html=viewer(DRAGON_POSTER, 'The printed parts of the LED dragon staff', note='Click a part to see it on its own.'),
                 text=['Click a part to see it in 3D, download it and see how to print it. Each part has its own link, so you can share it.'],
                 html='<ul class="plist">' + ''.join(f'<li><a href="#part-{p["id"]}">{H(p["name"])}</a></li>' for p in DRAGON_PARTS) + '</ul>',
                 wide_html=''.join(part_panel(p) for p in DRAGON_PARTS) + PARTS_JS + VIEWER_JS)])],
    next_html='Printed your parts? The build guide takes you through the rest.',
    next_links=[('build-led-dragon-staff.html', 'Dragon staff build guide'), ('download-3d-print-files.html#dragon-staff', 'All 3D print files')])
render(model_page, 'led-dragon-staff-3d-model.html')
for p in DRAGON_PARTS:
    nm = plain(p['name'])
    render(dict(simple=True, noindex=True,
        title=f'LED Dragon Staff {nm}: 3D Model and Print File | Pixel Props',
        desc=f'The {nm[0].lower() + nm[1:]} for the LED dragon staff: turn it around in 3D, download the print file and see how to print it.',
        h1=f'LED dragon staff: {nm[0].lower() + nm[1:]}', kicker='Printed part', crumb=nm,
        crumbs=[('LED Pixel Props', 'led-pixel-props.html'), ('LED dragon staff', 'led-dragon-staff.html'), ('3D model and parts', 'led-dragon-staff-3d-model.html')],
        prop_name='LED dragon staff', prop_page='led-dragon-staff.html',
        intro_html=f'One of the 3D printed parts of the LED dragon staff. Turn it around, download it and see how to print it.',
        badges_html=['Free download', 'Print settings'],
        parts=[dict(title=nm, id='part', steps=[
            dict(title='The part in 3D', nophoto=True, text=['Drag to turn it, scroll or pinch to zoom.'],
                 html=viewer(DRAGON_POSTER, '3D model of the ' + nm.lower(), p['file'], '3D model of this part coming soon.', big=True)),
            dict(title='About this part', nophoto=True,
                 text=[p['what'], f'Print <b>{p["per"]}</b> for one end, <b>{p["both"]}</b> for the whole staff.'],
                 html=f'<div class="row">{part_dl(p)}</div>' + HOWPRINT + VIEWER_JS)])],
        next_html='See how this part fits with the others, or carry on with the build.',
        next_links=[('led-dragon-staff-3d-model.html#part-' + p['id'], 'All the parts in 3D'), ('build-led-dragon-staff.html#step-2-1', 'Dragon staff build guide: step 2.1'),
                    ('download-3d-print-files.html#dragon-staff', 'All 3D print files')]), PART_PAGE(p))
os.makedirs(DRAFTS, exist_ok=True)
if READY['build-led-dragon-staff.html']:
    render(dragon, 'build-led-dragon-staff.html')
else:
    render(dragon, os.path.join(DRAFTS, 'build-led-dragon-staff.html'))
    coming_soon(dragon, 'build-led-dragon-staff.html',
                'The LED dragon staff build guide is coming soon. We\'re taking the photos and checking every step so it\'s easy to follow. '
                'Join the Facebook group to hear when it\'s ready, or to ask anything in the meantime.',
                [('led-dragon-staff.html', 'About the LED dragon staff'), ('install-firmware-and-app.html', 'Install the firmware and app')])
render(template, 'build-template.html')

with io.open('bom/led-dragon-staff-bom.csv', 'w', encoding='utf-8-sig', newline='') as f:
    w = csv.writer(f)
    w.writerow(['Group', 'Part', 'Qty', 'Notes', 'Where to buy', 'Rough cost', 'Photo file'])
    for grp, rows in [('Prop materials', MATERIALS), ('Electronics', ELECTRONICS)]:
        for row in rows:
            w.writerow([grp] + [plain(x) for x in row])
print('wrote bom csv')

# ================================================================ draft guides for every other prop (best guesses)
import sys as _sys
_sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import prop_guides
prop_guides.make(globals())

# ================================================================ site map page + sitemap.xml (runs last, so it sees every page)
import datetime as _dt, glob as _glob
def _public_pages(drafts=False):
    pages = {}
    for p in sorted(_glob.glob('*.html')):
        if p == 'site-map.html':
            continue
        t = io.open(p, encoding='utf-8').read()
        m = re.search(r'<meta name="robots"[^>]*>', t)
        if bool(m and 'noindex' in m.group(0)) != drafts:
            continue
        ti = re.search(r'<title>([^<]*)</title>', t)
        name = html.unescape(ti.group(1) if ti else p)
        name = re.split(r'\s+[|–—]\s+', name)[0].strip()
        name = name.split(': ')[0].strip()
        pages[p] = name
    return pages

SITEMAP_GROUPS = [
    ('Getting started', ['index.html', 'build-your-first-led-prop.html', 'install-firmware-and-app.html', 'web-flasher.html', 'esp32-serial-monitor.html']),
    ('Guides and tools', ['esp32-led-prop-firmware.html', 'diy-led-pixel-prop-hardware.html', 'led-prop-app.html', 'led-prop-pixel-link.html', 'led-prop-bluetooth-transmitter.html',
                          'wire-apa102-hd107-leds-to-esp32.html', 'led-prop-battery-and-power.html', 'balance-a-spinning-led-prop.html']),
    ('About and community', ['about.html', 'led-prop-gallery.html', 'led-pixel-prop-videos.html', 'now-and-next.html', 'progress.html', 'support-pixel-props.html']),
]
def make_site_map():
    pages = _public_pages()
    used = {p for _, ps in SITEMAP_GROUPS for p in ps}
    parts3d = [p for p in pages if p.startswith('led-dragon-staff-')] + [p for p in pages if p == 'download-3d-print-files.html']
    builds = [p for p in pages if p.startswith('build-') and p != 'build-your-first-led-prop.html']
    used |= set(parts3d) | set(builds)
    props = ['led-pixel-props.html'] + [p for p in pages if p not in used and p != 'led-pixel-props.html' and re.match(r'(led|laser)-', p)]
    groups = [SITEMAP_GROUPS[0], ('LED Pixel Props', props), ('Build guides', builds), ('LED dragon staff 3D model and parts', parts3d)] + SITEMAP_GROUPS[1:]
    used |= set(props)
    other = [p for p in pages if p not in used]
    if other:
        groups.append(('More pages', other))
    pub_groups = groups
    # drafts (noindex) are listed on the page so people can find them, but not in sitemap.xml
    dr = _public_pages(drafts=True)
    pages = {**pages, **dr}
    dgroups = [('Drafts, not shown to Google', [p for p in dr if p.startswith('build-')]),
               ('LED dragon staff 3D model and parts', [p for p in dr if p.startswith('led-dragon-staff-')] + [p for p in dr if p == 'download-3d-print-files.html'])]
    dused = {p for _, ps in dgroups for p in ps}
    dgroups.append(('Guides and pages being written', [p for p in dr if p not in dused]))
    groups = groups + dgroups
    parts = []
    for title, ps in groups:
        ps = [p for p in ps if p in pages]
        if not ps:
            continue
        items = [f'<a href="{p}">{html.escape(pages[p] if p != "index.html" else "Home")}</a>' for p in ps]
        parts.append(dict(title=title, id=re.sub(r'[^a-z]+', '-', title.lower()).strip('-'),
                          steps=[dict(title='', nophoto=True, html=UL(items))]))
    g = dict(simple=True, not_prop=True,
             title='Site Map: Every Page on Pixel Props | Pixel Props',
             desc='A list of every page on Pixel Props: getting started, each DIY LED pixel prop, the firmware, app and web tools, and the community pages.',
             h1='Site map', kicker='All pages', crumb='Site map', crumbs=[],
             intro_html='Every page on the site in one place. Can\'t find something? <a href="mailto:contact@pixelprops.co.uk">Just email us</a>.',
             badges_html=[], parts=parts)
    render(g, 'site-map.html')
    # sitemap.xml: every public page, keeping existing dates; new pages get today's date
    base = 'https://www.pixelprops.co.uk/'
    old = {}
    if os.path.exists('sitemap.xml'):
        for loc, lm in re.findall(r'<loc>([^<]*)</loc><lastmod>([^<]*)</lastmod>', io.open('sitemap.xml', encoding='utf-8').read()):
            old[loc] = lm
    today = _dt.date.today().isoformat()
    order = [p for _, ps in pub_groups for p in ps if p in pages] + ['site-map.html']
    lines = ['<?xml version="1.0" encoding="UTF-8"?>', '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">']
    for p in order:
        loc = base + ('' if p == 'index.html' else p)
        lines.append(f'  <url><loc>{loc}</loc><lastmod>{old.get(loc, today)}</lastmod></url>')
    lines.append('</urlset>')
    io.open('sitemap.xml', 'w', encoding='utf-8', newline='\n').write('\n'.join(lines) + '\n')
    print('wrote site-map.html and sitemap.xml with', len(order), 'pages')
make_site_map()
