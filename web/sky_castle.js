/* ===== sky_castle.js (inlined into sky.js by add_sky.py at the include marker; shares sky.js scope: SX,SZ,SY,ISL_R,root,L,lam,puffTex) =====
   Walkable procedural castle (walls + wall-walk, 4 corner towers, gatehouse, hollow keep with stairs to its roof terrace),
   plus the island meadow: textured grass deck, cobble path, instanced trees / grass tufts / flowers / bushes / rocks. */
const CW=34;                                   /* castle: half-size of the wall square (wall centre line) */
const CB=[];                                   /* island colliders. nf = blocks walking only, never becomes a floor (trees) */
const solid=(x0,x1,z0,z1,y0,y1,nf)=>{CB.push({minX:x0,maxX:x1,minZ:z0,maxZ:z1,botY:y0,topY:y1,nf:!!nf})};
function cbHit(x,z,y){if(y<SY-2||y>SY+32)return false;for(let i=0;i<CB.length;i++){const c=CB[i];if(x>c.minX&&x<c.maxX&&z>c.minZ&&z<c.maxZ&&y>=c.botY&&y<c.topY-.6)return true}return false}
function cbFloor(x,z,y){let f=-1e9;for(let i=0;i<CB.length;i++){const c=CB[i];if(!c.nf&&x>c.minX&&x<c.maxX&&z>c.minZ&&z<c.maxZ&&y>=c.topY-.8&&c.topY>f)f=c.topY}return f}

/* ---------- small helpers ---------- */
function rng(seed){let a=seed>>>0;return()=>{a=(a+0x6D2B79F5)>>>0;let t=Math.imul(a^a>>>15,1|a);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296}}
const hsh=(x,y)=>{const h=Math.sin(x*127.1+y*311.7)*43758.5453;return h-Math.floor(h)};
function vnoise(x,y){const xi=Math.floor(x),yi=Math.floor(y),xf=x-xi,yf=y-yi,u=xf*xf*(3-2*xf),v=yf*yf*(3-2*yf);
 return hsh(xi,yi)*(1-u)*(1-v)+hsh(xi+1,yi)*u*(1-v)+hsh(xi,yi+1)*(1-u)*v+hsh(xi+1,yi+1)*u*v}
const fbm=(x,y)=>.55*vnoise(x,y)+.3*vnoise(x*2.1+5,y*2.1+9)+.15*vnoise(x*4.3+11,y*4.3+3);
function ctex(w,h,draw,rx,ry){const c=document.createElement('canvas');c.width=w;c.height=h;draw(c.getContext('2d'),w,h);
 const t=new THREE.CanvasTexture(c);t.encoding=THREE.sRGBEncoding;t.wrapS=t.wrapT=THREE.RepeatWrapping;t.anisotropy=4;if(rx)t.repeat.set(rx,ry||rx);return t}
const lamT=o=>new THREE.MeshLambertMaterial(o);

