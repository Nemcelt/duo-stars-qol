-- Builds one scene per feature on a fresh map and, once a player is connected
-- with graphics, takes the pictures of the mod portal page into
-- script-output/showcase/. Never published.

local OUT = "showcase/"
local FLOOR = "refined-concrete"

local function ground(surface, c, w, h, tile)
  surface.request_to_generate_chunks(c, math.ceil(math.max(w, h) / 64) + 2)
  surface.force_generate_chunk_requests()
  local area = {{c.x - w / 2, c.y - h / 2}, {c.x + w / 2, c.y + h / 2}}
  for _, entity in pairs(surface.find_entities_filtered{area = area}) do
    if entity.valid and entity.type ~= "character" then entity.destroy() end
  end
  surface.destroy_decoratives{area = area}
  local tiles = {}
  for x = math.floor(area[1][1]), math.ceil(area[2][1]) do
    for y = math.floor(area[1][2]), math.ceil(area[2][2]) do table.insert(tiles, {name = tile or FLOOR, position = {x, y}}) end
  end
  surface.set_tiles(tiles, true)
end

local function placer(surface, c)
  return function(name, x, y, extra)
    local spec = {name = name, position = {c.x + x, c.y + y}, force = "player", raise_built = true}
    for k, v in pairs(extra or {}) do spec[k] = v end
    return surface.create_entity(spec)
  end
end

local shots = {}
local function shot(file, c, zoom) table.insert(shots, {file = file, position = c, zoom = zoom}) end

-- A block of loose chests, then the same chests merged, in three shapes.
local function scene_chests(surface)
  local c = {x = -600, y = -600}
  ground(surface, c, 60, 40)
  local place = placer(surface, c)
  for x = 0, 3 do for y = 0, 3 do place("steel-chest", -13.5 + x, -1.5 + y) end end
  place("duo-stars-merged-steel-chest-4x4", -6, 0)
  place("duo-stars-merged-steel-chest-6x6", 1, 0)
  place("duo-stars-merged-requester-chest-6x1", 8.5, -2.5, {direction = defines.direction.north})
  place("duo-stars-merged-storage-chest-3x3", 7, 0.5)
  place("duo-stars-merged-passive-provider-chest-2x2", 10.5, 0)
  place("duo-stars-merged-wooden-chest-6x1", 8.5, 2.5, {direction = defines.direction.north})
  shot("chests.png", {x = c.x - 0.5, y = c.y}, 2)
end

-- Characters between machines, chests and pipes that touch each other.
local function scene_walk(surface)
  local c = {x = -600, y = -500}
  ground(surface, c, 60, 40)
  local place = placer(surface, c)
  for x = 0, 3 do for y = 0, 1 do place("solar-panel", -9 + 3 * x, -2.5 + 3 * y) end end
  for x = 0, 2 do for y = 0, 1 do place("assembling-machine-2", 4 + 3 * x, -2.5 + 3 * y) end end
  for x = -11, 11 do place("pipe", x + 0.5, 3.5) end
  for x = 0, 3 do place("steel-chest", 3 + x + 0.5, 4.5) end
  place("character", -4.5, -0.6, {direction = defines.direction.south})
  place("character", 5.5, -2.2, {direction = defines.direction.north})
  place("character", 0.75, 4.6, {direction = defines.direction.north})
  shot("walk.png", {x = c.x + 0.8, y = c.y + 0.5}, 2.4)
end

-- A repair turret at work: buildings are damaged again just before the picture.
local function scene_repair(surface)
  local c = {x = -600, y = -400}
  ground(surface, c, 60, 40)
  local place = placer(surface, c)
  place("electric-energy-interface", 0, 14)
  place("substation", 0, 10)
  for tier = 1, 6 do
    local turret = place("duo-stars-repair-turret-" .. tier, -12.5 + 5 * (tier - 1), 0.5)
    turret.energy = 1e9
    turret.get_inventory(defines.inventory.roboport_material).insert{name = "repair-pack", count = 100}
  end
  local hurt = {}
  for x = -13, 13 do table.insert(hurt, place("stone-wall", x + 0.5, -4.5)) end
  for x = -12, 12, 4 do table.insert(hurt, place("gun-turret", x, 4)) end
  storage.hurt = hurt
  shot("repair.png", {x = c.x, y = c.y - 0.5}, 2)
