-- Altar rites. The victim walks to the Altar and dies there; the effect is
-- applied by State's onSacrificed callback when the walk completes.
local ritesData = require("src.data.rites")
local Buildings = require("src.sim.buildings")
local Walls = require("src.sim.walls")
local Villagers = require("src.sim.villagers")
local Nodes = require("src.sim.nodes")
local Particles = require("src.fx.particles")
local Audio = require("src.audio.audio")
local Checklist = require("src.sim.checklist")

local Rites = {}
local byId = {}
for i = 1, #ritesData do byId[ritesData[i].id] = ritesData[i] end

function Rites.list() return ritesData end
function Rites.def(id) return byId[id] end

local function canAfford(S, cost)
  if not cost then return true end
  for res, amt in pairs(cost) do
    if (S.stock[res] or 0) < amt then return false end
  end
  return true
end

local function pay(S, cost)
  if not cost then return end
  for res, amt in pairs(cost) do S.stock[res] = (S.stock[res] or 0) - amt end
end

function Rites.canStart(S, id, victim)
  local def = byId[id]
  if not def or not Checklist.ritualUnlocked() then return false end
  if not victim or not Villagers.canSacrifice(victim) then return false end
  if id == "vessel" then
    local c = Villagers.chosenCouple()
    if not c or not c.pregnant or victim.coupleId == c.id then return false end
  end
  return canAfford(S, def.cost)
end

function Rites.start(S, id, victim, altar)
  if not Rites.canStart(S, id, victim) then return false end
  if not altar or altar > Buildings.n or Buildings.role[altar] ~= "altar" or not Buildings.built[altar] then return false end
  if not Villagers.startSacrifice(victim, altar, id) then return false end
  pay(S, byId[id].cost)
  if S.ritualVictim == victim then S.ritualVictim = nil end
  Audio.play("ritual")
  return true
end

local function healBuildings()
  local v = nil
  for i = 1, Buildings.n do
    if Buildings.built[i] then
      Buildings.hp[i] = math.min(Buildings.maxHp[i], Buildings.hp[i] + Buildings.maxHp[i] * 0.25)
    end
  end
  for i = 1, Walls.n do
    Walls.hp[i] = math.min(Walls.maxHp[i], Walls.hp[i] + Walls.maxHp[i] * 0.25)
  end
  return v
end

function Rites.apply(id, S, victim)
  local def = byId[id]
  if not def then return false end
  local bx, by = S.village.x, S.village.y
  if victim then bx, by = victim.x, victim.y end
  if id == "fervor" then
    Villagers.riteFervor = math.max(Villagers.riteFervor or 0, 45)
    Checklist.notice("RITE OF FERVOR", "the flock is seized by holy hunger")
  elseif id == "warding" then
    S.village.hp = math.min(S.village.maxHp, S.village.hp + S.village.maxHp * 0.25)
    healBuildings()
    Particles.ritual(S.village.x, S.village.y)
    Checklist.notice("RITE OF WARDING", "the Heart and its walls endure")
  elseif id == "insight" then
    local advanced = false
    for i = 1, Buildings.n do
      if Buildings.role[i] == "research" and Buildings.built[i] and Buildings.project[i] then
        Buildings.rprogress[i] = (Buildings.rprogress[i] or 0) + 20
        advanced = true
        break
      end
    end
    if not advanced then
      S.stock.faith = (S.stock.faith or 0) + 10
    end
    Checklist.notice("RITE OF INSIGHT", advanced and "a project advances" or "ten Faith is gathered")
  elseif id == "vessel" then
    local c = Villagers.chosenCouple()
    if c and c.pregnant and c.monthsLeft then
      c.monthsLeft = math.max(1, c.monthsLeft - 3)
      c.vesselPower = (c.vesselPower or 0) + 1
      Checklist.notice("RITE OF THE VESSEL", "the birth draws nearer")
    else
      Checklist.notice("RITE OF THE VESSEL", "the vessel is already lost")
    end
  elseif id == "sabbath" then
    local healed = 0
    for i = 1, #Villagers.list do
      local v = Villagers.list[i]
      if v and not v.dead and not v.undead and not v.construct then
        v.hp = v.maxHp
        healed = healed + 1
      end
    end
    Particles.ritual(S.village.x, S.village.y)
    Checklist.notice("RITE OF THE SABBATH", healed .. " servants restored")
  elseif id == "plenty" then
    local burst = 0
    for i = 1, Buildings.n do
      local role = Buildings.role[i]
      if Buildings.built[i] and (role == "farm" or role == "grove" or role == "quarry" or role == "claypit") then
        local nd = Nodes.atWorld(Buildings.x[i], Buildings.y[i])
        if nd then
          nd.amount = math.min(nd.max, nd.amount + 20)
          burst = burst + 1
        end
      end
    end
    if burst == 0 then S.stock.food = (S.stock.food or 0) + 20 end
    Particles.ritual(bx, by)
    Checklist.notice("RITE OF PLENTY", "the earth gives up its store")
  end
  local devotion = (def.devotion or 4) + Villagers.traitSacrifice(victim)
  Villagers.addDevotion(devotion)
  Checklist.rites = (Checklist.rites or 0) + 1
  Audio.play("ritual")
  Particles.ritual(bx, by)
  return true
end

return Rites
