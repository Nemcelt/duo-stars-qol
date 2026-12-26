-- One checkbox per feature (owner's rule). Unticking a feature never removes
-- what is already built. The control stage reads them too (control.lua).

local function checkbox(name, order)
  return {type = "bool-setting", name = "duo-stars-qol-" .. name, setting_type = "startup", default_value = true, order = order}
end

data:extend({
  checkbox("walk-between", "a"),
  checkbox("merge-chests", "b"),
  checkbox("adjustable-inserters", "c"),
})
