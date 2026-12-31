"""Old Landings side by side: python tools/ux_overview.py <out.png> <first> <last> (rows of ../../ux-shots/list.txt)"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw
rows=[l.split('|') for l in Path('D:/code/worktrees/ux-shots/list.txt').read_text(encoding='utf-8').splitlines()][int(sys.argv[2])-1:int(sys.argv[3])]
W,H,N=250,444,8
s=Image.new('RGB',(W*N,(H+18)*((len(rows)+N-1)//N)))
d=ImageDraw.Draw(s)
for k,(t,g,c) in enumerate(rows):
    x,y=(k%N)*W,(k//N)*(H+18)
    f=[p for p in (Path(f'games/{g}/review/boxes/405x720/{n}.png') for n in ('landing','home')) if p.exists()]
    if f: s.paste(Image.open(f[0]).convert('RGB').resize((W-4,H)),(x,y+18))
    d.text((x+2,y+3),f'{int(sys.argv[2])+k} {g}',fill='white')
s.save(sys.argv[1])
