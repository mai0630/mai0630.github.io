# Roblox のゲームページ用サムネイル（1920x1080）を4枚つくる
# 使い方: python3 roblox/tools/make_thumbs.py <太い日本語フォント.ttf>
import math
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageOps

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REPO = os.path.dirname(ROOT)
OUT = os.path.join(ROOT, 'assets', 'store')
FONT = sys.argv[1] if len(sys.argv) > 1 else '/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc'
W, H = 1920, 1080
RC = {'N': (150, 170, 200), 'R': (90, 170, 255), 'SR': (196, 120, 255), 'SSR': (255, 205, 80)}
random.seed(7)


def font(n):
    return ImageFont.truetype(FONT, n)


def card_img(cid):
    for d in (os.path.join(REPO, 'genju', 'img', 'cards'), os.path.join(ROOT, 'assets', 'cards')):
        p = os.path.join(d, cid + '.jpg')
        if os.path.exists(p):
            return Image.open(p).convert('RGB')
    raise FileNotFoundError(cid)


def rarity(cid):
    src = open(os.path.join(ROOT, 'src', 'shared', 'CardData.lua'), encoding='utf-8').read()
    i = src.index('id = "%s"' % cid)
    j = src.index('r = "', i) + 5
    return src[j:src.index('"', j)]