/* ---------- procedural textures (small canvases, made once) ---------- */
let TX=null;
function textures(){
 if(TX)return TX;TX={};
 TX.grass=ctex(256,256,(g,w,h)=>{const R=rng(11);g.fillStyle='#69a63e';g.fillRect(0,0,w,h);const cols=['#5b9835','#7bbb4b','#4e8a2f','#8ac85a','#69a63e','#74b244'];
  for(let i=0;i<2600;i++){const x=R()*w,y=R()*h,l=3+R()*6,a=(R()-.5)*.9-Math.PI/2;g.strokeStyle=cols[(R()*cols.length)|0];g.lineWidth=1+R()*1.3;
   for(const ox of[-w,0,w])for(const oy of[-h,0,h]){const X=x+ox,Y=y+oy;if(X<-10||X>w+10||Y<-10||Y>h+10)continue;g.beginPath();g.moveTo(X,Y);g.lineTo(X+Math.cos(a)*l,Y+Math.sin(a)*l);g.stroke()}}
  for(let i=0;i<60;i++){g.fillStyle=R()<.5?'rgba(150,120,70,.16)':'rgba(255,255,255,.07)';g.beginPath();g.arc(R()*w,R()*h,1+R()*2.2,0,6.3);g.fill()}});
 TX.rock=ctex(256,128,(g,w,h)=>{const R=rng(5);for(let y=0;y<h;y+=3){g.fillStyle='hsl('+(28+R()*10)+','+(14+R()*8)+'%,'+(38+R()*16)+'%)';g.fillRect(0,y,w,3)}
  for(let i=0;i<900;i++){g.fillStyle='rgba('+(R()<.5?'0,0,0':'255,255,255')+','+(.04+R()*.08)+')';g.fillRect(R()*w,R()*h,2+R()*10,1+R()*2)}
  for(let i=0;i<46;i++){g.fillStyle=R()<.5?'#5f8f3a':'#6aa83f';g.fillRect(R()*w,0,2+R()*5,5+R()*18)}},26,1);
 TX.brick=ctex(256,256,(g,w,h)=>{const R=rng(7);g.fillStyle='#7d786d';g.fillRect(0,0,w,h);const rows=8,rh=h/rows,n=4,bw=w/n;
  for(let r=0;r<rows;r++){const off=(r%2)*bw/2;for(let i=-1;i<=n;i++){g.fillStyle='hsl('+(34+R()*10)+','+(8+R()*10)+'%,'+(60+R()*14)+'%)';g.fillRect(i*bw+off+2,r*rh+2,bw-4,rh-4);
   if(R()<.35){g.fillStyle='rgba(60,70,40,.18)';g.fillRect(i*bw+off+2,r*rh+2+(rh-4)*.6,bw-4,(rh-4)*.4)}}}
  for(let i=0;i<500;i++){g.fillStyle='rgba(0,0,0,'+R()*.07+')';g.fillRect(R()*w,R()*h,1+R()*3,1+R()*3)}});
 TX.cobble=ctex(256,256,(g,w,h)=>{const R=rng(3);g.fillStyle='#625d54';g.fillRect(0,0,w,h);const n=8,c=w/n;
  for(let j=0;j<n;j++)for(let i=0;i<n;i++){const cx=(i+.5+(j%2)*.5)*c+(R()-.5)*4,cy=(j+.5)*c+(R()-.5)*4;g.fillStyle='hsl('+(30+R()*12)+','+(5+R()*9)+'%,'+(48+R()*18)+'%)';
   for(const ox of[-w,0,w]){g.beginPath();g.ellipse(cx+ox,cy,c*.46,c*.42,0,0,6.3);g.fill()}}});
 TX.roof=ctex(128,128,(g,w,h)=>{const R=rng(9);g.fillStyle='#4d1d19';g.fillRect(0,0,w,h);const rows=8,rh=h/rows,n=6,bw=w/n;
  for(let r=0;r<rows;r++){const off=(r%2)*bw/2;for(let i=-1;i<=n;i++){g.fillStyle='hsl('+(7+R()*6)+','+(42+R()*12)+'%,'+(33+R()*10)+'%)';g.beginPath();g.moveTo(i*bw+off+1,r*rh);g.lineTo(i*bw+off+bw-1,r*rh);g.lineTo(i*bw+off+bw-1,r*rh+rh*.7);g.quadraticCurveTo(i*bw+off+bw/2,r*rh+rh*1.15,i*bw+off+1,r*rh+rh*.7);g.fill()}}});
 TX.wood=ctex(128,128,(g,w,h)=>{const R=rng(13);const n=6,pw=w/n;for(let i=0;i<n;i++){g.fillStyle='hsl('+(26+R()*6)+','+(38+R()*10)+'%,'+(26+R()*10)+'%)';g.fillRect(i*pw,0,pw,h);g.fillStyle='rgba(0,0,0,.35)';g.fillRect(i*pw,0,2,h)}
  for(let i=0;i<160;i++){g.fillStyle='rgba(0,0,0,'+R()*.1+')';g.fillRect(R()*w,R()*h,1,4+R()*14)}});
 TX.blade=ctex(64,64,(g,w,h)=>{const R=rng(21);g.clearRect(0,0,w,h);for(let i=0;i<9;i++){const x=6+i*6.2+(R()-.5)*3,tip=x+(R()-.5)*22,top=8+R()*20,gr=g.createLinearGradient(0,h,0,top);gr.addColorStop(0,'#3d7a28');gr.addColorStop(1,'#9ad35e');
   g.fillStyle=gr;g.beginPath();g.moveTo(x-2.4,h);g.quadraticCurveTo(x+(tip-x)*.3,h*.5,tip,top);g.quadraticCurveTo(x+(tip-x)*.5+1,h*.5,x+2.4,h);g.fill()}});
 TX.flag=ctex(128,72,(g,w,h)=>{g.clearRect(0,0,w,h);g.fillStyle='#a31f34';g.beginPath();g.moveTo(0,0);g.lineTo(w,0);g.lineTo(w-22,h/2);g.lineTo(w,h);g.lineTo(0,h);g.closePath();g.fill();
  g.strokeStyle='#f0c050';g.lineWidth=4;g.strokeRect(4,4,w-34,h-8);g.fillStyle='#f0c050';g.beginPath();g.arc(48,h/2,15,0,6.3);g.fill();g.fillStyle='#a31f34';g.beginPath();g.arc(48,h/2,8,0,6.3);g.fill()});
 TX.flag.wrapS=TX.flag.wrapT=THREE.ClampToEdgeWrapping;
 TX.banner=ctex(96,192,(g,w,h)=>{g.fillStyle='#8f1d2c';g.fillRect(0,0,w,h);g.strokeStyle='#e8b94c';g.lineWidth=6;g.strokeRect(6,6,w-12,h-12);g.fillStyle='#e8b94c';
  g.beginPath();g.arc(w/2,h*.38,22,0,6.3);g.fill();g.fillStyle='#8f1d2c';g.beginPath();g.arc(w/2,h*.38,12,0,6.3);g.fill();g.fillStyle='#e8b94c';g.fillRect(w/2-4,h*.5,8,h*.32);g.fillRect(w/2-18,h*.6,36,8)});
 TX.banner.wrapS=TX.banner.wrapT=THREE.ClampToEdgeWrapping;
 return TX}
const cobTex=(rx,ry)=>{const t=textures().cobble.clone();t.needsUpdate=true;t.repeat.set(rx,ry);return t};

/* ---------- batching: everything static is merged per material into one mesh ---------- */
let BK=null,PUFF=null,flames=[],flags=[];
function wbox(w,h,d,s){const g=new THREE.BoxGeometry(w,h,d),uv=g.attributes.uv,dm=[[d,h],[d,h],[w,d],[w,d],[w,h],[w,h]];   /* UVs in metres / s, so bricks keep their size */
 for(let f=0;f<6;f++)for(let v=0;v<4;v++){const i=f*4+v;uv.setXY(i,uv.getX(i)*dm[f][0]/s,uv.getY(i)*dm[f][1]/s)}return g}
function put(key,geo,x,y,z,ry){if(ry)geo.rotateY(ry);geo.translate(x,y,z);(BK[key]=BK[key]||[]).push(geo)}
const box=(key,w,h,d,x,y0,z,ry,s)=>put(key,wbox(w,h,d,s||6),x,y0+h/2,z,ry||0);       /* y0 = bottom of the box */
function mergeG(gs){const ng=gs.map(g=>g.index?g.toNonIndexed():g);let n=0;ng.forEach(g=>n+=g.attributes.position.count);
 const P=new Float32Array(n*3),N=new Float32Array(n*3),U=new Float32Array(n*2);let o=0;
 ng.forEach(g=>{P.set(g.attributes.position.array,o*3);N.set(g.attributes.normal.array,o*3);if(g.attributes.uv)U.set(g.attributes.uv.array,o*2);o+=g.attributes.position.count});
 const m=new THREE.BufferGeometry();m.setAttribute('position',new THREE.BufferAttribute(P,3));m.setAttribute('normal',new THREE.BufferAttribute(N,3));m.setAttribute('uv',new THREE.BufferAttribute(U,2));return m}
function pyramid(key,r,h,x,y0,z){const g=new THREE.CylinderGeometry(0,r,h,4,1);g.rotateY(Math.PI/4);const uv=g.attributes.uv;for(let i=0;i<uv.count;i++)uv.setXY(i,uv.getX(i)*6,uv.getY(i)*3);put(key,g,x,y0+h/2,z)}
function merlonLine(x0,z0,x1,z1,y){const Ln=Math.hypot(x1-x0,z1-z0),n=Math.max(1,Math.round(Ln/2)),dx=(x1-x0)/Ln,dz=(z1-z0)/Ln,ry=Math.atan2(-dz,dx);
 for(let i=0;i<n;i++){const s=(i+.5)*Ln/n;box('stone',1.2,1.5,.9,x0+dx*s,y,z0+dz*s,ry,3)}}
