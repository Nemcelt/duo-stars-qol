-- Damage the game does not see. It sends a robot the tick after a building
-- lost health, and nothing can call off a repair alone: a robot is only kept
-- in its roboport when the building looks whole. So a building in the care of
-- a repair turret (scripts/repair-robots.lua) gets its health back at once,
-- and what it lost is counted here, shown by a bar like the game's. It dies at
-- the same total damage, and the turret repairs it at its usual pace.

local repair_damage = {}

-- Nobody reads the health of these as a building's: a vehicle shows its own,
-- and drives out of the area.
local LEFT_ALONE = {
  ["car"] = true, ["spider-vehicle"] = true, ["locomotive"] = true, ["cargo-wagon"] = true, ["fluid-wagon"] = true,
  ["artillery-wagon"] = true, ["infinity-cargo-wagon"] = true, ["unit-spawner"] = true, ["turret"] = true,
}

local types = {}
for _, prototype in pairs(prototypes.entity) do
  if prototype.is_building and not LEFT_ALONE[prototype.type] then types[prototype.type] = true end
end

--- The types of the buildings counted, sorted: every player of a game must
--- register the same event filters.
function repair_damage.types()
  local list = {}
  for type in pairs(types) do table.insert(list, type) end
  table.sort(list)
  return list
end

local function records()
  storage.repair_damage = storage.repair_damage or {}
  return storage.repair_damage
end

--- What a building lost, counted here or not.
function repair_damage.missing(entity)
  local record = entity.unit_number and records()[entity.unit_number]
  return entity.max_health - entity.health + (record and record.amount or 0)
end

---------------------------------------------------------------- the bar
local BACK = {r = 0.08, g = 0.08, b = 0.08, a = 0.9}

local function color(share)
  if share > 0.5 then return {r = 0.25, g = 0.85, b = 0.25} end
  if share > 0.25 then return {r = 0.95, g = 0.75, b = 0.15} end
  return {r = 0.90, g = 0.20, b = 0.15}
end

local function draw(record)
  local entity = record.entity
  local share = 1 - record.amount / entity.max_health
  if not (record.bar and record.bar.valid and record.back.valid) then
    local box, position = entity.selection_box, entity.position
    record.left = box.left_top.x - position.x + 0.1
    record.width = box.right_bottom.x - box.left_top.x - 0.2
    record.y = box.right_bottom.y - position.y - 0.1
    local function line(width, tint)
      return rendering.draw_line{
        surface = entity.surface, forces = {entity.force}, width = width, color = tint,
        from = {entity = entity, offset = {record.left, record.y}},
        to = {entity = entity, offset = {record.left + record.width, record.y}},
      }
    end
    record.back, record.bar = line(5, BACK), line(3, color(share))
  end
  record.bar.to = {entity = entity, offset = {record.left + record.width * share, record.y}}
  record.bar.color = color(share)
end

---------------------------------------------------------------- counting
local function forget(unit_number)
  local record = records()[unit_number]
  if not record then return end
  for _, line in pairs({record.back, record.bar}) do
    if line.valid then line.destroy() end
  end
  records()[unit_number] = nil
end
repair_damage.forget = forget

--- Counts what a building lost and makes it look whole.
function repair_damage.take(entity)
  if not types[entity.type] or entity.health >= entity.max_health then return end
  local record = records()[entity.unit_number] or {entity = entity}
  record.amount = repair_damage.missing(entity)
  entity.health = entity.max_health
  records()[entity.unit_number] = record
  draw(record)
end

--- Gives a building its true health back: robots may come.
function repair_damage.give_back(entity)
  local lost = repair_damage.missing(entity)
  forget(entity.unit_number)
  entity.health = math.max(1, entity.max_health - lost)
end

function repair_damage.mend(entity, amount)
  local record = records()[entity.unit_number]
  if not record then
    entity.health = math.min(entity.max_health, entity.health + amount)
    return
  end
  record.amount = record.amount - amount
  if record.amount < 0.01 then forget(entity.unit_number) else draw(record) end
end

function repair_damage.is_counted(entity)
  return entity.unit_number ~= nil and records()[entity.unit_number] ~= nil
end

repair_damage.records = records

return repair_damage
