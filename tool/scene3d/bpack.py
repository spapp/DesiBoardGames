from PIL import Image
import os
D='/tmp/nat/assets/scene/'
B=Image.open('out/b/board.png').crop((178,100,1822,1958));B.resize((1400,1582),1).save(D+'business_board.webp',quality=88,method=6)
z=169;S=Image.new('RGBA',(z*7,z*3))
rows=[['t0','t1','t2','t3','house','hotel','coin'],['d%d'%n for n in range(1,7)],['s_t0','s_house','s_hotel','s_d1']]
for j,r in enumerate(rows):
    for i,n in enumerate(r):S.paste(Image.open(f'out/b/{n}.png').crop((915,870,1125,1080)).resize((z,z),1),(i*z,j*z))
S.save(D+'business_set.webp',quality=90,method=6)
Image.open('out/t_business.png').crop((536,396,1864,1516)).save(D+'table_business.webp',quality=86,method=6,alpha_quality=90)
Image.open('out/i_business.png').crop((30,75,635,590)).resize((300,255),1).save(D+'pick_business.webp',quality=86,method=6)
for f in sorted(os.listdir(D)):
    if 'business' in f:print(f,os.path.getsize(D+f)//1024)
v=Image.new('RGB',(1900,1240),'#0B2A1B')
for f,x,y,w in(('table_business',0,0,1000),('pick_business',1050,40,300),('business_set',1000,400,880),('business_board',0,860,430)):
    m=Image.open(D+f+'.webp').convert('RGBA');m=m.resize((w,round(m.height*w/m.width)),1);v.paste(m,(x,y),m)
v.save('v.png')