function torch(x,z,h){h=h||2.3;put('dark',new THREE.CylinderGeometry(.07,.09,h,5),x,SY+h/2,z);put('dark',new THREE.CylinderGeometry(.3,.14,.32,6),x,SY+h+.1,z);
 const s=new THREE.Sprite(new THREE.SpriteMaterial({map:PUFF,color:0xffa84a,transparent:true,opacity:.95,depthWrite:false,blending:THREE.AdditiveBlending,fog:false}));
 s.scale.set(1.5,1.9,1);s.position.set(x,SY+h+.7,z);root.add(s);flames.push({s,p:x*1.7+z})}
function flag(x,y,z){put('dark',new THREE.CylinderGeometry(.08,.1,4.2,5),x,y+2.1,z);const g=new THREE.PlaneGeometry(3.2,1.8,1,1);g.translate(1.6,0,0);
 const m=new THREE.Mesh(g,new THREE.MeshLambertMaterial({map:textures().flag,side:THREE.DoubleSide,transparent:true,alphaTest:.4,emissive:L(0x330008)}));m.position.set(x,y+3.2,z);root.add(m);flags.push({m,p:x+z})}
function banner(x,y,z,ry,sc){const m=new THREE.Mesh(new THREE.PlaneGeometry(1.5*(sc||1),3*(sc||1)),new THREE.MeshLambertMaterial({map:textures().banner,side:THREE.DoubleSide}));m.position.set(x,y,z);m.rotation.y=ry||0;root.add(m)}
function slits(cx,cz,size,y,glow){for(const d of[[0,1],[0,-1],[1,0],[-1,0]]){const px=cx+d[0]*(size/2+.06),pz=cz+d[1]*(size/2+.06);
 box(glow?'glow':'dark',d[0]?.15:.55,1.7,d[1]?.15:.55,px,y,pz,0,3)}}
function door(hx,hz,w,open,side,key){const ph=side<0?open:Math.PI-open,cx=hx+Math.cos(ph)*w/2,cz=hz-Math.sin(ph)*w/2;box(key||'wood',w,6.2,.28,cx,SY,cz,ph,3)}

/* square tower: solid body, corbelled top, pyramid roof, arrow slits, flag */
function tower(cx,cz,size,h,roofH,withFlag){
 box('stone',size,h+1,size,cx,SY-1,cz,0,6);box('stone',size+1.2,1.3,size+1.2,cx,SY+h-1.3,cz,0,4);box('stone',size+.5,.6,size+.5,cx,SY+h*.45,cz,0,4);
 slits(cx,cz,size,SY+h*.62,false);slits(cx,cz,size,SY+h*.25,false);
 pyramid('roof',(size+1.8)/2*Math.SQRT2,roofH,cx,SY+h,cz);if(withFlag)flag(cx,SY+h+roofH,cz);
 solid(cx-size/2,cx+size/2,cz-size/2,cz+size/2,SY-2,SY+h)}

/* straight stair run hugging a wall: 18 steps x 0.5 = 9 m. axis 'x'|'z', start = where step 1 begins, dir = +1/-1 along the axis, c0..c1 = across */
function stairRun(axis,start,dir,c0,c1,steps,rise,depth,open){
 const e=open>0?c1-.14:c0+.14,len=Math.hypot(steps*depth,steps*rise),mid=start+dir*steps*depth/2,hy=SY+rise*(steps+1)/2+1.15;
 const bar=new THREE.BoxGeometry(.18,.18,len);bar.rotateX(-dir*Math.atan2(rise,depth));if(axis==='x')bar.rotateY(Math.PI/2),bar.scale(1,1,1);
 if(axis==='x'){const g=new THREE.BoxGeometry(len,.18,.18);g.rotateZ(dir*Math.atan2(rise,depth));put('wood',g,mid,hy,e,0)}else put('wood',bar,e,hy,mid,0);
 for(let i=0;i<steps;i++){const s=start+dir*(i+.5)*depth,h=rise*(i+1),a0=s-depth/2,a1=s+depth/2;
  if(i%3===0||i===steps-1)axis==='x'?box('wood',.16,1.15,.16,s,SY+h,e,0,2):box('wood',.16,1.15,.16,e,SY+h,s,0,2);
  axis==='x'?solid(a0,a1,e-.14,e+.14,SY+h-.6,SY+h+2,true):solid(e-.14,e+.14,a0,a1,SY+h-.6,SY+h+2,true)}
 for(let i=0;i<steps;i++){const s0=start+dir*i*depth,s1=start+dir*(i+1)*depth,a0=Math.min(s0,s1),a1=Math.max(s0,s1),h=rise*(i+1);
  if(axis==='x'){box('stone',a1-a0,h+.1,c1-c0,(a0+a1)/2,SY-.1,(c0+c1)/2,0,3);solid(a0,a1,c0,c1,SY-2,SY+h)}
  else{box('stone',c1-c0,h+.1,a1-a0,(c0+c1)/2,SY-.1,(a0+a1)/2,0,3);solid(c0,c1,a0,a1,SY-2,SY+h)}}}

