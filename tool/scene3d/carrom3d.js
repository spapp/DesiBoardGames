// The carrom table: pale ply, a dark frame with brass, four net pockets, and turned coins.
const CR=(()=>{const{T,V}=K,H=Math.PI/2,U=1/6.2; // one unit is 6.2 cm, so the board is about as large as the others
const lathe=(p,n=56)=>new T.LatheGeometry(p.map(q=>new T.Vector2(q[0],q[1])),n);
const half=37*U,PR=2.75*U,CO=(37-2.75-.1)*U;
function top(){const N=2048,c=document.createElement('canvas');c.width=c.height=N;const g=c.getContext('2d'),u=N/74,X=v=>(v+37)*u,TAU=Math.PI*2;let s=5;const r=()=>(s=(s*16807)%2147483647)/2147483647;
 const q=g.createLinearGradient(0,0,N,N);q.addColorStop(0,'#F3D7A2');q.addColorStop(.5,'#ECCB90');q.addColorStop(1,'#DDB573');g.fillStyle=q;g.fillRect(0,0,N,N);
 for(let i=0;i<420;i++){const y=r()*N,b=r()*30-15;g.globalAlpha=.05+r()*.09;g.strokeStyle=r()>.4?'#A8722F':'#FFF1CF';g.lineWidth=1+r()*3.4;g.beginPath();g.moveTo(-9,y);g.bezierCurveTo(N*.3,y+b,N*.7,y-b,N+9,y+b*.4);g.stroke()}g.globalAlpha=1;
 const ink='#4A1B0C',red='#B8261A';const circ=(x,y,R,f,st,w)=>{g.beginPath();g.arc(X(x),X(y),R*u,0,TAU);if(f){g.fillStyle=f;g.fill()}if(st){g.strokeStyle=st;g.lineWidth=w*u;g.stroke()}};
 for(let k=0;k<4;k++){g.save();g.translate(N/2,N/2);g.rotate(k*H);g.translate(-N/2,-N/2);
  // the two base lines and their red circles
  g.strokeStyle=ink;g.lineWidth=.5*u;g.beginPath();g.moveTo(X(-21.9),X(26.75));g.lineTo(X(21.9),X(26.75));g.stroke();g.lineWidth=.2*u;g.beginPath();g.moveTo(X(-21.9),X(23.75));g.lineTo(X(21.9),X(23.75));g.stroke();
  for(const x of[-21.9,21.9]){circ(x,25.25,1.6,'#F6DDAE',ink,.22);circ(x,25.25,1.25,red)}
  // the arrow to the pocket
  g.save();g.translate(N/2,N/2);g.rotate(Math.PI/4);g.strokeStyle=ink;g.lineWidth=.22*u;g.beginPath();g.moveTo(0,20*u);g.lineTo(0,40.6*u);g.stroke();g.fillStyle=ink;g.beginPath();g.moveTo(0,43*u);g.lineTo(-1.05*u,40.4*u);g.lineTo(1.05*u,40.4*u);g.fill();g.lineWidth=.26*u;g.beginPath();g.arc(0,20*u,3.1*u,-H+.62,-H-.62+TAU);g.stroke();for(const a of[-1,1]){const t=-H+a*.62,x=Math.cos(t)*3.1*u,y=20*u+Math.sin(t)*3.1*u;g.save();g.translate(x,y);g.rotate(t+(a>0?-H:H));g.fillStyle=ink;g.beginPath();g.moveTo(1.3*u,0);g.lineTo(-.3*u,-.7*u);g.lineTo(-.3*u,.7*u);g.fill();g.restore()}g.restore();g.restore()}
 // the flower in the middle
 circ(0,0,8.5,'rgba(255,240,205,.5)',ink,.34);circ(0,0,7.9,null,ink,.12);g.save();g.translate(N/2,N/2);for(let i=0;i<16;i++){g.save();g.rotate(i*TAU/16);g.fillStyle=i%2?'#C8402A':'#1F6B5A';g.globalAlpha=.9;g.beginPath();g.moveTo(0,-1.9*u);g.quadraticCurveTo(1.5*u,-4.7*u,0,-7.6*u);g.quadraticCurveTo(-1.5*u,-4.7*u,0,-1.9*u);g.fill();g.restore()}g.restore();circ(0,0,1.75,red,ink,.24);
 const t=new T.CanvasTexture(c);t.colorSpace=T.SRGBColorSpace;t.anisotropy=16;return t}
const square=(w,r,path)=>{const s=path?new T.Path():new T.Shape(),a=w/2;s.moveTo(-a+r,-a);s.lineTo(a-r,-a);s.quadraticCurveTo(a,-a,a,-a+r);s.lineTo(a,a-r);s.quadraticCurveTo(a,a,a-r,a);s.lineTo(-a+r,a);s.quadraticCurveTo(-a,a,-a,a-r);s.lineTo(-a,-a+r);s.quadraticCurveTo(-a,-a,-a+r,-a);return s};
function board(w){const g=new T.Group(),mk=(q,m)=>{const o=new T.Mesh(q,m);o.castShadow=o.receiveShadow=true;g.add(o);return o};
 const face=square(half*2,.001);for(const a of[-1,1])for(const b of[-1,1]){const h=new T.Path();h.absarc(a*CO,b*CO,PR,0,Math.PI*2);face.holes.push(h)}
 const fg=new T.ShapeGeometry(face,48),uv=fg.attributes.uv,ps=fg.attributes.position;for(let i=0;i<uv.count;i++)uv.setXY(i,ps.getX(i)/(half*2)+.5,ps.getY(i)/(half*2)+.5);
 const p=mk(fg,new T.MeshPhysicalMaterial({map:top(),color:'#E2B878',roughness:.3,clearcoat:.5,clearcoatRoughness:.22,envMapIntensity:.3}));p.rotation.x=-H;p.castShadow=false;
 // frame, standing up round the table
 const FW=.62,fr=square(half*2+FW*2,.42);fr.holes.push(square(half*2,.1,true));const bev={bevelEnabled:true,bevelThickness:.05,bevelSize:.05,bevelOffset:-.05,bevelSegments:5,curveSegments:16};
 const f=mk(new T.ExtrudeGeometry(fr,{depth:.42,...bev}),new T.MeshPhysicalMaterial({color:'#3B130B',roughness:.38,clearcoat:.5,clearcoatRoughness:.25,envMapIntensity:.55}));f.rotation.x=-H;f.position.y=-.16;
 const li=square(half*2+FW*1.16,.26);li.holes.push(square(half*2+FW*.98,.24,true));const l=mk(new T.ExtrudeGeometry(li,{depth:.02,bevelEnabled:false}),w.mat.brass);l.rotation.x=-H;l.position.y=.305;
 for(const a of[-1,1])for(const b of[-1,1]){const s=mk(new T.SphereGeometry(.12,24,16),w.mat.brass);s.scale.y=.5;s.position.set(a*(half+FW*.53),.31,b*(half+FW*.53))}
 // pockets: a brass rim, a dark cup and a net
 for(const a of[-1,1])for(const b of[-1,1]){const x=a*CO,z=b*CO;const t=mk(new T.TorusGeometry(PR+.012,.03,12,60),w.mat.brass);t.rotation.x=H;t.position.set(x,.004,z);
  const cup=mk(new T.CylinderGeometry(PR,PR*.8,.7,40,1,true),new T.MeshBasicMaterial({color:'#1C0B06',side:T.BackSide}));cup.position.set(x,-.35,z);const bt=mk(new T.CircleGeometry(PR*.82,32),new T.MeshBasicMaterial({color:'#0C0503'}));bt.rotation.x=-H;bt.position.set(x,-.69,z)}
 const base=mk(new T.BoxGeometry(half*2+.4,.12,half*2+.4),new T.MeshStandardMaterial({color:'#2A0E07'}));base.position.y=-.75;return g}
const mats=new Map();const mt=(c,o={})=>{const k=c+JSON.stringify(o);if(!mats.has(k))mats.set(k,new T.MeshPhysicalMaterial({color:c,roughness:.32,clearcoat:.7,clearcoatRoughness:.2,envMapIntensity:.45,...o}));return mats.get(k)};
// one turned coin: a lipped edge, a ring groove and a raised eye
function coin(kind){const g=new T.Group(),q=k=>k*1.6*U,[a,b,e]={w:['#FFFBF0','#7A3F16','#C98F45'],b:['#26201E','#C08A4A','#3A312E'],q:['#D3202B','#FFC4A8','#E8434A']}[kind];const h=.17;
 const m=(p,c,o)=>{const x=new T.Mesh(p,mt(c,o));x.castShadow=x.receiveShadow=true;g.add(x)};
 m(lathe([[0,0],[q(.93),0],[q(1),.03],[q(1),h-.04],[q(.95),h],[q(.8),h],[q(.76),h-.03],[q(.62),h-.03],[q(.58),h-.004],[q(.4),h-.004],[q(.36),h-.03],[0,h-.03]]),a);
 const flat=(p,c,y)=>{const x=new T.Mesh(p,mt(c,{envMapIntensity:.2}));x.rotation.x=-H;x.position.y=y;x.receiveShadow=true;g.add(x)};flat(new T.RingGeometry(q(.625),q(.755),56),b,h-.026);flat(new T.CircleGeometry(q(.2),40),b,h-.026);return g}
function striker(w){const g=new T.Group(),q=k=>k*2.1*U,h=.21;const m=(p,c,o)=>{const x=new T.Mesh(p,mt(c,o));x.castShadow=x.receiveShadow=true;g.add(x)};
 m(lathe([[0,0],[q(.92),0],[q(1),.04],[q(1),h-.05],[q(.94),h],[0,h]]),'#FBF6EA',{roughness:.2,clearcoat:1});
 const c=document.createElement('canvas');c.width=c.height=512;const x=c.getContext('2d');x.fillStyle='#FBF6EA';x.fillRect(0,0,512,512);x.translate(256,256);const C=(r,s,l)=>{x.beginPath();x.arc(0,0,r,0,7);x.strokeStyle=s;x.lineWidth=l;x.stroke()};C(228,'#0E6E68',14);C(204,'#D9A441',7);for(let i=0;i<12;i++){x.save();x.rotate(i*Math.PI/6);x.fillStyle=i%2?'#0E6E68':'#D9732A';x.beginPath();x.moveTo(0,-62);x.quadraticCurveTo(44,-120,0,-184);x.quadraticCurveTo(-44,-120,0,-62);x.fill();x.restore()}x.beginPath();x.arc(0,0,46,0,7);x.fillStyle='#D9A441';x.fill();x.beginPath();x.arc(0,0,26,0,7);x.fillStyle='#0E6E68';x.fill();
 const t=new T.CanvasTexture(c);t.colorSpace=T.SRGBColorSpace;t.anisotropy=16;const d=new T.Mesh(new T.CircleGeometry(q(.93),56),new T.MeshPhysicalMaterial({map:t,roughness:.2,clearcoat:1,envMapIntensity:.5}));d.rotation.x=-H;d.position.y=h+.002;d.receiveShadow=true;g.add(d);return g}
return{board,coin,striker,U}})();
