"""What the player will see, per map: the game's own picture (_tools/publish/local/<map>.png), the skull patches,
our boss marks with names, and the see-through cut-out as a magenta line. LOOK at it: every mark on drawn cave,
no painted skull left, the line round the whole cave.  python _tools/maptools/drawncheck.py out.png <map> ...
Local tool, not part of the add-on."""
# every Blizzard map as the game shows it: the game's own picture, patches, our marks, and the see-through cut-out outline
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from lupa import LuaRuntime
lua=LuaRuntime(); lua.execute("NA={}"); lua.eval("function(s) assert(load(s))('Runbook', NA) end")(open("Data/BlizzMaps.lua",encoding="utf-8").read())
BM=lua.globals().NA.BlizzMaps
f=ImageFont.truetype("arialbd.ttf",26)
def render(m):
    b=BM[m]; r=b.region
    im=Image.open(f"_tools/publish/local/{m}.png").convert("RGBA").crop((0,0,1002,668))
    if b.skulls:
        for i in range(1,len(b.skulls)+1):
            x,y=b.skulls[i][1],b.skulls[i][2]
            im.alpha_composite(Image.open(f"Media/BossMarks/Patch{m}_{i}.tga").convert("RGBA").resize((36,36),Image.LANCZOS),(x-18,y-18))
    # the cave cut-out (see-through map) as a magenta outline
    mk=np.array(Image.open(f"Media/Masks/{b.mask}.tga").getchannel("A").resize((1002,1002),Image.BILINEAR))[167:835]
    edge=(mk>128)&~(np.array(Image.fromarray(((mk>128)*255).astype(np.uint8)).filter(ImageFilter.MinFilter(5)))>0)
    a=np.array(im); a[edge]=[255,0,255,255]; im=Image.fromarray(a)
    d=ImageDraw.Draw(im); M=Image.open("Media/BossMarks/Mark1.tga").convert("RGBA").resize((30,30),Image.LANCZOS)
    for i in range(1,len(b.bosses)+1):
        n,x,y=b.bosses[i][1],b.bosses[i][2],b.bosses[i][3]
        u=(r[4]+x)/(r[4]-r[3]); v=(r[2]+y)/(r[2]-r[1])
        im.alpha_composite(M,(int(u*1002-15),int(v*668-15)))
        d.text((u*1002+16,v*668-10),n,font=ImageFont.truetype("arialbd.ttf",16),fill=(255,255,255),stroke_width=2,stroke_fill=(0,0,0))
    d.text((20,620),m,font=f,fill=(255,230,150),stroke_width=3,stroke_fill=(0,0,0))
    return im.convert("RGB")
import sys
maps=sys.argv[2:]
g=Image.new("RGB",(2010,674*((len(maps)+1)//2)))
for i,m in enumerate(maps): g.paste(render(m),((i%2)*1008,(i//2)*674))
g.save(sys.argv[1])
