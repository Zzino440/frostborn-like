import sys
from pathlib import Path
from PIL import Image,ImageDraw,ImageFilter,ImageChops
d,s=map(Path,sys.argv[1:])
L=lambda n:Image.open(d/f"weapon_hammer_smith_concept_{n}.png").convert("RGB")
k=440/820; P=lambda pts:[(480+x*k,20+y*k) for x,y in pts]
out=L("e1")
def put(img,polys,f=1.5):
    m=Image.new("L",out.size,0);dr=ImageDraw.Draw(m)
    for p in polys: dr.polygon(P(p),fill=255)
    out.paste(img,(0,0),m.filter(ImageFilter.GaussianBlur(f)))
mid=[(385,160),(550,240),(545,300),(400,490),(415,560),(400,610),(345,590),(330,540),(300,515),(245,500),(238,430),(232,390),(300,270)]
put(L("e1_v2"),[mid],2)
lb=[(378,92),(412,140),(400,180),(330,285),(268,400),(232,432),(178,410),(192,338),(262,225),(340,140)]
rb=[(545,240),(612,282),(560,330),(500,420),(462,500),(440,590),(405,560),(388,500),(420,410),(480,330)]
put(L("e1_v3"),[lb,rb])
out.save(d/"weapon_hammer_smith_concept_e1_final.png")
a=L("e1")
w=Image.new("RGB",(1640,820))
for i,im in enumerate((a,out)): w.paste(im.crop((480,20,920,460)).resize((820,820),Image.LANCZOS),(i*820,0))
w.save(s/"merge.png")
