local buildingData = require("src.data.buildings")
local potionData = require("src.data.potions")
local Buildings = require("src.sim.buildings")
local Villagers = require("src.sim.villagers")
local Walls = require("src.sim.walls")
local Stats = require("src.sim.stats")
local Checklist = require("src.sim.checklist")
local Audio = require("src.audio.audio")

local WITCH_RATE = 0.12
local BREW_TIME = 24
local MAX_CHARGES = 3

local Occult = {
  charges = 0,
  brewProgress = 0,
  omens = 0,
  forewarnYear = 0,
}

function Occult.reset()
  Occult.charges = 0
  Occult.brewProgress = 0
  Occult.omens = 0
  Occult.forewarnYear = 0
end

function Occult.snapshot()
  return {
    charges = Occult.charges,
    brewProgress = Occult.brewProgress,
    omens = Occult.omens,
    forewarnYear = Occult.forewarnYear,
  }
end

function Occult.load(data)
  data = data or {}
  Occult.charges = data.charges or 0
  Occult.brewProgress = data.brewProgress or 0
  Occult.omens = data.omens or 0
  Occult.forewarnYear = data.forewarnYear or 0
end

function Occult.maxCharges()
  return MAX_CHARGES
end

function Occult.brewProgressFrac()
  return math.min(1, Occult.brewProgress / BREW_TIME)
end

function Occult.faithRateAt(i)
  local d = buildingData[Buildings.kind[i]]
  return (d and d.faithRate or 0) * Villagers.countAt("pray", i) * Stats.value("faithRate")
end

function Occult.idolFaithRateAt(i)
  local d = buildingData[Buildings.kind[i]]
  if not d or Buildings.role[i] ~= "idol" then return 0 end
  return (d.faithRate or 0) * Stats.value("faithRate")
end

function Occult.brewRateAt(i)
  return Villagers.countAt("witch", i) * WITCH_RATE * Stats.value("brewSpeed")
end

function Occult.totalFaithRate()
  local rate = 0
  for i = 1, Buildings.n do
    if Buildings.built[i] then
      if Buildings.role[i] == "chapel" then
        rate = rate + Occult.faithRateAt(i)
      elseif Buildings.role[i] == "idol" then
        rate = rate + Occult.idolFaithRateAt(i)
      end
    end
  end
  return rate
end

function Occult.update(dt, S)
  local faith = 0
  for i = 1, Buildings.n do
    if Buildings.built[i] then
      if Buildings.role[i] == "chapel" then
        faith = faith + Occult.faithRateAt(i)
      elseif Buildings.role[i] == "idol" then
        faith = faith + Occult.idolFaithRateAt(i)
      elseif Buildings.role[i] == "coven" and Occult.charges < MAX_CHARGES then
        local rate = Occult.brewRateAt(i)
        if rate > 0 then
          Occult.brewProgress = Occult.brewProgress + rate * dt
          if Occult.brewProgress >= BREW_TIME then
            Occult.brewProgress = Occult.brewProgress - BREW_TIME
            Occult.charges = math.min(MAX_CHARGES, Occult.charges + 1)
            Audio.play("ritual")
            Checklist.notice("THE COVEN BREWS", "a potion is ready")
          end
        end
      end
    end
  end
  if faith > 0 then
    S.stock.faith = (S.stock.faith or 0) + faith * dt
  end
end

function Occult.usePotion(id, S)
  local def = potionData[id]
  if not def or Occult.charges <= 0 then return false end
  Occult.charges = Occult.charges - 1
  if id == "blood" then
    for i = 1, #Villagers.list do
      local v = Villagers.list[i]
      if not v.dead then v.hp = v.maxHp end
    end
  elseif id == "hex" then
    S.waves.hexMul = math.max(0.5, (S.waves.hexMul or 1) * 0.8)
  elseif id == "ward" then
    for i = 1, Buildings.n do
      if Buildings.built[i] then
        Buildings.hp[i] = math.min(Buildings.maxHp[i], Buildings.hp[i] + Buildings.maxHp[i] * 0.25)
      end
    end
    for i = 1, Walls.n do
      Walls.hp[i] = math.min(Walls.maxHp[i], Walls.hp[i] + Walls.maxHp[i] * 0.25)
    end
  end
  Audio.play("ritual")
  Checklist.notice("POTION USED", def.name .. " — " .. def.desc)
  return true
end

function Occult.canForewarn(S)
  local d = buildingData.spire
  if not d or not S.waves or S.waves.phase ~= "village" then return false end
  if S.waves.calendar.t <= 0 then return false end
  if Occult.forewarnYear == S.waves.calendar.year then return false end
  if (S.stock.faith or 0) < (d.forewarnCost or 0) then return false end
  return Villagers.jobCount("prophet") > 0
end

function Occult.forewarn(S)
  if not Occult.canForewarn(S) then return false end
  local d = buildingData.spire
  S.stock.faith = (S.stock.faith or 0) - (d.forewarnCost or 0)
  local cal = S.waves.calendar
  cal.t = math.max(0, cal.t - (d.forewarnSeconds or 24))
  Occult.forewarnYear = cal.year
  Occult.omens = Occult.omens + 1
  Audio.play("ritual")
  Checklist.notice("THE OMEN IS READ", "the horde is delayed")
  return true
end

return Occult
