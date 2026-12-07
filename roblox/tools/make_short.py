#!/usr/bin/env python3
"""プレイ録画から、YouTube ショート用の縦長動画（1080×1920・20秒くらい）を作る。

  python3 roblox/tools/make_short.py 録画.mp4 フォント.ttf 出力.mp4

場面ごとに見せ方を選べます。
  'crop' … まんなかを縦長に切り出して大きく見せる（カードが1枚だけの場面）
  'fit'  … 横長のまま大きめにのせて、うしろはぼかした同じ映像（バトルなど横に広い場面）
"""
import os
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_trailer import BGM, END_IMG, esc, run  # noqa: E402

W, H, FPS = 1080, 1920, 30
# (開始秒, 長さ, 見せ方, 上の文字)
SEGMENTS = [
    (52.5, 3.0, 'fit', 'SSRが 出た！！'),
    (33.4, 2.6, 'crop', 'パックを開けて ゲット！'),
    (58.6, 2.0, 'crop', 'NEW！'),
    (85.4, 3.0, 'crop', 'くるくる3Dキラカード'),
    (103.6, 1.8, 'fit', None),
    (204.0, 2.5, 'fit', '属性バトル！'),
    (220.4, 2.3, 'fit', '必殺技カットイン！'),
    (232.7, 1.6, 'crop', None),
]
END_SEC = 3.2


def title(font, text, delay=0.1):
    # 1行で画面におさまる大きさ（12文字くらいまで）
    size = min(100, int(1000 / max(1, len(text))))
    return (f"drawbox=x=0:y=130:w=iw:h=190:color=black@0.5:t=fill,"
            f"drawtext=fontfile='{font}':text='{esc(text)}':fontsize={size}:fontcolor=0xFFE27A:borderw=10:bordercolor=0x3A1660:"
            f"x=(w-text_w)/2:y=225-text_h/2:alpha='min(1,max(0,(t-{delay})/0.25))'")


def footer(font):
    return (f"drawtext=fontfile='{font}':text='Roblox「幻獣覚醒」':fontsize=64:fontcolor=white:borderw=6:bordercolor=0x2A1050:"
            f"x=(w-text_w)/2:y=h-330")


def segment(src, font, start, dur, mode, text, out):
    zoom = f"scale=w='{{w}}*(1+0.06*t/{dur})':h=-2:eval=frame"
    if mode == 'crop':
        # 縦1200の録画から、まんなかの縦長（9:16）を切り出して大きく
        chain = (f"[0:v]crop=ih*9/16:ih:(iw-ih*9/16)/2:0,{zoom.format(w=W)},crop={W}:{H},setsar=1,fps={FPS},"
                 f"fade=t=in:st=0:d=0.2:color=white")
    else:
        # うしろ：同じ映像をぼかして画面いっぱい ／ まえ：横長のまま大きめに
        chain = (f"[0:v]split[a][b];"
                 f"[a]crop=ih*9/16:ih:(iw-ih*9/16)/2:0,scale={W}:{H},boxblur=30:3,eq=brightness=-0.12[bg];"
                 f"[b]crop=ih*4/3:ih:(iw-ih*4/3)/2:0,{zoom.format(w=W)},crop={W}:{W * 3 // 4}[fg];"
                 f"[bg][fg]overlay=0:(H-h)/2,setsar=1,fps={FPS},fade=t=in:st=0:d=0.2:color=white")
    if text:
        chain += ',' + title(font, text)
    chain += '[v]'
    run(['-ss', str(start), '-t', str(dur), '-i', src, '-filter_complex', chain, '-map', '[v]', '-map', '0:a',
         '-af', 'aresample=44100,aformat=channel_layouts=stereo', '-ar', '44100', '-ac', '2',
         '-c:v', 'libx264', '-preset', 'medium', '-crf', '18', '-pix_fmt', 'yuv420p', '-c:a', 'aac', out])


def end_card(font, out):
    d = END_SEC
    vf = [f"scale=-2:{H}", f"scale=w='iw*(1.1-0.08*t/{d})':h=-2:eval=frame", f"crop={W}:{H}:(iw-{W})/2+120:(ih-{H})/2",
          'setsar=1', f'fps={FPS}', 'fade=t=in:st=0:d=0.3:color=white',
          f"drawtext=fontfile='{font}':text='幻獣覚醒':fontsize=200:fontcolor=0xFFD54A:borderw=14:bordercolor=0x4A1E00:"
          f"x=(w-text_w)/2:y=330:alpha='min(1,max(0,(t-0.3)/0.4))'",
          f"drawtext=fontfile='{font}':text='GENJUU KAKUSEI':fontsize=56:fontcolor=white:borderw=5:bordercolor=0x2A1050:"
          f"x=(w-text_w)/2:y=570:alpha='min(1,max(0,(t-0.6)/0.4))'",
          f"drawbox=x=0:y=ih-520:w=iw:h=300:color=black@0.5:t=fill",
          f"drawtext=fontfile='{font}':text='Robloxで':fontsize=84:fontcolor=white:borderw=7:bordercolor=0x2A1050:"
          f"x=(w-text_w)/2:y=h-500:alpha='min(1,max(0,(t-0.9)/0.3))'",
          f"drawtext=fontfile='{font}':text='いますぐ あそぼう！':fontsize=100:fontcolor=0xFFE27A:borderw=9:bordercolor=0x3A1660:"
          f"x=(w-text_w)/2:y=h-390:alpha='min(1,max(0,(t-1.1)/0.3))'"]
    run(['-loop', '1', '-t', str(d), '-i', END_IMG, '-f', 'lavfi', '-t', str(d), '-i', 'anullsrc=r=44100:cl=stereo',
         '-vf', ','.join(vf), '-c:v', 'libx264', '-preset', 'medium', '-crf', '18', '-pix_fmt', 'yuv420p',
         '-c:a', 'aac', '-shortest', out])


def main():
    src, font, out = sys.argv[1], sys.argv[2], sys.argv[3]
    tmp = tempfile.mkdtemp()
    parts = []
    for i, (s, d, m, t) in enumerate(SEGMENTS):
        p = os.path.join(tmp, f'{i:02d}.mp4')
        segment(src, font, s, d, m, t, p)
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
    total = sum(x[1] for x in SEGMENTS) + END_SEC
    run(['-i', joined, '-stream_loop', '-1', '-i', BGM,
         '-filter_complex',
         f'[1:a]volume=0.9,atrim=0:{total}[m];[0:a]volume=0.5[g];[m][g]amix=inputs=2:duration=first:normalize=0,'
         f'afade=t=out:st={total - 1.2}:d=1.2[a]',
         '-map', '0:v', '-map', '[a]', '-c:v', 'copy', '-c:a', 'aac', '-b:a', '192k', '-t', str(total), out])
    print('done', out, round(total, 1), 'sec')


if __name__ == '__main__':
    main()
