local buildingData = require("src.data.buildings")
local Buildings = require("src.sim.buildings")
local Enemies = require("src.sim.enemies")
local enemyData = require("src.data.enemies")
local Particles = require("src.fx.particles")
local Audio = require("src.audio.audio")
local Stats = require("src.sim.stats")

local Towers = { shots = 0 }

function Towers.clear()
  Towers.shots = 0
end

function Towers.canPlace(gx, gy, village)
  return Buildings.canPlace(gx, gy, village)
end

-- Instant-build helper for test harnesses (skips cost + construction).
function Towers.place(gx, gy, kind)
  return Buildings.place(gx, gy, kind or "arrow_tower", true)
end

local probeBest, probeBestD, probeTargetD = 0, math.huge, math.huge
local probeX, probeY = 0, 0
local probeMode = "nearest"
local function probeCallback(j)
  if Enemies.hp[j] > 0 then
    local dx = probeX - Enemies.x[j]
    local dy = probeY - Enemies.y[j]
    local d2 = dx * dx + dy * dy
    local score = d2
    if probeMode == "strongest" then
      score = -Enemies.hp[j]
    elseif probeMode == "lowest" then
      score = Enemies.hp[j]
    elseif probeMode == "boss" then
      local d = enemyData[Enemies.KINDS[Enemies.kind[j]]]
      score = (d and d.boss) and d2 or (1e12 + d2)
    end
    if score < probeBestD then
      probeBestD = score
      probeBest = j
      probeTargetD = d2
    end
  end
end

function Towers.update(dt, hash, projectiles)
  local B = Buildings
  local E = Enemies
  for i = 1, B.n do
    if B.isTower[i] and B.built[i] and B.crewCount[i] >= B.maxCrew[i] then
      B.cd[i] = B.cd[i] - dt
      if B.cd[i] <= 0 then
        local d = buildingData[B.kind[i]]
        probeBest = 0
        probeBestD = math.huge
        probeTargetD = math.huge
        probeX = B.x[i]
        probeY = B.y[i]
        probeMode = B.targetMode[i] or "nearest"
        hash:queryCircle(B.x[i], B.y[i], d.range, probeCallback)
        local j = probeBest
        if j > 0 then
          B.cd[i] = d.fireInterval / Stats.value("towerRate")
          Towers.shots = Towers.shots + 1
          Particles.muzzle(B.x[i], B.y[i], E.x[j] - B.x[i], E.y[j] - B.y[i], "spark")
          Audio.play(B.kind[i] == "ballista" and "ballista" or "shoot")
          local flight = math.sqrt(probeTargetD) / d.projectileSpeed
          local damage = d.damage * Stats.value("towerDamage")
          if d.splash then damage = damage * Stats.value("catapultDamage") end
          projectiles.spawn(B.x[i], B.y[i],
            E.x[j] + E.hx[j] * E.speed[j] * flight,
            E.y[j] + E.hy[j] * E.speed[j] * flight,
            d.projectileSpeed, damage, d.splash, d.splash and "splash" or "projectile")
        end
      end
    end
  end
end

return Towers
