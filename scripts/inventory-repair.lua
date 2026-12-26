-- Damaged items in a player's inventory are repaired little by little with
-- the repair packs carried, at the speed and pack cost of repairing by hand.
-- After Inventory Repair by calcwizard (MIT, see CREDITS.md); that mod, when
-- installed, does the work instead (control.lua).

local inventory_repair = {}

local EVERY = 30              -- ticks between two passes
-- The game gives back `speed` health per tick and spends half as much
-- durability (measured with a construction robot; the wiki says the same).
local HEALTH_PER_USE = 2      -- health given back per point of durability

--- Health points a stack lacks, all its items together; 0 for what cannot be damaged.
local function missing(stack)
  if not stack.valid_for_read or stack.health >= 1 then return 0 end
  local entity = stack.prototype.place_result
  local health = entity and entity.get_max_health(stack.quality) or 0
  return (1 - stack.health) * health * stack.count, health * stack.count
end

--- One pass on an inventory. Returns nil when there is nothing (more) to do,
--- "working" after a pass, "repaired" when it made a stack whole.
function inventory_repair.pass(inventory)
  local pack, target, lacks, whole
  for i = 1, #inventory do
    local stack = inventory[i]
    if stack.valid_for_read then
      if not pack and stack.type == "repair-tool" then pack = stack end
      if not target then
        local points, total = missing(stack)
        if points > 0 then target, lacks, whole = stack, points, total end
      end
      if pack and target then break end
    end
  end
  if not (pack and target) then return nil end

  local amount = math.min(lacks, pack.prototype.speed * EVERY, pack.durability * HEALTH_PER_USE)
  local done = amount >= lacks
  target.health = done and 1 or math.min(1, target.health + amount / whole)
  pack.drain_durability(amount / HEALTH_PER_USE)
  return done and "repaired" or "working"
end

-- Reading a whole inventory twice a second would be a waste: a player is only
-- looked at after their inventory changed, and until nothing is left to do.
local function wake(player_index)
  storage.inventory_repair = storage.inventory_repair or {}
  storage.inventory_repair[player_index] = true
end

local function wake_event(event) wake(event.player_index) end

local function wake_all()
  storage.inventory_repair = {}
  for index in pairs(game.players) do wake(index) end
end

inventory_repair.on_init = wake_all
inventory_repair.on_configuration_changed = wake_all

inventory_repair.events = {
  [defines.events.on_player_main_inventory_changed] = wake_event,
  [defines.events.on_player_created] = wake_event,
  [defines.events.on_player_respawned] = wake_event,
  [defines.events.on_player_removed] = function(event)
    if storage.inventory_repair then storage.inventory_repair[event.player_index] = nil end
  end,
}

inventory_repair.on_nth_tick = {
  [EVERY] = function()
    for index in pairs(storage.inventory_repair or {}) do
      local player = game.get_player(index)
      if not player then
        storage.inventory_repair[index] = nil
      elseif player.connected and player.character then
        local inventory = player.character.get_main_inventory()
        local result = inventory and inventory_repair.pass(inventory)
        if not result then
          storage.inventory_repair[index] = nil
        elseif result == "repaired" and player.auto_sort_main_inventory then
          -- the repaired item joins the others
          inventory.sort_and_merge()
        end
      end
    end
  end,
}

return inventory_repair
