#!/usr/bin/env python3
"""プレイ録画から、ゲームページ用の30秒くらいの紹介動画を作る。

  python3 roblox/tools/make_trailer.py 録画.mp4 フォント.ttf 出力.mp4

場面（録画の何秒目から何秒か）と文字は SEGMENTS で変えられます。
画面は横1920×縦1080（16:9）。場面の切りかわりは白く光り、ゆっくりズームします。
音楽はゲームのバトルBGM、録画の音（効果音）も小さめに重ねます。
"""
import os
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BGM = os.path.join(ROOT, 'assets', 'sfx', 'bgm_battle.wav')
END_IMG = os.path.join(ROOT, 'assets', 'opening', 'op6.jpg')

# (開始秒, 長さ, 文字)  文字が None なら、画面の文字だけ
SEGMENTS = [
    (15.6, 2.4, None),                                # タイトル画面
    (33.4, 3.0, 'パックを開けて 幻獣をゲット！'),
    (52.5, 3.6, 'SSRは ド派手な演出！'),
    (58.6, 2.0, 'NEW！のカードは 光る！'),
    (85.4, 3.4, 'キラカードは くるくる3D！'),
    (77.0, 2.8, '図鑑を コンプリートしよう'),
    (103.6, 2.4, None),                               # ステージ名とバトル開始
    (204.0, 3.0, '属性バトルで 3ポイント先取！'),
    (220.4, 2.3, '必殺技は カットインで ド派手！'),
    (232.7, 2.3, None),                               # VICTORY
]
END_SEC = 3.4
W, H, FPS = 1920, 1080, 30


def run(args):
    subprocess.run(['ffmpeg', '-loglevel', 'error', '-y'] + args, check=True)


def esc(t):
    return t.replace('\\', '\\\\').replace(':', '\\:').replace("'", "\\'")


def caption(font, text, size=88, y='h-190', delay=0.15):
    return (f"drawbox=x=0:y=ih-250:w=iw:h=250:color=black@0.45:t=fill,"
            f"drawtext=fontfile='{font}':text='{esc(text)}':fontsize={size}:fontcolor=0xFFE27A:"
            f"borderw=9:bordercolor=0x3A1660:x=(w-text_w)/2:y={y}:"
            f"alpha='min(1,max(0,(t-{delay})/0.3))'")


def segment(src, font, start, dur, text, out):
    vf = [f'crop={W}:{H}:0:(ih-{H})/2',                                    # 16:10 → 16:9
          f"scale=w='{W}*(1+0.05*t/{dur})':h=-2:eval=frame",                # ゆっくりズーム
          f'crop={W}:{H}', 'setsar=1', f'fps={FPS}',
          'fade=t=in:st=0:d=0.25:color=white']                             # 白く光って切りかわる
    if text:
        vf.append(caption(font, text))
    run(['-ss', str(start), '-t', str(dur), '-i', src, '-vf', ','.join(vf),
         '-af', 'aresample=44100,aformat=channel_layouts=stereo', '-ar', '44100', '-ac', '2',
         '-c:v', 'libx264', '-preset', 'medium', '-crf', '18', '-pix_fmt', 'yuv420p', '-c:a', 'aac', out])


def end_card(font, out):
    d = END_SEC
    vf = [f"scale=w='{W}*(1.12-0.08*t/{d})':h=-2:eval=frame", f'crop={W}:{H}', 'setsar=1', f'fps={FPS}',
          'fade=t=in:st=0:d=0.3:color=white',
          f"drawtext=fontfile='{font}':text='幻獣覚醒':fontsize=230:fontcolor=0xFFD54A:borderw=14:bordercolor=0x4A1E00:"
          f"x=(w-text_w)/2:y=110:alpha='min(1,max(0,(t-0.3)/0.4))'",
          f"drawtext=fontfile='{font}':text='GENJUU KAKUSEI':fontsize=58:fontcolor=white:borderw=5:bordercolor=0x2A1050:"
          f"x=(w-text_w)/2:y=370:alpha='min(1,max(0,(t-0.7)/0.4))'",
          caption(font, 'Roblox で いますぐ あそぼう！', size=92, delay=1.0)]
    run(['-loop', '1', '-t', str(d), '-i', END_IMG, '-f', 'lavfi', '-t', str(d), '-i', 'anullsrc=r=44100:cl=stereo',
         '-vf', ','.join(vf), '-c:v', 'libx264', '-preset', 'medium', '-crf', '18', '-pix_fmt', 'yuv420p',
         '-c:a', 'aac', '-shortest', out])


def main():
    src, font, out = sys.argv[1], sys.argv[2], sys.argv[3]
    tmp = tempfile.mkdtemp()
    parts = []
    for i, (s, d, t) in enumerate(SEGMENTS):
        p = os.path.join(tmp, f'{i:02d}.mp4')
        segment(src, font, s, d, t, p)
        parts.append(p)
        print('scene', i + 1, flush=True)
    p = os.path.join(tmp, 'end.mp4')
    end_card(font, p)
    parts.append(p)
    lst = os.path.join(tmp, 'list.txt')
    with open(lst, 'w') as f:
        f.write(''.join(f"file '{x}'\n" for x in parts))
    joined = os.path.join(tmp, 'joined.mp4')
    run(['-f', 'concat', '-safe', '0', '-i', lst, '-c', 'copy', joined])
    total = sum(d for _, d, _ in SEGMENTS) + END_SEC
    # 音：BGM（くり返し）＋ 録画の効果音を小さめに。最後はフェードアウト
    run(['-i', joined, '-stream_loop', '-1', '-i', BGM,
         '-filter_complex',
         f'[1:a]volume=0.9,atrim=0:{total}[m];[0:a]volume=0.45[g];[m][g]amix=inputs=2:duration=first:normalize=0,'
         f'afade=t=out:st={total - 1.5}:d=1.5[a]',
         '-map', '0:v', '-map', '[a]', '-c:v', 'copy', '-c:a', 'aac', '-b:a', '192k', '-t', str(total), out])
    print('done', out, round(total, 1), 'sec')


if __name__ == '__main__':
    main()
