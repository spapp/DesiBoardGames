from PIL import Image
D='/tmp/nat/assets/scene/'
b=Image.open('out/k/board.png').getbbox();print(b)
L,T,R,B=108,144,1892,1882
Image.open('out/k/board.png').crop((L,T,R,B)).resize((1440,round(1440*(B-T)/(R-L))),1).save(D+'carrom_board.webp',quality=88,method=6)
S=Image.new('RGBA',(120*6,120))
for i,n in enumerate(('w','b','q','s','s_w','s_s')):S.paste(Image.open(f'out/k/{n}.png').crop((940,942,1060,1062)),(i*120,0))
S.save(D+'carrom_set.webp',quality=92,method=6)
Image.open('out/t_carrom.png').crop((536,396,1864,1516)).save(D+'table_carrom.webp',quality=86,method=6,alpha_quality=90)
Image.open('out/i_carrom.png').crop((30,75,635,590)).resize((300,255),1).save(D+'pick_carrom.webp',quality=86,method=6)
for n in('striker','ruby'):
    m=Image.open(f'out/{n}.png');b=m.getbbox();m=m.crop((b[0]-4,b[1]-4,b[2]+4,b[3]+4));m=m.resize((260,round(260*m.height/m.width)),1);m.save(D+n+'.webp',quality=88,method=6);print(n,m.size)
