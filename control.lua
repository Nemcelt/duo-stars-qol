local events = require("__duo-stars__.lib.events")
local adjustable_inserter = require("scripts.adjustable-inserter")
local merge_chests = require("scripts.merge-chests")
local repair_damage = require("scripts.repair-damage")
local repair_turret = require("scripts.repair-turret")
local repair_robots = require("scripts.repair-robots")
local inventory_repair = require("scripts.inventory-repair")

local function on(option) return settings.startup["duo-stars-qol-" .. option].value end

-- The repair turret works with its option off too, for those already built.
local modules = {merge_chests, repair_turret, repair_robots}
if on("adjustable-inserters") then
  table.insert(modules, adjustable_inserter)
else
  -- The option was just turned off: a panel left open in the save goes away.
  table.insert(modules, {on_configuration_changed = adjustable_inserter.close_all})
end
-- The mod Inventory Repair does the same: it keeps the work.
if on("inventory-repair") and not script.active_mods["inventory-repair"] then table.insert(modules, inventory_repair) end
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
  --- Finds the repair turrets no build event told about (returns how many are
  --- tracked); those the alert is about; raises it for a player.
  repair_rescan = function()
    repair_turret.rescan()
    return table_size(storage.repair_turrets or {})
  end,
  --- The packs of a turret and of its network, and the label that tells them.
  repair_packs = function(turret) return repair_turret.packs(turret) end,
  repair_label = function(turret) return repair_turret.label(turret).valid end,
  repair_out_of_packs = function() return repair_turret.out_of_packs() end,
  --- What a building lost, hidden from the game or not, and how many buildings
  --- have hidden damage.
  repair_missing = function(entity) return repair_damage.missing(entity) end,
  repair_hidden = function() return table_size(repair_damage.records()) end,
  --- One repair pass on the main inventory of a character or player: nil when
  --- nothing is left to do, "working" or "repaired".
  inventory_repair_pass = function(owner) return inventory_repair.pass(owner.get_main_inventory()) end,
  repair_alert = function(player, turret) repair_turret.alert(player, turret) end,
})
