// The Business board, its tokens and buildings. Uses the room's own tools (K).
globalThis.BZ=(()=>{const {T,V,fuse,geo,lathe,M4}=K,H=Math.PI/2,S=5.6,ZS=6.9,PC=['#E23B2E','#1E8C4E','#F2B51D','#2F6FDB'];
const GC=['#8A5A33','#4DB9EA','#E4559C','#F07F1A','#D32B2B','#F3C614','#2A9A4B','#2C4CC0'];
const SQ=[['START','s'],['PAT',0,600],['!','d'],['RAN',0,800],['BUS','h',2000],['BBI',1,1000],['SOLAR','u',1500],['RPR',1,1000],['GAU',1,1200],['LOCK-UP','l'],['BHO',2,1400],['IND',2,1400],['NAG',2,1600],['RAIL','h',2000],['LKO',3,1800],['?','c'],['ATQ',3,1800],['SRT',3,2000],['FAIR','f'],['JAI',4,2200],['COK',4,2200],['!','d'],['GOA',4,2400],['PORT','h',2000],['AMD',5,2600],['PUN',5,2600],['KOL',5,2800],['CAUGHT','x'],['CHE',6,3000],['HYD',6,3000],['NET','u',1500],['BLR',6,3200],['AIR','h',2000],['DEL',7,3500],['?','c'],['MUM',7,4000]];
// x, z, width, depth and which side the inner edge is on
const cell=i=>{const k=i%9,q=Math.floor(i/9);if(!k)return[[-S,5],[4,5],[4,-ZS],[-S,-ZS]][q].concat([1.6,1.9,-1]);const n=k-1;return[[-4+n,5,1,1.9,0],[4,5-1.25*(n+1),1.6,1.25,1],[3-n,-ZS,1,1.9,2],[-S,-5+1.25*n,1.6,1.25,3]][q]};
function tex(){const N=2048,c=document.createElement('canvas');c.width=N;const NH=c.height=Math.round(N*(ZS+.16)/(S+.16));const g=c.getContext('2d'),W=S+.16,u=N/(2*W),X=v=>(v+W)*u,Y=v=>(v+ZS+.16)*u;
 g.fillStyle='#5A1A12';g.fillRect(0,0,N,NH);
 // the field inside
 const m=N/2,mz=NH/2,rg=g.createRadialGradient(m,mz,0,m,mz,6.4*u);rg.addColorStop(0,'#1F8A56');rg.addColorStop(1,'#0B4A33');g.fillStyle=rg;g.fillRect(X(-4),Y(-5),8*u,10*u);g.save();g.translate(0,mz);g.scale(1,1.25);g.translate(0,-m);
 const pet=(n,a,b,w,col,ln)=>{for(let i=0;i<n;i++){g.save();g.translate(m,m);g.rotate(i*2*Math.PI/n);g.beginPath();g.moveTo(a*u,0);g.quadraticCurveTo((a+b)/2*u,w*u,b*u,0);g.quadraticCurveTo((a+b)/2*u,-w*u,a*u,0);g.fillStyle=col;g.fill();if(ln){g.strokeStyle=ln;g.lineWidth=3;g.stroke()}g.restore()}};
 pet(20,1.6,3.75,.75,'rgba(255,214,120,.10)','rgba(242,199,92,.5)');pet(14,1,2.6,.7,'rgba(255,240,200,.10)','rgba(242,199,92,.55)');
 g.strokeStyle='#E3B04B';for(const[r,w]of[[3.82,7],[3.72,2.5],[1,5]]){g.lineWidth=w;g.beginPath();g.arc(m,m,r*u,0,7);g.stroke()}
 for(let i=0;i<40;i++){const a=i*Math.PI/20;g.fillStyle='#F2C75C';g.beginPath();g.arc(m+Math.cos(a)*3.77*u,m+Math.sin(a)*3.77*u,i%2?4:8,0,7);g.fill()}
 for(const x of[-1,1])for(const y of[-1,1]){g.save();g.translate(m+x*3.45*u,m+y*3.45*u);for(let i=0;i<8;i++){g.rotate(Math.PI/4);g.fillStyle=i%2?'#F0B93E':'#E2742A';g.beginPath();g.ellipse(.2*u,0,.18*u,.08*u,0,0,7);g.fill()}g.fillStyle='#FFF1CF';g.beginPath();g.arc(0,0,.07*u,0,7);g.fill();g.restore()}
g.restore();
 const T_=(s,x,y,z,col,w=700)=>{g.font=`${w} ${z*u}px B2`;g.fillStyle=col;g.textAlign='center';g.textBaseline='middle';g.fillText(s,X(x),Y(y))};
 const icon=(k,x,y,z)=>{g.save();g.translate(X(x),Y(y));g.scale(z*u,z*u);g.lineCap=g.lineJoin='round';const R=(a,b,w,h,r,f)=>{g.fillStyle=f;g.beginPath();g.roundRect(a,b,w,h,r);g.fill()},C=(a,b,r,f)=>{g.fillStyle=f;g.beginPath();g.arc(a,b,r,0,7);g.fill()},L=(p,w,f)=>{g.strokeStyle=f;g.lineWidth=w;g.beginPath();p.forEach(([a,b],i)=>i?g.lineTo(a,b):g.moveTo(a,b));g.stroke()};
  ({CHEST(){g.fillStyle='#F2B53A';g.beginPath();g.roundRect(-.4,-.36,.8,.4,[.2,.2,.02,.02]);g.fill();R(-.4,-.02,.8,.38,.05,'#E09A26');R(-.4,-.05,.8,.07,.01,'#7A3D12');R(-.29,-.34,.07,.7,.01,'#FFE3A0');R(.22,-.34,.07,.7,.01,'#FFE3A0');R(-.09,-.1,.18,.2,.04,'#FFF4D6');C(0,-.02,.035,'#7A3D12')},
   BUS(){R(-.42,-.34,.84,.6,.1,'#D8402B');R(-.34,-.25,.28,.24,.04,'#CDEBFA');R(.02,-.25,.32,.24,.04,'#CDEBFA');C(-.22,.28,.11,'#2A1A12');C(.22,.28,.11,'#2A1A12')},
   RAIL(){R(-.3,-.42,.6,.68,.16,'#2C57B8');R(-.2,-.3,.4,.24,.05,'#CDEBFA');C(-.15,.1,.06,'#FFD66B');C(.15,.1,.06,'#FFD66B');L([[-.24,.3],[-.36,.44]],.07,'#4A3222');L([[.24,.3],[.36,.44]],.07,'#4A3222')},
   PORT(){L([[0,-.26],[0,.36]],.1,'#1E5F86');g.beginPath();g.strokeStyle='#1E5F86';g.lineWidth=.1;g.arc(0,.02,.36,.25,Math.PI-.25);g.stroke();L([[-.18,-.12],[.18,-.12]],.09,'#1E5F86');g.beginPath();g.lineWidth=.08;g.arc(0,-.34,.09,0,7);g.stroke()},
   AIR(){g.rotate(-.7);g.fillStyle='#3B7BC9';g.beginPath();g.ellipse(0,0,.46,.09,0,0,7);g.fill();g.beginPath();g.moveTo(.1,0);g.lineTo(-.14,-.42);g.lineTo(-.24,-.42);g.lineTo(-.1,0);g.lineTo(-.24,.42);g.lineTo(-.14,.42);g.fill();g.beginPath();g.moveTo(-.3,0);g.lineTo(-.44,-.18);g.lineTo(-.5,-.18);g.lineTo(-.42,0);g.lineTo(-.5,.18);g.lineTo(-.44,.18);g.fill()},
   SOLAR(){for(let i=0;i<8;i++){const a=i*Math.PI/4;L([[Math.cos(a)*.3,Math.sin(a)*.3],[Math.cos(a)*.44,Math.sin(a)*.44]],.08,'#F09A1C')}C(0,0,.21,'#F7B92C')},
   NET(){for(let i=0;i<4;i++)R(-.38+i*.2,.32-(i+1)*.17,.14,(i+1)*.17,.03,'#7A3FB0')},
   START(){L([[-.5,0],[.42,0]],.17,'#FFF4DC');L([[.12,-.3],[.44,0],[.12,.3]],.17,'#FFF4DC')},
   'LOCK-UP'(){R(-.42,-.42,.84,.84,.08,'#F3E3C0');for(let i=0;i<4;i++)R(-.34+i*.2,-.42,.08,.84,.02,'#4A4E58')},
   FAIR(){g.lineWidth=.06;g.strokeStyle='#FFF4DC';g.beginPath();g.arc(0,-.04,.36,0,7);g.stroke();for(let i=0;i<8;i++){const a=i*Math.PI/4;L([[0,-.04],[Math.cos(a)*.36,-.04+Math.sin(a)*.36]],.03,'#FFF4DC');C(Math.cos(a)*.36,-.04+Math.sin(a)*.36,.09,['#F6C64A','#E4559C','#4DB9EA','#7BD07A'][i%4])}L([[-.22,.46],[0,-.04],[.22,.46]],.06,'#FFF4DC')},
   CAUGHT(){g.lineWidth=.13;g.strokeStyle='#FFF4DC';g.beginPath();g.arc(0,0,.38,0,7);g.stroke();L([[-.26,-.26],[.26,.26]],.13,'#FFF4DC')}})[k]();g.restore()};
 SQ.forEach(([n,k,p],i)=>{const[x,z,w,d,e]=cell(i),corner=e<0;let bg='#FBEFD3';if(corner)bg={s:'#C23A22',l:'#3F5470',f:'#7A2C7E',x:'#C26A12'}[k];else if(k=='c')bg='#8E2F86';else if(k=='d')bg='#1C5FA8';else if(k=='h')bg='#E9EEF2';else if(k=='u')bg='#F6F1C9';
  const lg=g.createLinearGradient(0,Y(z),0,Y(z+d));lg.addColorStop(0,bg);lg.addColorStop(1,bg);g.fillStyle=lg;g.fillRect(X(x),Y(z),w*u,d*u);
  if(typeof k=='number'){g.fillStyle=GC[k];const t=.42;if(e==0)g.fillRect(X(x),Y(z),w*u,t*u);if(e==1)g.fillRect(X(x),Y(z),t*u,d*u);if(e==2)g.fillRect(X(x),Y(z+d-t),w*u,t*u);if(e==3)g.fillRect(X(x+w-t),Y(z),t*u,d*u);
   const cx=e==1?x+(w+t)/2:e==3?x+(w-t)/2:x+w/2,cz=e==0?z+(d+t)/2:e==2?z+(d-t)/2:z+d/2,o=e%2?.25:.3,cs=e%2?.52:.44;T_(n,cx,cz-o+.02,cs,'#2A1005',700);T_('₹'+p,cx,cz+o,e%2?.36:.31,'#6B3A1E',700)}
  else if(k=='c'){T_('?',x+w/2,z+d/2+.05,1.15,'#FFD977')}
  else if(k=='d')icon('CHEST',x+w/2,z+d/2,1);
  else if(k=='h'||k=='u'){if(e%2){icon(n,x+w*.27,z+d/2,.72);T_(n,x+w*.7,z+d/2-.22,n.length>4?.29:.4,'#2A1005');T_('₹'+p,x+w*.7,z+d/2+.24,.31,'#6B3A1E')}else{icon(n,x+w/2,z+.5,.86);T_(n,x+w/2,z+1.16,n.length>4?.31:.4,'#2A1005');T_('₹'+p,x+w/2,z+1.56,.31,'#6B3A1E')}}
  else{icon(n,x+w/2,z+d*.42,1.05);T_(n,x+w/2,z+d*.85,n.length>6?.31:.36,'#FFF4DC')}
  g.strokeStyle='#7A4A1C';g.lineWidth=5;g.strokeRect(X(x),Y(z),w*u,d*u)});
 g.strokeStyle='#E3B04B';g.lineWidth=9;g.strokeRect(X(-4),Y(-5),8*u,10*u);g.lineWidth=7;g.strokeRect(X(-S),Y(-ZS),2*S*u,2*ZS*u);
 const t=new T.CanvasTexture(c);t.colorSpace=T.SRGBColorSpace;t.anisotropy=16;return t}
const box=(w,h,d,r=.05)=>{const s=new T.Shape(),a=w/2-r,b=h/2-r;s.moveTo(-a,-b);s.lineTo(a,-b);s.lineTo(a,b);s.lineTo(-a,b);s.closePath();const g=new T.ExtrudeGeometry(s,{depth:d-2*r,bevelEnabled:true,bevelThickness:r,bevelSize:r,bevelSegments:4,curveSegments:4});g.translate(0,0,-(d-2*r)/2);return g};
const plate=c=>[[lathe([[0,0],[.42,0],[.45,.03],[.44,.1],[.38,.13],[0,.13]],40),c],[geo.tor(.435,.025,Math.PI*2,40),'#F2C75C',M4([0,.06,0],[H,0,0])]];
const wheel=(x,y,z,r=.11)=>[[geo.cyl(r,r,.08,20),'#241712',M4([x,y,z],[H,0,0])],[geo.cyl(r*.5,r*.5,.1,14),'#E8D9B8',M4([x,y,z],[H,0,0])]];
const cream='#FFF1D6',glass='#8FD3F0',gold='#F2C75C';
const TK=[
 // a red auto-rickshaw
 c=>[...plate(c),[box(.62,.26,.42,.07),c,M4([.02,.36,0])],[box(.5,.07,.44,.03),'#F7C531',M4([-.03,.8,0])],[box(.08,.38,.4,.03),c,M4([-.26,.62,0])],[box(.05,.36,.05,.02),'#3A2015',M4([.18,.62,.17])],[box(.05,.36,.05,.02),'#3A2015',M4([.18,.62,-.17])],[box(.03,.26,.34,.01),glass,M4([.21,.64,0],[0,0,.2])],[box(.2,.16,.24,.06),c,M4([.33,.34,0])],[geo.sph(.05,14,10),'#FFF3B0',M4([.43,.38,0])],...wheel(.34,.21,0,.1),...wheel(-.18,.21,.2),...wheel(-.18,.21,-.2)],
 // a green elephant with a gold cloth
 c=>[...plate(c),...[[-.17,-.13],[-.17,.13],[.13,-.13],[.13,.13]].map(([x,z])=>[geo.cyl(.085,.09,.34,16),c,M4([x,.29,z])]),[geo.sph(.29,28,20),c,M4([-.03,.6,0],[0,0,0],[1.12,.92,.9])],[geo.sph(.2,24,18),c,M4([.3,.76,0])],[geo.sph(.15,20,14),c,M4([.2,.76,.17],[0,.4,0],[.75,1.1,.3])],[geo.sph(.15,20,14),c,M4([.2,.76,-.17],[0,-.4,0],[.75,1.1,.3])],...[[.46,.68,.075],[.51,.57,.065],[.52,.46,.058],[.5,.36,.05],[.55,.29,.045]].map(([x,y,r])=>[geo.sph(r*1.15,16,12),c,M4([x,y,0])]),[geo.cone(.03,.16,10),cream,M4([.45,.58,.09],[0,0,-2.2])],[geo.cone(.03,.16,10),cream,M4([.45,.58,-.09],[0,0,-2.2])],[geo.sph(.3,28,16),gold,M4([-.05,.63,0],[0,0,0],[.72,.94,.96]),(x,y,z)=>y<.56?'#C23A22':(Math.abs(Math.sin(x*22))>.93?'#C23A22':gold)],[geo.sph(.028,10,8),'#241712',M4([.42,.83,.12])],[geo.sph(.028,10,8),'#241712',M4([.42,.83,-.12])]],
 // a yellow taxi
 c=>[...plate(c),[box(.82,.22,.42,.09),c,M4([0,.35,0])],[box(.46,.24,.36,.09),'#2A1A12',M4([-.02,.55,0])],[box(.36,.15,.375,.03),glass,M4([-.02,.545,0])],[box(.44,.05,.34,.02),c,M4([-.02,.675,0])],[box(.14,.07,.1,.02),cream,M4([-.02,.735,0])],[geo.sph(.055,14,10),'#FFF7C9',M4([.4,.38,.13])],[geo.sph(.055,14,10),'#FFF7C9',M4([.4,.38,-.13])],[box(.04,.05,.44,.015),'#D9DDE2',M4([.43,.28,0])],...[[.25,.2],[.25,-.2],[-.25,.2],[-.25,-.2]].flatMap(([x,z])=>wheel(x,.23,z))],
 // a blue steam engine
 c=>[...plate(c),[geo.cyl(.17,.17,.5,24),c,M4([.12,.47,0],[0,0,H])],[geo.tor(.17,.022,Math.PI*2,28),gold,M4([.37,.47,0],[0,H,0])],[geo.tor(.17,.018,Math.PI*2,28),gold,M4([.1,.47,0],[0,H,0])],[box(.28,.44,.36,.04),c,M4([-.26,.53,0])],[box(.36,.05,.44,.02),'#C23A22',M4([-.26,.78,0])],[box(.15,.14,.38,.02),glass,M4([-.26,.62,0])],[geo.cyl(.09,.055,.2,18),'#241712',M4([.27,.72,0])],[geo.sph(.07,16,12),gold,M4([.05,.66,0])],[box(.8,.07,.3,.02),'#C23A22',M4([0,.27,0])],...[.24,.02,-.24].flatMap(x=>[...wheel(x,.23,.17,.1),...wheel(x,.23,-.17,.1)])]];
const cache={},get=(k,f)=>cache[k]=cache[k]||fuse(f());
const roof=(w,h,d)=>{const s=new T.Shape();s.moveTo(-w/2,0);s.lineTo(w/2,0);s.lineTo(0,h);s.closePath();const g=new T.ExtrudeGeometry(s,{depth:d,bevelEnabled:false});g.translate(0,0,-d/2);return g};
const house=()=>[[box(.3,.24,.28,.02),'#FFF1D6',M4([0,.12,0])],[roof(.42,.2,.36),'#D2402A',M4([0,.23,0])],[box(.08,.14,.02,.005),'#7A3D1C',M4([0,.08,.145])],[box(.05,.06,.02,.005),'#4DA3D9',M4([-.09,.14,.143])],[box(.05,.06,.02,.005),'#4DA3D9',M4([.09,.14,.143])]];
const hotel=()=>[[box(.62,.5,.34,.03),'#E8732C',M4([0,.25,0])],[box(.68,.06,.4,.02),'#FFF1D6',M4([0,.52,0])],[geo.sph(.13,20,14),gold,M4([0,.55,0])],[geo.cone(.03,.14,10),gold,M4([0,.72,0])],...[-.25,.25].flatMap(x=>[[geo.cyl(.06,.06,.12,14),'#FFF1D6',M4([x,.6,0])],[geo.sph(.065,14,10),gold,M4([x,.66,0])]]),...[-.2,0,.2].flatMap(x=>[.17,.37].map(y=>[box(.1,.12,.02,.005),y<.2&&!x?'#7A2C12':'#FFE9A6',M4([x,y,.175])]))];
const coin=()=>[[geo.cyl(.2,.2,.06,32),'#F2C04A'],[geo.tor(.18,.022,Math.PI*2,32),'#FFE08A',M4([0,.03,0],[H,0,0])]];
const mesh=(g,m)=>{const o=new T.Mesh(g,m);o.castShadow=o.receiveShadow=true;return o};
let gloss;const mat=()=>gloss=gloss||new T.MeshPhysicalMaterial({vertexColors:true,roughness:.32,clearcoat:.9,clearcoatRoughness:.14,envMapIntensity:.8});
const token=p=>{const o=mesh(get('t'+p,()=>TK[p](PC[p])),mat());o.rotation.y=-.42;o.scale.setScalar(1.12);return o};
const simple=(k,f)=>()=>mesh(get(k,f),mat());
function board(w){const g=new T.Group(),sl=mesh(new T.BoxGeometry(11.7,.5,14.3),w.mat.wood);sl.position.y=-.27;g.add(sl);const t=new T.Mesh(new T.PlaneGeometry(11.52,14.12),new T.MeshPhysicalMaterial({map:tex(),roughness:.5,clearcoat:.3,clearcoatRoughness:.3,envMapIntensity:.25}));t.rotation.x=-H;t.receiveShadow=true;g.add(t);
 for(const[x,z,a,b]of[[0,7.1,11.7,.09],[0,-7.1,11.7,.09],[5.8,0,.09,14.3],[-5.8,0,.09,14.3]]){const m=new T.Mesh(new T.BoxGeometry(a,.1,b),w.mat.brass);m.position.set(x,0,z);g.add(m)}
 for(const x of[-1,1])for(const z of[-1,1]){const m=mesh(geo.sph(.18,24,18),w.mat.brass);m.position.set(x*5.8,.05,z*7.1);g.add(m)}
 // the two packs of cards, face down: luck on the left, treasure on the right
 const back=(bg,ink,f)=>{const c=document.createElement('canvas');c.width=512;c.height=360;const g=c.getContext('2d');g.fillStyle=bg;g.fillRect(0,0,512,360);g.strokeStyle=ink;g.lineWidth=9;g.beginPath();g.roundRect(20,20,472,320,24);g.stroke();g.translate(256,186);f(g,ink);const t=new T.CanvasTexture(c);t.colorSpace=T.SRGBColorSpace;t.anisotropy=16;return t};
 const packs=[[-2.65,.32,'#8E2F86','#FFD977',(g,k)=>{g.font='700 270px B2';g.fillStyle=k;g.textAlign='center';g.textBaseline='middle';g.fillText('?',0,12)}],[2.65,-.32,'#1C5FA8','#FFD977',g=>{g.scale(230,230);const R=(a,b,w,h,r,f)=>{g.fillStyle=f;g.beginPath();g.roundRect(a,b,w,h,r);g.fill()};R(-.4,-.42,.8,.4,[.2,.2,.02,.02],'#F2B53A');R(-.4,-.08,.8,.42,.05,'#E09A26');R(-.4,-.11,.8,.07,.01,'#7A3D12');R(-.09,-.16,.18,.2,.04,'#FFF4D6')}]];
 for(const[x,a,bg,ink,f]of packs){for(let i=0;i<8;i++){const m=mesh(box(1.7,.05,1.2,.018),new T.MeshPhysicalMaterial({color:i%2?'#F7E9C9':'#EAD6AC',roughness:.5}));m.position.set(x,.03+i*.05,-3.55);m.rotation.y=a+(i%3-1)*.025;g.add(m)}
  const t=new T.Mesh(new T.PlaneGeometry(1.7,1.2),new T.MeshPhysicalMaterial({map:back(bg,ink,f),roughness:.45,clearcoat:.4,envMapIntensity:.25}));t.rotation.set(-H,0,a,'YXZ');t.rotation.order='YXZ';t.rotation.set(-H,a,0);t.position.set(x,.03+7*.05+.03,-3.55);g.add(t)}
 return g}
return{board,token,house:simple('house',house),hotel:simple('hotel',hotel),coin:simple('coin',coin),cell}})();
