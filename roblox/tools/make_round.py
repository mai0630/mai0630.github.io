"""3D の束で使う「角の丸いカード」の画像を作る（assets/cards_round/<id>.png）
カードの絵（横長の絵はカードの形に合わせた版）をカードの形 0.72 に切りぬいて、角を丸くして外を透明にする。
角の丸さは画面のカード（UICorner 0.07）と同じ。"""
import os, sys
from PIL import Image, ImageDraw
sys.path.insert(0, os.path.dirname(__file__))
import roblox_cloud as rc

OUT = os.path.join(rc.ROOT, 'assets', 'cards_round')
os.makedirs(OUT, exist_ok=True)
src = dict(rc.sources())
ids = [k for k in src if not k.startswith(('pack', 'sfx_', 'fit_', 'title', 'tex_', 'stage_', 'op_', 'rnd_', 'face_'))]
W, H = 432, 600  # 0.72
SS = 4           # ふちをなめらかにするため大きく描いて縮める
n = 0
for k in ids:
    path = src.get('fit_' + k, src[k])
    im = Image.open(path).convert('RGB')
    # まん中を 0.72 の形に切りぬく（画面のカードと同じ Crop）
    a = im.width / im.height
    if a > 0.72:
        nw = round(im.height * 0.72); x = (im.width - nw) // 2; im = im.crop((x, 0, x + nw, im.height))
    else:
        nh = round(im.width / 0.72); y = (im.height - nh) // 2; im = im.crop((0, y, im.width, y + nh))
    im = im.resize((W, H), Image.LANCZOS).convert('RGBA')
    mask = Image.new('L', (W * SS, H * SS), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, W * SS - 1, H * SS - 1), radius=round(0.07 * W * SS), fill=255)
    im.putalpha(mask.resize((W, H), Image.LANCZOS))
    im.save(os.path.join(OUT, k + '.png'))
    n += 1
print('made', n)
