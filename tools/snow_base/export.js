// Step 16.1 - read a Roblox place (.rbxl) and write the parts of the base as a compact JSON list.
// usage: node export.js snow_usmc.rbxl parts.json     (needs: npm install rbx-reader)
const fs = require("fs"), reader = require("rbx-reader");
const res = reader.parseBuffer(fs.readFileSync(process.argv[2]));
const ws = res.result.find(r => r.ClassName === "Workspace");
const REGION = { x: [-2500, 900], z: [-1250, 800], y: [700, 1100] };   // studs: the base, not the ships / sky / far camps
const SKIP_NAMES = new Set(["Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg", "HumanoidRootPart", "Bark", "Trunk", "Bush",
  "ThreeDTextHandle", "ThreeDTextBoundingBox", "LightPart"]);
const parts = [], trees = [];
const stats = { seen: 0, skipped: 0 };
function val(P, k, d) { return P[k] && P[k].value !== undefined ? P[k].value : d; }
function walk(inst) {
  if ((inst.Children || []).some(c => c.ClassName === "Humanoid")) return;       // NPC dummies
  const P = inst.Properties, cls = inst.ClassName;
  if (P && P.CFrame && P.size && ["Part", "MeshPart", "UnionOperation", "WedgePart", "CornerWedgePart", "Seat", "VehicleSeat", "SpawnLocation"].includes(cls)) {
    stats.seen++;
    const cf = P.CFrame.value, s = P.size.value;
    const ok = cf[0] > REGION.x[0] && cf[0] < REGION.x[1] && cf[2] > REGION.z[0] && cf[2] < REGION.z[1] && cf[1] > REGION.y[0] && cf[1] < REGION.y[1];
    const tr = val(P, "Transparency", 0);
    const big = Math.max(s[0], s[1], s[2]);
    if (ok && inst.Name === "Leaves") {                                           // Roblox tree crowns -> real trees later
      trees.push([cf[0], cf[1] - s[1] / 2, cf[2], s[1]]);
    } else if (!ok || tr >= 0.5 || big < 1.2 || SKIP_NAMES.has(inst.Name)) {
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
