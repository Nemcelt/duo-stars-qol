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

return checks