/* ---------- walls, gatehouse, towers, stairs ---------- */
function curtainWalls(){
 const T=3;
 const wallBox=(x0,x1,z0,z1,outer)=>{box('stone',x1-x0,10,z1-z0,(x0+x1)/2,SY-1,(z0+z1)/2,0,6);solid(x0,x1,z0,z1,SY-2,SY+9);
  if(outer==='n'){merlonLine(x0,z0+.45,x1,z0+.45,SY+9);solid(x0,x1,z0,z0+.9,SY+8.5,SY+10.7)}
  if(outer==='s'){merlonLine(x0,z1-.45,x1,z1-.45,SY+9);solid(x0,x1,z1-.9,z1,SY+8.5,SY+10.7)}
  if(outer==='w'){merlonLine(x0+.45,z0,x0+.45,z1,SY+9);solid(x0,x0+.9,z0,z1,SY+8.5,SY+10.7)}
  if(outer==='e'){merlonLine(x1-.45,z0,x1-.45,z1,SY+9);solid(x1-.9,x1,z0,z1,SY+8.5,SY+10.7)}};
 const e=CW+T/2;
 wallBox(SX-e,SX+e,SZ-CW-T/2,SZ-CW+T/2,'n');
 wallBox(SX-CW-T/2,SX-CW+T/2,SZ-e,SZ+e,'w');
 wallBox(SX+CW-T/2,SX+CW+T/2,SZ-e,SZ+e,'e');
 wallBox(SX-e,SX-4,SZ+CW-T/2,SZ+CW+T/2,'s');
 wallBox(SX+4,SX+e,SZ+CW-T/2,SZ+CW+T/2,'s');
 /* gate: lintel with a walkable top, raised portcullis, doors swung open */
 box('stone',8,2.5,T,SX,SY+6.5,SZ+CW,0,4);solid(SX-4,SX+4,SZ+CW-T/2,SZ+CW+T/2,SY+6.5,SY+9);
 merlonLine(SX-4,SZ+CW+T/2-.45,SX+4,SZ+CW+T/2-.45,SY+9);solid(SX-4,SX+4,SZ+CW+T/2-.9,SZ+CW+T/2,SY+8.5,SY+10.7);
 for(let i=0;i<9;i++)box('dark',.16,1.3,.16,SX-3.6+i*.9,SY+5.2,SZ+CW+.9,0,3);box('dark',7.6,.18,.18,SX,SY+5.9,SZ+CW+.9,0,3);
 door(SX-3.9,SZ+CW-1,3.8,1.3,-1);door(SX+3.9,SZ+CW-1,3.8,1.3,1);
 banner(SX-6.5,SY+8,SZ+CW+4.6,0,1.2);banner(SX+6.5,SY+8,SZ+CW+4.6,0,1.2);
 /* towers: 4 corners + 2 gatehouse towers */
 for(const sx of[-1,1])for(const sz of[-1,1])tower(SX+sx*CW,SZ+sz*CW,10,16,6.5,true);
 tower(SX-8.5,SZ+CW,9,13,5.5,true);tower(SX+8.5,SZ+CW,9,13,5.5,true);
 /* arrow slits along the outer wall faces */
 for(let i=-28;i<=28;i+=8){box('dark',.5,1.5,.15,SX+i,SY+4.5,SZ-CW-T/2-.05,0,3);box('dark',.15,1.5,.5,SX-CW-T/2-.05,SY+4.5,SZ+i,0,3);box('dark',.15,1.5,.5,SX+CW+T/2+.05,SY+4.5,SZ+i,0,3);
  if(Math.abs(i)>14)box('dark',.5,1.5,.15,SX+i,SY+4.5,SZ+CW+T/2+.05,0,3)}
 /* wall-walk stairs on the inside: east, west, north, south-left, south-right */
 const ci=CW-T/2;
 stairRun('z',SZ-6,1,SX+ci-3,SX+ci,18,.5,.62,-1);
 stairRun('z',SZ+6,-1,SX-ci,SX-ci+3,18,.5,.62,1);
 stairRun('x',SX-6,1,SZ-ci,SZ-ci+3,18,.5,.62,1);
 stairRun('x',SX-14,-1,SZ+ci-3,SZ+ci,18,.5,.62,-1);
 stairRun('x',SX+14,1,SZ+ci-3,SZ+ci,18,.5,.62,-1);
 /* torches at the gate (inside and out) */
 torch(SX-5.2,SZ+CW+4.2);torch(SX+5.2,SZ+CW+4.2);torch(SX-5.2,SZ+CW-4.5);torch(SX+5.2,SZ+CW-4.5)}

