-- Enemy roster. `color` drives the runtime sprite generator (base, rim, shine).
-- Optional per-kind knobs: wallDamageMul (melee damage vs walls/buildings),
-- range + projectileSpeed (ranged siege behavior), boss (milestone waves).
return {
  grunt = {
    name = "Grunt", hp = 30, speed = 42, r = 7, damage = 5, attackInterval = 1.0,
    color = { { 0.82, 0.20, 0.24 }, { 0.45, 0.08, 0.12 }, { 1, 0.55, 0.55 } },
  },
  runner = {
    name = "Runner", hp = 14, speed = 88, r = 5, damage = 3, attackInterval = 0.8,
    color = { { 0.93, 0.62, 0.18 }, { 0.55, 0.30, 0.06 }, { 1, 0.85, 0.55 } },
  },
  brute = {
    name = "Brute", hp = 150, speed = 26, r = 11, damage = 25, attackInterval = 1.6,
    wallDamageMul = 3,
    color = { { 0.45, 0.16, 0.50 }, { 0.22, 0.05, 0.26 }, { 0.85, 0.55, 0.90 } },
  },
  spitter = {
    name = "Spitter", hp = 40, speed = 34, r = 7, damage = 10, attackInterval = 2.2,
    range = 150, projectileSpeed = 240,
    color = { { 0.35, 0.65, 0.25 }, { 0.14, 0.32, 0.10 }, { 0.75, 1, 0.6 } },
  },
  sapper = {
    name = "Sapper", hp = 55, speed = 52, r = 7, damage = 6, attackInterval = 1.1,
    wallDamageMul = 12, structureSeek = true, structureRange = 150,
    explodeRadius = 60, explodeDamage = 70,
    color = { { 0.78, 0.38, 0.14 }, { 0.40, 0.16, 0.06 }, { 1.0, 0.72, 0.32 } },
  },
  summoner = {
    name = "Summoner", hp = 110, speed = 24, r = 9, damage = 8, attackInterval = 1.6,
    summonInterval = 10, summonKind = "grunt", summonCount = 2, summonLimit = 3,
    color = { { 0.48, 0.28, 0.66 }, { 0.20, 0.08, 0.30 }, { 0.88, 0.65, 1.0 } },
  },
  shieldbearer = {
    name = "Shieldbearer", hp = 200, speed = 20, r = 11, damage = 14, attackInterval = 1.6,
    wallDamageMul = 2, armor = 0.55,
    color = { { 0.40, 0.44, 0.58 }, { 0.16, 0.18, 0.26 }, { 0.76, 0.82, 1.0 } },
  },
  wraith = {
    name = "Wraith", hp = 70, speed = 46, r = 7, damage = 7, attackInterval = 1.2,
    flying = true,
    color = { { 0.48, 0.62, 0.82 }, { 0.16, 0.24, 0.38 }, { 0.82, 0.95, 1.0 } },
  },
  shaman = {
    name = "Shaman", hp = 80, speed = 30, r = 7, damage = 6, attackInterval = 2.0,
    healInterval = 4, healRadius = 120, healAmount = 18,
    color = { { 0.32, 0.66, 0.48 }, { 0.10, 0.28, 0.18 }, { 0.70, 1.0, 0.74 } },
  },
  behemoth = {
    name = "Behemoth", hp = 1800, speed = 16, r = 18, damage = 60, attackInterval = 2.0,
    wallDamageMul = 8, boss = true,
    color = { { 0.16, 0.10, 0.18 }, { 0.55, 0.08, 0.14 }, { 0.7, 0.3, 0.4 } },
  },
}
