-- Walk between buildings: collision boxes stand far enough from the edge of
-- their tiles for a character to pass between two neighbours. Sprites and
-- selection boxes do not change. The idea and the list of building types
-- follow Squeak Through 2 by _CodeGreen (see CREDITS.md); the code is ours.
--
-- Walls and gates are left out on purpose: a defence line stays closed.

local walk = {}

-- A character is 0.4 tiles wide: two neighbours leave 2 x 0.21 = 0.42.
-- An inserter drops 0.2 past the centre of a tile, so a 1x1 chest must keep a
-- box wider than that (here 0.29).
local INSET = 0.21

-- Largest half size of what stands in long lines or has no grid.
local HALF_MAX = {["pipe"] = 0.1, ["pipe-to-ground"] = 0.1, ["infinity-pipe"] = 0.1, ["tree"] = 0.2}

local TYPES = {
  -- storage
  "container", "infinity-container", "linked-container", "logistic-container", "proxy-container", "temporary-container",
  -- circuits
  "arithmetic-combinator", "constant-combinator", "decider-combinator", "selector-combinator", "display-panel", "lamp",
  "power-switch", "programmable-speaker",
  -- production
  "agricultural-tower", "assembling-machine", "beacon", "furnace", "lab", "mining-drill", "rocket-silo",
  -- fluids and heat
  "heat-interface", "heat-pipe", "infinity-pipe", "offshore-pump", "pipe", "pipe-to-ground", "pump", "storage-tank", "valve",
  -- power
  "accumulator", "boiler", "burner-generator", "electric-energy-interface", "electric-pole", "fusion-generator",
  "fusion-reactor", "generator", "lightning-attractor", "reactor", "solar-panel",
  -- defence (not walls and gates)
  "ammo-turret", "artillery-turret", "electric-turret", "fluid-turret",
  -- logistics
  "cargo-landing-pad", "inserter", "radar", "roboport", "train-stop",
  -- nature
  "tree",
}

-- Mods that do the same: leave them the work.
local SAME = {"squeak-through-2", "Squeak Through"}

local function has_flag(prototype, flag)
  for _, value in pairs(prototype.flags or {}) do
    if value == flag then return true end
  end
  return false
end

-- Distance of an edge to the centre, once moved in. Tile edges are every half
-- tile from the centre of a building.
local function moved(edge, half_max)
  local distance = math.abs(edge)
  local new = math.min(distance, math.ceil(distance * 2) / 2 - INSET, half_max or math.huge)
  -- never past the centre, nor a box that grows
  if new <= 0 then return edge end
  return edge < 0 and -new or new
end

local function tiles(from, to) return math.ceil(to - from) end

--- The box of `prototype` once moved in, or nil when it does not change.
local function squeezed(prototype)
  local box = prototype.collision_box
  if not box then return nil end
  local lt, rb = box[1] or box.left_top, box[2] or box.right_bottom
  local x0, y0, x1, y1 = lt.x or lt[1], lt.y or lt[2], rb.x or rb[1], rb.y or rb[2]
  local half_max = HALF_MAX[prototype.type]
  local nx0, ny0, nx1, ny1 = moved(x0, half_max), moved(y0, half_max), moved(x1, half_max), moved(y1, half_max)
  -- The game reads the size in tiles from the box: it must stay the same.
  if prototype.type ~= "tree" and (tiles(nx0, nx1) ~= tiles(x0, x1) or tiles(ny0, ny1) ~= tiles(y0, y1)) then return nil end
  if nx0 == x0 and ny0 == y0 and nx1 == x1 and ny1 == y1 then return nil end
  return {{nx0, ny0}, {nx1, ny1}}
end

function walk.apply()
  for _, name in pairs(SAME) do
    if mods[name] then
      log("duo-stars-qol: walking between buildings is left to " .. name)
      return
    end
  end
  for _, prototype_type in pairs(TYPES) do
    for _, prototype in pairs(data.raw[prototype_type] or {}) do
      local tree = prototype_type == "tree"
      if tree or not has_flag(prototype, "placeable-off-grid") then
        local box = squeezed(prototype)
        if box then
          -- the map keeps generating as many trees as before
          if tree and not prototype.map_generator_bounding_box then
            prototype.map_generator_bounding_box = prototype.collision_box
          end
          prototype.collision_box = box
        end
      end
    end
  end
end

return walk