/* ---------- the keep: hollow hall, stairs up to a roof terrace, tall tower on top ---------- */
function keep(){
 const KX=SX,KZ=SZ-8,H=9.2;
 const wall=(x0,x1,z0,z1)=>{box('stone',x1-x0,H+1,z1-z0,(x0+x1)/2,SY-1,(z0+z1)/2,0,6);solid(x0,x1,z0,z1,SY-2,SY+H)};
 wall(KX-11,KX-9,KZ-8,KZ+8);wall(KX+9,KX+11,KZ-8,KZ+8);wall(KX-9,KX+9,KZ-8,KZ-6);wall(KX-9,KX-2.25,KZ+6,KZ+8);wall(KX+2.25,KX+9,KZ+6,KZ+8);
 box('stone',4.5,H-5.6,2,KX,SY+5.6,KZ+7,0,4);solid(KX-2.25,KX+2.25,KZ+6,KZ+8,SY+5.6,SY+H);
 /* ceiling slab (top = terrace floor); a hole over the stairs along the east inner wall */
 const slab=(x0,x1,z0,z1)=>{box('stone',x1-x0,1.2,z1-z0,(x0+x1)/2,SY+8,(z0+z1)/2,0,4);solid(x0,x1,z0,z1,SY+8,SY+H)};
 slab(KX-9,KX+6.6,KZ-6,KZ+6);slab(KX+6.6,KX+9,KZ-6,KZ-5.5);slab(KX+6.6,KX+9,KZ+5.5,KZ+6);
 stairRun('z',KZ+5.5,-1,KX+6.6,KX+9,20,.46,.55,-1);
 /* terrace parapet */
 merlonLine(KX-10.5,KZ-7.5,KX+10.5,KZ-7.5,SY+H);merlonLine(KX-10.5,KZ+7.5,KX+10.5,KZ+7.5,SY+H);merlonLine(KX-10.5,KZ-7.5,KX-10.5,KZ+7.5,SY+H);merlonLine(KX+10.5,KZ-7.5,KX+10.5,KZ+7.5,SY+H);
 solid(KX-11,KX+11,KZ-8,KZ-7.1,SY+H-.5,SY+H+1.6);solid(KX-11,KX+11,KZ+7.1,KZ+8,SY+H-.5,SY+H+1.6);solid(KX-11,KX-10.1,KZ-8,KZ+8,SY+H-.5,SY+H+1.6);solid(KX+10.1,KX+11,KZ-8,KZ+8,SY+H-.5,SY+H+1.6);
 box('stone',22.8,.5,16.8,KX,SY+H-.1,KZ,0,4);                                    /* cornice under the terrace */
 /* tall tower on the terrace */
 const tx=KX-3.5,tz=KZ-2;box('stone',9,11,8,tx,SY+H,tz,0,6);box('stone',10.2,1.3,9.2,tx,SY+H+9.7,tz,0,4);
 slits(tx,tz,8.5,SY+H+6,true);pyramid('roof',7.2,7,tx,SY+H+11,tz);flag(tx,SY+H+18,tz);solid(tx-4.5,tx+4.5,tz-4,tz+4,SY+H-1,SY+H+11);
 /* windows (warm glow) */
 for(const wx of[-7,7]){box('dark',1.5,2.5,.2,KX+wx,SY+3.6,KZ+8.08,0,3);box('glow',1.1,2.1,.2,KX+wx,SY+3.8,KZ+8.12,0,3)}
 for(const wz of[-4,4]){box('dark',.2,2.5,1.5,KX-11.08,SY+3.6,KZ+wz,0,3);box('glow',.2,2.1,1.1,KX-11.12,SY+3.8,KZ+wz,0,3);box('dark',.2,2.5,1.5,KX+11.08,SY+3.6,KZ+wz,0,3);box('glow',.2,2.1,1.1,KX+11.12,SY+3.8,KZ+wz,0,3)}
 door(KX-2.25,KZ+7,2.2,1.35,-1);door(KX+2.25,KZ+7,2.2,1.35,1);
 torch(KX-4.2,KZ+10.5);torch(KX+4.2,KZ+10.5);
 /* interior: floor, carpet, dais + throne, long tables, fireplace, chandeliers, banners */
 const fl=new THREE.Mesh(new THREE.PlaneGeometry(18,12),new THREE.MeshLambertMaterial({map:(()=>{const t=textures().wood.clone();t.needsUpdate=true;t.repeat.set(5,3);return t})()}));fl.rotation.x=-Math.PI/2;fl.position.set(KX,SY+.04,KZ);fl.receiveShadow=true;root.add(fl);
 const cp=new THREE.Mesh(new THREE.PlaneGeometry(3,10),lamT({color:L(0x9b1c2b)}));cp.rotation.x=-Math.PI/2;cp.position.set(KX,SY+.06,KZ+1);root.add(cp);
 box('gold',3.4,.06,.2,KX,SY+.06,KZ-4,0,3);
 box('stone',7,.35,3.4,KX,SY,KZ-4.3,0,3);solid(KX-3.5,KX+3.5,KZ-6,KZ-2.6,SY,SY+.35);box('stone',4.4,.35,2.2,KX,SY+.35,KZ-4.9,0,3);solid(KX-2.2,KX+2.2,KZ-6,KZ-3.8,SY,SY+.7);
 box('gold',1.7,.9,1.5,KX,SY+.7,KZ-5,0,3);box('gold',1.9,3.4,.3,KX,SY+.7,KZ-5.8,0,3);box('gold',2.4,.5,.35,KX,SY+4.1,KZ-5.8,0,3);
 for(const sx of[-1,1]){box('wood',1.3,.9,8,KX+sx*4.4,SY,KZ+.5,0,3);solid(KX+sx*4.4-.65,KX+sx*4.4+.65,KZ-3.5,KZ+4.5,SY,SY+.9);
  for(const sd of[-1,1]){box('wood',.55,.5,8,KX+sx*4.4+sd*1.35,SY,KZ+.5,0,3);solid(KX+sx*4.4+sd*1.35-.28,KX+sx*4.4+sd*1.35+.28,KZ-3.5,KZ+4.5,SY,SY+.5)}}
 box('stone',1.6,3.2,5,KX-8.2,SY,KZ+1,0,3);box('dark',1.6,1.6,2.6,KX-7.5,SY+.3,KZ+1,0,3);solid(KX-9,KX-7.4,KZ-1.5,KZ+3.5,SY,SY+3.2);
 for(let i=0;i<3;i++){const s=new THREE.Sprite(new THREE.SpriteMaterial({map:PUFF,color:0xff8a2a,transparent:true,opacity:.95,depthWrite:false,blending:THREE.AdditiveBlending,fog:false}));s.scale.set(1.4,1.8,1);s.position.set(KX-7.2,SY+.9,KZ+.2+i*.9);root.add(s);flames.push({s,p:i*2.1})}
 for(const cz of[KZ-1.5,KZ+3.2]){const r=new THREE.Mesh(new THREE.TorusGeometry(1.3,.08,6,20),lamT({color:L(0x2a2622)}));r.rotation.x=Math.PI/2;r.position.set(KX,SY+6.2,cz);root.add(r);
  put('dark',new THREE.CylinderGeometry(.04,.04,1.8,4),KX,SY+7.1,cz);
  for(let k=0;k<8;k++){const a=k/8*6.283,px=KX+Math.cos(a)*1.3,pz=cz+Math.sin(a)*1.3;put('wax',new THREE.CylinderGeometry(.07,.07,.3,5),px,SY+6.45,pz);
   const s=new THREE.Sprite(new THREE.SpriteMaterial({map:PUFF,color:0xffc060,transparent:true,opacity:.9,depthWrite:false,blending:THREE.AdditiveBlending,fog:false}));s.scale.set(.5,.65,1);s.position.set(px,SY+6.85,pz);root.add(s);flames.push({s,p:k+cz})}}
 banner(KX-3,SY+5.2,KZ-7.85,0,1.2);banner(KX+3,SY+5.2,KZ-7.85,0,1.2);banner(KX,SY+6.5,KZ-7.85,0,1.4);
 banner(KX-8.85,SY+5.4,KZ-4,Math.PI/2,1);banner(KX+8.85-.3,SY+5.4,KZ-1,-Math.PI/2,1);banner(KX-8.85,SY+5.4,KZ+4.8,Math.PI/2,1);
 const li=new THREE.PointLight(0xffc27a,1.15,26);li.position.set(KX,SY+5,KZ);root.add(li)}

