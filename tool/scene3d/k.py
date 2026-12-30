from playwright.sync_api import sync_playwright
import base64,json,os
os.makedirs('out/k',exist_ok=True)
with sync_playwright() as p:
    b=p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']);g=b.new_page();g.set_default_timeout(280000);g.on('pageerror',lambda e:print('ERR',e));g.on('console',lambda m:print(m.text) if m.type=='error' else 0)
    g.goto('file:///home/claude/hs/k.html');g.wait_for_function('window.ok')
    def s(n,js):open(f'out/k/{n}.png','wb').write(base64.b64decode(g.evaluate('()=>'+js).split(',')[1]))
    s('board','board()')
    for k in 'wbqs':s(k,f"piece('{k}')")
    s('s_w',"shadow('w')");s('s_s',"shadow('s')")
    json.dump(g.evaluate('()=>pts()'),open('out/k/p.json','w'));b.close()
