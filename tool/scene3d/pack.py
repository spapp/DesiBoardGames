from PIL import Image
D='/tmp/nat/assets/scene/'
B=Image.open('out/c/board.png').crop((118,226,1882,1868));B.resize((1432,1333),1).save(D+'chess_board.webp',quality=88,method=6)
S=Image.new('RGBA',(201*6,216*3))
for i,k in enumerate('pnbrqk'):
    for j,n in enumerate((k+'0',k+'1','s'+k)):S.paste(Image.open(f'out/c/{n}.png').crop((912,812,1180,1100)).resize((201,216),1),(i*201,j*216))
S.save(D+'chess_set.webp',quality=90,method=6)
Image.open('out/t_chess.png').crop((536,396,1864,1516)).save(D+'table_chess.webp',quality=86,method=6,alpha_quality=90)
m=Image.open('out/i_chess.png').crop((30,75,635,590));m.resize((300,255),1).save(D+'pick_chess.webp',quality=86,method=6)
import sys
if len(sys.argv)<2:sys.exit()
for n,o in(('horse','horse'),('crown','queen')):
    m=Image.open(f'out/{n}.png');b=m.getbbox();m=m.crop((b[0]-6,b[1]-6,b[2]+6,b[3]+6));m.save(D+o+'.webp',quality=88,method=6);print(o,m.size)
import os
for f in sorted(os.listdir(D)):print(f,os.path.getsize(D+f)//1024,end='  ')