/* ---------- courtyard: paving, well, crates, barrels, trees' beds ---------- */
function courtyard(){
 const inner=2*CW-4,pv=new THREE.Mesh(new THREE.PlaneGeometry(inner,inner),lamT({map:cobTex(inner/4,inner/4)}));pv.rotation.x=-Math.PI/2;pv.position.set(SX,SY+.03,SZ);pv.receiveShadow=true;
 pv.material.polygonOffset=true;pv.material.polygonOffsetFactor=-1;pv.material.polygonOffsetUnits=-1;root.add(pv);
 /* the road from the stairs to the gate */
 const z0=SZ+CW-3,z1=SZ+ISL_R-.6,pl=z1-z0,pa=new THREE.Mesh(new THREE.PlaneGeometry(6,pl),lamT({map:cobTex(6/4,pl/4)}));pa.rotation.x=-Math.PI/2;pa.position.set(SX,SY+.05,(z0+z1)/2);pa.receiveShadow=true;
 pa.material.polygonOffset=true;pa.material.polygonOffsetFactor=-2;pa.material.polygonOffsetUnits=-2;root.add(pa);
 for(let z=SZ+CW+9;z<SZ+ISL_R-4;z+=9){torch(SX-3.8,z);torch(SX+3.8,z+4.5)}
 /* well */
 const wx=SX+17,wz=SZ+14;put('stone',new THREE.CylinderGeometry(1.8,1.95,1.2,12),wx,SY+.6,wz);
 const wt=new THREE.Mesh(new THREE.CircleGeometry(1.45,12),new THREE.MeshBasicMaterial({color:0x2a5f86}));wt.rotation.x=-Math.PI/2;wt.position.set(wx,SY+1.0,wz);root.add(wt);
 for(const s of[-1,1])put('wood',new THREE.BoxGeometry(.22,3.2,.22),wx+s*1.7,SY+2.4,wz);
 box('wood',4,.22,.22,wx,SY+3.9,wz,0,3);pyramid('roof',2.9,1.5,wx,SY+4,wz);solid(wx-1.9,wx+1.9,wz-1.9,wz+1.9,SY,SY+1.2);
 /* crates + barrels by the south-west tower */
 const cr=[[-22,24,1.4],[-19.6,25,1.1],[-21,22,1.0],[24,23,1.3],[22,25,1.0]];
 for(const c of cr){box('wood',c[2],c[2],c[2],SX+c[0],SY,SZ+c[1],c[0]*.3,3);solid(SX+c[0]-c[2]/2,SX+c[0]+c[2]/2,SZ+c[1]-c[2]/2,SZ+c[1]+c[2]/2,SY,SY+c[2])}
 for(const b of[[-24,20],[25.5,20.5],[-23.5,18.8]]){put('wood',new THREE.CylinderGeometry(.55,.55,1.1,9),SX+b[0],SY+.55,SZ+b[1]);solid(SX+b[0]-.55,SX+b[0]+.55,SZ+b[1]-.55,SZ+b[1]+.55,SY,SY+1.1)}
 /* lantern light for the yard */
 const li=new THREE.PointLight(0xffb66b,.9,44);li.position.set(SX,SY+8,SZ+20);root.add(li)}

function buildCastle(){
 const T=textures();PUFF=puffTex();BK={};
 curtainWalls();keep();courtyard();
 const MATS={stone:lamT({map:T.brick}),roof:lamT({map:T.roof}),wood:lamT({map:T.wood}),dark:new THREE.MeshBasicMaterial({color:0x17130f}),glow:new THREE.MeshBasicMaterial({color:0xffd27a}),
  gold:lamT({color:L(0xe0b040),emissive:L(0x55380a)}),wax:lamT({color:L(0xf2ead2)})};
 for(const k in BK){const m=new THREE.Mesh(mergeG(BK[k]),MATS[k]);m.castShadow=(k==='stone'||k==='roof');m.receiveShadow=true;root.add(m)}
 BK=null}

/* ================= MEADOW: deck, rim, trees, grass, flowers ================= */
function grassDisc(){
 const RS=60,AS=96,pos=[],uv=[],col=[],nor=[],idx=[],c=new THREE.Color();
 for(let r=0;r<=RS;r++){const t=r/RS,rad=ISL_R*t;for(let a=0;a<=AS;a++){const an=a/AS*6.28318,x=Math.cos(an)*rad,z=Math.sin(an)*rad;
   pos.push(x,0,z);nor.push(0,1,0);uv.push(x/7,z/7);
   const n=fbm(x*.045+3,z*.045+7),m=fbm(x*.16,z*.16),dry=Math.max(0,fbm(x*.07+40,z*.07+20)-.55)*2.2,lt=.78+.4*n+.12*(m-.5);
   let cr=lt*(1-.18*dry),cg=lt*(1-.04*dry),cb=lt*(.86-.25*dry);
   const e=Math.max(0,Math.min(1,(rad-(ISL_R-7))/6.5));cr=cr*(1-e)+.8*e*lt;cg=cg*(1-e)+.62*e*lt;cb=cb*(1-e)+.45*e*lt;      /* dirt creeps in at the rim */
   c.setRGB(Math.min(1.1,cr),Math.min(1.1,cg),Math.min(1.1,cb)).convertSRGBToLinear();col.push(c.r,c.g,c.b)}}
 for(let r=0;r<RS;r++)for(let a=0;a<AS;a++){const A=r*(AS+1)+a,B=A+AS+1,C=A+1,D=B+1;idx.push(A,C,B,C,D,B)}
 const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(pos,3));g.setAttribute('normal',new THREE.Float32BufferAttribute(nor,3));
 g.setAttribute('uv',new THREE.Float32BufferAttribute(uv,2));g.setAttribute('color',new THREE.Float32BufferAttribute(col,3));g.setIndex(idx);
 const m=new THREE.Mesh(g,new THREE.MeshLambertMaterial({map:textures().grass,vertexColors:true}));m.position.set(SX,SY,SZ);m.receiveShadow=true;return m}

const _M1=new THREE.Matrix4(),_M2=new THREE.Matrix4(),_M3=new THREE.Matrix4();
function instParts(list,parts){
 for(const pt of parts){const im=new THREE.InstancedMesh(pt.geo,pt.mat,list.length);im.frustumCulled=false;im.castShadow=!!pt.shadow;
  list.forEach((t,i)=>{_M1.makeRotationY(t.r);_M1.setPosition(t.x,SY+(t.y||0),t.z);_M2.makeScale(t.s,t.sy||t.s,t.s);_M1.multiply(_M2);
   _M3.makeTranslation(pt.p[0],pt.p[1],pt.p[2]);_M2.makeScale(pt.s[0],pt.s[1],pt.s[2]);_M3.multiply(_M2);_M1.multiply(_M3);im.setMatrixAt(i,_M1);if(pt.col)im.setColorAt(i,pt.col(t))});
  im.instanceMatrix.needsUpdate=true;if(im.instanceColor)im.instanceColor.needsUpdate=true;root.add(im)}}
const hslL=(h,s,l)=>new THREE.Color().setHSL(h,s,l).convertSRGBToLinear();


