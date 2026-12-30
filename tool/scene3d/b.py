from playwright.sync_api import sync_playwright
import base64,json
with sync_playwright() as p:
    b=p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']);g=b.new_page();g.set_default_timeout(280000);g.on('pageerror',lambda e:print('ERR',e))
    g.goto('file:///home/claude/hs/b.html');g.wait_for_function('window.ok')
    def s(n,js):open(f'out/b/{n}.png','wb').write(base64.b64decode(g.evaluate('()=>'+js).split(',')[1]))
    s('board','board()')
    for k in ['t0','t1','t2','t3','house','hotel','coin']+['d%d'%n for n in range(1,7)]:s(k,f"piece('{k}')")
    for k in ('t0','house','hotel','d1'):s('s_'+k,f"shadow('{k}')")
    q=g.evaluate('()=>pts()');json.dump(q,open('out/b/p.json','w'));print(json.dumps(q));b.close()
