from PIL import Image,ImageDraw,ImageFilter
import math
S=2048
def ground():
    import numpy as np
    y,x=np.mgrid[0:S,0:S];d=np.clip(np.hypot(x-S/2,y-S*.42)/(S*.78),0,1)[...,None]
    a,b=np.array([0xD8,0x3A,0x1E]),np.array([0x4A,0x08,0x12]);g=Image.fromarray((a*(1-d)+b*d).astype('uint8')).convert('RGBA')
    L=Image.new('RGBA',(S,S));D=ImageDraw.Draw(L);c=S/2
    def petals(n,r0,r1,w,col):
        for i in range(n):
            t=i*2*math.pi/n;P=[]
            for k in range(41):
                u=k/40;q=u*2 if u<=.5 else 2-u*2;s=1 if u<=.5 else -1
                r=r0+(r1-r0)*q;h=w*math.sin(math.pi*q)**.8*s;P.append((c+r*math.cos(t)-h*math.sin(t),c+r*math.sin(t)+h*math.cos(t)))
            D.polygon(P,fill=col)
    petals(16,S*.2,S*.56,S*.075,(255,150,40,70));petals(16,S*.2,S*.44,S*.05,(255,200,90,60))
    g.alpha_composite(L);D2=Image.new('RGBA',(S,S));E=ImageDraw.Draw(D2)
    for r,w,a in((.43,16,235),(.405,6,170)):E.ellipse([c-S*r,c-S*r,c+S*r,c+S*r],outline=(247,201,96,a),width=w)
    g.alpha_composite(D2);return g
h=Image.open('out/hero.png');h=h.crop(h.getbbox())
def art(k,dy=0):
    w=round(S*k);m=h.resize((w,round(h.height*w/h.width)),1);o=Image.new('RGBA',(S,S));at=((S-w)//2,(S-m.height)//2+round(S*dy))
    sh=Image.new('RGBA',(S,S));sh.paste((30,0,6,190),(at[0]+10,at[1]+34),m);o.alpha_composite(sh.filter(ImageFilter.GaussianBlur(26)));o.alpha_composite(m,at);return o
full=ground();full.alpha_composite(art(.74,.01))
import os,json
N='/tmp/nat/';R=N+'android/app/src/main/res/'
fore=art(.465)
for n,k in dict(mdpi=1,hdpi=1.5,xhdpi=2,xxhdpi=3,xxxhdpi=4).items():
    z=int(48*k);m=full.resize((z,z),1);r=Image.new('L',(z*4,z*4));ImageDraw.Draw(r).rounded_rectangle([0,0,z*4-1,z*4-1],z*.9,fill=255);m.putalpha(r.resize((z,z),1));m.save(f'{R}mipmap-{n}/ic_launcher.png')
    z=int(108*k);fore.resize((z,z),1).save(f'{R}mipmap-{n}/ic_launcher_foreground.png')
    # the adaptive ground: its middle two thirds are what shows
    g=ground();b=Image.new('RGBA',(S,S),(0x4A,8,0x12,255));q=g.resize((z,z),1);q.convert('RGB').save(f'{R}mipmap-{n}/ic_launcher_background.png')
open(R+'mipmap-anydpi-v26/ic_launcher.xml','w').write('''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
</adaptive-icon>
''')
I=N+'ios/Runner/Assets.xcassets/';rgb=full.convert('RGB')
for i in json.load(open(I+'AppIcon.appiconset/Contents.json'))['images']:
    if 'filename' in i:z=round(float(i['size'].split('x')[0])*int(i.get('scale','1x')[0]));rgb.resize((z,z),1).save(I+'AppIcon.appiconset/'+i['filename'])
rgb.resize((512,512),1).save(N+'docs/store/icon-512.png')
# opening picture, the same everywhere
mk=Image.open('out/mark.png');old=Image.open(N+'assets/scene/mark.webp');b=mk.getbbox();print('mark',b,'old',old.size)
W=b[2]-b[0]+20;H=round(W*old.height/old.width);cy=(b[1]+b[3])/2;H=max(H,b[3]-b[1]+10);W=round(H*old.width/old.height);cx=(b[0]+b[2])/2
mk=mk.crop((round(cx-W/2),round(cy-H/2),round(cx+W/2),round(cy+H/2)));mk.resize(old.size,1).save(N+'assets/scene/mark.webp',quality=88,method=6)
import glob
for f in glob.glob(R+'drawable-*/splash_*.png')+glob.glob(I+'LaunchImage.imageset/*.png'):
    o=Image.open(f);bb=o.getbbox();w,hh=bb[2]-bb[0],bb[3]-bb[1]
    if 'splash_icon' in f:
        w=round(o.width*.62);m=mk.resize((w,round(w*mk.height/mk.width)),1);n=Image.new('RGBA',o.size);n.alpha_composite(m,((o.width-m.width)//2,(o.height-m.height)//2))
    else:n=mk.resize(o.size,1)
    print(f[-34:],o.size,bb);n.save(f)
V=Image.new('RGB',(1500,620),'#ddd');V.paste(full.resize((600,600),1).convert('RGB'),(10,10))
ad=Image.new('RGBA',(432,432));ad.alpha_composite(Image.open(R+'mipmap-xxxhdpi/ic_launcher_background.png').convert('RGBA'));ad.alpha_composite(Image.open(R+'mipmap-xxxhdpi/ic_launcher_foreground.png'));ad=ad.crop((72,72,360,360));ms=Image.new('L',ad.size);ImageDraw.Draw(ms).ellipse([0,0,287,287],fill=255);V.paste(ad.convert('RGB'),(640,10),ms)
for i,z in enumerate((180,120,80,58,40)):V.paste(rgb.resize((z,z),1),(640+sum((180,120,80,58,40)[:i])+i*16,330))
m=mk.resize((480,round(480*mk.height/mk.width)),1);V.paste(m,(1000,10),m);V.save('v2.png')
