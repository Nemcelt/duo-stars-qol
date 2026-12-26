-- Last data stage, after Duo Stars' own data-final-fixes.

-- Always: inserters already set, by this mod or by Duo Stars before 0.18.0,
-- keep their tiles even with the option off.
for _, inserter in pairs(data.raw.inserter) do
  inserter.allow_custom_vectors = true
end

-- After every mod made its recipes.
if not settings.startup["duo-stars-qol-repair-turret"].value then
  require("prototypes.repair-turret").retire()
end

-- Once the chests have their look.
require("prototypes.merge-chests")

-- After the merged chests, which it covers too.
if settings.startup["duo-stars-qol-walk-between"].value then
  require("prototypes.walk-between").apply()
end