/* ---------- trees: same GLB models as the ground world (tree4 / tree6 from glb-trees), recoloured pink / autumn like there ---------- */
const TW={value:0};
function skyTrees(list,fallback){
 const el=document.getElementById('glb-trees');if(!el)return false;
 new THREE.GLTFLoader().parse(Uint8Array.from(atob(el.textContent.trim()),c=>c.charCodeAt(0)).buffer,'',gltf=>{try{
  gltf.scene.updateMatrixWorld(true);
  const recolor=(t,rgb)=>{const i=t.image,c=document.createElement('canvas');c.width=i.width;c.height=i.height;const x=c.getContext('2d');x.drawImage(i,0,0);const d=x.getImageData(0,0,c.width,c.height),a=d.data;
   for(let k=0;k<a.length;k+=4){const l=(a[k]*.3+a[k+1]*.6+a[k+2]*.1)/115;a[k]=Math.min(255,rgb[0]*l);a[k+1]=Math.min(255,rgb[1]*l);a[k+2]=Math.min(255,rgb[2]*l)}
   x.putImageData(d,0,0);const n=new THREE.CanvasTexture(c);n.flipY=false;n.encoding=THREE.sRGBEncoding;n.wrapS=t.wrapS;n.wrapT=t.wrapT;return n};
  const protos=['tree4','tree6'].map(name=>{const parts=[],box=new THREE.Box3(),bark=new THREE.Box3();
   gltf.scene.getObjectByName(name).traverse(n=>{if(!n.isMesh)return;const g=n.geometry.clone().applyMatrix4(n.matrixWorld);g.computeBoundingBox();box.union(g.boundingBox);const leaf=/leaves/.test(n.name);if(!leaf)bark.union(g.boundingBox);parts.push({g,leaf,map:n.material.map})});
   const P=parts.find(p=>!p.leaf).g.attributes.position;let x=0,z=0,c=0;for(let i=0;i<P.count;i++)if(P.getY(i)<bark.min.y+(bark.max.y-bark.min.y)*.08){x+=P.getX(i);z+=P.getZ(i);c++}
   const k=11/(box.max.y-box.min.y);parts.forEach(p=>{p.g.translate(-x/c,-box.min.y,-z/c);p.g.scale(k,k,k);if(p.leaf){const A=p.g.attributes.position,C=[];for(let i=0;i<A.count;i++){const f=Math.pow(Math.max(.18,Math.min(1,(A.getY(i)-3.5)/7)),1.3);C.push(f,f,f*.9)}p.g.setAttribute('color',new THREE.Float32BufferAttribute(C,3))}});return parts});
  const mats={},mat=(p,tone)=>{const key=p.leaf?tone:'bark';if(mats[key])return mats[key];const map=p.leaf&&tone!=='green'?recolor(p.map,tone==='pink'?[240,150,180]:[215,130,45]):p.map;
   const m=new THREE.MeshLambertMaterial({map,side:THREE.DoubleSide,vertexColors:p.leaf,color:p.leaf?(tone==='green'?0xc4d890:0xffffff):0xd9a888,alphaTest:p.leaf?.22:0,emissive:p.leaf?(tone==='pink'?0x66384a:tone==='autumn'?0x4a2808:0x141c06):0x221208});
   m.onBeforeCompile=h=>{h.uniforms.uW=TW;h.vertexShader='uniform float uW;\n'+h.vertexShader.replace('#include <begin_vertex>','vec3 transformed=position;transformed.x+=sin(uW*1.6+instanceMatrix[3].x*.3+instanceMatrix[3].z*.2)*.012*max(position.y-3.,0.);')};
   return mats[key]=m};
  const d=new THREE.Object3D();
  for(const tone of['green','pink','autumn'])for(const v of[0,1]){const items=list.filter(t=>t.tone===tone&&t.v===v);if(!items.length)continue;
   protos[v].forEach(pt=>{const im=new THREE.InstancedMesh(pt.g,mat(pt,tone),items.length);im.frustumCulled=false;im.castShadow=true;
    items.forEach((t,q)=>{d.position.set(t.x,SY,t.z);d.scale.setScalar(t.s);d.rotation.y=t.r;d.updateMatrix();im.setMatrixAt(q,d.matrix)});im.instanceMatrix.needsUpdate=true;root.add(im)})}
 }catch(e){console.error('sky trees',e);fallback()}},e=>{console.error('sky trees',e);fallback()});
 return true}

