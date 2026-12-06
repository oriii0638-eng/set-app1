# יוצר גופנים בעברית לשעון (BMFont: .fnt + .png) מ-Heebo (רישיון OFL).
# שימוש: python3 make_fonts.py <heebo files dir> <garmin dir>
import sys, os
from PIL import Image, ImageDraw, ImageFont
src, out = sys.argv[1], sys.argv[2]
HEB = [chr(c) for c in range(0x05D0, 0x05EB)] + ['\u05F3', '\u05F4']
CHARS = [chr(c) for c in range(32, 127)] + HEB + ['\u00B7']
# הגופן הגדול משמש רק לשורת היעד ("8 x 47.5 ק״ג"): ספרות, x, נקודה ועברית
CHARS_L = list(' 0123456789.x-+') + HEB
# גודל הגופן נקבע לפי רזולוציית המסך (תיקיות resources-round-WxH שמתאימות לכל שעון ברזולוציה הזאת).
# מסכי MIP (עד 280px) ומסכי AMOLED (360px ומעלה) מקבלים יחס מעט שונה.
def amo(w): return {'HebXT': (round(w*.0617), 500), 'HebS': (round(w*.0749), 500), 'HebM': (round(w*.0969), 700), 'HebL': (round(w*.1366), 700)}
def mip(w): return {'HebXT': (round(w*.0643), 500), 'HebS': (round(w*.0786), 500), 'HebM': (round(w*.1), 700), 'HebL': (round(w*.1357), 700)}
SIZES = {
    'round-218x218': mip(218), 'round-240x240': mip(240), 'round-260x260': mip(260), 'round-280x280': mip(280),
    'round-360x360': amo(360), 'round-390x390': amo(390), 'round-416x416': amo(416), 'round-454x454': amo(454),
    'round-466x466': amo(466), 'rectangle-320x360': amo(330), 'rectangle-448x486': amo(448),
}
def fonts(px, wt):
    return (ImageFont.truetype(os.path.join(src, f'heebo-hebrew-{wt}-normal.woff'), px),
            ImageFont.truetype(os.path.join(src, f'heebo-latin-{wt}-normal.woff'), px))
for dev, table in SIZES.items():
    d = os.path.join(out, f'resources-{dev}', 'fonts'); os.makedirs(d, exist_ok=True)
    xml = ['<fonts>']
    for fid, (px, wt) in table.items():
        he, la = fonts(px, wt)
        asc, desc = la.getmetrics(); asc2, desc2 = he.getmetrics(); asc, desc = max(asc, asc2), max(desc, desc2)
        glyphs = []
        for ch in (CHARS_L if fid == 'HebL' else CHARS):
            f = he if '֐' <= ch <= '׿' else la
            l, t, r, b = f.getbbox(ch, anchor='ls')
            adv = round(f.getlength(ch))
            glyphs.append((ch, f, l, t, r, b, adv))
        W, pad, x, y, rowh = 512, 2, 2, 2, 0
        pos = []
        for g in glyphs:
            w, h = max(0, g[4] - g[2]), max(0, g[5] - g[3])
            if x + w + pad > W: x, y, rowh = 2, y + rowh + pad, 0
            pos.append((x, y, w, h)); x += w + pad; rowh = max(rowh, h)
        H = y + rowh + 2
        img = Image.new('RGBA', (W, H), (255, 255, 255, 0)); dr = ImageDraw.Draw(img)
        lines = []
        for (ch, f, l, t, r, b, adv), (gx, gy, w, h) in zip(glyphs, pos):
            if w and h: dr.text((gx - l, gy - t), ch, font=f, fill=(255, 255, 255, 255), anchor='ls')
            lines.append(f'char id={ord(ch)} x={gx} y={gy} width={w} height={h} xoffset={l} yoffset={asc + t} xadvance={adv} page=0 chnl=15')
        png = fid.lower() + '.png'; img.save(os.path.join(d, png))
        hdr = [f'info face="Heebo" size={px} bold={1 if wt >= 700 else 0} italic=0 charset="" unicode=1 stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=1,1',
               f'common lineHeight={asc + desc} base={asc} scaleW={W} scaleH={H} pages=1 packed=0',
               f'page id=0 file="{png}"', f'chars count={len(lines)}']
        open(os.path.join(d, fid.lower() + '.fnt'), 'w').write('\n'.join(hdr + lines) + '\n')
        xml.append(f'    <font id="{fid}" filename="{fid.lower()}.fnt" antialias="true"/>')
        print(dev, fid, px, 'atlas', W, 'x', H)
    xml.append('</fonts>')
    open(os.path.join(d, 'fonts.xml'), 'w').write('\n'.join(xml) + '\n')
