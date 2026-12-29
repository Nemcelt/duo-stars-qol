-- The jet a repair turret shoots at the building it repairs (owner's choice,
-- 2026-12-29). The turret may stand a few tiles away or, at tier 6, 140 tiles
-- (the corner of its square): the game gives a jet one speed, so there is one
-- jet per distance, the far ones faster. Every jet lands within ARRIVAL ticks,
-- and the far ones are shorter: a spurt that flies by, not a line across the base.

local repair_jet = {}

repair_jet.ARRIVAL = 40
-- Up to how many tiles, how high it curves, how many ticks it pours.
repair_jet.ranges = {
  {reach = 12, height = 1.5, pours = 24},
  {reach = 25, height = 2.5, pours = 18},
  {reach = 50, height = 4, pours = 13},
  {reach = 90, height = 5.5, pours = 10},
  {reach = 150, height = 7, pours = 8},
}
repair_jet.sizes = {"small", "large"}
repair_jet.sound = "duo-stars-repair-jet"
repair_jet.source = {0, -3.36}  -- the emitter on top of the tower

function repair_jet.name(index, size)
  return "duo-stars-repair-jet-" .. index .. "-" .. size
end

function repair_jet.splash(size)
  return "duo-stars-repair-splash-" .. size
end

--- The jet for a distance in tiles and the width of the building.
function repair_jet.pick(distance, width)
  local size = width > 1.5 and "large" or "small"
  for index, range in ipairs(repair_jet.ranges) do
    if distance <= range.reach then return repair_jet.name(index, size) end
  end
  return repair_jet.name(#repair_jet.ranges, size)
end

return repair_jet
