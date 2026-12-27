-- One checkbox per feature (owner's rule). Unticking a feature never removes
-- what is already built. All of them are startup settings (owner's choice).

local function checkbox(name, order)
  return {type = "bool-setting", name = "duo-stars-qol-" .. name, setting_type = "startup", default_value = true, order = order}
end

data:extend({
  checkbox("walk-between", "a"),
  checkbox("merge-chests", "b"),
  checkbox("adjustable-inserters", "c"),
  checkbox("repair-turret", "d"),
  checkbox("inventory-repair", "e"),
  checkbox("long-reach", "f"),
  checkbox("large-inventory", "g"),
})
