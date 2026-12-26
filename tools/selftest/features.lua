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
  -- the six of the walking test were placed without a build event
  local tracked = remote.call("duo-stars-qol", "repair_rescan")
  report(tracked == 9, "the script tracks every repair turret (" .. tracked .. ")")
  report(test.damaged.health > 110, string.format("a repair turret repairs a damaged wall (%.0f)", test.damaged.health))
  report(test.corner.health > 100 and test.outside.health < 101, string.format(
    "it covers its whole square, 50 tiles around (corner %.0f, outside %.0f)", test.corner.health, test.outside.health))
  report(test.linked_wall.health > 100 and test.alone_wall.health < 101, string.format(
    "it uses the packs of the turrets it is linked to (linked %.0f, alone %.0f)", test.linked_wall.health, test.alone_wall.health))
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

-- Depleted drills (scripts/depleted-drills.lua): each drill mines a few ores.
function checks.drills_build(report, test)
  local surface = game.create_surface("duo-stars-qol-drills", {width = 400, height = 200})
  surface.generate_with_lab_tiles = true
  surface.request_to_generate_chunks({0, 0}, 5)
  surface.force_generate_chunk_requests()
  local force = game.forces.player
  local function place(name, position, more)
    local def = {name = name, position = position, force = force, raise_built = true}
    for key, value in pairs(more or {}) do def[key] = value end
    return surface.create_entity(def)
  end
  local function drill(x, ore, amount, name)
    place("electric-energy-interface", {x, 7})
    place("substation", {x + 2, 7})
    surface.create_entity{name = ore, position = {x + 0.5, 0.5}, amount = amount}
    place("steel-chest", {x + 0.5, -1.5})
    return place(name or "electric-mining-drill", {x + 0.5, 0.5})
  end
  test.drills = {}
  test.drills.plain = drill(-120, "iron-ore", 2)
  test.drills.more = drill(-80, "iron-ore", 2)
  surface.create_entity{name = "copper-ore", position = {-78.5, 1.5}, amount = 5000}
  test.drills.wired = drill(-40, "iron-ore", 2)
  local lamp = place("small-lamp", {-36.5, 3.5})
  local red = defines.wire_connector_id.circuit_red
  test.drills.wired.get_wire_connector(red, true).connect_to(lamp.get_wire_connector(red, true))
  test.drills.fluid = drill(0, "uranium-ore", 2)
  for _, x in pairs({-1.5, 2.5}) do place("pipe", {x, 0.5}).insert_fluid{name = "sulfuric-acid", amount = 100} end
  test.drills.oil = drill(40, "crude-oil", 300000, "pumpjack")
  local built = 0
  for _ in pairs(test.drills) do built = built + 1 end
  local neighbours = 0
  for _, list in pairs(test.drills.fluid.fluidbox_neighbours) do neighbours = neighbours + #list end
  report(built == 5 and neighbours == 2, "five drills are built, one with acid passing through (" .. built .. ", " .. neighbours .. " pipes)")
end

function checks.drills_after(report, test, on)
  local left, marked = {}, {}
  for name, drill in pairs(test.drills) do
    local ores = 0
    for _, ore in pairs(drill.surface.find_entities_filtered{area = drill.mining_area, type = "resource"}) do ores = ores + ore.amount end
    left[name], marked[name] = ores, drill.to_be_deconstructed()
  end
  report(left.plain == 0 and left.wired == 0 and left.fluid == 0 and left.more > 0,
    string.format("the drills emptied their ore (%d, %d, %d; %d left in the mixed one)", left.plain, left.wired, left.fluid, left.more))
  report(marked.plain == on, "a depleted drill is " .. (on and "marked for deconstruction" or "left alone with the option off"))
  report(not marked.more, "a drill with another ore left is not marked")
  report(not marked.wired, "a drill wired to a circuit is not marked")
  report(not marked.fluid, "a drill that passes acid on is not marked")
  report(not marked.oil and not remote.call("duo-stars-qol", "check_drill", test.drills.oil), "a pumpjack on endless oil is not marked")
end

return checks
