-- The jets of the repair turret, one per distance (lib/repair-jet.lua), the
-- splash on the building and the sound. Pictures and sound by
-- tools/make-repair-jet.py.

local repair_jet = require("lib.repair-jet")

local PICTURES = "__duo-stars-qol__/graphics/entity/repair-jet/"

local function splash(size, side)
  return {
    type = "explosion", name = repair_jet.splash(size), flags = {"not-on-map"}, hidden = true,
    height = 0,  -- the game lifts an explosion by one tile otherwise
    animations = {{
      filename = PICTURES .. "splash-" .. size .. ".png", width = side, height = side, frame_count = 24, line_length = 6,
      scale = 0.5, animation_speed = 0.45, draw_as_glow = true,
    }},
  }
end

local function jet(index, range, size)
  local ticks = repair_jet.ARRIVAL
  return {
    type = "stream", name = repair_jet.name(index, size), flags = {"not-on-map"}, hidden = true,
    particle_horizontal_speed = range.reach / ticks,
    particle_horizontal_speed_deviation = range.reach / ticks * 0.02,
    particle_vertical_acceleration = 8 * range.height / (ticks * ticks),
    particle_spawn_interval = 1,
    particle_spawn_timeout = range.pours,
    particle_buffer_size = 40,
    particle_loop_frame_count = 8,
    particle_loop_exit_threshold = 1,
    particle_start_scale = 0.6,
    particle_start_alpha = 0.9,
    target_position_deviation = size == "large" and 0.5 or 0.12,
    particle = {
      filename = PICTURES .. "particle.png", width = 48, height = 48, frame_count = 8, line_length = 8,
      scale = 0.5, animation_speed = 0.5, draw_as_glow = true, priority = "extra-high",
    },
    spine_animation = {
      filename = PICTURES .. "spine.png", width = 64, height = 20, frame_count = 8, line_length = 8,
      scale = 0.5, animation_speed = 0.5, draw_as_glow = true, tint = {r = 0.75, g = 0.75, b = 0.75, a = 0.75},
    },
    shadow = {
      filename = "__base__/graphics/entity/acid-projectile/projectile-shadow.png", width = 28, height = 16,
      frame_count = 33, line_length = 5, shift = {-0.09, 0.395}, priority = "high",
    },
    initial_action = {{
      type = "direct",
      action_delivery = {type = "instant", target_effects = {{type = "create-explosion", entity_name = repair_jet.splash(size)}}},
    }},
  }
end

data:extend({splash("small", 96), splash("large", 208)})
for index, range in ipairs(repair_jet.ranges) do
  for _, size in ipairs(repair_jet.sizes) do data:extend({jet(index, range, size)}) end
end

-- Soft on purpose (owner's taste), and never more than two at once: a base may
-- have dozens of turrets.
data:extend({{
  type = "sound", name = repair_jet.sound, category = "game-effect",
  filename = "__duo-stars-qol__/sound/repair-jet.ogg", volume = 0.25, audible_distance_modifier = 0.5,
  aggregation = {max_count = 2, remove = true, count_already_playing = true},
}})
