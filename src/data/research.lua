-- Research catalog. Projects are run at a research building (School /
-- University); a servant is assigned per researcher slot and they walk there
-- and add progress. `time` is in researcher-seconds (N researchers finish in
-- time/N). `effect` feeds the Stats modifier channels.
return {
  brainwash = { name = "Light Brainwash", desc = "Unlock Barracks and Archery Range", age = "blood", tier = 1,
    cost = { food = 40, wood = 40 }, time = 24, effect = {} },

  rammed_earth = { name = "Rammed Earth", desc = "+25% wall hp", age = "blood", tier = 1,
    cost = { clay = 30, wood = 20 }, time = 24, effect = { wallHp = 0.25 } },

  kiln_firing = { name = "Kiln Firing", desc = "Unlock Fired Golems at the Kiln", age = "bones", tier = 1,
    cost = { clay = 60, stone = 30 }, time = 30, effect = { golemDamage = 0.15 } },

  sharp_bolts = { name = "Sharpened Bolts", desc = "+15% tower damage", age = "blood", tier = 1,
    cost = { wood = 40 }, time = 20, effect = { towerDamage = 0.15 } },

  swords = { name = "Forge Swords", desc = "Servants fight back", age = "blood", tier = 1,
    cost = { wood = 45, stone = 15 }, time = 24, effect = { villagerDamage = 1.0 } },

  shields = { name = "Beat Shields", desc = "Servants take less damage", age = "blood", tier = 1,
    cost = { wood = 35, stone = 30 }, time = 24, effect = { villagerArmor = 0.4 } },

  cursed_foundations = { name = "Cursed Foundations", desc = "+25% wall hp", age = "bones", tier = 2,
    cost = { stone = 80 }, time = 30, effect = { wallHp = 0.25 } },

  swift_hands = { name = "Swift Hands", desc = "+20% gather speed", age = "bones", tier = 2,
    cost = { wood = 60 }, time = 28, effect = { gatherSpeed = 0.2 } },

  bloody_rites = { name = "Bloody Rites", desc = "+25% tower damage", age = "chosen", tier = 3,
    cost = { wood = 100, stone = 60 }, time = 40, effect = { towerDamage = 0.25 } },

  witchcraft = { name = "Witchcraft", desc = "+50% coven brewing speed", age = "chosen", tier = 3,
    cost = { wood = 80, bone = 40 }, time = 36, effect = { brewSpeed = 0.5 } },

  liturgy = { name = "Dark Liturgy", desc = "+30% Faith from cantors", age = "chosen", tier = 3,
    cost = { stone = 90, bone = 30 }, time = 36, effect = { faithRate = 0.3 } },

  bone_legion = { name = "Bone Legion", desc = "+2 undead warrior cap", age = "bones", tier = 2,
    cost = { bone = 60 }, time = 32, effect = { warriorCap = 2 } },

  grave_might = { name = "Grave Might", desc = "+25% undead warrior damage", age = "chosen", tier = 3,
    cost = { bone = 80, stone = 40 }, time = 36, effect = { undeadDamage = 0.25 } },

  sword_drills = { name = "Sword Drills", desc = "+25% swordsman damage", age = "blood", tier = 1,
    cost = { wood = 50, stone = 15 }, time = 24, effect = { swordDamage = 0.25 } },

  fletching = { name = "Fletching", desc = "+25% archer damage", age = "blood", tier = 1,
    cost = { wood = 45 }, time = 24, effect = { archerDamage = 0.25 } },

  siege_engines = { name = "Siege Engines", desc = "+25% catapult damage", age = "bones", tier = 2,
    cost = { wood = 90, stone = 70 }, time = 36, effect = { catapultDamage = 0.25 } },

  -- Doctrine branches. The two projects in a pair are mutually exclusive.
  shock_tactics = { name = "Shock Tactics", desc = "Swordsmen +35% damage; archers -10%",
    age = "blood", tier = 1, requires = { "sword_drills" }, excludes = { "volley_tactics" },
    cost = { wood = 60, stone = 30 }, time = 30, effect = { swordDamage = 0.35, archerDamage = -0.10 } },

  volley_tactics = { name = "Volley Tactics", desc = "Archers +35% damage; swordsmen -10%",
    age = "blood", tier = 1, requires = { "fletching" }, excludes = { "shock_tactics" },
    cost = { wood = 55, stone = 25 }, time = 30, effect = { archerDamage = 0.35, swordDamage = -0.10 } },

  blood_pact = { name = "Blood Pact", desc = "Faith +40%, servants +20% damage",
    age = "chosen", tier = 3, requires = { "bloody_rites" }, excludes = { "bone_covenant" },
    cost = { wood = 120, bone = 40 }, time = 42, effect = { faithRate = 0.40, villagerDamage = 0.20 } },

  bone_covenant = { name = "Bone Covenant", desc = "Undead +40% damage; +2 warrior cap",
    age = "chosen", tier = 3, requires = { "grave_might" }, excludes = { "blood_pact" },
    cost = { bone = 100, stone = 50 }, time = 42, effect = { undeadDamage = 0.40, warriorCap = 2 } },
}
