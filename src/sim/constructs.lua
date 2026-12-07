-- Constructs: clay golems trained at Kilns. Each Kiln supports a local number
-- of living golems; there is no global construct cap. Golems are not people:
-- they need no housing, never couple, and do not count against population.
local buildingData = require("src.data.buildings")
local Buildings = require("src.sim.buildings")
local Villagers = require("src.sim.villagers")
local Audio = require("src.audio.audio")
local Checklist = require("src.sim.checklist")
local Research = require("src.sim.research")

local Constructs = {}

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

local function kindSpec(d, kind)
  if kind == "fired_golem" then
    return d.firedGolemCost, d.firedGolemTime, d.firedResearch
  end
  return d.golemCost, d.golemTime, nil
end

function Constructs.slots(b)
  local d = buildingData[Buildings.kind[b]]
  return (d and d.golemSlots) or 0
end

function Constructs.countAt(b, kind)
  return Villagers.countGolems(b, kind)
end

function Constructs.canTrain(S, b, kind)
  if not S or not b or b > Buildings.n or not Buildings.built[b] then return false end
  if Buildings.role[b] ~= "kiln" then return false end
  if kind ~= "golem" and kind ~= "fired_golem" then return false end
  local d = buildingData[Buildings.kind[b]]
  local cost, _, research = kindSpec(d, kind)
  if not cost then return false end
  if research and not Research.has(research) then return false end
  if Buildings.golemKind[b] then return false end
  if Villagers.countGolems(b) >= Constructs.slots(b) then return false end
  return canAfford(S, cost)
end

function Constructs.start(S, b, kind)
  if not Constructs.canTrain(S, b, kind) then return false end
  local d = buildingData[Buildings.kind[b]]
  local cost = kindSpec(d, kind)
  pay(S, cost)
  Buildings.golemKind[b] = kind
  Buildings.golemProgress[b] = 0
  Audio.play("click")
  return true
end

function Constructs.cancel(S, b)
  if not b or b > Buildings.n or not Buildings.golemKind[b] then return false end
  local d = buildingData[Buildings.kind[b]]
  local cost = kindSpec(d, Buildings.golemKind[b])
  if cost then
    for res, amt in pairs(cost) do
      local n = math.floor(amt * 0.5)
      if n > 0 then S.stock[res] = (S.stock[res] or 0) + n end
    end
  end
  Buildings.golemKind[b] = nil
  Buildings.golemProgress[b] = 0
  return true
end

function Constructs.update(dt, S)
  for i = 1, Buildings.n do
    local kind = Buildings.golemKind[i]
    if kind then
      local d = buildingData[Buildings.kind[i]]
      if not Buildings.built[i] or not d or Buildings.role[i] ~= "kiln" then
        Buildings.golemKind[i] = nil
        Buildings.golemProgress[i] = 0
      else
        local _, time = kindSpec(d, kind)
        Buildings.golemProgress[i] = (Buildings.golemProgress[i] or 0) + dt
        if Buildings.golemProgress[i] >= (time or 12) then
          if Villagers.countGolems(i) >= Constructs.slots(i) then
            Buildings.golemProgress[i] = time or 12
          else
            Buildings.golemKind[i] = nil
            Buildings.golemProgress[i] = 0
            local off = (Villagers.countGolems(i) % 2 == 0) and -12 or 12
            Villagers.spawnGolem(kind, Buildings.x[i] + off, Buildings.y[i] + 10, i)
            Audio.play("build_done")
            Checklist.notice("CLAY TAKES SHAPE", kind == "fired_golem" and "a fired golem rises" or "a clay golem rises")
          end
        end
      end
    end
  end
end

return Constructs
