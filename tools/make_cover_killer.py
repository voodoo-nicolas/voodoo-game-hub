# Builds games/guess_person/cover_killer.jpg from cover_criminal.jpg (owner 2026-12-09: no new art).
# python tools/make_cover_killer.py games/guess_person/cover_criminal.jpg games/guess_person/cover_killer.jpg
import sys
from PIL import Image, ImageDraw, ImageFont
src,dst=sys.argv[1],sys.argv[2]
im=Image.open(src).convert("RGBA")
bw,bh=700,185
ban=Image.new("RGBA",(bw+40,bh+40),(0,0,0,0)); d=ImageDraw.Draw(ban)
d.rounded_rectangle((26,30,bw+26,bh+30),radius=26,fill=(20,8,8,150))          # shadow
d.rounded_rectangle((14,14,bw+14,bh+14),radius=26,fill=(250,236,200,255))     # cream rim
d.rounded_rectangle((26,26,bw+2,bh+2),radius=20,fill=(190,22,28,255))         # red
d.rounded_rectangle((38,38,bw-10,bh-10),radius=14,outline=(250,236,200,255),width=5)
f=ImageFont.truetype("C:/Windows/Fonts/impact.ttf",145)
t="KILLER"; bb=d.textbbox((0,0),t,font=f)
x=14+bw//2-(bb[2]-bb[0])//2-bb[0]; y=14+bh//2-(bb[3]-bb[1])//2-bb[1]
d.text((x+5,y+6),t,font=f,fill=(70,6,10,255))
d.text((x,y),t,font=f,fill=(255,244,220,255),stroke_width=4,stroke_fill=(70,6,10,255))
ban=ban.rotate(4,resample=Image.BICUBIC,expand=True)
cx,cy=842,262
im.alpha_composite(ban,(cx-ban.width//2,cy-ban.height//2))
im.convert("RGB").save(dst,quality=90)
