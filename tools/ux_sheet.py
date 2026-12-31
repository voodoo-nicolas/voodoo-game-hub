"""One sheet out of a folder of pictures: python tools/ux_sheet.py <out.png> <height> <picture>..."""
import sys
from PIL import Image
out, h, *fs = sys.argv[1:]
ims = [Image.open(f).convert("RGB") for f in fs]
h = int(h)
ims = [i.resize((max(1, i.width * h // i.height), h), Image.LANCZOS) for i in ims]
W = sum(i.width + 10 for i in ims) - 10
s = Image.new("RGB", (W, h), (90, 90, 100))
x = 0
for i in ims:
    s.paste(i, (x, 0)); x += i.width + 10
s.save(out)
