-- Researches for the characters: a longer reach and a larger inventory, each
-- with its checkbox. They add up with the mission rewards of Duo Stars.
--
-- Reach: 10 tiles at first, +80 here, +30 from the missions (owner's choice:
-- about 120). Building, opening, mining and dropping always go as far
-- (owner's rule), so each level adds the same to all four.
--
-- With an option off its researches are hidden, not removed: those already
-- done keep their effect, and ticking it again finds them researched.

local util = require("util")
local ICONS = "__duo-stars-qol__/graphics/technology/"

local RED, GREEN, BLUE = "automation-science-pack", "logistic-science-pack", "chemical-science-pack"
local PURPLE, YELLOW, WHITE = "production-science-pack", "utility-science-pack", "space-science-pack"

local LINES = {
  {
    option = "long-reach", icons = util.technology_icon_constant_range, order = "c-k-n",
    effects = function(tiles)
      local effects = {{type = "nothing", icon = ICONS .. "long-reach.png", icon_size = 256,
                        effect_description = {"duo-stars-gui.long-reach-effect", tostring(tiles)}}}
      for _, kind in pairs({"build", "reach", "resource-reach", "item-drop"}) do
        table.insert(effects, {type = "character-" .. kind .. "-distance", modifier = tiles, hidden = true})
      end
      return effects
    end,
    levels = {
      {add = 10, packs = {RED, GREEN}, after = {GREEN}, count = 100, time = 30},
      {add = 15, packs = {RED, GREEN, BLUE}, after = {BLUE}, count = 200, time = 30},
      {add = 25, packs = {RED, GREEN, BLUE, YELLOW}, after = {YELLOW}, count = 300, time = 45},
      {add = 30, packs = {RED, GREEN, BLUE, YELLOW, WHITE}, after = {WHITE}, count = 500, time = 60},
    },
  },
  {
    option = "large-inventory", icons = util.technology_icon_constant_capacity, order = "c-k-m",
    effects = function(slots) return {{type = "character-inventory-slots-bonus", modifier = slots}} end,
    levels = {
      {add = 10, packs = {RED, GREEN, BLUE}, after = {"toolbelt", BLUE}, count = 150, time = 30},
      {add = 10, packs = {RED, GREEN, BLUE, PURPLE}, after = {PURPLE}, count = 300, time = 45},
      {add = 10, packs = {RED, GREEN, BLUE, PURPLE, WHITE}, after = {WHITE}, count = 500, time = 60},
    },
  },
}

for _, line in pairs(LINES) do
  local enabled = settings.startup["duo-stars-qol-" .. line.option].value
  for level, rule in ipairs(line.levels) do
    local ingredients, prerequisites = {}, {}
    for _, pack in pairs(rule.packs) do table.insert(ingredients, {pack, 1}) end
    if level > 1 then table.insert(prerequisites, "duo-stars-" .. line.option .. "-" .. (level - 1)) end
    for _, name in pairs(rule.after) do
      if data.raw.technology[name] then table.insert(prerequisites, name) end
    end
    data:extend{{
      type = "technology",
      name = "duo-stars-" .. line.option .. "-" .. level,
      icons = line.icons(ICONS .. line.option .. ".png"),
      effects = line.effects(rule.add),
      prerequisites = prerequisites,
      unit = {count = rule.count, time = rule.time, ingredients = ingredients},
      upgrade = true,
      order = line.order .. "-" .. level,
      hidden = not enabled,
      enabled = enabled,
    }}
  end
end
