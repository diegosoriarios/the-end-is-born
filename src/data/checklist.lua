-- The Antichrist checklist. Ordered chain: an entry becomes visible only once
-- every id in `requires` is complete. `age` groups customs into an Age (its
-- objectives); `unlocks` are display hints. `progress(S)` is optional and
-- returns current, max for the HUD.
local Buildings = require("src.sim.buildings")

return {
  {
    id = "first_union", age = "whispers",
    name = "The first union",
    desc = "Bind a couple to a house",
    condition = function(S) return S.villagers.coupleCount() >= 1 end,
    progress = function(S) return math.min(S.villagers.coupleCount(), 1), 1 end,
  },
  {
    id = "prove_flock", age = "whispers",
    name = "Prove the flock",
    desc = "Survive the first horde",
    condition = function(S) return S.waves.hordesSurvived >= 1 end,
    progress = function(S) return math.min(S.waves.hordesSurvived, 1), 1 end,
  },
  {
    id = "flock_grows", age = "whispers",
    name = "The flock grows",
    desc = "Grow the village to 8 servants",
    condition = function(S) return S.villagers.population() >= 8 end,
    progress = function(S) return math.min(S.villagers.population(), 8), 8 end,
  },
  {
    id = "raise_altar", age = "blood",
    name = "Raise the Altar",
    desc = "Build the Altar",
    requires = { "flock_grows" },
    condition = function() return Buildings.hasBuilt("altar") end,
  },
  {
    id = "first_rite", age = "blood",
    name = "The first rite",
    desc = "Perform an Altar rite",
    requires = { "raise_altar" },
    condition = function(S) return (S.checklist.rites or 0) >= 1 end,
    progress = function(S) return math.min(S.checklist.rites or 0, 1), 1 end,
  },
  {
    id = "first_company", age = "blood",
    name = "The first company",
    desc = "Train 3 brainwashed swordsmen at a Barracks",
    requires = { "raise_altar" },
    condition = function(S) return S.villagers.countArmy("sword") >= 3 end,
    progress = function(S) return math.min(S.villagers.countArmy("sword"), 3), 3 end,
  },
  {
    id = "first_blood", age = "blood",
    name = "First blood",
    desc = "Let 10 servants die",
    requires = { "raise_altar" },
    condition = function(S) return S.villagers.deaths >= 10 end,
    progress = function(S) return math.min(S.villagers.deaths, 10), 10 end,
  },
  {
    id = "harvest_burns", age = "blood",
    name = "The harvest burns",
    desc = "Burn 50 food at the Altar",
    requires = { "first_blood" },
    condition = function(S) return S.checklist.burns >= 1 end,
  },
  {
    id = "blood_soil", age = "bones",
    name = "Blood for the soil",
    desc = "Sacrifice 3 servants at the Altar",
    requires = { "harvest_burns" },
    condition = function(S) return S.checklist.sacrifices >= 3 end,
    progress = function(S) return math.min(S.checklist.sacrifices, 3), 3 end,
  },
  {
    id = "coven_gathers", age = "bones",
    name = "A coven gathers",
    desc = "Build a Coven and employ 2 witches",
    requires = { "blood_soil" },
    condition = function(S)
      return Buildings.hasBuilt("coven") and S.villagers.jobCount("witch") >= 2
    end,
    progress = function(S) return math.min(S.villagers.jobCount("witch"), 2), 2 end,
  },
  {
    id = "dead_serve", age = "bones",
    name = "The dead serve",
    desc = "Build a Catacomb and employ a necromancer",
    requires = { "blood_soil" },
    condition = function(S)
      return Buildings.hasBuilt("catacomb") and S.villagers.jobCount("necro") >= 1
    end,
  },
  {
    id = "horde_sated", age = "bones",
    name = "The horde is sated",
    desc = "Survive the year-5 horde",
    requires = { "blood_soil" },
    condition = function(S) return S.waves.hordesSurvived >= 5 end,
    progress = function(S) return math.min(S.waves.hordesSurvived, 5), 5 end,
  },
  {
    id = "bone_legion_custom", age = "chosen",
    name = "A legion of bone",
    desc = "Field 4 undead warriors at once",
    requires = { "dead_serve" },
    condition = function(S) return S.villagers.countWarriors() >= 4 end,
    progress = function(S) return math.min(S.villagers.countWarriors(), 4), 4 end,
  },
  {
    id = "chapel_sings", age = "chosen",
    name = "The chapel sings",
    desc = "Raise 100 Faith in the Black Chapel",
    requires = { "horde_sated" },
    condition = function(S) return (S.stock.faith or 0) >= 100 end,
    progress = function(S) return math.min(S.stock.faith or 0, 100), 100 end,
  },
  {
    id = "prophet_speaks", age = "chosen",
    name = "The prophet speaks",
    desc = "Use an omen at the Prophet's Spire",
    requires = { "chapel_sings" },
    condition = function(S) return S.occult and S.occult.omens >= 1 end,
  },
  {
    id = "arrow_volley", age = "chosen",
    name = "A volley of arrows",
    desc = "Train 3 brainwashed archers at an Archery Range",
    requires = { "first_company" },
    condition = function(S) return S.villagers.countArmy("archer") >= 3 end,
    progress = function(S) return math.min(S.villagers.countArmy("archer"), 3), 3 end,
  },
  {
    id = "fields_red", age = "chosen",
    name = "The fields run red",
    desc = "Let 50 servants die",
    requires = { "horde_sated" },
    condition = function(S) return S.villagers.deaths >= 50 end,
    progress = function(S) return math.min(S.villagers.deaths, 50), 50 end,
  },
  {
    id = "stars_right", age = "chosen",
    name = "The stars are right",
    desc = "Survive the year-6 horde",
    requires = { "fields_red" },
    condition = function(S) return S.waves.hordesSurvived >= 6 end,
    progress = function(S) return math.min(S.waves.hordesSurvived, 6), 6 end,
  },
  {
    id = "vessel_quickens", age = "end",
    name = "The vessel quickens",
    desc = "Conceive the Antichrist",
    requires = { "stars_right" },
    condition = function(S) return S.villagers.conceived end,
  },
}
