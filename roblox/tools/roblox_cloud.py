#!/usr/bin/env python3
"""Roblox Open Cloud で画像をアップロードし、プレイスを公開する。

APIキーは環境の「ネットワークシークレット」から x-api-key ヘッダーとして自動で付きます
（このスクリプトにはキーを書きません）。

  python3 roblox/tools/roblox_cloud.py upload  --user USER_ID   # 画像をアップロード → Images.lua を更新
  python3 roblox/tools/roblox_cloud.py publish --universe U --place P
"""
import argparse
import io
import json
import os
import subprocess
import sys
import time

import requests
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REPO = os.path.dirname(ROOT)
MAP = os.path.join(ROOT, 'images.json')
API = 'https://apis.roblox.com'
HEAD = {'x-api-key': 'set-by-proxy'}  # 本物のキーはプロキシが入れる


def load_map():
    if os.path.exists(MAP):
        with open(MAP, encoding='utf-8') as f:
            return json.load(f)
    return {}


def save_map(m):
    with open(MAP, 'w', encoding='utf-8') as f:
        json.dump(m, f, ensure_ascii=False, indent=1, sort_keys=True)
    write_images_lua(m)


def write_images_lua(m):
    full = {k: v for k, v in m.items() if not k.startswith(('pack', 'sfx_', 'fit_', 'title', 'tex_', 'stage_', 'op_', 'rnd_', 'face_'))}
    cards = {k: m.get('fit_' + k, v) for k, v in full.items()}   # 横長の絵はキャラ全体が入る版を使う
    lines = ['-- 画像のアセットID（tools/roblox_cloud.py upload が自動で書きこみます）', 'return {', '\tcards = {']
    for k in sorted(cards):
        lines.append(f'\t\t{k} = "rbxassetid://{cards[k]}",')
    lines.append('\t},')
    lines.append('\tfull = {   -- 大きく見る用（元の絵）')
    for k in sorted(full):
        lines.append(f'\t\t{k} = "rbxassetid://{full[k]}",')
    lines.append('\t},')
    src = dict(sources())
    lines.append('\taspect = {   -- 元の絵の よこ÷たて')
    for k in sorted(full):
        if k in src:
            w, h = Image.open(src[k]).size
            lines.append(f'\t\t{k} = {w / h:.3f},')
    lines.append('\t},')
    lines.append('\tround = {   -- 角の丸いカード（3Dの束用・まわりが透明）')
    for k in sorted(x for x in m if x.startswith('rnd_')):
        lines.append(f'\t\t{k[4:]} = "rbxassetid://{m[k]}",')
    lines.append('\t},')
    lines.append('\tface = {   -- カードの表（レア度・HP・名前つき・3Dの束用・まわりが透明）')
    for k in sorted(x for x in m if x.startswith('face_')):
        lines.append(f'\t\t{k[5:]} = "rbxassetid://{m[k]}",')
    lines.append('\t},')
    lines.append('\tsounds = {')
    for k in sorted(x for x in m if x.startswith('sfx_')):
        lines.append(f'\t\t{k[4:]} = "rbxassetid://{m[k]}",')
    lines.append('\t},')
    lines.append('\tstages = {   -- バトルの背景（属性ごと）')
    for k in sorted(x for x in m if x.startswith('stage_')):
        lines.append(f'\t\t{k[6:]} = "rbxassetid://{m[k]}",')
    lines.append('\t},')
    lines.append('\topening = {   -- オープニングの紙芝居')
    for k in sorted(x for x in m if x.startswith('op_')):
        lines.append(f'\t\t{k[3:]} = "rbxassetid://{m[k]}",')
    lines.append('\t},')
    lines.append('\tfx = {')
    for k in sorted(x for x in m if x.startswith('tex_')):
        lines.append(f'\t\t{k[4:]} = "rbxassetid://{m[k]}",')
    lines.append('\t},')
    for k in ('pack', 'pack2', 'pack3', 'pack4', 'pack5', 'pack6', 'pack7', 'pack8', 'title'):
        lines.append(f'\t{k} = ' + (f'"rbxassetid://{m[k]}",' if k in m else 'nil,'))
    lines.append('}')
    with open(os.path.join(ROOT, 'src', 'shared', 'Images.lua'), 'w', encoding='utf-8') as f:
        f.write('\n'.join(lines) + '\n')


