// The chess set and its board, for r.html / c.html. Uses the room's own tools (K).
globalThis.CH=(()=>{const {T,V,fuse,geo,lathe,M4}=K,H=Math.PI/2;
const C=[{b:'#F6E6C6',g:'#D9A23C',e:'#3A1C10'},{b:'#241722',g:'#E0A83E',e:'#F2C75C'}];
const base=(r,c)=>[[lathe([[0,0],[r,0],[r*1.04,.05],[r*1.02,.13],[r*.86,.18],[r*.8,.24],[r*.6,.3],[0,.3]],48),c.b],[geo.tor(r*.98,.03,Math.PI*2,48),c.g,M4([0,.1,0],[H,0,0])]];
const ring=(r,y,t,c)=>[geo.tor(r,t,Math.PI*2,40),c,M4([0,y,0],[H,0,0])];
const body=(r0,r1,y0,y1)=>lathe([[0,y0],[r0,y0],[r0*.78,y0+(y1-y0)*.18],[r1*1.05,y0+(y1-y0)*.6],[r1,y1],[0,y1]],40);
const col=(r,y,c)=>[[lathe([[0,y-.05],[r*.75,y-.05],[r,y],[r,y+.03],[r*.7,y+.08],[0,y+.08]],40),c.b],ring(r*.96,y+.015,.018,c.g)];
const P={
 p:c=>[...base(.31,c),[body(.22,.11,.28,.62),c.b],...col(.2,.62,c),[geo.sph(.2,32,24),c.b,M4([0,.86,0])]],
 r:c=>[...base(.35,c),[body(.27,.19,.28,.78),c.b],...col(.27,.78,c),[lathe([[0,.84],[.24,.84],[.28,.92],[.29,1.12],[.2,1.12],[.2,1.02],[0,1.02]],40),c.b],...Array.from({length:6},(_,i)=>{const a=i*Math.PI/3+.3;return[new T.BoxGeometry(.13,.13,.1),c.b,M4([Math.cos(a)*.245,1.17,Math.sin(a)*.245],[0,H-a,0])]}),ring(.285,.95,.018,c.g)],
 b:c=>[...base(.34,c),[body(.25,.12,.28,.88),c.b],...col(.23,.88,c),[lathe([[0,.94],[.12,.94],[.2,1.06],[.205,1.16],[.15,1.33],[.06,1.46],[0,1.48]],36),c.b,null,(x,y,z)=>Math.abs((y-1.22)-x*1.1)<.035&&z>-.02?c.g:c.b],[geo.sph(.06,18,14),c.g,M4([0,1.52,0])]],
 q:c=>[...base(.37,c),[body(.28,.14,.28,1.05),c.b],...col(.27,1.05,c),[lathe([[0,1.1],[.14,1.1],[.18,1.2],[.27,1.44],[.22,1.44],[.12,1.36],[0,1.36]],40),c.b],...Array.from({length:9},(_,i)=>{const a=i*Math.PI*2/9;return[geo.sph(.052,14,10),c.g,M4([Math.cos(a)*.255,1.48,Math.sin(a)*.255])]}),[geo.sph(.13,24,18),c.b,M4([0,1.42,0])],[geo.sph(.06,16,12),c.g,M4([0,1.58,0])]],
 k:c=>[...base(.38,c),[body(.29,.16,.28,1.12),c.b],...col(.29,1.12,c),[lathe([[0,1.18],[.16,1.18],[.2,1.28],[.26,1.5],[.2,1.56],[.09,1.62],[0,1.63]],40),c.b],ring(.255,1.5,.026,c.g),[new T.BoxGeometry(.075,.3,.075),c.g,M4([0,1.76,0])],[new T.BoxGeometry(.23,.075,.075),c.g,M4([0,1.79,0])]],
 n:c=>{const s=new T.Shape();s.moveTo(-.24,.28);s.bezierCurveTo(-.27,.5,-.33,.66,-.27,.9);s.bezierCurveTo(-.23,1.1,-.1,1.22,.02,1.26);s.lineTo(.045,1.39);s.lineTo(.12,1.27);s.bezierCurveTo(.2,1.22,.23,1.14,.26,1.06);s.lineTo(.42,.86);s.bezierCurveTo(.46,.8,.45,.72,.39,.69);s.bezierCurveTo(.33,.67,.29,.7,.25,.75);s.bezierCurveTo(.18,.79,.12,.77,.07,.74);s.bezierCurveTo(.06,.62,.22,.5,.24,.28);s.closePath();
  const g=new T.ExtrudeGeometry(s,{depth:.14,bevelEnabled:true,bevelThickness:.085,bevelSize:.05,bevelOffset:-.04,bevelSegments:6,curveSegments:14});g.translate(0,0,-.07);
  const m=[];for(let i=0;i<7;i++){const t=i/6,x=-.30+(t>.55?(t-.55)*.6:Math.sin(t*3)*-.02),y=.5+t*.72;m.push([geo.sph(.075,14,10),c.g,M4([x,y,0],[0,0,-.5+t*.4],[.8,1.05,.75])])}
  return[...base(.35,c),[g,c.b],...m,[new T.BoxGeometry(.035,.27,.335),c.g,M4([.305,.84,0],[0,0,-.72])],[new T.BoxGeometry(.03,.42,.325),c.g,M4([.035,1.0,0],[0,0,.12])],...[-1,1].map(z=>[new T.BoxGeometry(.26,.028,.02),c.g,M4([.16,.86,z*.158],[0,0,-.1])]),...[-1,1].map(z=>[geo.sph(.035,14,10),'#D6321F',M4([.045,.885,z*.17])]),[geo.sph(.035,12,10),c.e,M4([.17,1.06,.135])],[geo.sph(.035,12,10),c.e,M4([.17,1.06,-.135])],[geo.sph(.018,8,6),c.e,M4([.39,.79,.12])],[geo.sph(.018,8,6),c.e,M4([.39,.79,-.12])]]}};
const cache={};const piece=(k,s)=>cache[k+s]=cache[k+s]||fuse(P[k](C[s]).map(([g,c,m,f])=>[g,c,m||undefined,f]));
const mat=[new T.MeshPhysicalMaterial({vertexColors:true,roughness:.33,clearcoat:.9,clearcoatRoughness:.14,envMapIntensity:.75}),new T.MeshPhysicalMaterial({vertexColors:true,roughness:.32,clearcoat:.9,clearcoatRoughness:.14,envMapIntensity:1.15})];
const mesh=(k,s)=>{const o=new T.Mesh(piece(k,s),mat[s]);o.castShadow=o.receiveShadow=true;o.scale.set(1,.88,1);if(k=='n')o.rotation.y=s?-.45:-.45;return o};
function boardTex(){const c=document.createElement('canvas');c.width=c.height=1800;const g=c.getContext('2d'),u=1800/8.36,r=(()=>{let s=7;return()=>(s=(s*16807)%2147483647)/2147483647})();
 g.fillStyle='#4A1712';g.fillRect(0,0,1800,1800);
 // inlaid border
 g.strokeStyle='#E3B04B';g.lineWidth=9;g.strokeRect(u*.155,u*.155,1800-u*.31,1800-u*.31);
 for(let y=0;y<8;y++)for(let x=0;x<8;x++){const X=(x+.18)*u,Y=(y+.18)*u,d=(x+y)%2;g.save();g.beginPath();g.rect(X,Y,u+1,u+1);g.clip();const q=g.createLinearGradient(X,Y,X+u,Y+u);d?(q.addColorStop(0,'#B0693A'),q.addColorStop(1,'#96522B')):(q.addColorStop(0,'#F7E7C5'),q.addColorStop(1,'#EBD2A2'));g.fillStyle=q;g.fillRect(X,Y,u+1,u+1);
  g.globalAlpha=d?.2:.14;for(let i=0;i<26;i++){g.strokeStyle=r()>.5?(d?'#5E2B12':'#B98A4E'):(d?'#D08C55':'#FFF6E0');g.lineWidth=1+r()*3;const yy=Y+r()*u,k=r()*16-8;g.beginPath();g.moveTo(X-4,yy);g.bezierCurveTo(X+u*.3,yy+k,X+u*.7,yy-k,X+u+4,yy+k*.6);g.stroke()}g.restore()}
 const t=new T.CanvasTexture(c);t.colorSpace=T.SRGBColorSpace;t.anisotropy=16;return t}
// a board of unit squares, its top at y=0
function board(w){const g=new T.Group(),sl=new T.Mesh(new T.BoxGeometry(8.6,.5,8.6),w.mat.wood);sl.position.y=-.3;sl.castShadow=sl.receiveShadow=true;g.add(sl);
 const t=new T.Mesh(new T.PlaneGeometry(8.36,8.36),new T.MeshPhysicalMaterial({map:boardTex(),roughness:.42,clearcoat:.35,clearcoatRoughness:.3,envMapIntensity:.3}));t.rotation.x=-H;t.receiveShadow=true;g.add(t);
 for(const[x,z,a,b]of[[0,4.23,8.58,.1],[0,-4.23,8.58,.1],[4.23,0,.1,8.58],[-4.23,0,.1,8.58]]){const m=new T.Mesh(new T.BoxGeometry(a,.1,b),w.mat.brass);m.position.set(x,.0,z);g.add(m)}
 for(const x of[-1,1])for(const z of[-1,1]){const m=new T.Mesh(geo.sph(.12,24,18),w.mat.brass);m.position.set(x*4.22,.03,z*4.22);m.castShadow=true;g.add(m)}return g}
return{mesh,board}})();
