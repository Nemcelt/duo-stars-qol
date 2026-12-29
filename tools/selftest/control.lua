-- Self-test for tools/test-load.ps1, on a flat test surface.
--
-- 1. Each checkbox does what it says; merged chests and adjustable inserters
--    work (features.lua).
-- 2. Walk between buildings: on a flat test surface, rows of the same
-- building stand side by side; a character walks north into the middle of
-- each row. With the option on it must pass every row but walls and gates;
-- with the option off the report only says what happens.

local checks = require("features")

local function option(name) return settings.startup["duo-stars-qol-" .. name].value end

local ON = settings.startup["duo-stars-qol-walk-between"].value
local REPORT = "duo-stars-qol-selftest.txt"
local COUNT = 6          -- buildings in a row
local WALK_TICKS = 240
local LATE_TICKS = 2200   -- the alert of the repair turret waits 1800 ticks

local CASES = {
  {name = "pipe"}, {name = "pipe-to-ground"}, {name = "heat-pipe"},
  {name = "iron-chest"}, {name = "steel-chest"}, {name = "requester-chest"},
  {name = "duo-stars-merged-steel-chest-2x2"}, {name = "duo-stars-merged-steel-chest-6x6"},
  {name = "solar-panel"}, {name = "accumulator"}, {name = "steel-furnace"}, {name = "electric-furnace"},
  {name = "assembling-machine-1"}, {name = "lab"}, {name = "storage-tank"}, {name = "beacon"}, {name = "roboport"},
  {name = "chemical-plant"}, {name = "steam-engine"}, {name = "boiler"}, {name = "gun-turret"}, {name = "laser-turret"},
  {name = "duo-stars-repair-turret-1"}, {name = "inserter"}, {name = "medium-electric-pole"}, {name = "electric-mining-drill"},
  {name = "stone-wall", blocks = true}, {name = "gate", blocks = true, force = "enemy"},  -- a gate opens for its own force
}

local function option_checks(report)
  local merge, inserters = option("merge-chests"), option("adjustable-inserters")
  report((prototypes.item["duo-stars-merge-chests"] ~= nil) == merge and (prototypes.shortcut["duo-stars-merge-chests"] ~= nil) == merge,
    "the merge tool follows its checkbox (" .. tostring(merge) .. ")")
  report(prototypes.entity["duo-stars-merged-steel-chest-6x6"] ~= nil, "merged chests stay in the game either way")
  local sides = prototypes.technology["duo-stars-inserter-sides"]
  report(sides.hidden == not inserters and sides.enabled == inserters, "the inserter researches follow their checkbox (" .. tostring(inserters) .. ")")
  report(prototypes.recipe["long-handed-inserter"].hidden == inserters, "the long-handed inserter shows when adjustable inserters are off")
  local turret = option("repair-turret")
  local shown, seen = 0, 0
  for _, technology in pairs(prototypes.technology) do
    for _, effect in pairs(technology.effects) do
      local recipe = effect.type == "unlock-recipe" and prototypes.recipe[effect.recipe]
      if recipe and recipe.main_product and string.find(recipe.main_product.name, "^duo%-stars%-repair%-turret%-") then
        seen = seen + 1
        if technology.enabled and not technology.hidden and not recipe.hidden then shown = shown + 1 end
      end
    end
  end
  report(seen >= 6 and shown == (turret and seen or 0), "the repair turret researches follow their checkbox (" .. shown .. " of " .. seen .. " shown)")
  report(prototypes.entity["burner-inserter"].allow_custom_vectors, "inserters already set keep their tiles either way")
end

-- The researches of the characters, on a force of their own.
local REACH = {"character_build_distance_bonus", "character_reach_distance_bonus", "character_resource_reach_distance_bonus",
               "character_item_drop_distance_bonus"}
local function character_checks(report)
  local force = game.create_force("duo-stars-qol-character")
  local function line(name, levels, fields, goals)
    local on = option(name)
    for level = 1, levels do
      local technology = force.technologies["duo-stars-" .. name .. "-" .. level]
      if not technology then return report(false, name .. " " .. level .. ": no such research") end
      report(technology.enabled == on and technology.prototype.hidden == not on, name .. " " .. level .. " follows its checkbox (" .. tostring(on) .. ")")
      local before = {}
      for _, field in pairs(fields) do before[field] = force[field] end
      technology.researched = true
      local right, values = true, {}
      for _, field in pairs(fields) do
        table.insert(values, force[field])
        if force[field] - before[field] ~= goals[level] then right = false end
      end
      report(right, name .. " " .. level .. ": +" .. goals[level] .. " (" .. table.concat(values, ", ") .. ")")
    end
  end
  line("long-reach", 4, REACH, {10, 15, 25, 30})
  line("large-inventory", 3, {"character_inventory_slots_bonus"}, {10, 10, 10})
  force.reset_technology_effects()
  report(force.character_build_distance_bonus == 80, "the researches done keep their effect (" .. force.character_build_distance_bonus .. ")")
end

