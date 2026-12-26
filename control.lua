local events = require("__duo-stars__.lib.events")
local adjustable_inserter = require("scripts.adjustable-inserter")
local merge_chests = require("scripts.merge-chests")

local function on(option) return settings.startup["duo-stars-qol-" .. option].value end

local modules = {merge_chests}
if on("adjustable-inserters") then
  table.insert(modules, adjustable_inserter)
else
  -- The option was just turned off: a panel left open in the save goes away.
  table.insert(modules, {on_configuration_changed = adjustable_inserter.close_all})
end
events.register(modules)

-- For other mods and for tools/selftest.
remote.add_interface("duo-stars-qol", {
  --- Merges the chests among `entities` as the merge tool does (returns how
  --- many merged chests were made); splits a merged chest (returns its chests).
  merge_chests = function(entities) return merge_chests.merge(entities) end,
  split_chest = function(entity) return merge_chests.split(entity) end,
  --- The tiles of an inserter, and setting one as the panel does (returns ok,
  --- reason, research).
  inserter_read = function(entity) return adjustable_inserter.read(entity) end,
  inserter_set = function(entity, kind, a, b) return adjustable_inserter.set(entity, kind, a, b) end,
})