def sources():
    out = []
    cdir = os.path.join(REPO, 'genju', 'img', 'cards')
    for fn in sorted(os.listdir(cdir)):
        if fn.endswith('.jpg'):
            out.append((fn[:-4], os.path.join(cdir, fn)))
    ndir = os.path.join(ROOT, 'assets', 'cards')                                  # Roblox版だけの新しいカード
    for fn in sorted(os.listdir(ndir)) if os.path.isdir(ndir) else []:
        if fn.endswith('.jpg'):
            out.append((fn[:-4], os.path.join(ndir, fn)))
    fdir = os.path.join(ROOT, 'assets', 'cards_fit')                              # 横長の絵をカードの形に合わせた版
    for fn in sorted(os.listdir(fdir)) if os.path.isdir(fdir) else []:
        if fn.endswith('.jpg'):
            out.append(('fit_' + fn[:-4], os.path.join(fdir, fn)))
    rdir = os.path.join(ROOT, 'assets', 'cards_round')                            # 角の丸いカード（tools/make_round.py で作る・gitには入れない）
    for fn in sorted(os.listdir(rdir)) if os.path.isdir(rdir) else []:
        if fn.endswith('.png'):
            out.append(('rnd_' + fn[:-4], os.path.join(rdir, fn)))
    edir = os.path.join(ROOT, 'assets', 'cards_face')                             # カードの表（tools/make_face.py で作る・gitには入れない）
    for fn in sorted(os.listdir(edir)) if os.path.isdir(edir) else []:
        if fn.endswith('.png'):
            out.append(('face_' + fn[:-4], os.path.join(edir, fn)))
    gdir = os.path.join(ROOT, 'assets', 'stages')                                 # バトルの背景（fire.jpg など属性の名前）
    for fn in sorted(os.listdir(gdir)) if os.path.isdir(gdir) else []:
        if fn.endswith(('.jpg', '.png')):
            out.append(('stage_' + fn[:-4], os.path.join(gdir, fn)))
    odir = os.path.join(ROOT, 'assets', 'opening')                                # オープニングの紙芝居（op1.jpg …）
    for fn in sorted(os.listdir(odir)) if os.path.isdir(odir) else []:
        if fn.endswith('.jpg'):
            out.append(('op_' + fn[:-4], os.path.join(odir, fn)))
    for k in ('holo', 'glare', 'ring'):
        out.append(('tex_' + k, os.path.join(ROOT, 'assets', 'fx', k + '.png')))     # 3Dカードの光
    out.append(('title', os.path.join(ROOT, 'assets', 'store', 'thumb_1920x1080.jpg')))  # タイトル画面
    out.append(('pack', os.path.join(ROOT, 'assets', 'premium_pack.png')))        # はじまりのパック（通常）
    out.append(('pack2', os.path.join(ROOT, 'assets', 'pack_base_premium.png')))  # はじまりのパック（プレミアム）
    p4 = os.path.join(ROOT, 'assets', 'pack_tsuki_premium.png')
    if os.path.exists(p4):
        out.append(('pack4', p4))                                                 # 月影と雷鳴パック（プレミアム）
    out.append(('pack3', os.path.join(ROOT, 'assets', 'pack_tsuki.png')))         # 月影と雷鳴パック
    out.append(('pack5', os.path.join(ROOT, 'assets', 'pack_yuki.png')))          # 氷と雪の王国パック
    out.append(('pack6', os.path.join(ROOT, 'assets', 'pack_yuki_premium.png')))  # 氷と雪の王国パック（プレミアム）
    out.append(('pack7', os.path.join(ROOT, 'assets', 'pack_xmas.png')))          # 聖夜のプレゼントパック（期間限定）
    out.append(('pack8', os.path.join(ROOT, 'assets', 'pack_xmas_premium.png')))  # 聖夜のプレゼントパック（プレミアム）
    sdir = os.path.join(ROOT, 'assets', 'sfx')
    for fn in sorted(os.listdir(sdir)):
        if fn.endswith('.wav'):
            out.append(('sfx_' + fn[:-4], os.path.join(sdir, fn)))                  # 効果音
    return out


def image_bytes(path):
    png = path.endswith(('.webp', '.png'))  # パックは透明部分を残す
    im = Image.open(path).convert('RGBA' if png else 'RGB')
    if max(im.size) > 1024:
        s = 1024 / max(im.size)
        im = im.resize((round(im.width * s), round(im.height * s)), Image.LANCZOS)
    b = io.BytesIO()
    im.save(b, 'PNG' if png else 'JPEG', quality=90)
    return b.getvalue(), ('image/png' if png else 'image/jpeg')


def wait_op(path):
    for i in range(60):
        r = requests.get(f'{API}/assets/v1/{path}', headers=HEAD, timeout=30)
        r.raise_for_status()
        j = r.json()
        if j.get('done'):
            if 'error' in j:
                raise RuntimeError(j['error'])
            return j['response']['assetId']
        time.sleep(min(1 + i, 5))
    raise TimeoutError(path)


