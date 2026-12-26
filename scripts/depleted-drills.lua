-- A mining drill with nothing left to mine is marked for deconstruction.
--
-- Left alone: a drill that still has a resource it can mine in its area (an
-- infinite one never runs out, so pumpjacks stay), one that passes a fluid on
-- to its neighbours, and one wired to a circuit: removing those would cut
-- something else. Drills that ran out before the option was on are left alone
-- too: only the end of a resource wakes this up.

local depleted_drills = {}

local EVERY = 60

-- The largest area any drill mines, once per session (the same for everyone:
-- it comes from the prototypes).
local reach
local function largest_reach()
  if reach then return reach end
  reach = 0
  for _, drill in pairs(prototypes.get_entity_filtered{{filter = "type", type = "mining-drill"}}) do
    for _, quality in pairs(prototypes.quality) do
      reach = math.max(reach, drill.get_mining_drill_radius(quality) or 0)
    end
  end
  -- some drills mine beside themselves: their centre may be further away
  reach = 2 * reach + 2
  return reach
end

local function has_work(drill)
  local categories = drill.prototype.resource_categories or {}
  for _, resource in pairs(drill.surface.find_entities_filtered{area = drill.mining_area, type = "resource"}) do
    if categories[resource.prototype.resource_category] and (resource.amount > 0 or resource.prototype.infinite_resource) then
      return true
    end
  end
  return false
end

local function passes_fluid(drill)
  local neighbours = 0
  for _, list in pairs(drill.fluidbox_neighbours or {}) do neighbours = neighbours + #list end
  return neighbours >= 2
end

local function wired(drill)
  for _, id in pairs({defines.wire_connector_id.circuit_red, defines.wire_connector_id.circuit_green}) do
    local connector = drill.get_wire_connector(id, false)
    if connector and connector.connection_count > 0 then return true end
  end
  return false
end

--- Marks the drill if it has nothing left to do; true if it did.
function depleted_drills.check(drill)
  if not drill.valid or drill.to_be_deconstructed() or not drill.minable then return false end
  if passes_fluid(drill) or wired(drill) or has_work(drill) then return false end
  return drill.order_deconstruction(drill.force)
end

depleted_drills.events = {
  [defines.events.on_resource_depleted] = function(event)
    local resource = event.entity
    if not (resource and resource.valid) then return end
    local at = resource.position
    for _, drill in pairs(resource.surface.find_entities_filtered{type = "mining-drill", position = at, radius = largest_reach()}) do
      local area = drill.mining_area
      -- the fluid is read now: a drill may lose its pipe connections with its ore
      if at.x >= area.left_top.x and at.x <= area.right_bottom.x and at.y >= area.left_top.y and at.y <= area.right_bottom.y
         and not passes_fluid(drill) then
        storage.drained_drills = storage.drained_drills or {}
        storage.drained_drills[drill.unit_number] = drill
      end
    end
  end,
}

-- The resource is still there during its event: look a little later.
depleted_drills.on_nth_tick = {
  [EVERY] = function()
    if not storage.drained_drills then return end
    local drills = storage.drained_drills
    storage.drained_drills = nil
    for _, drill in pairs(drills) do
      if drill.valid then depleted_drills.check(drill) end
    end
  end,
}

return depleted_drills
