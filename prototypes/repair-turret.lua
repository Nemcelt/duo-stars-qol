-- Repair turret: repairs nearby buildings with repair packs
-- (scripts/repair-turret.lua). Tier 1 is made here, tiers 2 to 6 and their
-- researches by Duo Stars' tier generator. The images are still in Duo Stars,
-- with the paint of each tier.
--
-- With the option off, retire() hides its recipes and researches; turrets
-- already built stay and still repair.

local repair_turret = {}

local PREFIX = "duo-stars-repair-turret-"

function repair_turret.create()
  local graphics = DuoStars.graphics
  local repair_tint = {r = 0.55, g = 1.00, b = 0.60, a = 1}

  -- A small roboport drawn as a lattice tower: its single material slot holds
  -- repair packs, and it extends the construction area like a roboport.

  local repair = table.deepcopy(data.raw.roboport.roboport)
  repair.name = "duo-stars-repair-turret-1"
  repair.icon = nil
  repair.icons = graphics.icon("duo-stars-repair-turret")
  repair.minable.result = repair.name
  repair.fast_replaceable_group = "duo-stars-repair-turret"
  repair.next_upgrade = nil
  repair.max_health = 400
  repair.collision_box = {{-0.9, -0.9}, {0.9, 0.9}}
  repair.selection_box = {{-1, -1}, {1, 1}}
  repair.robot_slots_count = 0
  repair.material_slots_count = 1
  repair.logistics_radius = 2
  -- Links to other turrets and roboports up to 50 tiles away, 25 more per tier.
  repair.logistics_connection_distance = 50
  repair.construction_radius = 50  -- as far as the links, so linked turrets leave no gap; 10 more per tier
  repair.charging_offsets = {}
  repair.charging_station_count = 0
  repair.surface_conditions = nil
  -- No robot charges here: a small reserve, not the roboport's 100 MJ at 5 MW,
  -- which drained a young power grid each time a turret was placed.
  repair.energy_source.buffer_capacity = "2MJ"
  repair.energy_source.input_flow_limit = "200kW"
  repair.recharge_minimum = "500kJ"
  repair.drawing_box_vertical_extension = 2.5

  -- Shifts put the tower's ground centre on the entity (64 px per tile at
  -- scale 0.5, canvases from make-graphics.py).
  local tower_dir = graphics.path("entity/repair-turret/")
  local empty = {filename = tower_dir .. "empty.png", size = 1, frame_count = 1}
  repair.base = {layers = {
    {filename = tower_dir .. "repair-tower.png", width = 192, height = 352, shift = {0.1875, -1.625}, scale = 0.5},
    {filename = tower_dir .. "repair-tower-shadow.png", width = 448, height = 224, shift = {2, -0.25}, scale = 0.5,
      draw_as_shadow = true},
  }}
  repair.base_patch = empty
  repair.base_animation = {
    filename = tower_dir .. "repair-tower-glow.png", width = 48, height = 48, frame_count = 8, animation_speed = 0.25,
    shift = {0, -3.36}, scale = 0.5, draw_as_glow = true, blend_mode = "additive",
  }
  repair.door_animation_up = empty
  repair.door_animation_down = empty
  repair.frozen_patch = nil
  repair.corpse = "medium-remnants"  -- not the roboport wreck
  repair.water_reflection = nil

  local beam = table.deepcopy(data.raw.beam["laser-beam"])
  beam.name = "duo-stars-repair-beam"
  beam.action = nil
  graphics.tint_sprites(beam, repair_tint)

  data:extend({
    repair, beam,
    {
      type = "item", name = repair.name, icons = table.deepcopy(repair.icons),
      subgroup = "logistic-network", order = "c[signal]-z[duo-stars-repair]", place_result = repair.name, stack_size = 20,
    },
    {
      type = "recipe", name = repair.name, enabled = false, energy_required = 10,
      ingredients = {
        {type = "item", name = "steel-plate", amount = 10},
        {type = "item", name = "advanced-circuit", amount = 10},
        {type = "item", name = "repair-pack", amount = 10},
        {type = "item", name = "duo-stars-solder", amount = 10},
      },
      results = {{type = "item", name = repair.name, amount = 1}},
    },
    {
      type = "technology",
      name = "duo-stars-repair-turret",
      icons = table.deepcopy(repair.icons),
      effects = {{type = "unlock-recipe", recipe = repair.name}},
      prerequisites = {"construction-robotics", "duo-stars-solder"},
      unit = {count = 200, time = 30, ingredients = {
        {"automation-science-pack", 1}, {"logistic-science-pack", 1}, {"chemical-science-pack", 1},
      }},
    },
  })

  DuoStars.generate_tiers({
    {
      id = "repair-turret", group = "repair-turret", trade = "defense", size = "medium", type = "roboport",
      chain = {"duo-stars-repair-turret-1"}, min_science = 3,
      stats = function(proto, base, tier)
        proto.construction_radius = base.construction_radius + 10 * (tier - 1)
        proto.logistics_connection_distance = base.logistics_connection_distance + 25 * (tier - 1)
        DuoStars.tier_stats.scale_health(proto, base, tier)
      end,
    },
  })
end

--- Hides every recipe that makes a repair turret (other mods' too) and every
--- research that unlocks nothing else.
function repair_turret.retire()
  local retired = {}
  for name, recipe in pairs(data.raw.recipe) do
    for _, result in pairs(recipe.results or {}) do
      if string.sub(result.name or "", 1, #PREFIX) == PREFIX and not string.find(name, "%-recycling$") then retired[name] = true end
    end
  end
  for name in pairs(retired) do
    data.raw.recipe[name].hidden = true
    data.raw.recipe[name].enabled = false
  end
  for _, technology in pairs(data.raw.technology) do
    local ours, others = 0, 0
    for _, effect in pairs(technology.effects or {}) do
      if effect.type == "unlock-recipe" and retired[effect.recipe] then ours = ours + 1 else others = others + 1 end
    end
    if ours > 0 and others == 0 then
      technology.hidden = true
      technology.enabled = false
    end
  end
end

return repair_turret
