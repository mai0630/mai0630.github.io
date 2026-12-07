import sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter
def ribbon(src, dst, cx=512, cy=997, W=450, H=72):
    im=Image.open(src).convert('RGBA')
    x0,y0=cx-W//2,cy-H//2
    g=Image.new('RGBA',im.size,(0,0,0,0)); gd=ImageDraw.Draw(g)
    gd.rounded_rectangle((x0-6,y0-6,x0+W+6,y0+H+6),radius=22,fill=(255,200,80,170)); g=g.filter(ImageFilter.GaussianBlur(8))
    im=Image.alpha_composite(im,g)
    body=Image.new('RGBA',(W,H)); bd=ImageDraw.Draw(body)
    for y in range(H):
        t=y/(H-1); bd.line((0,y,W,y),fill=(int(55-25*t),int(35-20*t),int(140-60*t),250))
    mask=Image.new('L',(W,H),0); ImageDraw.Draw(mask).rounded_rectangle((0,0,W-1,H-1),radius=18,fill=255)
    im.paste(body,(x0,y0),mask)
    d=ImageDraw.Draw(im)
    d.rounded_rectangle((x0,y0,x0+W,y0+H),radius=18,outline=(255,215,110,255),width=4)
    d.rounded_rectangle((x0+7,y0+7,x0+W-7,y0+H-7),radius=13,outline=(255,240,190,120),width=1)
    for sx in (x0,x0+W):
        d.polygon([(sx,cy-25),(sx+18,cy),(sx,cy+25),(sx-18,cy)],fill=(255,205,70,255),outline=(255,245,200,255))
    F=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf',44)
    txt='PREMIUM'; w=d.textlength(txt,font=F)
    t=Image.new('RGBA',im.size,(0,0,0,0)); ImageDraw.Draw(t).text((cx-w/2,cy-28),txt,font=F,fill=(255,200,80,200)); t=t.filter(ImageFilter.GaussianBlur(5))
    im=Image.alpha_composite(im,t); d=ImageDraw.Draw(im)
    d.text((cx-w/2,cy-28),txt,font=F,fill=(255,236,170,255),stroke_width=2,stroke_fill=(120,70,10,255))
    im.convert('RGB').save(dst)
S='/tmp/claude-0/s/101547339407/scratchpad/'
ribbon('roblox/design/pack_base_premium_blank.png', S+'b_new.png', cx=518)
ribbon('roblox/design/pack_tsuki_premium_orig.png', S+'t_new.png', cx=518)
a=Image.open(S+'b_new.png'); b=Image.open(S+'t_new.png')
side=Image.new('RGB',(2048,1536)); side.paste(a,(0,0)); side.paste(b,(1024,0)); side.resize((1024,768)).save(S+'side.png')
