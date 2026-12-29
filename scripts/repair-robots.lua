-- Robots stay in their roboport while a repair turret does the job. The game
-- sends one the tick after a building is damaged, often from the other side of
-- the base, and the turret is done long before it arrives. The damage of the
-- buildings a working turret covers is hidden from the game
-- (scripts/repair-damage.lua); it comes back when no turret can repair them any
-- more (no power, no pack, destroyed), and robots go as usual.
-- Before 0.5.2 the robots left and were stopped in the air: refused by the
-- owner (2026-12-29), they waited there with their pack.

local repair_damage = require("scripts.repair-damage")
local repair_turret = require("scripts.repair-turret")

local repair_robots = {}

local EVERY = 10

local function on_damaged(event)
  local entity = event.entity
  if not (entity.valid and entity.unit_number) or not next(storage.repair_turrets or {}) then return end
  if event.final_health <= 0 then return repair_damage.forget(entity.unit_number) end
  if repair_damage.is_counted(entity) then
    -- it looked whole before this hit: it dies at the same total as ever
    if repair_damage.missing(entity) >= entity.max_health then
      repair_damage.forget(entity.unit_number)
      local cause = event.cause and event.cause.valid and event.cause or nil
      entity.die(event.force, cause)
      return
    end
  elseif not repair_turret.coverage()(entity) then
    return
  end
  repair_damage.take(entity)
end

local function pass()
  if not next(repair_damage.records()) then return end
  local covered = repair_turret.coverage()
  for unit_number, record in pairs(repair_damage.records()) do
    if not record.entity.valid then
      repair_damage.forget(unit_number)
    elseif not covered(record.entity) then
      repair_damage.give_back(record.entity)
    end
  end
end

-- The item of a damaged building keeps its damage.
local function before_mined(event)
  if repair_damage.is_counted(event.entity) then repair_damage.give_back(event.entity) end
end

if settings.startup["duo-stars-qol-repair-turret"].value then
  repair_turret.hides_damage = true
  repair_robots.on_nth_tick = {[EVERY] = pass}
  repair_robots.events = {
    [defines.events.on_entity_damaged] = on_damaged,
    [defines.events.on_pre_player_mined_item] = before_mined,
    [defines.events.on_robot_pre_mined] = before_mined,
    [defines.events.on_space_platform_pre_mined] = before_mined,
  }
  local filters = {}
  for _, type in ipairs(repair_damage.types()) do table.insert(filters, {filter = "type", type = type}) end
  repair_robots.event_filters = {[defines.events.on_entity_damaged] = filters}
end

-- After a change of mods or of the option, every building gets its true health
-- back, and the robots stopped in the air by 0.5.1 go on.
function repair_robots.on_configuration_changed()
  for unit_number, record in pairs(repair_damage.records()) do
    if record.entity.valid then repair_damage.give_back(record.entity) else repair_damage.forget(unit_number) end
  end
  for _, held in pairs(storage.held_robots or {}) do
    if held.robot.valid then held.robot.disabled_by_script = false end
  end
  storage.held_robots = nil
end

return repair_robots
