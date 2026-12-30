// The chess set and its board, for r.html / c.html. Uses the room's own tools (K).
globalThis.CH=(()=>{const {T,V,fuse,geo,lathe,M4}=K,H=Math.PI/2;
// A modern set: one smooth turned shape a piece, satin finish, metal only on the crowns.
const C=[{b:'#FBF6EC',g:'#D8A441',e:'#5A6478'},{b:'#2A2220',g:'#E2AE52',e:'#E2AE52'}];
const turn=(pts,n=44)=>{const v=pts.map(([x,y])=>new T.Vector3(x,y,0)),c=new T.CatmullRomCurve3(v,false,'centripetal').getPoints(pts.length*7);c[0].x=0;return new T.LatheGeometry(c.map(p=>new T.Vector2(Math.max(p.x,0),p.y)),n)};
const ring=(r,y,t,c)=>[geo.tor(r,t,Math.PI*2,44),c,M4([0,y,0],[H,0,0])];
// foot radius, waist, waist height, neck height, collar
const stem=(r,w,hw,h,k,c)=>[[turn([[0,0],[r*.98,0],[r,.05],[r*.98,.11],[r*.8,.17],[w*1.45,.26],[w,hw],[w*.94,h-.1],[k,h-.02],[k*1.03,h+.02],[k*.9,h+.05],[0,h+.055]]),c.b]];
const P={
 p:c=>[...stem(.33,.125,.44,.58,.19,c),[geo.sph(.2,36,26),c.b,M4([0,.78,0])]],
 r:c=>[...stem(.37,.2,.5,.76,.26,c),[lathe([[0,.8],[.24,.8],[.29,.86],[.3,1.1],[.21,1.1],[.21,1],[0,1]],44),c.b],...Array.from({length:4},(_,i)=>{const a=i*H+Math.PI/4;return[new T.BoxGeometry(.2,.13,.1),c.b,M4([Math.cos(a)*.25,1.14,Math.sin(a)*.25],[0,H-a,0])]}),ring(.285,.8,.02,c.g)],
 b:c=>[...stem(.36,.14,.56,.84,.22,c),[turn([[0,.86],[.11,.88],[.2,1.02],[.205,1.12],[.14,1.3],[.05,1.42],[0,1.44]]),c.b],[geo.sph(.065,20,14),c.g,M4([0,1.47,0])],ring(.2,.88,.018,c.g)],
 q:c=>[...stem(.39,.155,.66,1.02,.25,c),[lathe([[0,1.05],[.13,1.05],[.17,1.14],[.27,1.4],[.22,1.41],[.13,1.33],[0,1.33]],44),c.b],...Array.from({length:8},(_,i)=>{const a=i*Math.PI/4;return[geo.sph(.058,16,12),c.g,M4([Math.cos(a)*.25,1.43,Math.sin(a)*.25])]}),[geo.sph(.13,26,18),c.b,M4([0,1.4,0])],[geo.sph(.06,16,12),c.g,M4([0,1.54,0])],ring(.23,1.06,.018,c.g)],
 k:c=>[...stem(.4,.17,.7,1.1,.27,c),[turn([[0,1.12],[.14,1.14],[.2,1.26],[.27,1.45],[.25,1.52],[.1,1.58],[0,1.59]]),c.b],[new T.BoxGeometry(.085,.3,.085),c.g,M4([0,1.72,0])],[new T.BoxGeometry(.27,.085,.085),c.g,M4([0,1.76,0])],ring(.25,1.14,.018,c.g)],
 n:c=>{const s=new T.Shape();s.moveTo(-.24,.2);s.bezierCurveTo(-.2,.42,-.36,.62,-.3,.9);s.bezierCurveTo(-.25,1.12,-.1,1.24,.03,1.27);s.lineTo(.07,1.4);s.lineTo(.14,1.26);s.bezierCurveTo(.2,1.22,.24,1.14,.27,1.06);s.lineTo(.42,.87);s.bezierCurveTo(.46,.8,.44,.72,.38,.7);s.bezierCurveTo(.31,.69,.27,.74,.2,.77);s.bezierCurveTo(.12,.79,.06,.76,.04,.72);s.bezierCurveTo(.06,.58,.2,.46,.24,.2);s.closePath();
  const g=new T.ExtrudeGeometry(s,{depth:.12,bevelEnabled:true,bevelThickness:.1,bevelSize:.06,bevelOffset:-.045,bevelSegments:9,curveSegments:22});g.translate(0,0,-.06);
  const mane=[];for(let i=0;i<9;i++){const t=i/8,a=lerp(-.29,.0,Math.pow(t,1.7));mane.push([geo.sph(.06,16,12),c.g,M4([a-.035,.66+t*.6,0],[0,0,-.3-t*.7],[.75,1.25,.8])])}
  return[[turn([[0,0],[.36,0],[.37,.05],[.36,.11],[.3,.17],[.27,.24],[0,.25]]),c.b],[g,c.b],...mane,[geo.sph(.032,14,10),c.e,M4([.17,1.06,.155])],[geo.sph(.032,14,10),c.e,M4([.17,1.06,-.155])]]}};
const lerp=(a,b,t)=>a+(b-a)*t;
const cache={};const piece=(k,s)=>cache[k+s]=cache[k+s]||fuse(P[k](C[s]).map(([g,c,m,f])=>[g,c,m||undefined,f]));
const mat=[new T.MeshPhysicalMaterial({vertexColors:true,roughness:.36,clearcoat:.55,clearcoatRoughness:.3,envMapIntensity:.7}),new T.MeshPhysicalMaterial({vertexColors:true,roughness:.42,clearcoat:.6,clearcoatRoughness:.28,envMapIntensity:.6})];
const mesh=(k,s)=>{const o=new T.Mesh(piece(k,s),mat[s]);o.castShadow=o.receiveShadow=true;o.scale.set(1,.88,1);if(k=='n')o.rotation.y=s?-.45:-.45;return o};
function boardTex(){const c=document.createElement('canvas');c.width=c.height=2048;const g=c.getContext('2d'),u=2048/8.36,r=(()=>{let s=11;return()=>(s=(s*16807)%2147483647)/2147483647})();
 g.fillStyle='#3A170C';g.fillRect(0,0,2048,2048);
 // walnut and maple: every tile is its own piece of wood, with fine grain that runs one way
 for(let y=0;y<8;y++)for(let x=0;x<8;x++){const X=(x+.18)*u,Y=(y+.18)*u,d=(x+y)%2,v=r()*.12-.06,sh=(h,k)=>'#'+[1,3,5].map(i=>Math.max(0,Math.min(255,Math.round(parseInt(h.slice(i,i+2),16)*(1+k)))).toString(16).padStart(2,'0')).join('');
  g.save();g.beginPath();g.rect(X,Y,u+1,u+1);g.clip();const q=g.createLinearGradient(X,Y,X+u,Y+u);d?(q.addColorStop(0,sh('#A4582B',v)),q.addColorStop(1,sh('#843F1C',v))):(q.addColorStop(0,sh('#F2D9A8',v*.6)),q.addColorStop(1,sh('#E2BF85',v*.6)));g.fillStyle=q;g.fillRect(X,Y,u+1,u+1);
  const bow=r()*26-13,off=r()*u;for(let i=0;i<46;i++){const yy=Y+((i/46)*u*1.1+off)%(u*1.1)-u*.05,k=bow+r()*7-3.5;g.globalAlpha=(d?.13:.11)+r()*.12;g.strokeStyle=r()>.42?(d?'#4A1E0B':'#B07B3A'):(d?'#CF8049':'#FFF0CC');g.lineWidth=.8+r()*2.2;g.beginPath();g.moveTo(X-4,yy);g.bezierCurveTo(X+u*.3,yy+k,X+u*.7,yy-k*.6,X+u+4,yy+k*.3);g.stroke()}
  g.globalAlpha=1;g.fillStyle='rgba(255,240,205,.34)';g.fillRect(X,Y,u,3);g.fillRect(X,Y,3,u);g.fillStyle='rgba(50,18,5,.42)';g.fillRect(X,Y+u-3,u,3);g.fillRect(X+u-3,Y,3,u);g.restore()}
 const t=new T.CanvasTexture(c);t.colorSpace=T.SRGBColorSpace;t.anisotropy=16;return t}
const slab=(w,r,h)=>{const s=new T.Shape(),a=w/2;s.moveTo(-a+r,-a);s.lineTo(a-r,-a);s.quadraticCurveTo(a,-a,a,-a+r);s.lineTo(a,a-r);s.quadraticCurveTo(a,a,a-r,a);s.lineTo(-a+r,a);s.quadraticCurveTo(-a,a,-a,a-r);s.lineTo(-a,-a+r);s.quadraticCurveTo(-a,-a,-a+r,-a);const g=new T.ExtrudeGeometry(s,{depth:h,bevelEnabled:true,bevelThickness:.04,bevelSize:.04,bevelSegments:5,curveSegments:20});g.rotateX(H);return g};
// a board of unit squares, its top at y=0
function board(w){const g=new T.Group(),m=(o,c,r,e,y)=>{const b=new T.Mesh(o,new T.MeshPhysicalMaterial({color:c,roughness:r,metalness:e,clearcoat:.5,clearcoatRoughness:.3,envMapIntensity:.9}));b.position.y=y;b.castShadow=b.receiveShadow=true;g.add(b)};
 m(slab(8.52,.24,.34),'#3E190D',.34,0,-.045);m(slab(8.55,.25,.06),'#E9B34C',.26,.9,-.2);for(const[x,z,a,b]of[[0,4.085,8.21,.04],[0,-4.085,8.21,.04],[4.085,0,.04,8.21],[-4.085,0,.04,8.21]]){const o=new T.Mesh(new T.BoxGeometry(a,.05,b),w.mat.brass);o.position.set(x,0,z);g.add(o)}
 const t=new T.Mesh(new T.PlaneGeometry(8.1,8.1),new T.MeshPhysicalMaterial({map:boardTex(),roughness:.34,clearcoat:.4,clearcoatRoughness:.25,envMapIntensity:.32}));const v=t.geometry.attributes.uv,k=8.1/8.36;for(let i=0;i<v.count;i++)v.setXY(i,.5+(v.getX(i)-.5)*k,.5+(v.getY(i)-.5)*k);t.rotation.x=-H;t.receiveShadow=true;g.add(t);return g}
return{mesh,board}})();