def upload(args):
    m = load_map()
    asset_type = args.type
    for key, path in sources():
        if key in m:
            continue
        if path.endswith('.wav'):
            # Roblox で確実に鳴るように OGG にしてから送る
            data = subprocess.run(['ffmpeg', '-loglevel', 'error', '-i', path, '-ar', '44100', '-ac', '2', '-c:a', 'libvorbis', '-q:a', '6', '-f', 'ogg', '-'],
                                  check=True, capture_output=True).stdout
            mime, atype, desc = 'audio/ogg', 'Audio', 'Genju Kakusei sound'
        else:
            (data, mime), atype, desc = image_bytes(path), asset_type, 'Genju Kakusei card art'
        req = {'assetType': atype, 'displayName': f'genju_{key}', 'description': desc,
               'creationContext': {'creator': {'userId': str(args.user)} if args.user else {'groupId': str(args.group)}}}
        for attempt in range(5):
            r = requests.post(f'{API}/assets/v1/assets', headers=HEAD, timeout=60,
                              files={'request': (None, json.dumps(req), 'application/json'),
                                     'fileContent': (os.path.basename(path).replace('.webp', '.png').replace('.wav', '.ogg'), data, mime)})
            if r.status_code == 429:
                time.sleep(10 * (attempt + 1)); continue
            break
        if r.status_code >= 400:
            print('upload failed', key, r.status_code, r.text[:500]); sys.exit(1)
        op = r.json()
        aid = op['response']['assetId'] if op.get('done') else wait_op(op['path'])
        m[key] = str(aid)
        save_map(m)
        print('uploaded', key, aid, flush=True)
    save_map(m)
    print('done', len(m), 'images')


def publish(args):
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import build_place
    out = build_place.build()
    with open(out, 'rb') as f:
        body = f.read()
    url = f'{API}/universes/v1/{args.universe}/places/{args.place}/versions?versionType=Published'
    r = requests.post(url, headers={**HEAD, 'Content-Type': 'application/xml'}, data=body, timeout=120)
    print(r.status_code, r.text[:500])
    r.raise_for_status()


def thumbs(args):
    """ゲームページのサムネイル（roblox/assets/store/thumb_*.jpg）を入れる。いまの1枚目は残して、うしろに足す"""
    import glob
    files = sorted(glob.glob(os.path.join(ROOT, 'assets', 'store', 'thumb_[0-9]_*.jpg')))  # 1枚目（タイトル）はもう入っている
    r = requests.get(f'{API}/assets/v1/assets/{args.place}?readMask=previews', headers=HEAD, timeout=30)
    r.raise_for_status()
    old = r.json().get('previews', [])
    keep = old[:1]
    new = []
    for path in files:
        with open(path, 'rb') as f:
            data = f.read()
        req = {'assetType': 'Image', 'displayName': 'genju_' + os.path.basename(path)[:-4], 'description': 'Genju Kakusei thumbnail',
               'creationContext': {'creator': {'userId': str(args.user)}}}
        r = requests.post(f'{API}/assets/v1/assets', headers=HEAD, timeout=60,
                          files={'request': (None, json.dumps(req), 'application/json'),
                                 'fileContent': (os.path.basename(path), data, 'image/jpeg')})
        if r.status_code >= 400:
            print('upload failed', path, r.status_code, r.text[:500]); sys.exit(1)
        op = r.json()
        aid = op['response']['assetId'] if op.get('done') else wait_op(op['path'])
        print('uploaded', os.path.basename(path), aid, flush=True)
        new.append({'asset': f'assets/{aid}', 'altText': '幻獣覚醒'})
    req = {'assetId': str(args.place), 'previews': keep + new}
    r = requests.patch(f'{API}/assets/v1/assets/{args.place}?updateMask=previews', headers=HEAD, timeout=60,
                       files={'request': (None, json.dumps(req), 'application/json')})
    print(r.status_code, r.text[:800])
    r.raise_for_status()


def grant(args):
    """音のデータをこのゲームで使えるようにする（Asset Permissions の書きこみ権限が必要）"""
    m = load_map()
    ids = [int(v) for k, v in m.items() if k.startswith('sfx_')]
    body = {'subjectType': 'Universe', 'subjectId': str(args.universe), 'action': 'Use',
            'requests': [{'assetId': i} for i in ids]}
    r = requests.patch(f'{API}/asset-permissions-api/v1/assets/permissions', headers={**HEAD, 'Content-Type': 'application/json'},
                       data=json.dumps(body), timeout=60)
    print(r.status_code, r.text[:800])
    r.raise_for_status()


if __name__ == '__main__':
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest='cmd', required=True)
    u = sub.add_parser('upload'); u.add_argument('--user'); u.add_argument('--group'); u.add_argument('--type', default='Image')
    p = sub.add_parser('publish'); p.add_argument('--universe', required=True); p.add_argument('--place', required=True)
    g = sub.add_parser('grant'); g.add_argument('--universe', required=True)
    t = sub.add_parser('thumbs'); t.add_argument('--place', required=True); t.add_argument('--user', required=True)
    a = ap.parse_args()
    {'upload': upload, 'publish': publish, 'grant': grant, 'thumbs': thumbs}[a.cmd](a)
