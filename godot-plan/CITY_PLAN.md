# City + open-world plan (tmr-branch)

Goal
- Add a CITY map to the open world.
- Join ALL maps (meadow, villa, skate plaza, boom park, sky stairs, zones, city) into one world, no hidden teleport needed.
- The world ends with an OPEN ending: no walls that feel like a border (road keeps going, open land / sea horizon), so it feels like a real open world.
- Roads are drivable: car, cycle, skateboard all work on every road (width, slope, curbs, bridges).

Legend: [ ] todo, [x] done

## Step 1 - Study
- [x] 1.1 Read maps.gd, roads.gd, landscape.gd, solo.gd, car.gd, skateboard.gd; write facts (world size, offsets, road format, collision) into CITY_PROGRESS.md
- [ ] 1.2 Inspect the uploaded snow_usmc.rbxl (city reference?) and decide what can be reused

## Step 2 - Vehicles: cycle
- [ ] 2.1 cycle.gd (model in code, ride/get off button, speed, steer)
- [ ] 2.2 pose + sync in multiplayer (like skateboard bd/bs fields)

## Step 3 - City map
- [ ] 3.1 City chunk entry in maps.gd (offset, radius, zone), empty ground + grid of roads
- [ ] 3.2 Buildings (low-poly, MultiMesh where possible), sidewalks, lamps
- [ ] 3.3 Collision + walk test, perf numbers
- [ ] 3.4 Car spawn points in the city

## Step 4 - One connected world
- [ ] 4.1 Road graph: every map connected to the city by road (roads.gd)
- [ ] 4.2 Roads usable by car / cycle / skateboard (flat, no curb traps, ramps at height changes)
- [ ] 4.3 Walk/drive test from every map to every other map

## Step 5 - Open ending
- [ ] 5.1 Replace the hard outer wall with an open edge (road continues, fade/fog, soft bounce-back far away)
- [ ] 5.2 Test: drive to the edge, no void fall

## Step 6 - Final
- [ ] 6.1 Perf pass, version bump, [build] only if the user asks
