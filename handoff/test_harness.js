const chromium=require('@sparticuz/chromium'),P=require('puppeteer-core'),http=require('http'),fs=require('fs');
const PUB='/home/claude/repo/worker/public/';
module.exports=async function(fn,vp){
 const srv=http.createServer((q,r)=>{let u=decodeURIComponent(q.url.split('?')[0]);
  if(u==='/'||u==='/index.html'){let s=fs.readFileSync(PUB+'index.html','utf8').replace('https://cdn.tailwindcss.com/3.4.17','data:text/javascript,').replace('https://cdnjs.cloudflare.com/ajax/libs/three.js/r128/three.min.js','/nm/three/build/three.min.js').replace('https://cdn.jsdelivr.net/npm/three@0.128.0/examples/js/loaders/GLTFLoader.js','/nm/three/examples/js/loaders/GLTFLoader.js').replace(/<link href="https:\/\/fonts[^>]*>/g,'')
   .replace('    window.ROX_ADDON =','window.__dbg={get scene(){return worldScene},get cam(){return worldCamera},get r(){return worldRenderer},playerState,worldState,others,parkCycles,colliders,get toggle(){return toggleInteraction},get cfh(){return computeFloorHeight},get cww(){return collidesWithWorld},TELEPORT_ZONES,pressedKeys,THREE};\n    window.ROX_ADDON =');
   r.setHeader('content-type','text/html');return r.end(s)}
  const f=u.startsWith('/nm/')?'/home/claude/t/node_modules/'+u.slice(4):PUB+u.slice(1);
  fs.readFile(f,(e,d)=>{if(e){r.statusCode=404;return r.end()}r.setHeader('content-type',f.endsWith('.js')?'text/javascript':'application/octet-stream');r.end(d)})}).listen(8765);
 const b=await P.launch({executablePath:await chromium.executablePath(),headless:true,protocolTimeout:280000,args:[...chromium.args,'--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});
 const p=await b.newPage();await p.setViewport(vp||{width:800,height:460});
 p.on('pageerror',e=>console.log('[pageerror]',e.message.slice(0,200)));
 p.on('console',m=>{if(m.type()==='error'&&!/404|Failed to load/.test(m.text()))console.log('[err]',m.text().slice(0,200))});
 await p.goto('http://localhost:8765/',{waitUntil:'domcontentloaded',timeout:120000});await new Promise(r=>setTimeout(r,3000));
 await p.evaluate(()=>{const g=document.getElementById('rx-gate');if(g)g.remove()});
 console.log('enter',await p.evaluate(()=>window.RXG?String(window.RXG.enter(10,null)):'noRXG'));
 await new Promise(r=>setTimeout(r,8000));
 try{await fn(p)}catch(e){console.log('TEST ERR',e.message)}
 await b.close();srv.close();
};
