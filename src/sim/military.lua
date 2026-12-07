-- Military: brainwashed recruits are trained at Barracks / Archery Ranges and
-- belong to the army, not the population. The army cap comes from built
-- military buildings. Soldiers may be released back into the flock or created
-- by converting an idle servant (a volunteer).
local buildingData = require("src.data.buildings")
local Buildings = require("src.sim.buildings")
local Villagers = require("src.sim.villagers")
local Stats = require("src.sim.stats")
local Audio = require("src.audio.audio")
local Checklist = require("src.sim.checklist")
local Research = require("src.sim.research")

local Military = {}

local function canAfford(S, cost)
  if not cost then return true end
  for res, amt in pairs(cost) do
    if (S.stock[res] or 0) < amt then return false end
  end
  return true
end

local function pay(S, cost)
  if not cost then return end
  for res, amt in pairs(cost) do
    S.stock[res] = (S.stock[res] or 0) - amt
  end
end

local KIND_ROLE = { sword = "barracks", archer = "archery" }

function Military.armyCap()
  local cap = 0
  for i = 1, Buildings.n do
    if Buildings.built[i] then
      local d = buildingData[Buildings.kind[i]]
      cap = cap + ((d and d.armyCap) or 0)
    end
  end
  return cap + Stats.bonus("armyCap")
end

function Military.queued()
  local n = 0
  for i = 1, Buildings.n do
    if Buildings.trainKind[i] then n = n + 1 end
  end
  return n
end

function Military.total()
  return Villagers.countArmy() + Military.queued()
end

function Military.canTrain(S, i, kind)
  if not S or not i or i > Buildings.n or not Buildings.built[i] then return false end
  if not KIND_ROLE[kind] or Buildings.role[i] ~= KIND_ROLE[kind] then return false end
  local d = buildingData[Buildings.kind[i]]
  if not d or not d.trainCost then return false end
  if d.requiresResearch and not Research.has(d.requiresResearch) then return false end
  if Buildings.trainKind[i] then return false end
  if Military.total() >= Military.armyCap() then return false end
  return canAfford(S, d.trainCost)
end

function Military.start(S, i, kind)
  if not Military.canTrain(S, i, kind) then return false end
  local d = buildingData[Buildings.kind[i]]
  pay(S, d.trainCost)
  Buildings.trainKind[i] = kind
  Buildings.trainProgress[i] = 0
  Audio.play("click")
  return true
end

function Military.cancel(S, i)
  if not i or i > Buildings.n or not Buildings.trainKind[i] then return false end
  local d = buildingData[Buildings.kind[i]]
  if d and d.trainCost then
    local refund = {}
    for res, amt in pairs(d.trainCost) do
      local n = math.floor(amt * 0.5)
      if n > 0 then refund[res] = n end
    end
    for res, amt in pairs(refund) do S.stock[res] = (S.stock[res] or 0) + amt end
  end
  Buildings.trainKind[i] = nil
  Buildings.trainProgress[i] = 0
  return true
end

function Military.update(dt, S)
  for i = 1, Buildings.n do
    local kind = Buildings.trainKind[i]
    if kind then
      local d = buildingData[Buildings.kind[i]]
      if not Buildings.built[i] or not d then
        Buildings.trainKind[i] = nil
        Buildings.trainProgress[i] = 0
      else
        Buildings.trainProgress[i] = (Buildings.trainProgress[i] or 0) + dt
        if Buildings.trainProgress[i] >= (d.trainTime or 8) then
          if Villagers.countArmy() >= Military.armyCap() then
            -- The cap dropped (a military building was lost); hold the recruit.
            Buildings.trainProgress[i] = d.trainTime or 8
          else
            Buildings.trainKind[i] = nil
            Buildings.trainProgress[i] = 0
            local off = (Villagers.countArmy(kind) % 2 == 0) and -10 or 10
            Villagers.spawnSoldier(kind, Buildings.x[i] + off, Buildings.y[i] + 8, i)
            Audio.play("build_done")
            Checklist.notice("A RECRUIT IS BROKEN", kind == "archer" and "an archer joins the company" or "a swordsman joins the company")
          end
        end
      end
    end
  end
end

function Military.release(S, v)
  if not v or not v.soldier or v.dead then return false end
  local cap = S and S.buildings and S.buildings.popCap() or Buildings.popCap()
  if Villagers.population() >= cap then return false end
  if not Villagers.releaseSoldier(v) then return false end
  if Villagers.onNotice then Villagers.onNotice("A recruit is released", "the brainwashing fades") end
  return true
end

function Military.canVolunteer(S, v, kind)
  if not v or v.dead or v.undead or v.soldier or v.confined or v.age == "child" then return false end
  if v.coupleId or v.job ~= "idle" then return false end
  if Military.total() >= Military.armyCap() then return false end
  return true
end

function Military.volunteer(S, v, kind, building)
  if not Military.canVolunteer(S, v, kind) then return false end
  if not Villagers.volunteer(v, kind, building) then return false end
  if Villagers.onNotice then Villagers.onNotice("A volunteer is taken", "the cult reshapes the mind") end
  return true
end

return Military
