-- Robots of the base wait while a repair turret does the job. The game sends a
-- robot as soon as a building is damaged, often from the other side of the
-- base, and the turret is done long before it arrives. The robot is held in
-- the air as soon as it is out of its roboport: it keeps its order, so the game
-- sends no other one, and flies back once the building is whole. It goes on
-- when no turret can do it (no power, no pack, destroyed).
-- Robots of a personal roboport are left alone (owner's choice, 2026-12-29).

local repair_turret = require("scripts.repair-turret")

local repair_robots = {}

local EVERY = 10
-- Robots looked at in one pass, per network: a big construction site has a
-- thousand of them in the air.
local PER_PASS = 100
-- A robot that leaves, enters or charges at a roboport must keep running: the
-- game crashes when one is stopped while it leaves (tried on 2.1.28).
local CLEAR = 6
local ENERGY_SHARE = 0.3  -- below 0.2 it goes to charge

local function clear_of_roboports(robot, network)
  local cell = network.find_cell_closest_to(robot.position)
  local owner = cell and cell.valid and cell.owner
  if not (owner and owner.valid) then return false end
  local dx, dy = owner.position.x - robot.position.x, owner.position.y - robot.position.y
  return dx * dx + dy * dy > CLEAR * CLEAR
end

local function charged(robot)
  local battery = robot.prototype.get_max_energy(robot.quality) * (1 + robot.force.worker_robots_battery_modifier)
  return robot.energy > ENERGY_SHARE * battery
end

local function damaged(target)
  return target and target.valid and target.unit_number and target.health and target.health < target.max_health
end

local function release(unit_number, held)
  if held.robot.valid then held.robot.disabled_by_script = false end
  storage.held_robots[unit_number] = nil
end

function repair_robots.release_all()
  for unit_number, held in pairs(storage.held_robots or {}) do release(unit_number, held) end
end

local function hold(network, covered)
  local robots = network.construction_robots
  local count = #robots
  if count == 0 then return end
  local first = count > PER_PASS and (game.tick / EVERY * PER_PASS) % count or 0
  for i = 1, math.min(count, PER_PASS) do
    local robot = robots[(first + i - 1) % count + 1]
    local order = robot.robot_order_queue[1]
    if order and order.type == defines.robot_order_type.repair and not storage.held_robots[robot.unit_number]
       and damaged(order.target) and charged(robot) and clear_of_roboports(robot, network) and covered(order.target) then
      robot.disabled_by_script = true
      storage.held_robots[robot.unit_number] = {robot = robot, target = order.target}
    end
  end
end

--- Surfaces with a repair turret, by force.
local function places()
  local found = {}
  for _, turret in pairs(storage.repair_turrets or {}) do
    if turret.valid then
      local force, surface = turret.force, turret.surface
      found[force.index .. "/" .. surface.index] = {force = force, surface = surface}
    end
  end
  return found
end

local function pass()
  storage.held_robots = storage.held_robots or {}
  local covered = repair_turret.coverage()
  for unit_number, held in pairs(storage.held_robots) do
    if not (held.robot.valid and damaged(held.target) and covered(held.target)) then release(unit_number, held) end
  end
  for _, place in pairs(places()) do
    for _, network in pairs(place.force.logistic_networks[place.surface.name] or {}) do
      local cell = network.cells[1]
      if cell and not cell.mobile then hold(network, covered) end
    end
  end
end

if settings.startup["duo-stars-qol-repair-turret"].value then
  repair_robots.on_nth_tick = {[EVERY] = pass}
end

-- Held robots start from scratch after a change of mods or of the option.
repair_robots.on_configuration_changed = repair_robots.release_all

return repair_robots
