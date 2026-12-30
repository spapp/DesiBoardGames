from playwright.sync_api import sync_playwright
import base64
with sync_playwright() as p:
    b=p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']);g=b.new_page();g.set_default_timeout(280000);g.on('pageerror',lambda e:print('ERR',e))
    g.goto('file:///home/claude/hs/r.html');g.wait_for_function('window.ok')
    def s(n,js):open(f'out/{n}.png','wb').write(base64.b64decode(g.evaluate('()=>'+js).split(',')[1]))
    only=lambda k,c:f"(()=>{{const g=group();g.add_(CH.mesh('{k}',{c}),[0,-.75,0],1);g.position.set(0,40,0);cam.fov=14;cam.position.set(0,42.6,13);cam.lookAt(0,40,0);w.warm.visible=false;const u=snap(700,700);w.warm.visible=true;solo.clear();return u}})()"
    s('horse',only('n',0));s('crown',only('q',1))
    s('t_chess','stage(2,2400,1800)');s('i_chess','icon(2,640)')
    g.evaluate('()=>which(true)');s('t_business','stage(2,2400,1800)');s('i_business','icon(2,640)');b.close()
