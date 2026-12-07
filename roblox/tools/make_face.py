"""3D の束で使う「カードの表（おもて）」の画像を作る（assets/cards_face/<id>.png）
パックから出たカードを1枚ずつ見る画面（showcase）と同じ見た目：
左上のレア度、右上のHP、下の名前の帯と属性。角は丸くて外は透明。
ふちの色は別の画像（assets/fx/ring.png・白）を3Dの方で色をつけて重ねる。"""
import json, os, subprocess, sys
from PIL import Image, ImageDraw, ImageFont
sys.path.insert(0, os.path.dirname(__file__))
import roblox_cloud as rc

OUT = os.path.join(rc.ROOT, 'assets', 'cards_face')
os.makedirs(OUT, exist_ok=True)
W, H = 576, 800  # 0.72
SS = 2
FONT = '/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc'
EMOJI = '/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf'
GOLD = (255, 214, 107)
WHITE = (255, 255, 255)
MUTED = (196, 186, 236)
EL = {'fire': ('火', (255, 112, 67), '🔥'), 'water': ('水', (66, 165, 245), '💧'), 'grass': ('草', (102, 187, 106), '🌿'),
      'thunder': ('雷', (255, 213, 79), '⚡'), 'light': ('光', (255, 241, 200), '✨'), 'dark': ('闇', (149, 117, 205), '🌙'),
      'any': ('無', (220, 220, 220), '⚪')}

LUA = r'''
local D = dofile("roblox/src/shared/CardData.lua")
local function q(s) return '"' .. tostring(s):gsub('\\','\\\\'):gsub('"','\\"') .. '"' end
local out = {}
for _, c in ipairs(D.list) do
  table.insert(out, string.format('{"id":%s,"r":%s,"name":%s,"hp":%d,"el":%s,"item":%s,"field":%s,"from":%s}',
    q(c.id), q(c.r), q(c.name), c.hp or 0, q(c.el or "any"), tostring(not not c.item), tostring(not not c.field), tostring(not not c.from)))
end
print("[" .. table.concat(out, ",") .. "]")
'''


def cards():
    r = subprocess.run(['lua5.1', '-e', LUA], cwd=rc.REPO, check=True, capture_output=True, text=True)
    return json.loads(r.stdout)


def font_fit(text, box_w, box_h, max_px):
    px = max_px
    while px > 8:
        f = ImageFont.truetype(FONT, px)
        l, t, r, b = f.getbbox(text)
        if r - l <= box_w and b - t <= box_h:
            return f
        px -= 1
    return ImageFont.truetype(FONT, 8)