local function build()
  local surface = game.create_surface("duo-stars-qol-test", {width = 2000, height = 200})
  surface.generate_with_lab_tiles = true
  surface.always_day = true
  local walkers = {}
  local x = -900
  for _, case in ipairs(CASES) do
    local prototype = prototypes.entity[case.name]
    if prototype then
      local w, h = prototype.tile_width, prototype.tile_height
      surface.request_to_generate_chunks({x + COUNT * w / 2, 0}, 2)
      surface.force_generate_chunk_requests()
      local built = 0
      -- a tile corner at (x, 0): the centre is half a size further
      for i = 0, COUNT - 1 do
        local entity = surface.create_entity{name = case.name, position = {x + i * w + w / 2, h / 2}, force = case.force or "player",
          direction = case.name == "gate" and defines.direction.east or nil}
        if entity then built = built + 1 end
      end
      -- `off`: how far the character starts from the middle of the gap, in tiles
      for _, off in pairs({0, 0.15}) do
        -- between two buildings of the row, one gap each
        local gap = x + (off == 0 and 2 or 4) * w + off
        local character = surface.create_entity{name = "character", position = {gap, h + 2}, force = "player"}
        table.insert(walkers, {case = case.name, blocks = case.blocks, off = off, character = character, built = built, goal = -1})
      end
      x = x + COUNT * w + 12
    else
      table.insert(walkers, {case = case.name, missing = true})
    end
  end
  storage.walkers = walkers

  local lines, test = {}, {}
  local function report(ok, text) table.insert(lines, (ok and "OK   " or "FAIL ") .. text) end
  surface.request_to_generate_chunks({20, 60}, 2)
  surface.force_generate_chunk_requests()
  for name, run in pairs({options = option_checks, character = character_checks,
      merge = function(r) checks.merge(surface, r) end, inserter = function(r) checks.inserter(surface, r, test) end,
      repair = function(r) checks.repair_build(r, test) end,
      robots = function(r) checks.robots_build(r, test) end,
      jet = function(r) checks.jet_build(r, test) end,
      inventory = function(r) checks.inventory(surface, r) end}) do
    local ok, problem = pcall(run, report)
    report(ok, "the " .. name .. " checks run" .. (ok and "" or (": " .. tostring(problem))))
  end
  storage.first_lines, storage.target, storage.test = lines, test.inserter_target, test
end

local function report()
  local lines = storage.first_lines
  local function check(ok, text) table.insert(lines, (ok and "OK   " or "FAIL ") .. text) end
  local moved = storage.target and storage.target.valid and storage.target.get_item_count("iron-plate") or 0
  check(moved > 0, "a long diagonal inserter moved plates from 3 tiles east to 3 tiles north-west (" .. moved .. ")")
  for _, walker in ipairs(storage.walkers) do
    if walker.missing then
      check(false, walker.case .. ": no such building")
    else
      local passed = walker.character.valid and walker.character.position.y < walker.goal
      local where = walker.case .. (walker.off == 0 and " (straight)" or " (aside)")
      local said = where .. (passed and ": passes" or ": blocked")
      if walker.built < COUNT then check(false, where .. ": only " .. walker.built .. " built")
      elseif ON then check(passed == not walker.blocks, said)
      elseif walker.blocks then check(not passed, said)
      else table.insert(lines, "     " .. said) end
    end
  end
  -- Every chest still takes what an inserter drops 0.2 past the centre of its tile.
  for name, prototype in pairs(prototypes.get_entity_filtered{{filter = "type", type = {"container", "logistic-container"}}}) do
    local box = prototype.collision_box
    if prototype.tile_width == 1 and box.right_bottom.x > 0 and box.right_bottom.x <= 0.2 then
      check(false, name .. ": too narrow for inserters (" .. box.right_bottom.x .. ")")
    end
  end
  checks.alert_early(check, storage.test)
end

local function late_report()
  local lines = storage.first_lines
  local function check(ok, text) table.insert(lines, (ok and "OK   " or "FAIL ") .. text) end
  checks.repair_after(check, storage.test)
  checks.robots_after(check, storage.test)
  checks.jet_after(check, storage.test)
  checks.alert_late(check, storage.test)
  helpers.write_file(REPORT, table.concat(lines, "\n") .. "\n")
end

script.on_init(build)
script.on_event(defines.events.on_tick, function(event)
  if not storage.walkers or storage.finished then return end
  if event.tick % 300 == 0 then checks.repair_power(storage.test) end
  checks.robots_follow(storage.test, event.tick)
  checks.jet_follow(storage.test, event.tick)
  if storage.reported then
    if event.tick - storage.start >= LATE_TICKS then
      storage.finished = true
      late_report()
    end
    return
  end
  storage.start = storage.start or event.tick
  for _, walker in ipairs(storage.walkers) do
    local character = walker.character
    if character and character.valid then
      character.walking_state = {walking = character.position.y > walker.goal - 1, direction = defines.direction.north}
    end
  end
  if event.tick - storage.start >= WALK_TICKS then
    storage.reported = true
    report()
  end
end)
