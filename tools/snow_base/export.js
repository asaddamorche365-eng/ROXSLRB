// Step 16.1 - read a Roblox place (.rbxl) and write the parts of the base as a compact JSON list.
// usage: node export.js snow_usmc.rbxl parts.json     (needs: npm install rbx-reader)
const fs = require("fs"), reader = require("rbx-reader");
const res = reader.parseBuffer(fs.readFileSync(process.argv[2]));
const ws = res.result.find(r => r.ClassName === "Workspace");
const REGION = { x: [-2500, 900], z: [-1250, 800], y: [700, 1100] };   // studs: the base, not the ships / sky / far camps
const SKIP_NAMES = new Set(["Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg", "HumanoidRootPart", "Bark", "Trunk", "Bush",
  "ThreeDTextHandle", "ThreeDTextBoundingBox", "LightPart"]);
const parts = [], trees = [];
// whole models that are plants: trees/palms become tree entries (real trees in the game), ferns/bushes are dropped
const TREE_MODEL = /^(Tree|BeechwoodTree|Palm)/i, PLANT_MODEL = /^(Fern|Bush|Swamp|PalmF)/i;
function plantBox(inst) {
  let n = 0, sx = 0, sz = 0, y0 = 1e9, y1 = -1e9;
  (function w(x) {
    const P = x.Properties;
    if (P && P.CFrame && P.size) { const c = P.CFrame.value, s = P.size.value; n++; sx += c[0]; sz += c[2]; y0 = Math.min(y0, c[1] - s[1] / 2); y1 = Math.max(y1, c[1] + s[1] / 2); }
    for (const ch of (x.Children || [])) w(ch);
  })(inst);
  return n ? [sx / n, y0, sz / n, y1 - y0] : null;
}
const stats = { seen: 0, skipped: 0 };
function val(P, k, d) { return P[k] && P[k].value !== undefined ? P[k].value : d; }
function walk(inst) {
  if ((inst.Children || []).some(c => c.ClassName === "Humanoid")) return;       // NPC dummies
  if (inst.ClassName === "Model" || inst.ClassName === "Folder") {
    if (PLANT_MODEL.test(inst.Name)) return;
    if (TREE_MODEL.test(inst.Name)) {
      const b = plantBox(inst);
      if (b && b[0] > REGION.x[0] && b[0] < REGION.x[1] && b[2] > REGION.z[0] && b[2] < REGION.z[1] && b[1] > REGION.y[0] && b[1] < REGION.y[1] && b[3] > 8) trees.push(b);
      return;
    }
  }
  const P = inst.Properties, cls = inst.ClassName;
  if (P && P.CFrame && P.size && ["Part", "MeshPart", "UnionOperation", "WedgePart", "CornerWedgePart", "Seat", "VehicleSeat", "SpawnLocation"].includes(cls)) {
    stats.seen++;
    const cf = P.CFrame.value, s = P.size.value;
    const ok = cf[0] > REGION.x[0] && cf[0] < REGION.x[1] && cf[2] > REGION.z[0] && cf[2] < REGION.z[1] && cf[1] > REGION.y[0] && cf[1] < REGION.y[1];
    const tr = val(P, "Transparency", 0);
    const big = Math.max(s[0], s[1], s[2]);
    const meshy = cls === "MeshPart" || cls === "UnionOperation";
    if (!ok || tr >= 0.5 || big < 1.2 || (meshy && big < 4.3) || SKIP_NAMES.has(inst.Name) || /^(Leaves|Trunk|Bark|meshblock|Swamp)/.test(inst.Name)) {
      stats.skipped++;
    } else {
      const c = val(P, "Color3uint8", [0.6, 0.6, 0.6]);
      let kind = 0;
      if (cls === "WedgePart") kind = 1;
      else if (cls === "Part") { const sh = val(P, "shape", 1); kind = sh === 0 ? 3 : sh === 2 ? 2 : 0; }
      parts.push([kind, ...cf, ...s, ...c, val(P, "CanCollide", true) ? 1 : 0, val(P, "Material", 256)]);
    }
  }
  for (const ch of (inst.Children || [])) walk(ch);
}
walk(ws);
console.log(JSON.stringify(stats), "kept", parts.length, "trees", trees.length);
fs.writeFileSync(process.argv[3], JSON.stringify({ parts, trees }));
