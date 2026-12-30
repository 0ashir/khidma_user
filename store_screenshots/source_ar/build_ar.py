"""Builds Arabic (RTL) customer store screenshots from the English HTML sources.

  Play  : ios/source/*.html with the iPhone <style>/<script> removed -> 1080x1920
  iPhone: ios/source/*.html as-is (1080x2348) -> 1206x2622 and 1320x2868
  iPad  : ipad/source/*.html as-is (1080x1440) -> 2048x2732 and 2064x2752
Usage: python build_ar.py <store_screenshots dir> [play|ios|ipad|all] [name-filter]
"""
import base64, os, re, sys
from PIL import Image
from playwright.sync_api import sync_playwright

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ar_text import AR, ar_time

ROOT = sys.argv[1]
WHAT = sys.argv[2] if len(sys.argv) > 2 else 'all'
ONLY = sys.argv[3] if len(sys.argv) > 3 else ''
NAMES = [('01_home', 'home'), ('02_provider', '02_provider'), ('03_service', '03_service'),
         ('04_checkout', '04_checkout'), ('05_booking', '05_booking'), ('06_bookings', '06_bookings'),
         ('07_chat', '07_chat'), ('08_request', '08_request')]

# Icons that point a direction: mirrored in RTL like Flutter does.
FLIP_ICONS = ['back_arrow_ltr', 'left_arrow', 'arrows_out_simple']
FLIP_MAT = ['M10 6 8.59 7.41 13.17 12l-4.58 4.59L10 18l6-6z']  # chevron_right

AR_HEAD = ('<link href="https://fonts.googleapis.com/css2?family=Noto+Sans+Arabic:wght@400;500;600;700;800'
           '&family=Noto+Kufi+Arabic:wght@600;700;800&display=block" rel="stylesheet">')
AR_CSS = """<style>
body,.screen,.screen *{font-family:'Noto Sans Arabic','Outfit',sans-serif}
.statusbar,.statusbar *{font-family:Arial,sans-serif!important}
.copy{direction:rtl}
.h1{font-family:'Noto Kufi Arabic','Outfit',sans-serif!important;letter-spacing:0!important;line-height:1.32!important;font-weight:800!important}
.h1 em{font-family:inherit!important}
.sub{font-family:'Noto Sans Arabic','Outfit',sans-serif!important;letter-spacing:0!important}
.screen{direction:rtl}
.screen .statusbar{direction:ltr}
.chip{direction:ltr}
.ar-flip{transform:scaleX(-1)}
.float,.prov-card,.svc-card{direction:rtl}
.sub{font-size:31px!important}
.ell,.screen span{letter-spacing:0!important}
</style>"""


def icon_b64(src_dir, name):
    p = os.path.join(src_dir, 'icons', name + '.svg')
    return base64.b64encode(open(p, 'rb').read()).decode() if os.path.exists(p) else None


def translate_text(html):
    """Replace text between tags (outside <style>/<script>) using the AR table."""
    out, pos, missing = [], 0, set()
    for m in re.finditer(r'(<style.*?</style>|<script.*?</script>)|>([^<]+)<', html, re.S):
        if m.group(1):
            continue
        raw = m.group(2)
        key = ' '.join(raw.replace('&amp;', '&').replace('&nbsp;', ' ').split())
        if not key or not any(c.isalpha() for c in key):
            continue
        if key in AR:
            new = AR[key]
        elif re.fullmatch(r'[\d/ ,:]+(AM|PM)', key):
            new = ar_time(key)
        else:
            if key not in ('Khidma Plus',) and not key.startswith('Esri') and not key.startswith('#'):
                missing.add(key)
            continue
        lead = ' ' if raw[:1].isspace() else ''
        trail = '&nbsp;' if raw.endswith('&nbsp;') else (' ' if raw[-1:].isspace() else '')
        out.append(html[pos:m.start(2)])
        out.append(lead + new.replace('&', '&amp;') + trail)
        pos = m.end(2)
    out.append(html[pos:])
    return ''.join(out), missing


def arabize(html, src_dir):
    html, missing = translate_text(html)
    html = html.replace('<html>', '<html lang="ar">', 1)
    html = html.replace('</head>', AR_HEAD + AR_CSS + '</head>', 1)
    for name in FLIP_ICONS:
        b = icon_b64(src_dir, name)
        if b:
            html = re.sub(r'<i class="ic"(?=[^>]*' + re.escape(b[:80]) + ')', '<i class="ic ar-flip"', html)
    for d in FLIP_MAT:
        html = html.replace(f'<path d="{d}"', f'<path class="ar-flip" style="transform-origin:12px 12px" d="{d}"')
    return html, missing


def strip_ios(html):
    """Play version: drop the injected iPhone <style> (2nd block) and the adapt <script>."""
    parts = html.split('</style><style>', 1)
    if len(parts) == 2:
        rest = parts[1].split('</style>', 1)[1]
        html = parts[0] + '</style>' + rest
    return re.sub(r'<script>\(\(\) => \{.*?\}\)\(\);</script>', '', html, flags=re.S)