def card(cid, h, glow=True):
    """角丸＋レア度の色のふち＋光のカード（RGBA）"""
    w = int(h * 0.72)
    art = ImageOps.fit(card_img(cid), (w, h), Image.LANCZOS)
    r = rarity(cid)
    col = RC[r]
    pad = 40
    out = Image.new('RGBA', (w + pad * 2, h + pad * 2), (0, 0, 0, 0))
    if glow:
        g = Image.new('RGBA', out.size, (0, 0, 0, 0))
        ImageDraw.Draw(g).rounded_rectangle((pad - 10, pad - 10, pad + w + 10, pad + h + 10), radius=int(w * 0.09), fill=col + (230,))
        out = Image.alpha_composite(out, g.filter(ImageFilter.GaussianBlur(16)))
    mask = Image.new('L', (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), radius=int(w * 0.07), fill=255)
    out.paste(art, (pad, pad), mask)
    d = ImageDraw.Draw(out)
    d.rounded_rectangle((pad, pad, pad + w, pad + h), radius=int(w * 0.07), outline=col + (255,), width=max(4, h // 90))
    # レア度の札
    f = font(max(18, h // 13))
    tw = d.textlength(r, font=f)
    bx, by = pad + int(w * 0.05), pad + int(h * 0.03)
    d.rounded_rectangle((bx, by, bx + tw + 24, by + f.size + 14), radius=12, fill=col + (255,), outline=(255, 255, 255, 255), width=2)
    d.text((bx + 12, by + 4), r, font=f, fill=(40, 25, 50))
    return out


def rot(im, deg):
    return im.rotate(deg, resample=Image.BICUBIC, expand=True)


def paste_c(base, im, cx, cy):
    base.alpha_composite(im, (int(cx - im.width / 2), int(cy - im.height / 2)))


def title(base, text, cx, cy, size, sub=None, subsize=58):
    """金色グラデーションの太い文字（こい影＋ふち）"""
    f = font(size)
    d = ImageDraw.Draw(base)
    tw = d.textlength(text, font=f)
    x, y = cx - tw / 2, cy - size / 2
    sh = Image.new('RGBA', base.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh).text((x + 6, y + 10), text, font=f, fill=(0, 0, 0, 200), stroke_width=14, stroke_fill=(0, 0, 0, 200))
    base.alpha_composite(sh.filter(ImageFilter.GaussianBlur(6)))
    ImageDraw.Draw(base).text((x, y), text, font=f, fill=(255, 255, 255), stroke_width=12, stroke_fill=(70, 30, 110))
    # 金のグラデーション
    m = Image.new('L', base.size, 0)
    ImageDraw.Draw(m).text((x, y), text, font=f, fill=255)
    grad = Image.new('RGBA', base.size)
    gd = ImageDraw.Draw(grad)
    for yy in range(int(y), int(y + size * 1.3)):
        t = (yy - y) / (size * 1.3)
        c = (255, int(250 - 70 * t), int(200 - 170 * t), 255) if t < 0.55 else (255, int(205 + 40 * (t - 0.55)), int(70 + 60 * (t - 0.55)), 255)
        gd.line((0, yy, W, yy), fill=c)
    base.paste(grad, (0, 0), m)
    if sub:
        fs = font(subsize)
        sw = d.textlength(sub, font=fs)
        ImageDraw.Draw(base).text((cx - sw / 2, cy + size * 0.72), sub, font=fs, fill=(255, 255, 255), stroke_width=7, stroke_fill=(40, 20, 70))


def rays(base, cx, cy, n=24, col=(255, 220, 130), alpha=70, length=1400):
    r = Image.new('RGBA', base.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(r)
    for k in range(n):
        a = k * 2 * math.pi / n
        a1, a2 = a - 0.05, a + 0.05
        d.polygon([(cx, cy), (cx + length * math.cos(a1), cy + length * math.sin(a1)), (cx + length * math.cos(a2), cy + length * math.sin(a2))], fill=col + (alpha,))
    base.alpha_composite(r.filter(ImageFilter.GaussianBlur(6)))


def sparkles(base, n=60, box=(0, 0, W, H), col=(255, 245, 200)):
    s = Image.new('RGBA', base.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(s)
    for _ in range(n):
        x, y = random.randint(box[0], box[2]), random.randint(box[1], box[3])
        r = random.choice([3, 4, 6, 9, 14])
        d.polygon([(x, y - r * 2), (x + r * 0.4, y - r * 0.4), (x + r * 2, y), (x + r * 0.4, y + r * 0.4), (x, y + r * 2), (x - r * 0.4, y + r * 0.4), (x - r * 2, y), (x - r * 0.4, y - r * 0.4)], fill=col + (random.randint(150, 255),))
    base.alpha_composite(s.filter(ImageFilter.GaussianBlur(0.8)))


def stage(name, dark=0.35, blur=0):
    im = Image.open(os.path.join(ROOT, 'assets', 'stages', name + '.jpg')).convert('RGB')
    im = ImageOps.fit(im, (W, H), Image.LANCZOS)
    if blur:
        im = im.filter(ImageFilter.GaussianBlur(blur))
    base = im.convert('RGBA')
    base.alpha_composite(Image.new('RGBA', (W, H), (0, 0, 0, int(255 * dark))))
    return base


def vignette(base, strength=170):
    v = Image.new('L', (W, H), 0)
    ImageDraw.Draw(v).ellipse((-W * 0.15, -H * 0.2, W * 1.15, H * 1.2), fill=255)
    v = ImageOps.invert(v.filter(ImageFilter.GaussianBlur(160)))
    base.alpha_composite(Image.new('RGBA', (W, H), (10, 0, 30, 255)), (0, 0)) if False else None
    dark = Image.new('RGBA', (W, H), (8, 2, 24, 0))
    dark.putalpha(v.point(lambda p: p * strength // 255))
    base.alpha_composite(dark)


def pack_img(fn, h):
    im = Image.open(os.path.join(ROOT, 'assets', fn)).convert('RGBA')
    return im.resize((int(im.width * h / im.height), h), Image.LANCZOS)


def save(base, name):
    base.convert('RGB').save(os.path.join(OUT, name), quality=92)
    print(name)


# 2) パック開封
def thumb_pack():
    base = stage('dark', 0.45, blur=6)
    rays(base, 640, 560, n=28, alpha=60)
    halo = Image.new('RGBA', base.size, (0, 0, 0, 0))
    ImageDraw.Draw(halo).ellipse((240, 160, 1040, 960), fill=(255, 210, 110, 120))
    base.alpha_composite(halo.filter(ImageFilter.GaussianBlur(90)))
    paste_c(base, rot(pack_img('pack_tsuki_premium.png', 640), 9), 470, 600)
    paste_c(base, rot(pack_img('pack_base_premium.png', 680), -6), 790, 590)
    for cid, x, y, a, h in (('kitsune', 1230, 650, 10, 540), ('star_whale', 1690, 650, -10, 540), ('white_dragon', 1460, 620, 0, 620)):
        paste_c(base, rot(card(cid, h), a), x, y)
    sparkles(base, 70)
    vignette(base, 140)
    title(base, 'パックを開けて 幻獣をゲット！', W / 2, 130, 112, 'SSR・キラカードは 演出もド派手！')
    save(base, 'thumb_2_pack.jpg')


# 3) バトル
def thumb_battle():
    base = stage('fire', 0.25)
    # ななめの帯
    band = Image.new('RGBA', (2600, 330), (0, 0, 0, 0))
    bd = ImageDraw.Draw(band)
    for y in range(330):
        t = y / 329
        bd.line((0, y, 2600, y), fill=(int(120 + 100 * (1 - abs(t - 0.5) * 2)), int(30 + 60 * (1 - abs(t - 0.5) * 2)), 40, 210))
    bd.line((0, 4, 2600, 4), fill=(255, 210, 90, 255), width=8)
    bd.line((0, 325, 2600, 325), fill=(255, 210, 90, 255), width=8)
    paste_c(base, rot(band, 7), W / 2, 610)
    sl = Image.new('RGBA', base.size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(sl)
    for _ in range(26):
        y = random.randint(470, 760); x = random.randint(-200, 1900)
        sd.line((x, y, x + random.randint(200, 500), y - 50), fill=(255, 255, 255, 150), width=3)
    base.alpha_composite(sl)
    paste_c(base, rot(card('flame_lion', 700), 6), 520, 610)
    paste_c(base, rot(card('crystal_wolf', 640), -6), 1420, 610)
    title(base, 'VS', W / 2, 560, 200)
    title(base, '属性バトルで 3ポイント先取！', W / 2, 120, 108)
    f = font(64)
    t = '必殺技「獅子王の咆哮」！'
    d = ImageDraw.Draw(base)
    tw = d.textlength(t, font=f)
    d.text((W / 2 - tw / 2, 930), t, font=f, fill=(255, 240, 180), stroke_width=8, stroke_fill=(110, 30, 10))
    sparkles(base, 30, col=(255, 210, 120))
    save(base, 'thumb_3_battle.jpg')


# 4) 図鑑
def thumb_book():
    base = stage('light', 0.5, blur=10)
    ids = ['flame_lion', 'kitsune', 'star_whale', 'crystal_wolf', 'pegasus', 'star_owl', 'leaf_dragon', 'sakura_rabbit',
           'white_dragon', 'thunder_dragon', 'koi', 'red_panda', 'moss_turtle', 'hedgehog', 'squirrel', 'bubble_dragon',
           'crystal_fox', 'spirit_deer', 'star_deer', 'wind_dragon', 'moon_baku', 'raiju', 'phoenix', 'jukai_dragon']
    random.shuffle(ids)
    cols, rows, h = 8, 3, 300
    for i, cid in enumerate(ids):
        c, r = i % cols, i // cols
        x = 150 + c * 232 + (r % 2) * 40
        y = 470 + r * 240
        paste_c(base, rot(card(cid, h, glow=(rarity(cid) in ('SR', 'SSR'))), random.uniform(-6, 6)), x, y)
    top = Image.new('RGBA', base.size, (0, 0, 0, 0))
    td = ImageDraw.Draw(top)
    for y in range(360):
        td.line((0, y, W, y), fill=(20, 10, 50, int(235 * (1 - y / 360))))
    base.alpha_composite(top)
    title(base, '100種類以上の幻獣を 集めよう！', W / 2, 120, 108, '図鑑コンプリートをめざせ！ キラ図鑑もあるよ')
    sparkles(base, 40)
    save(base, 'thumb_4_book.jpg')


# 5) トレード・対戦
def thumb_friends():
    base = stage('grass', 0.4, blur=4)
    rays(base, W / 2, 620, n=20, col=(255, 255, 230), alpha=45)
    paste_c(base, rot(card('pegasus', 560), 10), 420, 640)
    paste_c(base, rot(card('star_owl', 500), -4), 640, 700)
    paste_c(base, rot(card('flame_lion', 560), -10), 1500, 640)
    paste_c(base, rot(card('sakura_rabbit', 500), 4), 1280, 700)
    # ⇄ の矢印
    ar = Image.new('RGBA', base.size, (0, 0, 0, 0))
    ad = ImageDraw.Draw(ar)
    for y0, dirn in ((570, 1), (730, -1)):
        x0, x1 = 840, 1080
        if dirn < 0:
            x0, x1 = x1, x0
        ad.line((x0, y0, x1 - dirn * 40, y0), fill=(255, 220, 90, 255), width=34)
        ad.polygon([(x1, y0), (x1 - dirn * 70, y0 - 50), (x1 - dirn * 70, y0 + 50)], fill=(255, 220, 90, 255))
    glow = ar.filter(ImageFilter.GaussianBlur(14))
    base.alpha_composite(glow)
    base.alpha_composite(ar)
    title(base, '友だちと トレード＆対戦！', W / 2, 130, 112, 'ダブったカードを 交換しよう')
    f = font(60)
    d = ImageDraw.Draw(base)
    t = 'フレンドに カードのプレゼントも！'
    tw = d.textlength(t, font=f)
    d.rounded_rectangle((W / 2 - tw / 2 - 40, 935, W / 2 + tw / 2 + 40, 1035), radius=50, fill=(90, 50, 170, 220), outline=(255, 215, 110), width=5)
    d.text((W / 2 - tw / 2, 948), t, font=f, fill=(255, 255, 255))
    sparkles(base, 40)
    save(base, 'thumb_5_friends.jpg')


if __name__ == '__main__':
    thumb_pack()
    thumb_battle()
    thumb_book()
    thumb_friends()
