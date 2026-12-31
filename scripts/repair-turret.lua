-- Repair turret: every second, repairs damaged buildings of its force in its
-- construction area, the most damaged first, using repair packs: its own
-- first, then those of any turret or roboport it is linked to.
-- Higher tiers heal more and reach more buildings at once.
-- When a turret and everything it is linked to run out of packs, the players
-- of its force get an alert on the map (off with the option).

local repair_damage = require("scripts.repair-damage")
local repair_jet = require("lib.repair-jet")

local repair_turret = {}

local PREFIX = "duo-stars-repair-turret-"
local HEAL_PER_TIER = 15 -- health per second and per target

local function register(entity)
  if entity and entity.valid and string.sub(entity.name, 1, #PREFIX) == PREFIX then
    storage.repair_turrets = storage.repair_turrets or {}
    storage.repair_turrets[entity.unit_number] = entity
  end
end

local function pack_in(entity)
  local inventory = entity.get_inventory(defines.inventory.roboport_material)
  if not inventory then return nil end
  for i = 1, #inventory do
    local stack = inventory[i]
    if stack.valid_for_read and stack.type == "repair-tool" then return stack end
  end
end

--- A repair pack for the turret: its own, else one of its network, starting
--- with the turret or roboport that gave the last one.
local function find_pack(turret, scan)
  local own = pack_in(turret)
  if own then return own end
  local cell = turret.logistic_cell
  local network = cell and cell.valid and cell.logistic_network
  if not (network and network.valid) then return nil end
  local donor = scan.donor
  if donor and donor.valid then
    local donor_cell = donor.logistic_cell
    local donor_network = donor_cell and donor_cell.logistic_network
    local pack = donor_network and donor_network.network_id == network.network_id and pack_in(donor)
    if pack then return pack end
  end
  scan.donor = nil
  for _, other in pairs(network.cells) do
    local owner = other.owner
    if owner and owner.valid and owner.type == "roboport" and owner ~= turret then
      local pack = pack_in(owner)
      if pack then
        scan.donor = owner
        return pack
      end
    end
  end
end

-- The area is a square, as the game draws it. It is far too large to read whole
-- every second, so it is swept cell by cell: a full sweep takes 5 to 7 seconds.
-- The damaged buildings found are kept in a list until they are whole again,
-- and the last cell where one was found is read again every second.
local CELL = 20
local FOUND_MAX = 60

local function cells_per_step(tier)
  return 3 + 2 * tier
end

local function scan_cell(turret, scan, index, radius)
  local side = math.ceil(2 * radius / CELL)
  local left = turret.position.x - radius + (index % side) * CELL
  local top = turret.position.y - radius + math.floor(index / side) * CELL
  local right = math.min(left + CELL, turret.position.x + radius)
  local bottom = math.min(top + CELL, turret.position.y + radius)
  local hurt = false
  local hidden = repair_damage.records()
  for _, entity in pairs(turret.surface.find_entities_filtered{area = {{left, top}, {right, bottom}}, force = turret.force}) do
    local unit = entity.unit_number
    if unit and entity ~= turret and entity.type ~= "character" and entity.health
       and (entity.health < entity.max_health or hidden[unit]) then
      hurt = true
      if not scan.found[unit] and table_size(scan.found) < FOUND_MAX then scan.found[unit] = entity end
    end
  end
  return hurt
end

local function sweep(turret, scan, tier, radius)
  local side = math.ceil(2 * radius / CELL)
  local count = side * side
  if scan.hot and not (scan.hot < count and scan_cell(turret, scan, scan.hot, radius)) then scan.hot = nil end
  for _ = 1, math.min(cells_per_step(tier), count) do
    scan.cell = (scan.cell + 1) % count
    if scan.cell ~= scan.hot and scan_cell(turret, scan, scan.cell, radius) then scan.hot = scan.cell end
  end
end

--- The most damaged building of the list still in the area, not in `done`.
local function worst(turret, scan, radius, done)
  local best, best_unit, best_share
  for unit, entity in pairs(scan.found) do
    local share = entity.valid and entity.health and entity.surface == turret.surface
      and 1 - repair_damage.missing(entity) / entity.max_health or 1
    if share >= 1 or math.abs(entity.position.x - turret.position.x) > radius + 1
       or math.abs(entity.position.y - turret.position.y) > radius + 1 then
      scan.found[unit] = nil
    elseif not done[unit] and (not best_share or share < best_share) then
      best, best_unit, best_share = entity, unit, share
    end
  end
  return best, best_unit
end

local function shoot(turret, target)
  local source = {x = turret.position.x + repair_jet.source[1], y = turret.position.y + repair_jet.source[2]}
  local dx, dy = target.position.x - source.x, target.position.y - source.y
  local box = target.selection_box
  turret.surface.create_entity{
    name = repair_jet.pick(math.sqrt(dx * dx + dy * dy), box.right_bottom.x - box.left_top.x),
    position = source, source_position = source, target = target, force = turret.force,
  }
end

local function repair(turret)
  if turret.energy <= 0 then return end

  local tier = tonumber(string.sub(turret.name, #PREFIX + 1)) or 1
  local radius = turret.logistic_cell and turret.logistic_cell.construction_radius or 50
  local heal = HEAL_PER_TIER * tier

  storage.repair_scans = storage.repair_scans or {}
  local scan = storage.repair_scans[turret.unit_number]
  if not scan then
    scan = {cell = -1, found = {}}
    storage.repair_scans[turret.unit_number] = scan
  end
  sweep(turret, scan, tier, radius)

  -- Damage found by the sweep (turret just built, power back): the robots on
  -- their way turn back.
  if repair_turret.hides_damage and next(scan.found) and find_pack(turret, scan) then
    for _, entity in pairs(scan.found) do
      if entity.valid and entity.surface == turret.surface then repair_damage.take(entity) end
    end
  end

  local done, shot = {}, false
  for _ = 1, tier + 1 do
    local target, unit = worst(turret, scan, radius, done)
    if not target then break end
    local pack = find_pack(turret, scan)
    if not pack then break end
    done[unit] = true
    local amount = math.min(heal, repair_damage.missing(target))
    repair_damage.mend(target, amount)
    pack.drain_durability(amount)
    shoot(turret, target)
    shot = true
  end
  if shot then turret.surface.play_sound{path = repair_jet.sound, position = turret.position} end
end

--- A function telling, for this tick, whether a turret able to work covers a
--- damaged building. It then repairs that building without waiting for its sweep.
--- Asked at every hit: the turrets are read once per tick.
local asked = {tick = -1}
function repair_turret.coverage()
  if asked.tick == game.tick then return asked.covers end
  local places, packs = {}, {}
  for unit_number, turret in pairs(storage.repair_turrets or {}) do
    if turret.valid and turret.energy > 0 then
      local position, cell = turret.position, turret.logistic_cell
      table.insert(places, {unit_number = unit_number, turret = turret, x = position.x, y = position.y,
        surface = turret.surface_index, force = turret.force_index, radius = cell and cell.construction_radius or 50})
    end
  end
  local function able(place)
    if place.able ~= nil then return place.able end
    local cell = place.turret.logistic_cell
    local network = cell and cell.valid and cell.logistic_network
    place.able = pack_in(place.turret) ~= nil
    if not place.able and network and network.valid then
      -- asked once per network: without a pack, every roboport is read
      local id = network.network_id
      if packs[id] == nil then
        packs[id] = find_pack(place.turret, (storage.repair_scans or {})[place.unit_number] or {}) ~= nil
      end
      place.able = packs[id]
    end
    return place.able
  end
  asked = {tick = game.tick, covers = function(target)
    local position, surface, force, unit_number = target.position, target.surface_index, target.force_index, target.unit_number
    for _, place in ipairs(places) do
      if place.surface == surface and place.force == force and place.unit_number ~= unit_number
         and math.abs(position.x - place.x) <= place.radius and math.abs(position.y - place.y) <= place.radius
         and place.turret.valid and able(place) then
        local scan = (storage.repair_scans or {})[place.unit_number]
        if scan then scan.found[unit_number] = target end
        return true
      end
    end
    return false
  end}
  return asked.covers
end

local function on_built(event)
  register(event.entity or event.destination)
end

repair_turret.events = {
  [defines.events.on_built_entity] = on_built,
  [defines.events.on_robot_built_entity] = on_built,
  [defines.events.on_space_platform_built_entity] = on_built,
  [defines.events.script_raised_built] = on_built,
  [defines.events.script_raised_revive] = on_built,
  [defines.events.on_entity_cloned] = on_built,
}

-- Build events are not raised in every case (map editor, entities created
-- while a game starts), so all surfaces are also scanned once a minute.
function repair_turret.rescan()
  local names = {}
  for name in pairs(prototypes.get_entity_filtered{{filter = "type", type = "roboport"}}) do
    if string.sub(name, 1, #PREFIX) == PREFIX then table.insert(names, name) end
  end
  for _, surface in pairs(game.surfaces) do
    for _, entity in pairs(surface.find_entities_filtered{name = names}) do register(entity) end
  end
end

---------------------------------------------------------------- packs under the mouse
local LABEL_EVERY = 30

local function packs_in(entity)
  local inventory, count = entity.get_inventory(defines.inventory.roboport_material), 0
  for i = 1, inventory and #inventory or 0 do
    local stack = inventory[i]
    if stack.valid_for_read and stack.type == "repair-tool" then count = count + stack.count end
  end
  return count
end

--- Repair packs the turret can use: its own, and all those of its network
--- (turrets and roboports, as find_pack; not the chests, it cannot take there).
function repair_turret.packs(turret)
  local own = packs_in(turret)
  local cell = turret.logistic_cell
  local network = cell and cell.valid and cell.logistic_network
  if not (network and network.valid) then return own, own end
  local total = 0
  for _, other in pairs(network.cells) do
    local owner = other.owner
    if owner and owner.valid and owner.type == "roboport" then total = total + packs_in(owner) end
  end
  return own, total
end

local function is_turret(entity)
  return entity and entity.valid and string.sub(entity.name, 1, #PREFIX) == PREFIX
end

--- Writes the packs above a turret, for the players of the list only.
function repair_turret.label(turret, players)
  local own, total = repair_turret.packs(turret)
  return rendering.draw_text{
    text = {"duo-stars-qol.repair-turret-packs", own, total}, use_rich_text = true,
    color = total > 0 and {1, 1, 1} or {1, 0.35, 0.3}, scale = 1.5, alignment = "center",
    surface = turret.surface, target = {entity = turret, offset = {0, -4.6}}, players = players,
  }
end

--- The label of the turret under the mouse of a player, up to date.
local function update_label(player)
  storage.repair_labels = storage.repair_labels or {}
  local labels = storage.repair_labels
  local old = labels[player.index]
  if old and old.valid then old.destroy() end
  labels[player.index] = is_turret(player.selected) and repair_turret.label(player.selected, {player}) or nil
end

repair_turret.events[defines.events.on_selected_entity_changed] = function(event)
  local player = game.get_player(event.player_index)
  if is_turret(player.selected) or (storage.repair_labels or {})[player.index] then update_label(player) end
end

---------------------------------------------------------------- alert
local ALERT_EVERY = 300   -- an alert fades by itself: it is raised again while it holds
local ALERT_AFTER = 1800  -- time to fill a turret just built (30 s)

--- The turrets to warn about: one per network without a single pack, once it
--- has been empty for ALERT_AFTER ticks. A turret without power has no network:
--- the game already shows that, so it is left out.
function repair_turret.out_of_packs()
  local networks, first = {}, {}
  for _, turret in pairs(storage.repair_turrets or {}) do
    if turret.valid then
      local cell = turret.logistic_cell
      local network = cell and cell.valid and cell.logistic_network
      if network and network.valid and not networks[network.network_id] then
        local id = network.network_id
        networks[id] = pack_in(turret) ~= nil
        first[id] = first[id] or {turret = turret, network = network}
      end
    end
  end

  storage.repair_empty = storage.repair_empty or {}
  local since, empty = storage.repair_empty, {}
  local still = {}
  for id, has_pack in pairs(networks) do
    local turret, network = first[id].turret, first[id].network
    if not has_pack then
      -- a plain roboport of the network may hold some
      for _, cell in pairs(network.cells) do
        local owner = cell.owner
        if owner and owner.valid and owner.type == "roboport" and pack_in(owner) then has_pack = true break end
      end
    end
    if not has_pack then
      local unit_number = turret.unit_number
      still[unit_number] = since[unit_number] or game.tick
      if game.tick - still[unit_number] >= ALERT_AFTER then table.insert(empty, turret) end
    end
  end
  storage.repair_empty = still
  return empty
end

function repair_turret.alert(player, turret)
  player.add_custom_alert(turret, {type = "item", name = "repair-pack"}, {"duo-stars-qol.repair-turret-empty"}, true)
end

-- Each turret works once a second; they take turns, a sixth of them every
-- 10 ticks, so many turrets never work on the same tick.
repair_turret.on_nth_tick = {
  [10] = function(event)
    if event.tick % 3600 == 60 or not storage.repair_turrets then repair_turret.rescan() end
    if event.tick % LABEL_EVERY == 0 then
      for index in pairs(storage.repair_labels or {}) do
        local player = game.get_player(index)
        if player then update_label(player) else storage.repair_labels[index] = nil end
      end
    end
    local turn = event.tick / 10 % 6
    for unit_number, turret in pairs(storage.repair_turrets or {}) do
      if not turret.valid then
        storage.repair_turrets[unit_number] = nil
        if storage.repair_scans then storage.repair_scans[unit_number] = nil end
      elseif unit_number % 6 == turn then
        repair(turret)
      end
    end
  end,
}

if settings.startup["duo-stars-qol-repair-turret"].value then
  repair_turret.on_nth_tick[ALERT_EVERY] = function()
    for _, turret in pairs(repair_turret.out_of_packs()) do
      for _, player in pairs(turret.force.connected_players) do repair_turret.alert(player, turret) end
    end
  end
end

return repair_turret
