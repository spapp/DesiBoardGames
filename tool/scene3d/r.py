from playwright.sync_api import sync_playwright
import base64,sys,json
with sync_playwright() as p:
    b=p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']);g=b.new_page();g.set_default_timeout(280000);g.on('pageerror',lambda e:print('ERR',e))
    g.goto('file:///home/claude/hs/r.html');g.wait_for_function('window.ok')
    def s(n,js):open(f'out/{n}.png','wb').write(base64.b64decode(g.evaluate('()=>'+js).split(',')[1]))
    for i,k in enumerate(['ludo','snakes','chess','pachisi']):s('t_'+k,f'stage({i},2400,1800)')
    print(json.dumps(g.evaluate('()=>lamps()')))
    for i,k in enumerate(['ludo','snakes','chess','pachisi']):s('i_'+k,f'icon({i},640)')
    if len(sys.argv)>1:
        g.evaluate('()=>which(true)');s('t_business','stage(2,2400,1800)');s('i_business','icon(2,640)');b.close();sys.exit()
    s('floor','floor(2000,1500)')
    s('mark','mark(1200)')
    s('hero','hero(1400)')
    only=lambda k,c:f"(()=>{{const g=group();g.add_(CH.mesh('{k}',{c}),[0,-.75,0],1);g.position.set(0,40,0);cam.fov=14;cam.position.set(0,42.6,13);cam.lookAt(0,40,0);w.warm.visible=false;const u=snap(700,700);w.warm.visible=true;solo.clear();return u}})()"
    s('horse',only('n',0));s('crown',only('q',1))
    if len(sys.argv)>1:b.close();sys.exit()
    s('peg',"one('peg',640,.2,13)")
    for f in range(24):s(f'die{f:02}',f"one('die',220,{f}/24*Math.PI*2,9.5)");s(f'cow{f:02}',f"one('cow',160,{f}/24*Math.PI*2,6)")
    b.close()
