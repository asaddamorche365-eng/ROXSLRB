import re
src=open('/home/claude/roxslrb/worker/public/index.html',encoding='utf-8').read()
src=src.replace('https://cdn.tailwindcss.com/3.4.17','data:text/javascript,')
src=src.replace('https://cdnjs.cloudflare.com/ajax/libs/three.js/r128/three.min.js','test/node_modules/three/build/three.min.js')
src=src.replace('https://cdn.jsdelivr.net/npm/three@0.128.0/examples/js/loaders/GLTFLoader.js','test/node_modules/three/examples/js/loaders/GLTFLoader.js')
src=re.sub(r'<link href="https://fonts[^>]*>','',src)
dbg="window.__dbg={get scene(){return worldScene},get cam(){return worldCamera},playerState,worldState,social,others,parkCycles,colliders,get toggle(){return toggleInteraction},get find(){return findNearestInteractable},get myRide(){return myRide},get cfh(){return computeFloorHeight},get cww(){return collidesWithWorld},pressedKeys,TELEPORT_ZONES,get rb(){return renderBar},get onState(){return onState},get seatRemotes(){return seatRemotes},get sb(){return updateSocialBar},THREE};\n"
src=src.replace("    window.ROX_ADDON =",dbg+"    window.ROX_ADDON =",1)
open('/home/claude/work/test.html','w',encoding='utf-8').write(src)
print(len(src))