end

-- Three drills: the one in the middle has nothing left.
local function scene_drills(surface)
  local c = {x = -600, y = -300}
  ground(surface, c, 60, 40, "dirt-1")
  local place = placer(surface, c)
  place("electric-energy-interface", 0, 14)
  for _, x in pairs({-7, 7}) do
    for dx = -3, 3 do for dy = -3, 3 do
      surface.create_entity{name = "iron-ore", position = {c.x + x + dx + 0.5, c.y + dy + 0.5}, amount = 3000}
    end end
  end
  surface.create_entity{name = "iron-ore", position = {c.x + 0.5, c.y + 0.5}, amount = 1}
  for _, x in pairs({-6.5, 0.5, 7.5}) do
    place("electric-mining-drill", x, 0.5, {direction = defines.direction.south})
    place("medium-electric-pole", x + 2, 2.5)
  end
  for x = -13, 13 do place("transport-belt", x + 0.5, 2.5, {direction = defines.direction.east}) end
  place("substation", 0, 9)
  shot("drills.png", c, 2.6)
end

-- The panel of the adjustable inserters, with the game's own window.
local function scene_inserter(surface)
  local c = {x = -600, y = -200}
  ground(surface, c, 60, 40)
  local place = placer(surface, c)
  local inserter = place("fast-inserter", 0.5, 0.5)
  place("steel-chest", 3.5, 0.5).insert{name = "iron-plate", count = 200}
  for y = -8, 8 do place("transport-belt", -1.5, y + 0.5, {direction = defines.direction.north}) end
  remote.call("duo-stars-qol", "inserter_set", inserter, "pickup", 3, 0)
  remote.call("duo-stars-qol", "inserter_set", inserter, "drop", -2, -2)
  storage.inserter = inserter
end

script.on_init(function()
  local force = game.forces.player
  force.research_all_technologies()
  force.set_cease_fire("enemy", true)
  game.forces.enemy.set_cease_fire("player", true)
  local surface = game.surfaces.nauvis
  surface.peaceful_mode = true
  for name, scene in pairs({chests = scene_chests, walk = scene_walk, ["repair"] = scene_repair, drills = scene_drills, inserter = scene_inserter}) do
    local ok, err = pcall(scene, surface)
    if not ok then log("showcase scene " .. name .. " failed: " .. tostring(err)) end
  end
  storage.shots = shots
end)

script.on_event(defines.events.on_tick, function(event)
  local player = game.connected_players[1]
  if storage.finished or not player then return end
  storage.start = storage.start or event.tick
  local since = event.tick - storage.start
  local surface = game.surfaces.nauvis
  -- kept damaged: a turret takes a few seconds to find what to repair
  if since < 660 and since % 30 == 0 then
    for i, entity in pairs(storage.hurt or {}) do if entity.valid then entity.health = entity.max_health * (0.2 + 0.1 * (i % 5)) end end
  end
  if since == 60 then
    if player.controller_type == defines.controllers.cutscene then player.exit_cutscene() end
  elseif since == 600 then
    for _, s in pairs(storage.shots) do
      game.take_screenshot{surface = surface, position = s.position, resolution = {1920, 1080}, zoom = s.zoom, daytime = 0,
        path = OUT .. s.file, show_entity_info = false, anti_alias = true}
    end
  elseif since == 610 and storage.inserter and storage.inserter.valid then
    player.teleport({storage.inserter.position.x + 0.5, storage.inserter.position.y + 4}, surface)
  elseif since == 620 and storage.inserter and storage.inserter.valid then
    for _, place in pairs({"left", "top", "center", "screen"}) do player.gui[place].clear() end
    player.opened = storage.inserter
  elseif since == 670 then
    game.take_screenshot{player = player, by_player = player, surface = surface, show_gui = true, resolution = {1920, 1080},
      daytime = 0, path = OUT .. "inserter.png", anti_alias = true}
  elseif since == 690 then
    storage.finished = true
    helpers.write_file(OUT .. "done.txt", tostring(#storage.shots + 1))
  end
end)