def render(page, html_path, vw, vh, outs, ipad=False):
    page.set_viewport_size({'width': vw, 'height': vh})
    page.goto('file:///' + html_path.replace('\\', '/'), wait_until='networkidle')
    page.evaluate('document.fonts.ready')
    page.wait_for_timeout(400)
    # Mirror the floating cards to the other side, like the RTL screen.
    page.evaluate('''() => {
      const W = document.documentElement.clientWidth;
      for (const el of document.querySelectorAll('.float')) {
        const r = el.getBoundingClientRect();
        const left = parseFloat(getComputedStyle(el).left);
        el.style.setProperty('left', (left + (W - r.right) - r.left) + 'px', 'important');
      }
    }''')
    for fam in ("700 20px 'Noto Sans Arabic'", "800 20px 'Noto Kufi Arabic'"):
        page.evaluate(f'document.fonts.load("{fam}", "ع")')
        page.wait_for_function(f'document.fonts.check("{fam}", "ع")', timeout=30000)
    bad = page.evaluate("Array.from(document.images).filter(i=>!i.complete||!i.naturalWidth).map(i=>i.src.slice(0,80))")
    if bad:
        raise SystemExit(f'missing images {bad}')
    if ipad:
        # iPad layouts keep some phone-width blocks (banner, map) on the left; mirror them right.
        page.evaluate(r'''() => {
          const screen = document.querySelector('.screen');
          const map = document.querySelector('img[src*="minimap"]');
          const mapBox = map ? map.parentElement : null;
          if (map) {
            const dx = mapBox.clientWidth - map.offsetWidth;
            for (const ch of mapBox.children) {
              const st = ch.getAttribute('style') || '';
              if (/(^|;)\s*right:/.test(st)) { ch.style.right = 'auto'; ch.style.left = '12px'; }
              else { ch.style.transform = 'translateX(' + dx + 'px) ' + (ch.style.transform || ''); }
            }
          }
          for (const el of screen.querySelectorAll('[style*="position:absolute"]')) {
            if (mapBox && mapBox.contains(el)) continue;
            const st = el.getAttribute('style');
            if (!/(^|;)\s*left:/.test(st) || /(^|;)\s*right:/.test(st) || !/(^|;)\s*width:/.test(st)) continue;
            const par = el.offsetParent; if (!par) continue;
            const w = el.offsetWidth, pw = par.clientWidth;
            if (w >= pw * 0.9) continue;
            el.style.left = (pw - el.offsetLeft - w) + 'px';
          }
        }''')
        page.wait_for_timeout(100)
    tmp = html_path + '.png'
    page.screenshot(path=tmp)
    img = Image.open(tmp).convert('RGB')
    for dest, size in outs:
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        (img if img.size == size else img.resize(size, Image.LANCZOS)).save(dest, optimize=True)
    os.remove(tmp)


def main():
    jobs = []
    ios_src = os.path.join(ROOT, 'ios', 'source')
    ipad_src = os.path.join(ROOT, 'ipad', 'source')
    for name, src in NAMES:
        if ONLY and ONLY not in name:
            continue
        if WHAT in ('play', 'all'):
            jobs.append((ios_src, os.path.join(ios_src, src + '.html'), True, 1080, 1920,
                         [(os.path.join(ROOT, name + '_ar.png'), (1080, 1920))]))
        if WHAT in ('ios', 'all'):
            jobs.append((ios_src, os.path.join(ios_src, src + '.html'), False, 1080, 2348,
                         [(os.path.join(ROOT, 'ios', f'iphone_{w}x{h}', name + '_ar.png'), (w, h))
                          for w, h in ((1206, 2622), (1320, 2868))]))
        if WHAT in ('ipad', 'all'):
            ip = os.path.join(ipad_src, name + '.html')
            jobs.append((ipad_src, ip, 'ipad', 1080, 1440,
                         [(os.path.join(ROOT, 'ipad', f'ipad_{w}x{h}', name + '_ar.png'), (w, h))
                          for w, h in ((2048, 2732), (2064, 2752))]))
    all_missing = set()
    with sync_playwright() as p:
        try:
            browser = p.chromium.launch(channel='chrome')
        except Exception:
            browser = p.chromium.launch()
        page = browser.new_page(device_scale_factor=1)
        for src_dir, path, play, vw, vh, outs in jobs:
            html = open(path, encoding='utf-8').read()
            if play is True:
                html = strip_ios(html)
            html, missing = arabize(html, src_dir)
            all_missing |= missing
            tmp = os.path.join(src_dir, '_ar_' + os.path.basename(path))
            open(tmp, 'w', encoding='utf-8').write(html)
            try:
                render(page, tmp, vw, vh, outs, ipad=(play == 'ipad'))
            finally:
                os.remove(tmp)
            print('ok', os.path.basename(path), [o[0][len(ROOT):] for o in outs])
        browser.close()
    if all_missing:
        print('NOT TRANSLATED:', sorted(all_missing))


if __name__ == '__main__':
    main()
