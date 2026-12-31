-- Checks of the merged chests and the adjustable inserters, on the flat test
-- surface (tools/selftest/control.lua).

local checks = {}

-- Merged chests (scripts/merge-chests.lua): a 3 x 2 block of steel chests
-- (plates in two of them, a red bar, a wire to a lamp) and a single chest
-- beside it merge into one 3 x 2 chest; splitting it gives the chests back.
function checks.merge(surface, report)
  local force = game.forces.player
  local origin = {x = 0, y = 60}
  local chests = {}
  for dy = 0, 1 do
    for dx = 0, 2 do
      table.insert(chests, surface.create_entity{name = "steel-chest", position = {origin.x + dx + 0.5, origin.y + dy + 0.5}, force = force})
    end
  end
  local lone = surface.create_entity{name = "steel-chest", position = {origin.x + 4.5, origin.y + 0.5}, force = force}
  table.insert(chests, lone)
  chests[1].get_inventory(defines.inventory.chest).insert{name = "iron-plate", count = 500}
  chests[5].get_inventory(defines.inventory.chest).insert{name = "copper-plate", count = 300}
  chests[2].get_inventory(defines.inventory.chest).set_bar(11)
  local lamp = surface.create_entity{name = "small-lamp", position = {origin.x + 1.5, origin.y + 4.5}, force = force}
  chests[4].get_wire_connector(defines.wire_connector_id.circuit_red, true).connect_to(
    lamp.get_wire_connector(defines.wire_connector_id.circuit_red, true))
  local made = remote.call("duo-stars-qol", "merge_chests", chests)
  local merged = surface.find_entities_filtered{name = "duo-stars-merged-steel-chest-3x2", position = {origin.x + 1.5, origin.y + 1}}[1]
  report(made == 1 and merged ~= nil and lone.valid, "six steel chests merge into a 3 x 2 chest, the lone one stays (" .. tostring(made) .. ")")
  if not merged then return end
  local inventory = merged.get_inventory(defines.inventory.chest)
  report(#inventory == 48 * 6 and inventory.get_item_count("iron-plate") == 500 and inventory.get_item_count("copper-plate") == 300,
    "the merged chest has every slot and every item (" .. #inventory .. " slots)")
  report(inventory.get_bar() - 1 == 10 + 48 * 5, "the red bars add up (" .. (inventory.get_bar() - 1) .. " open slots)")
  local wired = #merged.get_wire_connector(defines.wire_connector_id.circuit_red, true).connections == 1
  report(wired, "the circuit wire follows the merged chest")
  local parts = remote.call("duo-stars-qol", "split_chest", merged) or {}
  local plates = 0
  for _, chest in pairs(parts) do plates = plates + chest.get_inventory(defines.inventory.chest).get_item_count("iron-plate") end
  report(#parts == 6 and not merged.valid and plates == 500, "the merged chest splits back into 6 chests with their items")
  local tall = {}
  for dy = 0, 3 do table.insert(tall, surface.create_entity{name = "wooden-chest", position = {origin.x - 4.5, origin.y + dy - 3.5}, force = force}) end
  remote.call("duo-stars-qol", "merge_chests", tall)
  local turned = surface.find_entities_filtered{name = "duo-stars-merged-wooden-chest-4x1"}[1]
  report(turned ~= nil and turned.direction == defines.direction.east, "a column of chests merges into a long chest turned east")
end

-- Adjustable inserters (scripts/adjustable-inserter.lua), on a force of their
-- own so the research steps can be set one by one. The inserter is then set
-- to pick up 3 tiles east and drop 3 tiles north-west, with chests there;
-- the runtime check sees plates moved.
function checks.inserter(surface, report, test)
  local force = game.forces["duo-test-inserters"] or game.create_force("duo-test-inserters")
  local steps = {"sides", "reach-1", "offset", "diagonal", "reach-2"}
  local function research(n)
    for i, step in ipairs(steps) do force.technologies["duo-stars-inserter-" .. step].researched = i <= n end
  end
  for _, step in pairs(steps) do
    report(prototypes.technology["duo-stars-inserter-" .. step] ~= nil, "research duo-stars-inserter-" .. step .. " exists")
  end
  local origin = {x = 40.5, y = 60.5}
  local inserter = surface.create_entity{name = "burner-inserter", position = origin, force = force, direction = defines.direction.north}
  if not inserter then report(false, "an inserter for the adjustable inserter checks") return end
  local function read() return remote.call("duo-stars-qol", "inserter_read", inserter) end
  local function set(kind, a, b) return remote.call("duo-stars-qol", "inserter_set", inserter, kind, a, b) end

  research(0)
  local start = read()
  report(start.pickup.dx == 0 and start.drop.dx == 0 and start.pickup.dy == -start.drop.dy and math.abs(start.drop.dy) == 1
    and start.offset.oy == start.drop.dy and start.offset.ox == 0,
    string.format("an inserter starts on its line, 1 tile, dropping on the far side (pickup %d,%d drop %d,%d offset %d,%d)",
      start.pickup.dx, start.pickup.dy, start.drop.dx, start.drop.dy, start.offset.ox, start.offset.oy))
  local ok, reason, needs = set("drop", 1, 0)
  report(not ok and reason == "locked" and needs == "sides", "without research, no side tile (" .. tostring(needs) .. ")")
  ok, reason, needs = set("drop", 0, 2 * start.drop.dy)
  report(not ok and needs == "reach-1", "without research, no 2-tile reach (" .. tostring(needs) .. ")")
  ok = set("drop", 0, start.pickup.dy)
  report(not ok, "pickup and drop cannot share a tile")
  ok = set("offset", -1, start.drop.dy)
  report(not ok, "without research, the drop point stays the base game's")

  research(1)
  ok = set("drop", 1, 0)
  local after = read()
  report(ok and after.drop.dx == 1 and after.drop.dy == 0 and after.offset.ox == 1 and after.offset.oy == 0,
    "Adjustable inserters: drop on a side, on its far side (" .. after.offset.ox .. "," .. after.offset.oy .. ")")
  ok, reason, needs = set("drop", 1, -1)
  report(not ok and needs == "diagonal", "no diagonal yet (" .. tostring(needs) .. ")")

  research(3)
  ok = set("offset", 1, -1)
  after = read()
  report(ok and after.offset.ox == 1 and after.offset.oy == -1, "Precise drop: the drop point moves in its tile")
  ok, reason, needs = set("pickup", 2, 2)
  report(not ok and needs == "diagonal", "Long inserters 1 still has no diagonal (" .. tostring(needs) .. ")")

  research(5)
  local pick_ok = set("pickup", 3, 0)
  local drop_ok = set("drop", -3, -3)
  local offset_ok = set("offset", 0, 0)
  after = read()
  report(pick_ok and drop_ok and offset_ok and after.pickup.dx == 3 and after.drop.dx == -3 and after.drop.dy == -3
    and after.offset.ox == 0 and after.offset.oy == 0, "Long inserters 2: pick up 3 east, drop 3 north-west, mid tile")

  research(0)
  after = read()
  report(after.pickup.dx == 3 and after.drop.dx == -3, "a setting past the research is kept")
  research(5)

  test.inserter_source = surface.create_entity{name = "iron-chest", position = {origin.x + 3, origin.y}, force = force}
  test.inserter_target = surface.create_entity{name = "iron-chest", position = {origin.x - 3, origin.y - 3}, force = force}
  test.inserter_source.insert{name = "iron-plate", count = 50}
  inserter.insert{name = "coal", count = 5}
  test.inserter = inserter
end

-- Repair turret (scripts/repair-turret.lua): one turret with packs, one linked
-- to it without, one alone without; walls to repair around them.
function checks.repair_build(report, test)
  local surface = game.create_surface("duo-stars-qol-repair", {width = 1200, height = 200})
  surface.generate_with_lab_tiles = true
  local force = game.forces.player
  local function place(name, position) return surface.create_entity{name = name, position = position, force = force, raise_built = true} end
  local function wall(position)
    local entity = place("stone-wall", position)
    entity.health = 100
    return entity
  end
  for _, x in pairs({-400, -302, 400}) do surface.request_to_generate_chunks({x, 60}, 3) end
  surface.force_generate_chunk_requests()
  test.repair = place("duo-stars-repair-turret-1", {-400, 60})
  test.repair.get_inventory(defines.inventory.roboport_material).insert{name = "repair-pack", count = 10}
  test.linked = place("duo-stars-repair-turret-1", {-302, 60})
  test.alone = place("duo-stars-repair-turret-1", {400, 60})
  for _, turret in pairs({test.repair, test.linked, test.alone}) do turret.energy = 1e9 end
  test.damaged = wall({-396, 60})
  -- in a corner of the area, where a circle would not reach, and just outside
  test.corner, test.outside = wall({-444.5, 15.5}), wall({-454.5, 15.5})
  test.linked_wall, test.alone_wall = wall({-260, 60}), wall({404, 60})
  for tier = 1, 6 do
    local prototype = prototypes.entity["duo-stars-repair-turret-" .. tier]
    local buffer = prototype.electric_energy_source_prototype.buffer_capacity
    report(prototype.construction_radius == 40 + 10 * tier and buffer <= 2e6, string.format(
      "repair turret %d: reach %d, reserve %.1f MJ", tier, prototype.construction_radius, buffer / 1e6))
  end
end

function checks.repair_after(report, test)
  local function health(entity) return entity.max_health - remote.call("duo-stars-qol", "repair_missing", entity) end
  -- the six of the walking test were placed without a build event
  local tracked = remote.call("duo-stars-qol", "repair_rescan")
  report(tracked == 14, "the script tracks every repair turret (" .. tracked .. ")")
  local own, total = remote.call("duo-stars-qol", "repair_packs", test.linked)
  local _, giver = remote.call("duo-stars-qol", "repair_packs", test.repair)
  report(own == 0 and total > 0 and total == giver and remote.call("duo-stars-qol", "repair_label", test.linked),
    "a turret counts the packs of its network (" .. own .. " here, " .. total .. " in all)")
  report(health(test.damaged) > 110, string.format("a repair turret repairs a damaged wall (%.0f)", health(test.damaged)))
  report(health(test.corner) > 100 and health(test.outside) < 101, string.format(
    "it covers its whole square, 50 tiles around (corner %.0f, outside %.0f)", health(test.corner), health(test.outside)))
  report(health(test.linked_wall) > 100 and health(test.alone_wall) < 101, string.format(
    "it uses the packs of the turrets it is linked to (linked %.0f, alone %.0f)", health(test.linked_wall), health(test.alone_wall)))
end

-- Robots stay in while a repair turret works (scripts/repair-robots.lua). Every
-- place has a wall damaged in the area of a turret, 45 tiles from the robots:
-- the turret at work (they stay), without power (they go), at work beside a
-- character with robots (they stay), and destroyed after the hit (they go).
local function missing(entity) return remote.call("duo-stars-qol", "repair_missing", entity) end

function checks.robots_build(report, test)
  local surface = game.create_surface("duo-stars-qol-robots", {width = 1600, height = 200})
  surface.generate_with_lab_tiles = true
  local function place(name, position)
    return surface.create_entity{name = name, position = position, force = "player", raise_built = true}
  end
  for _, x in pairs({-600, -200, 200, 600}) do surface.request_to_generate_chunks({x + 30, 0}, 4) end
  surface.force_generate_chunk_requests()
  local lanes = {}
  for name, x in pairs({working = -600, unpowered = -200, personal = 200, destroyed = 600}) do
    local lane = {wall = place("stone-wall", {x + 45, 0}), turret = place("duo-stars-repair-turret-1", {x + 60, 0}), from = x, far = 0, out = 0}
    lane.turret.get_inventory(defines.inventory.roboport_material).insert{name = "repair-pack", count = 10}
    if name ~= "unpowered" then
      place("electric-energy-interface", {x + 60, 10})
      place("substation", {x + 60, 5})
    end
    if name == "personal" then
      lane.from = x + 33
      local character = place("character", {lane.from, 0})
      local slot = character.get_inventory(defines.inventory.character_armor)[1]
      slot.set_stack{name = "power-armor"}
      local grid = slot.grid or slot.create_grid()
      grid.put{name = "personal-roboport-equipment"}.energy = 3e7
      character.insert{name = "construction-robot", count = 5}
      character.insert{name = "repair-pack", count = 5}
      lane.cell_owner = character
    else
      lane.cell_owner = place("roboport", {x, 0})
      lane.cell_owner.energy = 1e8
      lane.cell_owner.insert{name = "construction-robot", count = 5}
      lane.cell_owner.insert{name = "repair-pack", count = 5}
    end
    lanes[name] = lane
  end
  test.lanes = lanes
  -- the same hits on a wall a turret covers and on one far from any
  test.doomed = {covered = place("stone-wall", {-540, 20}), alone = place("stone-wall", {-400, 90})}
  test.dead = {}
  -- a damaged wall taken down by robots: its item keeps the damage
  test.mined = place("stone-wall", {585, 0})
  test.mined_into = place("storage-chest", {600, 6})
  test.mined_turret = place("duo-stars-repair-turret-1", {570, 0})
  test.mined_turret.get_inventory(defines.inventory.roboport_material).insert{name = "repair-pack", count = 10}
  place("electric-energy-interface", {570, 10})
  place("substation", {570, 5})
end

--- Damages the walls once the networks are up, then follows the robots.
function checks.robots_follow(test, tick)
  for name, lane in pairs(test.lanes) do
    if tick == 120 then lane.wall.damage(250, "enemy", "impact") end
    if tick == 150 and name == "destroyed" then lane.turret.destroy() end
    lane.most = math.max(lane.most or 0, missing(lane.wall))
    if tick == 121 then lane.looks_whole = lane.wall.health == lane.wall.max_health end
    local cell = lane.cell_owner.logistic_cell
    for _, robot in pairs(cell and cell.logistic_network and cell.logistic_network.construction_robots or {}) do
      -- the mined wall is west of the last place
      if robot.position.x > lane.from - 1 then
        lane.far = math.max(lane.far, robot.position.x - lane.from)
        lane.out = lane.out + 1
      end
    end
  end
  if tick >= 120 and tick < 180 then
    for name, wall in pairs(test.doomed) do
      if wall.valid then wall.damage(150, "enemy", "impact") end
      if not wall.valid and not test.dead[name] then test.dead[name] = tick end
    end
  end
  if tick == 120 then
    test.mined.damage(700, "enemy", "impact")
    test.mined_lost = missing(test.mined)
    test.mined.order_deconstruction("player")
  end
  if not test.mined_health then
    local stack = test.mined_into.get_inventory(defines.inventory.chest)[1]
    if stack.valid_for_read then test.mined_health = stack.health end
  end
end

function checks.robots_after(report, test)
  local on = settings.startup["duo-stars-qol-repair-turret"].value
  for name, lane in pairs(test.lanes) do
    report(lane.most > 0 and lane.wall.health == lane.wall.max_health and missing(lane.wall) == 0,
      string.format("the wall is whole again (%s, from %.0f)", name, lane.wall.max_health - lane.most))
  end
  local lanes = test.lanes
  report((lanes.working.out == 0) == on and lanes.working.looks_whole == on, string.format(
    "robots of the base stay in while a repair turret works (%.0f tiles)", lanes.working.far))
  report((lanes.personal.out == 0) == on, string.format("personal robots too (%.0f tiles)", lanes.personal.far))
  report(lanes.unpowered.far > 40, string.format("they go when the turret has no power (%.0f tiles)", lanes.unpowered.far))
  report(lanes.destroyed.far > 40, string.format("they go when the turret is destroyed (%.0f tiles)", lanes.destroyed.far))
  report(test.dead.covered and test.dead.covered == test.dead.alone, string.format(
    "a covered wall dies at the same hit as another (%s, %s)", tostring(test.dead.covered), tostring(test.dead.alone)))
  report(test.mined_health and test.mined_health < 1, string.format(
    "a damaged wall taken down keeps its damage (lost %.0f, item at %.2f)", test.mined_lost or 0, test.mined_health or -1))
  local out = 0
  for _, name in pairs({"working", "unpowered", "destroyed"}) do
    out = out + 5 - lanes[name].cell_owner.get_item_count("construction-robot")
  end
  report(out == 0, "every robot is back in its roboport (" .. out .. " out)")
  report(remote.call("duo-stars-qol", "repair_hidden") == 0, "no damage left hidden")
end

-- The jet of a tier 6 turret (lib/repair-jet.lua), from the wall at its foot to
-- the corner of its square: it must reach each of them, and fast.
local JET_AT = {{5, 0}, {20, 0}, {-45, 0}, {0, 80}, {98, 98}}

function checks.jet_build(report, test)
  local surface = game.create_surface("duo-stars-qol-jet", {width = 400, height = 400})
  surface.generate_with_lab_tiles = true
  surface.request_to_generate_chunks({0, 0}, 5)
  surface.force_generate_chunk_requests()
  local function place(name, position)
    return surface.create_entity{name = name, position = position, force = "player", raise_built = true}
  end
  local turret = place("duo-stars-repair-turret-6", {0, 0})
  turret.get_inventory(defines.inventory.roboport_material).insert{name = "repair-pack", count = 10}
  place("electric-energy-interface", {0, -10})
  place("substation", {0, -6})
  test.jet = {surface = surface, walls = {}}
  for i, at in ipairs(JET_AT) do test.jet.walls[i] = {wall = place("stone-wall", at)} end
end

function checks.jet_follow(test, tick)
  local jet = test.jet
  if tick == 200 then
    for _, lane in pairs(jet.walls) do lane.wall.damage(500, "enemy", "impact") end
  end
  if tick < 200 or tick > 700 then return end
  -- one volley a second, all landed before the next: the last one that left
  local flying = jet.surface.count_entities_filtered{type = "stream"}
  if flying > 0 and (jet.flying or 0) == 0 then jet.shot = tick end
  jet.flying, jet.count = flying, math.max(jet.count or 0, flying)
  for _, lane in pairs(jet.walls) do
    local position = lane.wall.position
    if not lane.landed and jet.surface.count_entities_filtered{
        name = {"duo-stars-repair-splash-small", "duo-stars-repair-splash-large"}, position = position, radius = 2} > 0 then
      lane.landed, lane.shot = tick, jet.shot
    end
  end
end

function checks.jet_after(report, test)
  local jet = test.jet
  -- a target per tier, plus one: the five walls at once. Without the option that
  -- keeps the robots in, the turret finds them one sweep after the other.
  report(jet.count == #JET_AT or not settings.startup["duo-stars-qol-repair-turret"].value and jet.count > 1, "one jet per building repaired (" .. tostring(jet.count) .. ")")
  for i, lane in ipairs(jet.walls) do
    local at = JET_AT[i]
    local ticks = lane.landed and lane.shot and lane.landed - lane.shot
    report(ticks and ticks <= 48, string.format("the jet lands on a wall %d tiles away (after %s ticks)",
      math.sqrt(at[1] ^ 2 + (at[2] + 3.36) ^ 2), tostring(ticks)))
  end
end

-- The turrets of this test the alert is about.
local function out_of_packs(test)
  local found = {}
  for _, turret in pairs(remote.call("duo-stars-qol", "repair_out_of_packs")) do
    if turret.surface == test.alone.surface then table.insert(found, turret) end
  end
  return found
end

--- Keeps the turrets of the test powered.
function checks.repair_power(test)
  for _, turret in pairs({test.repair, test.linked, test.alone}) do turret.energy = 1e9 end
end

-- The alert waits 30 seconds, names the turret left alone only, and stops once it is filled.
function checks.alert_early(report, test)
  report(#out_of_packs(test) == 0, "no alert yet for a turret just built")
end

function checks.alert_late(report, test)
  local empty = out_of_packs(test)
  report(#empty == 1 and empty[1] == test.alone, "the alert names the only turret without a pack at hand (" .. #empty .. ")")
  test.alone.get_inventory(defines.inventory.roboport_material).insert{name = "repair-pack", count = 1}
  report(#out_of_packs(test) == 0, "the alert stops once the turret has a pack")
  test.repair.get_inventory(defines.inventory.roboport_material).clear()
  report(#out_of_packs(test) == 0, "a network just emptied has its 30 seconds too")
end

-- Inventory repair (scripts/inventory-repair.lua), on a character's inventory.
function checks.inventory(surface, report)
  local character = surface.create_entity{name = "character", position = {60, 80}, force = "player"}
  local inventory = character.get_main_inventory()
  local function passes()
    local count = 0
    while count < 500 and remote.call("duo-stars-qol", "inventory_repair_pass", character) do count = count + 1 end
    return count
  end
  local function durability()
    local sum = 0
    for i = 1, #inventory do
      local stack = inventory[i]
      if stack.valid_for_read and stack.name == "repair-pack" then sum = sum + (stack.count - 1) * 300 + stack.durability end
    end
    return sum
  end
  inventory.insert{name = "gun-turret", count = 3, health = 0.5}
  report(passes() == 0, "nothing is repaired without a repair pack")
  inventory.insert{name = "repair-pack", count = 5}
  local before, count = durability(), passes()
  local turrets = inventory.find_item_stack("gun-turret")
  local health = 1.5 * prototypes.entity["gun-turret"].get_max_health()
  -- as by hand: 2 health per tick (60 a pass), 1 durability for 2 health
  report(turrets.health == 1 and turrets.count == 3 and count == math.ceil(health / 60) and math.abs(before - durability() - health / 2) < 0.1, "three damaged turrets are whole again (" .. count .. " passes, "
    .. string.format("%.0f durability for %.0f health)", before - durability(), health))
  inventory.clear()
  inventory.insert{name = "gun-turret", count = 1, health = 0.5, quality = "legendary"}
  inventory.insert{name = "repair-pack", count = 20}
  before = durability()
  passes()
  local used = before - durability()
  health = prototypes.entity["gun-turret"].get_max_health("legendary") / 2
  report(health > 200 and math.abs(used - health / 2) < 0.1, string.format("a legendary turret costs its own health (%.0f durability for %.0f health)", used, health))
  inventory.clear()
  inventory.insert{name = "iron-plate", count = 100}
  inventory.insert{name = "repair-pack", count = 1}
  report(passes() == 0 and durability() == 300, "no pack is used when nothing is damaged")
  character.destroy()
end

return checks