def text_center(d, box, text, color, max_px, stroke=(0, 0, 0), sw=2):
    x, y, w, h = box
    f = font_fit(text, w - 2 * sw - 12, h - 2 * sw - 6, max_px)
    l, t, r, b = f.getbbox(text)
    tx = x + (w - (r - l)) / 2 - l
    ty = y + (h - (b - t)) / 2 - t
    bold = max(1, f.size // 22)  # 太い字にする（同じ色のふちで太らせる）
    d.text((tx, ty), text, font=f, fill=stroke, stroke_width=sw + bold, stroke_fill=stroke)
    d.text((tx, ty), text, font=f, fill=color, stroke_width=bold, stroke_fill=color)
    return tx, f


def emoji(ch, size):
    f = ImageFont.truetype(EMOJI, 109)
    im = Image.new('RGBA', (136, 128), (0, 0, 0, 0))
    ImageDraw.Draw(im).text((0, 0), ch, font=f, embedded_color=True)
    im = im.crop(im.getbbox())
    s = size / im.height
    return im.resize((max(1, round(im.width * s)), size), Image.LANCZOS)


def art(cid):
    src = dict(rc.sources())
    path = src.get('fit_' + cid, src[cid])
    im = Image.open(path).convert('RGB')
    a = im.width / im.height
    if a > 0.72:
        nw = round(im.height * 0.72); x = (im.width - nw) // 2; im = im.crop((x, 0, x + nw, im.height))
    else:
        nh = round(im.width / 0.72); y = (im.height - nh) // 2; im = im.crop((0, y, im.width, y + nh))
    return im.resize((W, H), Image.LANCZOS).convert('RGBA')


def badge(base, box, fill, alpha, radius_scale, border=None, bw=0):
    x, y, w, h = box
    lay = Image.new('RGBA', base.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(lay)
    rad = radius_scale * min(w, h)
    d.rounded_rectangle((x, y, x + w, y + h), radius=rad, fill=fill + (alpha,), outline=(border + (255,)) if border else None, width=bw)
    base.alpha_composite(lay)


def make(c):
    im = art(c['id'])
    # 名前の帯（下 26%）：上はすけて、下ほど濃い
    py, ph = round(H * 0.74), H - round(H * 0.74)
    plate = Image.new('RGBA', (W, ph), (10, 6, 30, 0))
    for yy in range(ph):
        u = yy / max(1, ph - 1)
        tr = 1 - (u / 0.35) * 0.75 if u < 0.35 else 0.25 - (u - 0.35) / 0.65 * 0.2
        ImageDraw.Draw(plate).line((0, yy, W, yy), fill=(10, 6, 30, round(255 * (1 - tr))))
    im.alpha_composite(plate, (0, py))
    d = ImageDraw.Draw(im)
    # 名前の上の光る線（属性の色 → 金色、両はしはすける）
    ec = EL.get(c['el'], EL['any'])[1]
    lx, lw, ly, lh = round(W * 0.08), round(W * 0.84), py + round(ph * 0.3), max(2, round(ph * 0.025))
    line = Image.new('RGBA', (lw, lh))
    for xx in range(lw):
        u = xx / (lw - 1)
        col = tuple(round(ec[k] + (GOLD[k] - ec[k]) * u) for k in range(3))
        a = 1 - abs(u - 0.5) * 2
        ImageDraw.Draw(line).line((xx, 0, xx, lh), fill=col + (round(255 * a),))
    im.alpha_composite(line, (lx, ly))
    # 名前
    name_col = (255, 236, 160) if c['r'] == 'SSR' else WHITE
    text_center(d, (W * 0.05, py + ph * 0.36, W * 0.9, ph * 0.36), c['name'], name_col, 64, sw=3)
    # 属性・種類（絵文字＋文字）
    if c['item']:
        ch, kind = '🎒', 'どうぐカード'
    elif c['field']:
        ch, kind = '🏞', '場所カード'
    else:
        e = EL.get(c['el'], EL['any'])
        ch, kind = e[2], e[0] + '属性' + ('・覚醒' if c['from'] else '')
    kb = (W * 0.05, py + ph * 0.74, W * 0.9, ph * 0.2)
    f = font_fit(kind, kb[2] * 0.8, kb[3], 30)
    l, t, r, b = f.getbbox(kind)
    es = round((b - t) * 1.15)
    ei = emoji(ch, es)
    gap = 8
    total = ei.width + gap + (r - l)
    x0 = kb[0] + (kb[2] - total) / 2
    ty = kb[1] + (kb[3] - (b - t)) / 2 - t
    im.alpha_composite(ei, (round(x0), round(kb[1] + (kb[3] - es) / 2)))
    d.text((x0 + ei.width + gap - l, ty), kind, font=f, fill=MUTED, stroke_width=1, stroke_fill=MUTED)
    # 左上のレア度：暗い板に、SR・SSRは金・N・Rは白の太い字
    shiny = c['r'] in ('SR', 'SSR')
    rc_col = GOLD if shiny else WHITE
    rbox = (W * 0.04, H * 0.03, W * (0.3 if len(c['r']) >= 3 else 0.22), H * 0.09)
    badge(im, rbox, (20, 12, 40), 204, 0.35, rc_col, 3)
    text_center(ImageDraw.Draw(im), rbox, c['r'], rc_col, 60, stroke=(60, 30, 0), sw=3)
    # 右上のHP
    if not c['item'] and not c['field']:
        hbox = (W * 0.6, H * 0.03, W * 0.36, H * 0.09)
        badge(im, hbox, (0, 0, 0), 166, 0.35)
        text_center(ImageDraw.Draw(im), hbox, 'HP %d' % c['hp'], WHITE, 54, sw=2)
    # 角を丸くする
    mask = Image.new('L', (W * SS, H * SS), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, W * SS - 1, H * SS - 1), radius=round(0.07 * W * SS), fill=255)
    im.putalpha(mask.resize((W, H), Image.LANCZOS))
    im.save(os.path.join(OUT, c['id'] + '.png'))


def ring():
    """ふち（白・まわりと中は透明）。3D の方で Decal の色を変えてレア度・キラの色にする"""
    S2 = 4
    m = Image.new('L', (W * S2, H * S2), 0)
    d = ImageDraw.Draw(m)
    rad = round(0.07 * W * S2)
    d.rounded_rectangle((0, 0, W * S2 - 1, H * S2 - 1), radius=rad, fill=255)
    t = round(W * 0.016 * S2)
    d.rounded_rectangle((t, t, W * S2 - 1 - t, H * S2 - 1 - t), radius=rad - t, fill=0)
    im = Image.new('RGBA', (W, H), (255, 255, 255, 0))
    im.putalpha(m.resize((W, H), Image.LANCZOS))
    im.save(os.path.join(rc.ROOT, 'assets', 'fx', 'ring.png'))


if __name__ == '__main__':
    only = sys.argv[1:]
    n = 0
    for c in cards():
        if only and c['id'] not in only:
            continue
        make(c); n += 1
    ring()
    print('made', n)
