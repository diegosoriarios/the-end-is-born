-- Building registry. Each entry carries stats + framework metadata:
--   name, role (behavior tag), render (drawer key), category, order (build-bar
--   position), and gates (unlock = milestone id, or age = age id later).
-- role drives sim behavior; render drives drawing. Adding a building with an
-- existing role+render needs no code.
return {
  village_center = { name = "Heart", role = "heart", hp = 500, r = 48, popCap = 6, sacrificeHeal = 40 },

  wall = { name = "Wall", role = "wall", render = "wall", category = "defense", order = 1,
    hp = 300, cost = { wood = 5 } },

  gate = { name = "Gate", role = "gate", render = "gate", category = "defense", order = 2,
    hp = 240, cost = { wood = 8, stone = 4 } },

  arrow_tower = { name = "Arrow Tower", role = "tower", render = "arrow_tower", category = "defense", order = 3,
    range = 170, fireInterval = 0.75, damage = 14, projectileSpeed = 420, hp = 180,
    cost = { wood = 20, stone = 10 }, buildTime = 6, crew = 1 },

  ballista = { name = "Ballista", role = "tower", render = "ballista", category = "defense", order = 4,
    range = 260, fireInterval = 2.2, damage = 60, projectileSpeed = 560, hp = 240,
    cost = { wood = 40, stone = 25 }, buildTime = 10, crew = 2, age = "blood" },

  house = { name = "House", role = "house", render = "house", category = "economy", order = 4,
    hp = 200, cost = { wood = 30 }, buildTime = 8, popCap = 2 },

  altar = { name = "Altar", role = "altar", render = "altar", category = "ritual", order = 5,
    hp = 300, cost = { wood = 60, stone = 40 }, buildTime = 14, age = "blood" },

  school = { name = "School", role = "research", render = "school", category = "research", order = 6,
    hp = 200, cost = { wood = 50, stone = 20 }, buildTime = 10, age = "blood",
    researchSlots = 2, researchTier = 1,
    upgradeTo = { kind = "university", cost = { wood = 120, stone = 80, food = 50 } },
    color = { 0.55, 0.45, 0.72 } },

  university = { name = "University", role = "research", render = "university", category = "research",
    hp = 320, cost = { wood = 120, stone = 80, food = 50 }, buildTime = 14, age = "bones",
    researchSlots = 4, researchTier = 3, buildable = false,
    color = { 0.42, 0.34, 0.62 } },

  -- Farm: destroyable building that becomes a high-yield renewable food node.
  farm = { name = "Farm", role = "farm", render = "farm", category = "economy", order = 7,
    hp = 140, cost = { wood = 25 }, buildTime = 6, age = "blood",
    food = { res = "food", amount = 40, regen = 0.15, r = 9 } },

  -- Graveyard: gathers bones from the dead; raise the dead as undead servants.
  graveyard = { name = "Graveyard", role = "graveyard", render = "graveyard", category = "ritual", order = 8,
    hp = 180, cost = { wood = 40, stone = 30 }, buildTime = 8, age = "bones",
    bonesPerDeath = 5, raiseCost = { bone = 20 } },

  -- Coven: witches brew potions that heal, hex hordes, or ward the village.
  coven = { name = "Coven", role = "coven", render = "coven", category = "occult", order = 9,
    hp = 180, cost = { wood = 90, stone = 40, bone = 20 }, buildTime = 12, age = "bones",
    witchSlots = 2, color = { 0.35, 0.55, 0.38 } },

  -- Black Chapel: cantors pray, generating Faith for late-game occult acts.
  chapel = { name = "Black Chapel", role = "chapel", render = "chapel", category = "occult", order = 10,
    hp = 320, cost = { wood = 140, stone = 100, bone = 40 }, buildTime = 16, age = "chosen",
    prayerSlots = 3, faithRate = 0.25, color = { 0.46, 0.30, 0.56 } },

  -- Prophet's Spire: a prophet can delay the next horde with an omen.
  spire = { name = "Prophet's Spire", role = "prophecy", render = "spire", category = "occult", order = 11,
    hp = 240, cost = { wood = 120, stone = 140, bone = 60 }, buildTime = 16, age = "chosen",
    prophetSlots = 1, forewarnCost = 25, forewarnSeconds = 24, color = { 0.38, 0.34, 0.62 } },

  -- Catacomb: a necromancer raises fallen corpses into undead warriors.
  catacomb = { name = "Necromancer's Catacomb", role = "necro", render = "catacomb", category = "occult", order = 12,
    hp = 260, cost = { wood = 100, stone = 80, bone = 60 }, buildTime = 16, age = "bones",
    necroSlots = 1, warriorCap = 6, warriorCost = { bone = 15, corpse = 1 },
    color = { 0.30, 0.42, 0.30 } },

  barracks = { name = "Barracks", role = "barracks", render = "barracks", category = "military", order = 13,
    hp = 240, cost = { wood = 80, stone = 30 }, buildTime = 10, age = "blood",
    requiresResearch = "brainwash", armyCap = 4,
    trainCost = { food = 25, wood = 15 }, trainTime = 8, color = { 0.52, 0.34, 0.26 },
    upgradeTo = { kind = "war_camp", cost = { wood = 140, stone = 60, food = 40 } } },

  archery = { name = "Archery Range", role = "archery", render = "archery", category = "military", order = 14,
    hp = 200, cost = { wood = 90, stone = 40 }, buildTime = 10, age = "blood",
    requiresResearch = "brainwash", armyCap = 4,
    trainCost = { food = 20, wood = 25 }, trainTime = 10, color = { 0.42, 0.38, 0.24 },
    upgradeTo = { kind = "marksman_range", cost = { wood = 150, stone = 70, food = 40 } } },

  catapult = { name = "Catapult", role = "tower", render = "catapult", category = "military", order = 15,
    range = 320, fireInterval = 4.0, damage = 45, projectileSpeed = 240, splash = 70, hp = 300,
    cost = { wood = 120, stone = 100 }, buildTime = 14, crew = 3, age = "bones",
    color = { 0.48, 0.38, 0.26 } },

  -- Clay Pit: a renewable clay node, like a Farm for food.
  clay_pit = { name = "Clay Pit", role = "claypit", render = "clay_pit", category = "economy", order = 16,
    hp = 160, cost = { wood = 30, stone = 20 }, buildTime = 8, age = "blood",
    node = { kind = "claypit", res = "clay", amount = 60, regen = 0.10, r = 9 },
    color = { 0.48, 0.34, 0.22 } },

  -- Kiln: fires clay golems. Each Kiln supports a local number of constructs.
  kiln = { name = "Kiln", role = "kiln", render = "kiln", category = "military", order = 17,
    hp = 220, cost = { wood = 60, stone = 40, clay = 30 }, buildTime = 12, age = "blood",
    golemSlots = 2,
    golemCost = { clay = 20, stone = 10 }, golemTime = 12,
    firedGolemCost = { clay = 30, stone = 20 }, firedGolemTime = 16,
    firedResearch = "kiln_firing", color = { 0.58, 0.36, 0.22 },
    upgradeTo = { kind = "grand_kiln", cost = { wood = 100, stone = 80, clay = 60 } } },

  -- Clay Idol: a passive Faith trickle, no workers required.
  clay_idol = { name = "Clay Idol", role = "idol", render = "idol", category = "occult", order = 18,
    hp = 120, cost = { clay = 40, stone = 20 }, buildTime = 10, age = "bones",
    faithRate = 0.10, color = { 0.56, 0.42, 0.30 } },

  -- Upgraded military/industry buildings. These are reached through upgradeTo.
  war_camp = { name = "War Camp", role = "barracks", render = "barracks", category = "military",
    hp = 360, cost = { wood = 140, stone = 60, food = 40 }, buildTime = 14, age = "blood",
    armyCap = 6, trainCost = { food = 18, wood = 10 }, trainTime = 6, buildable = false,
    color = { 0.62, 0.30, 0.20 } },

  marksman_range = { name = "Marksman Range", role = "archery", render = "archery", category = "military",
    hp = 300, cost = { wood = 150, stone = 70, food = 40 }, buildTime = 14, age = "blood",
    armyCap = 6, trainCost = { food = 16, wood = 18 }, trainTime = 7, buildable = false,
    color = { 0.36, 0.46, 0.22 } },

  grand_kiln = { name = "Grand Kiln", role = "kiln", render = "kiln", category = "military",
    hp = 320, cost = { wood = 100, stone = 80, clay = 60 }, buildTime = 16, age = "blood",
    golemSlots = 3, golemCost = { clay = 18, stone = 8 }, golemTime = 10,
    firedGolemCost = { clay = 25, stone = 15 }, firedGolemTime = 14, firedResearch = "kiln_firing",
    buildable = false, color = { 0.66, 0.30, 0.16 } },

  grove = { name = "Forester's Grove", role = "grove", render = "grove", category = "economy", order = 19,
    hp = 160, cost = { wood = 35, stone = 15 }, buildTime = 8, age = "blood",
    node = { kind = "tree", res = "wood", amount = 60, regen = 0.10, r = 9 },
    color = { 0.28, 0.44, 0.24 } },

  quarry = { name = "Quarry", role = "quarry", render = "quarry", category = "economy", order = 20,
    hp = 200, cost = { wood = 45, stone = 20 }, buildTime = 10, age = "blood",
    node = { kind = "rock", res = "stone", amount = 55, regen = 0.08, r = 9 },
    color = { 0.48, 0.46, 0.50 } },
}
