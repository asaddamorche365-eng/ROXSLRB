const chromium=require('@sparticuz/chromium'),P=require('puppeteer-core'),http=require('http'),fs=require('fs');
const html=`<body style="margin:0"><script src="/nm/three/build/three.min.js"></script><script src="/nm/three/examples/js/loaders/GLTFLoader.js"></script><script>
const R=new THREE.WebGLRenderer({antialias:true});R.setSize(1000,700);document.body.appendChild(R.domElement);R.outputEncoding=THREE.sRGBEncoding;
const s=new THREE.Scene();s.background=new THREE.Color(0x88aacc);s.add(new THREE.HemisphereLight(0xffffff,0x555555,1.1));
const c=new THREE.PerspectiveCamera(45,10/7,1,20000);
window.shot=(cx,cy,cz,tx,ty,tz)=>{c.position.set(cx,cy,cz);c.lookAt(tx,ty,tz);R.render(s,c)};
new THREE.GLTFLoader().load('/park.glb',g=>{s.add(g.scene);window.ready=1});
</script>`;
const srv=http.createServer((q,r)=>{if(q.url==='/'){r.setHeader('content-type','text/html');return r.end(html)}const f=q.url==='/park.glb'?'/home/claude/w/out/skate_park.glb':'/home/claude/t/node_modules/'+q.url.slice(4);r.end(fs.readFileSync(f))}).listen(8766);
(async()=>{const b=await P.launch({executablePath:await chromium.executablePath(),headless:true,protocolTimeout:200000,args:[...chromium.args,'--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});
const p=await b.newPage();await p.setViewport({width:1000,height:700});await p.goto('http://localhost:8766/');await p.waitForFunction('window.ready',{timeout:100000});
for(const [n,a] of Object.entries(JSON.parse(process.argv[2]))){await p.evaluate(a=>shot(...a),a);await p.screenshot({path:n+'.png'})}await b.close();srv.close()})();