function meadow(){
 const leaf=lamT({color:0xffffff}),T=textures(),R=rng(2024),mob=window.matchMedia&&matchMedia('(pointer:coarse)').matches,Q=mob?.6:1;
 root.add(grassDisc());
 const inCastle=(dx,dz,m)=>Math.abs(dx)<CW+5+m&&Math.abs(dz)<CW+5+m,inPath=(dx,dz,w)=>Math.abs(dx)<w&&dz>CW-2;
 const spots=(n,ok,rmax)=>{const o=[];let g=0;while(o.length<n&&g++<n*40){const a=R()*6.2832,r=Math.sqrt(R())*(rmax||ISL_R-2),dx=Math.cos(a)*r,dz=Math.sin(a)*r;if(ok(dx,dz,r))o.push({x:SX+dx,z:SZ+dz,dx,dz,r:R()*6.283,s:1,c:R()})}return o};
 /* trees: oak, pine, birch; spaced out, never on the road or inside the walls (4 yard trees by hand) */
 const taken=[],spaced=(t,gap)=>{for(const q of taken)if((q.x-t.x)**2+(q.z-t.z)**2<gap*gap)return false;taken.push(t);return true};
 const treeOk=(dx,dz,r)=>!inCastle(dx,dz,2)&&!inPath(dx,dz,8)&&r<ISL_R-3.5;
 const pick=n=>spots(n*3,treeOk).filter(t=>spaced(t,4.2)).slice(0,n);
 const oaks=pick(Math.round(50*Q)),pines=pick(Math.round(34*Q)),birch=pick(Math.round(16*Q));
 for(const p of[[-24,14],[24,16],[-24,-14],[24,-16]])oaks.push({x:SX+p[0],z:SZ+p[1],r:R()*6.283,s:.9,c:R()});
 oaks.forEach(t=>{t.s=t.s===.9?.9:.85+R()*.55});pines.forEach(t=>t.s=.85+R()*.7);birch.forEach(t=>t.s=.9+R()*.4);
 for(const t of[].concat(oaks,pines,birch))solid(t.x-.6,t.x+.6,t.z-.6,t.z+.6,SY-1,SY+9,true);
 function oldTrees(){
 const trunk=lamT({color:L(0x6b4428)}),bark=lamT({color:L(0xe9e4d6)}),leaf=lamT({color:0xffffff});
  const oakCol=t=>hslL(.26+t.c*.07,.5,.27+t.c*.1),pineCol=t=>hslL(.36+t.c*.04,.45,.16+t.c*.07),birchCol=t=>hslL(.2+t.c*.06,.55,.38+t.c*.1);
  instParts(oaks,[{geo:new THREE.CylinderGeometry(.35,.55,3.4,6),mat:trunk,p:[0,1.7,0],s:[1,1,1],shadow:true},
   {geo:new THREE.IcosahedronGeometry(3,1),mat:leaf,p:[0,5.3,0],s:[1,.85,1],col:oakCol,shadow:true},
   {geo:new THREE.IcosahedronGeometry(2.1,1),mat:leaf,p:[1.5,6.6,.5],s:[1,.9,1],col:oakCol},
   {geo:new THREE.IcosahedronGeometry(1.9,1),mat:leaf,p:[-1.4,6.2,-.9],s:[1,.9,1],col:oakCol}]);
  instParts(pines,[{geo:new THREE.CylinderGeometry(.3,.5,3,6),mat:trunk,p:[0,1.5,0],s:[1,1,1]},
   {geo:new THREE.ConeGeometry(3.2,4.2,7),mat:leaf,p:[0,4.4,0],s:[1,1,1],col:pineCol,shadow:true},
   {geo:new THREE.ConeGeometry(2.5,3.6,7),mat:leaf,p:[0,6.6,0],s:[1,1,1],col:pineCol},
   {geo:new THREE.ConeGeometry(1.7,3,7),mat:leaf,p:[0,8.6,0],s:[1,1,1],col:pineCol}]);
  instParts(birch,[{geo:new THREE.CylinderGeometry(.2,.3,5.4,5),mat:bark,p:[0,2.7,0],s:[1,1,1]},
   {geo:new THREE.IcosahedronGeometry(2,1),mat:leaf,p:[0,6,0],s:[1,1.2,1],col:birchCol,shadow:true},
   {geo:new THREE.IcosahedronGeometry(1.3,1),mat:leaf,p:[.9,7.3,.3],s:[1,1,1],col:birchCol}]);
   }
 /* the same tree models, leaf textures and tones as the trees on the ground; the old blob trees stay as a fallback */
 const all=[].concat(oaks,pines,birch);all.forEach(t=>{const c=R();t.tone=c<.12?'pink':c<.2?'autumn':'green';t.v=R()<.5?0:1});
 if(!skyTrees(all,oldTrees))oldTrees();
 /* grass tufts: three crossed blade cards, lots of them */
 const tg=(()=>{const ps=[],uvs=[],ns=[];for(let k=0;k<3;k++){const a=k*Math.PI/3,c=Math.cos(a)*.5,s=Math.sin(a)*.5;ps.push(-c,0,-s,c,0,s,c,1,s,-c,0,-s,c,1,s,-c,1,-s);uvs.push(0,0,1,0,1,1,0,0,1,1,0,1)}
  for(let i=0;i<18;i++)ns.push(0,1,0);const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(ps,3));g.setAttribute('uv',new THREE.Float32BufferAttribute(uvs,2));g.setAttribute('normal',new THREE.Float32BufferAttribute(ns,3));return g})();
 const tufts=spots(Math.round(2800*Q),(dx,dz,r)=>!inCastle(dx,dz,0)&&!inPath(dx,dz,3.6),ISL_R-1.2);
 tufts.forEach(t=>{t.sy=.55+R()*.9;t.s=1.3+R()*1.5;t.col=hslL(.24+R()*.07,.5+R()*.2,.34+R()*.2)});
 instParts(tufts,[{geo:tg,mat:new THREE.MeshLambertMaterial({map:T.blade,alphaTest:.45,side:THREE.DoubleSide}),p:[0,0,0],s:[1,1,1],col:t=>t.col}]);
 /* flowers + bushes + rocks */
 const fcols=[0xffffff,0xfff06a,0xff8fb8,0x9ec8ff,0xffa24a,0xd7a6ff];
 const flw=spots(Math.round(520*Q),(dx,dz)=>!inCastle(dx,dz,0)&&!inPath(dx,dz,4),ISL_R-2);flw.forEach(t=>{t.s=.8+R()*.6;t.y=.22;t.col=L(fcols[(R()*fcols.length)|0])});
 instParts(flw,[{geo:new THREE.IcosahedronGeometry(.2,0),mat:lamT({color:0xffffff,emissive:L(0x1a1a1a)}),p:[0,0,0],s:[1,1,1],col:t=>t.col}]);
 const bush=spots(Math.round(80*Q),(dx,dz,r)=>!inCastle(dx,dz,1)&&!inPath(dx,dz,5)&&r<ISL_R-3);bush.forEach(t=>{t.s=.8+R()*.9;t.y=.5;t.col=hslL(.27+R()*.06,.5,.22+R()*.1)});
 instParts(bush,[{geo:new THREE.IcosahedronGeometry(1.1,1),mat:leaf,p:[0,0,0],s:[1.25,.85,1.25],col:t=>t.col,shadow:true}]);
 const rk=spots(Math.round(40*Q),(dx,dz)=>!inCastle(dx,dz,0)&&!inPath(dx,dz,4.5),ISL_R-2);
 const rim=[];for(let i=0;i<70;i++){const a=i/70*6.2832+R()*.05,r=ISL_R-.9-R()*.8;rim.push({x:SX+Math.cos(a)*r,z:SZ+Math.sin(a)*r,r:R()*6.283,s:1.3+R()*1.6,y:.1,c:R()})}
 const arrive=t=>Math.abs(t.x-SX)<7&&t.z>SZ+ISL_R-14;const rimK=rim.filter(t=>!arrive(t));
 const rcol=t=>hslL(.08,.1+t.c*.06,.32+t.c*.18);rk.forEach(t=>{t.s=.5+R()*1.1;t.sy=t.s*.7;t.y=.1;t.c=R()});
 instParts(rk.concat(rimK),[{geo:new THREE.DodecahedronGeometry(1,0),mat:leaf,p:[0,.2,0],s:[1,.75,1],col:rcol,shadow:true}]);
 }
