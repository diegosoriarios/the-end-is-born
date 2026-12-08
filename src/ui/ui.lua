local Camera = require("src.core.camera")
local Grid = require("src.sim.grid")
local Buildings = require("src.sim.buildings")
local Walls = require("src.sim.walls")
local Villagers = require("src.sim.villagers")
local Nodes = require("src.sim.nodes")
local Enemies = require("src.sim.enemies")
local Checklist = require("src.sim.checklist")
local Ages = require("src.sim.ages")
local Research = require("src.sim.research")
local Military = require("src.sim.military")
local Constructs = require("src.sim.constructs")
local Rites = require("src.sim.rites")
local Occult = require("src.sim.occult")
local Particles = require("src.fx.particles")
local Audio = require("src.audio.audio")
local enemyData = require("src.data.enemies")
local buildingData = require("src.data.buildings")
local potionData = require("src.data.potions")
local vData = require("src.data.villagers")
local modesData = require("src.data.modes")

local UI = {}

-- Layout regions.
local TOP_H = 100
local BOTTOM_H = 138
local ROSTER_X = 16
local ROSTER_Y = TOP_H + 8
local ROSTER_W = 380
local ROSTER_ROW = 27

local bigFont, medFont, smallFont, debugFont
local buttons = {}
local actionTitle = ""

local CATEGORY_LABEL = {
  defense = "Defense",
  economy = "Economy",
  ritual = "Ritual",
  research = "Research",
  occult = "Occult",
  military = "Military",
}

local POTION_ORDER = { "blood", "hex", "ward" }

local JOB_LABEL = {
  idle = "Idle",
  wood = "Wood",
  food = "Food",
  stone = "Stone",
  clay = "Clay",
  build = "Build",
}

local function kindLabel(kind)
  local d = buildingData[kind]
  return (d and d.name) or kind
end

local function pointInRect(px, py, r)
  return px >= r.x and px <= r.x + r.w and py >= r.y and py <= r.y + r.h
end

local function costLabel(cost)
  if not cost then return "" end
  local parts = {}
  for _, res in ipairs({ "wood", "food", "stone", "clay", "bone", "faith", "corpse" }) do
    if cost[res] then parts[#parts + 1] = cost[res] .. res:sub(1, 1) end
  end
  return table.concat(parts, " ")
end

function UI.load()
  bigFont = love.graphics.newFont(44)
  medFont = love.graphics.newFont(22)
  smallFont = love.graphics.newFont(15)
  debugFont = love.graphics.newFont(13)
end

-- ---------------------------------------------------------------------------
-- Command bar buttons
-- ---------------------------------------------------------------------------

local function addPaletteButton(x, y, kind, hotkey, S)
  local d = buildingData[kind]
  local lockLabel = Ages.lockLabel(kind)
  local locked = lockLabel ~= nil
  local affordable = true
  if d.cost then
    for res, amt in pairs(d.cost) do
      if (S.stock[res] or 0) < amt then affordable = false end
    end
  end
  buttons[#buttons + 1] = {
    x = x, y = y, w = 136, h = 42,
    label = (d.name or kind) .. (hotkey and (" [" .. hotkey .. "]") or ""),
    sub = locked and ("Locked: " .. lockLabel) or costLabel(d.cost),
    buildType = kind,
    disabled = locked or not affordable,
  }
end

-- Buildable kinds visible in a category (age-gated ones are hidden; research
-- gates stay visible and carry a lock label).
local function unlockedIn(cat)
  local out = {}
  for _, kind in ipairs(Buildings.buildIn(cat)) do
    if Ages.ageVisible(kind) then out[#out + 1] = kind end
  end
  return out
end

local function ensureCategory(S)
  if S.buildCategory and #unlockedIn(S.buildCategory) > 0 then return end
  for _, cat in ipairs(Buildings.categories()) do
    if #unlockedIn(cat) > 0 then
      S.buildCategory = cat
      return
    end
  end
  S.buildCategory = nil
end

local function rosterRows()
  local list = Villagers.roster()
  local maxRows = math.max(0, math.floor((love.graphics.getHeight() - ROSTER_Y - BOTTOM_H - 44) / ROSTER_ROW))
  local rows = {}
  for i = 1, math.min(#list, maxRows) do rows[#rows + 1] = list[i] end
  return rows, #list
end

local function rosterLabel(v)
  local role
  if v.warrior then role = "Undead Warrior"
  elseif v.undead then role = "Undead"
  elseif v.soldier then role = "Brainwashed " .. (v.unitKind == "archer" and "Archer" or "Swordsman")
  elseif v.construct then role = v.golemKind == "fired_golem" and "Fired Golem" or "Clay Golem"
  elseif v.age == "child" then role = "Child"
  elseif v.sex == "m" then role = "Man"
  else role = "Woman" end
  local status = v.confined and "Confined" or Villagers.jobLabel(v)
  local label = role
  if not v.construct and not v.undead then
    local trait = Villagers.traitLabel(v)
    label = (v.name or role) .. (trait and (" [" .. trait .. "]") or "")
  end
  return ("%s · %s · %d/%d"):format(label, status, math.ceil(v.hp), v.maxHp)
end

local function buildTabs(S)
  ensureCategory(S)
  local w, h = love.graphics.getWidth(), love.graphics.getHeight()
  local by = h - BOTTOM_H
  local x = 12
  for _, cat in ipairs(Buildings.categories()) do
    if #unlockedIn(cat) > 0 then
      buttons[#buttons + 1] = {
        x = x, y = by + 8, w = 108, h = 26,
        label = CATEGORY_LABEL[cat] or cat,
        tab = cat,
        active = S.buildCategory == cat,
      }
      x = x + 108 + 6
    end
  end
end

local function buildPalette(S)
  local w, h = love.graphics.getWidth(), love.graphics.getHeight()
  local by = h - BOTTOM_H
  local splitX = math.floor(w * 0.54)
  local list = unlockedIn(S.buildCategory)
  local bw, bh, gap = 136, 42, 8
  local leftW = splitX - 12
  local cols = math.max(1, math.floor((leftW + gap) / (bw + gap)))
  for i, kind in ipairs(list) do
    local col = (i - 1) % cols
    local row = math.floor((i - 1) / cols)
    addPaletteButton(12 + col * (bw + gap), by + 44 + row * (bh + gap), kind, i <= 9 and i or nil, S)
  end
end

local function buildGlobals(S)
  local w, h = love.graphics.getWidth(), love.graphics.getHeight()
  local by = h - BOTTOM_H
  local gw, gap = 106, 6
  local x = w - 12 - gw
  buttons[#buttons + 1] = {
    x = x, y = by + 8, w = gw, h = 26,
    label = "Debug [F3]", debugToggle = true, active = S.debug,
  }
  x = x - gap - gw
  buttons[#buttons + 1] = {
    x = x, y = by + 8, w = gw, h = 26,
    label = "Custom [C]", checklistToggle = true, active = S.checklistVisible ~= false,
  }
  x = x - gap - gw
  buttons[#buttons + 1] = {
    x = x, y = by + 8, w = gw, h = 26,
    label = "Roster [Tab]", rosterToggle = true, active = S.rosterOpen,
  }
  x = x - gap - gw
  buttons[#buttons + 1] = {
    x = x, y = by + 8, w = gw, h = 26,
    label = "Help [H]", helpToggle = true, active = S.helpOpen,
  }
end

local function buildRoster(S)
  if not S.rosterOpen then return end
  local rows = rosterRows()
  local y = ROSTER_Y + 34
  for i = 1, #rows do
    local v = rows[i]
    local active = S.selection and S.selection.villager == v
    if not active and S.selectedUnits then
      for k = 1, #S.selectedUnits do
        if S.selectedUnits[k] == v then active = true break end
      end
    end
    buttons[#buttons + 1] = {
      x = ROSTER_X + 8, y = y + (i - 1) * ROSTER_ROW, w = ROSTER_W - 16, h = ROSTER_ROW - 3,
      label = rosterLabel(v),
      rosterVillager = v,
      active = active,
    }
  end
end

local function buildActions(S)
  local w, h = love.graphics.getWidth(), love.graphics.getHeight()
  local by = h - BOTTOM_H
  local splitX = math.floor(w * 0.54)
  local ax = splitX + 12
  local aw = w - ax - 12
  local colW, gap, btnH = 168, 6, 26
  local cols = math.max(1, math.floor((aw + gap) / (colW + gap)))
  local y0 = by + 44
  local idx = 0
  local function act(label, fields, disabled, active)
    local col = idx % cols
    local row = math.floor(idx / cols)
    local b = {
      x = ax + col * (colW + gap), y = y0 + row * (btnH + 4),
      w = colW, h = btnH, label = label, disabled = disabled, active = active,
    }
    if fields then for k, v in pairs(fields) do b[k] = v end end
    buttons[#buttons + 1] = b
    idx = idx + 1
  end

  actionTitle = "Click a servant, a building, or the heart"
  local sel = S.selection
  if not sel then return end

  if sel.heart then
    local a = Ages.age()
    local nxt = Ages.next()
    actionTitle = nxt and ("The Heart — " .. a.name .. " -> " .. nxt.name) or ("The Heart — " .. a.name)
    if not Ages.isEnd() then
      act("Ascend to " .. ((nxt and nxt.name or ""):gsub("Age of ", "")), { ascend = true }, not Ages.canAscend(S))
    end
    if S.village.hp < S.village.maxHp then
      local heal = buildingData.village_center.sacrificeHeal or 40
      act(("Heal (+%d) — sacrifice"):format(heal), { heartHeal = true }, Villagers.pickHeartSacrifice() == nil)
    end
  elseif sel.villager then
    local v = sel.villager
    local multi = S.selectedUnits and #S.selectedUnits or 0
    if v.warrior then
      actionTitle = ("Undead Warrior — %s · hp %d/%d"):format(v.state or "guarding", math.ceil(v.hp), v.maxHp)
    elseif v.soldier then
      local trait = Villagers.traitLabel(v)
      actionTitle = ("Brainwashed %s — %s%s · %s · hp %d/%d")
        :format(v.unitKind == "archer" and "Archer" or "Swordsman",
          v.name or "recruit", trait and (" [" .. trait .. "]") or "", v.state or "drilling",
          math.ceil(v.hp), v.maxHp)
      act("Release into the flock", { releaseSoldier = v }, Villagers.population() >= Buildings.popCap())
    elseif v.construct then
      actionTitle = ("%s — %s · hp %d/%d")
        :format(v.golemKind == "fired_golem" and "Fired Golem" or "Clay Golem", v.state or "guarding",
          math.ceil(v.hp), v.maxHp)
    else
      local c = Villagers.coupleOf(v)
      if v.age == "child" then
        actionTitle = ("Child — grows up in %d months"):format(math.max(0, v.growLeft))
      else
        local trait = Villagers.traitLabel(v)
        actionTitle = ("%s — %s%s"):format(v.name or "Servant", Villagers.jobLabel(v),
          trait and (" [" .. trait .. "]") or "")
        if multi > 1 then actionTitle = actionTitle .. (" · %d selected"):format(multi) end
        if c then
          if not c.fertile then
            actionTitle = actionTitle .. " · devoted (+15% work)"
          else
            local mother = Villagers.coupleMother(c)
            if mother == v and c.conceived then
              actionTitle = actionTitle .. " · VESSEL"
            elseif mother == v and c.pregnant then
              actionTitle = actionTitle .. (" · with child (%d months)"):format(math.max(0, c.monthsLeft))
            end
          end
        end
        for _, job in ipairs({ "idle", "wood", "food", "stone", "clay", "build" }) do
          if multi > 1 then
            act("All: " .. JOB_LABEL[job], { bulkJob = job })
          else
            act(JOB_LABEL[job], { villagerJob = job, villager = v }, v.confined, v.job == job)
          end
        end
        if multi <= 1 and not c and not v.undead and not v.confined then
          local pp = S.pairPick or {}
          local picked = pp.a == v or pp.b == v
          act(picked and "Clear partner mark" or "Mark as partner", { pickPartner = v }, false, picked)
        end
      end
    end
  elseif sel.wall then
    local wi = sel.wall
    if wi > Walls.n then return end
    local gate = Walls.gate[wi]
    actionTitle = ("%s — hp %d/%d"):format(gate and "Gate" or "Wall", math.ceil(Walls.hp[wi]), Walls.maxHp[wi])
    local cost = Walls.repairCost(wi)
    if cost then
      act("Repair (" .. costLabel(cost) .. ")", { repairWall = wi }, not S.canAfford(cost))
    end
    act("Demolish", { demolishWall = wi })
  elseif sel.building then
    local bi = sel.building
    if bi > Buildings.n then return end
    local kind = Buildings.kind[bi]
    local d = buildingData[kind]
    local built = Buildings.built[bi]
    if not built then
      actionTitle = ("%s — building %d%%"):format(kindLabel(kind), math.floor(100 * Buildings.progress[bi] / d.buildTime))
    elseif kind == "house" then
      local c = Villagers.coupleAt(bi)
      local vesselStage = Ages.reached("end")
      local status = "empty"
      if c then
        if not c.fertile then status = "bonded"
        elseif c.conceived then status = "vessel"
        elseif c.pregnant then status = "expecting"
        else status = "bound" end
      end
      actionTitle = "House — " .. status .. " · +2 pop"
      if c then
        if c.fertile and not c.pregnant and not c.conceived and not c.conceiving then
          local cost = vData.birthCost or 0
          local canChild = (S.stock.food or 0) >= cost and Villagers.population() < Buildings.popCap()
          act("Make a child (" .. cost .. "f)", { makeChild = bi }, not canChild)
        end
        if c.fertile and vesselStage and not (c.conceived or c.conceiving) then
          act(Villagers.vesselId == c.id and "Unchoose vessel" or "Choose as vessel",
            { chooseCouple = bi }, false, Villagers.vesselId == c.id)
        end
        if not c.fertile then
          act("Devoted household · +15% work", nil, true, true)
        end
        act("Unbind", { unbindCouple = bi }, c.conceived or c.conceiving or (c.chosen and c.pregnant))
      else
        local pp = S.pairPick or {}
        act("Bind chosen pair", { bindPair = bi }, not Villagers.canBindPair(pp.a, pp.b))
        if not (pp.a and pp.b) then
          act("Mark two servants as partners", nil, true)
        end
      end
    elseif Buildings.role[bi] == "graveyard" then
      actionTitle = ("Graveyard — %d graves"):format(Buildings.graves[bi] or 0)
      local cost = (d.raiseCost and d.raiseCost.bone) or 0
      act("Raise undead (" .. cost .. "b)", { raiseUndead = bi }, (S.stock.bone or 0) < cost)
    elseif Buildings.role[bi] == "research" then
      local projId = Buildings.project[bi]
      local pname = projId and Research.def(projId)
      actionTitle = ("%s — %s"):format(kindLabel(kind), pname and pname.name or "idle")
      for _, e in ipairs(Research.available(kind)) do
        local afford = true
        if e.def.cost then
          for res, amt in pairs(e.def.cost) do
            if (S.stock[res] or 0) < amt then afford = false end
          end
        end
        act(e.def.name, { researchStart = e.id, researchIndex = bi }, (not afford) or projId ~= nil)
      end
      act("Assign researcher", { resAssign = bi },
        (Buildings.researchers[bi] or 0) >= (d.researchSlots or 0) or Villagers.idleAdults() == 0)
      act("Unassign researcher", { resUnassign = bi }, (Buildings.researchers[bi] or 0) == 0)
    elseif Buildings.role[bi] == "barracks" then
      local soldiers = Villagers.countArmy("sword")
      local total, cap = S.armyTotal(), S.armyCap()
      local training = Buildings.trainKind[bi]
      actionTitle = ("Barracks — swordsmen %d · army %d/%d"):format(soldiers, total, cap)
      if training then
        local pct = math.floor(100 * (Buildings.trainProgress[bi] or 0) / (d.trainTime or 8))
        act(("Training swordsman (%d%%)"):format(math.min(99, pct)), nil, true)
        act("Cancel training (50% refund)", { cancelTraining = bi })
      else
        act("Train swordsman (" .. costLabel(d.trainCost) .. ")", { trainSoldier = bi, trainKind = "sword" },
          not Military.canTrain(S, bi, "sword"))
        act("Volunteer idle adult", { volunteerSoldier = bi, volunteerKind = "sword" },
          Villagers.idleAdults() == 0 or total >= cap)
      end
      local soldier = Villagers.soldierAt(bi, "sword")
      if soldier then
        act("Release soldier", { releaseSoldier = soldier }, Villagers.population() >= Buildings.popCap())
      end
    elseif Buildings.role[bi] == "archery" then
      local soldiers = Villagers.countArmy("archer")
      local total, cap = S.armyTotal(), S.armyCap()
      local training = Buildings.trainKind[bi]
      actionTitle = ("Archery Range — archers %d · army %d/%d"):format(soldiers, total, cap)
      if training then
        local pct = math.floor(100 * (Buildings.trainProgress[bi] or 0) / (d.trainTime or 10))
        act(("Training archer (%d%%)"):format(math.min(99, pct)), nil, true)
        act("Cancel training (50% refund)", { cancelTraining = bi })
      else
        act("Train archer (" .. costLabel(d.trainCost) .. ")", { trainSoldier = bi, trainKind = "archer" },
          not Military.canTrain(S, bi, "archer"))
        act("Volunteer idle adult", { volunteerSoldier = bi, volunteerKind = "archer" },
          Villagers.idleAdults() == 0 or total >= cap)
      end
      local soldier = Villagers.soldierAt(bi, "archer")
      if soldier then
        act("Release soldier", { releaseSoldier = soldier }, Villagers.population() >= Buildings.popCap())
      end
    elseif Buildings.role[bi] == "kiln" then
      local golems = Villagers.countGolems(bi)
      local slots = d.golemSlots or 0
      local training = Buildings.golemKind[bi]
      actionTitle = ("Kiln — golems %d/%d"):format(golems, slots)
      if training then
        local total = (training == "fired_golem") and (d.firedGolemTime or 16) or (d.golemTime or 12)
        local pct = math.floor(100 * (Buildings.golemProgress[bi] or 0) / total)
        act(("Firing %s (%d%%)"):format(training == "fired_golem" and "fired golem" or "clay golem", math.min(99, pct)), nil, true)
        act("Cancel firing (50% refund)", { cancelGolem = bi })
      else
        act("Train Clay Golem (" .. costLabel(d.golemCost) .. ")", { trainGolem = bi, golemKind = "golem" },
          not Constructs.canTrain(S, bi, "golem"))
        act("Train Fired Golem (" .. costLabel(d.firedGolemCost) .. ")", { trainGolem = bi, golemKind = "fired_golem" },
          not Constructs.canTrain(S, bi, "fired_golem"))
      end
    elseif Buildings.role[bi] == "grove" then
      actionTitle = "Forester's Grove — renewable wood"
    elseif Buildings.role[bi] == "quarry" then
      actionTitle = "Quarry — renewable stone"
    elseif Buildings.role[bi] == "claypit" then
      actionTitle = "Clay Pit — renewable clay"
    elseif Buildings.role[bi] == "idol" then
      actionTitle = ("Clay Idol — Faith %.2f/s"):format(Occult.idolFaithRateAt(bi))
    elseif Buildings.role[bi] == "chapel" then
      local cantors = Villagers.countAt("pray", bi)
      local slots = d.prayerSlots or 0
      actionTitle = ("Black Chapel — cantors %d/%d · Faith %.1f/s"):format(cantors, slots, Occult.faithRateAt(bi))
      act("Assign cantor", { specialAssign = bi, specialJob = "pray" },
        cantors >= slots or Villagers.idleAdults() == 0)
      act("Unassign cantor", { specialUnassign = bi, specialJob = "pray" }, cantors == 0)
    elseif Buildings.role[bi] == "coven" then
      local witches = Villagers.countAt("witch", bi)
      actionTitle = ("Coven — witches %d/%d · brew %d%% · potions %d/%d")
        :format(witches, d.witchSlots or 0, math.floor(Occult.brewProgressFrac() * 100),
          Occult.charges, Occult.maxCharges())
      act("Assign witch", { specialAssign = bi, specialJob = "witch" },
        witches >= (d.witchSlots or 0) or Villagers.idleAdults() == 0)
      act("Unassign witch", { specialUnassign = bi, specialJob = "witch" }, witches == 0)
      for _, id in ipairs(POTION_ORDER) do
        local p = potionData[id]
        act("Use " .. p.name, { usePotion = id }, Occult.charges <= 0)
      end
    elseif Buildings.role[bi] == "prophecy" then
      local prophets = Villagers.countAt("prophet", bi)
      actionTitle = ("Prophet's Spire — prophets %d/%d · omens %d")
        :format(prophets, d.prophetSlots or 0, Occult.omens)
      act("Assign prophet", { specialAssign = bi, specialJob = "prophet" },
        prophets >= (d.prophetSlots or 0) or Villagers.idleAdults() == 0)
      act("Unassign prophet", { specialUnassign = bi, specialJob = "prophet" }, prophets == 0)
      act(("Read omens (%df)"):format(d.forewarnCost or 0), { forewarn = true }, not Occult.canForewarn(S))
    elseif Buildings.role[bi] == "necro" then
      local necros = Villagers.countAt("necro", bi)
      local warriors = Villagers.countWarriors()
      local cap = S.warriorCap()
      actionTitle = ("Necromancer's Catacomb — necromancers %d/%d · warriors %d/%d")
        :format(necros, d.necroSlots or 0, warriors, cap)
      act("Assign necromancer", { specialAssign = bi, specialJob = "necro" },
        necros >= (d.necroSlots or 0) or Villagers.idleAdults() == 0)
      act("Unassign necromancer", { specialUnassign = bi, specialJob = "necro" }, necros == 0)
      local cost = d.warriorCost
      act("Raise undead warrior (" .. costLabel(cost) .. ")", { raiseWarrior = bi },
        necros == 0 or warriors >= cap or not S.canAfford(cost))
    elseif kind == "altar" then
      local rites = Checklist.ritualUnlocked()
      local victim = S.ritualVictim
      if not victim or victim.dead then victim = S.selection and S.selection.villager end
      actionTitle = ("Altar — %s · Devotion %d")
        :format(rites and "rites awake" or "the rites sleep", math.floor(Villagers.devotion or 50))
      if victim and not victim.construct and not victim.undead then
        local trait = Villagers.traitLabel(victim)
        actionTitle = actionTitle .. " · offering: " .. (victim.name or "servant")
          .. (trait and (" [" .. trait .. "]") or "")
      else
        actionTitle = actionTitle .. " · select a servant as the offering"
      end
      act("Burn harvest (" .. Checklist.HARVEST_COST .. "f)", { ritualBurn = true }, not rites or (S.stock.food or 0) < Checklist.HARVEST_COST)
      act("Sacrifice a servant", { ritualSacrifice = bi }, not rites or Villagers.population() <= 1 or Villagers.pickSacrifice(bi) == nil)
      for _, def in ipairs(Rites.list()) do
        local label = def.name:gsub("^Rite of ", "")
        if def.cost then label = label .. " (" .. costLabel(def.cost) .. ")" end
        act(label, { ritualStart = def.id, ritualVictim = victim, ritualAltar = bi },
          not Rites.canStart(S, def.id, victim))
      end
      if Ages.reached("end") then
        act("Conceive the Antichrist", { ritualConceive = bi }, not Villagers.canConceive())
      end
    elseif Buildings.isTower[bi] then
      local mode = Buildings.targetMode[bi] or "nearest"
      actionTitle = ("%s — crew %d/%d · target %s"):format(kindLabel(kind), Buildings.crewCount[bi], Buildings.maxCrew[bi], mode)
      act("Assign", { crewAssign = bi }, Villagers.population() == 0)
      act("Unassign", { crewUnassign = bi }, Buildings.crewCount[bi] == 0)
      act("Target: " .. mode, { cycleTarget = bi })
    else
      actionTitle = kindLabel(kind)
    end
    if built then
      if d.upgradeTo then
        local utd = buildingData[d.upgradeTo.kind]
        act("Upgrade: " .. (utd and utd.name or d.upgradeTo.kind), { upgradeBuilding = bi }, not S.canAfford(d.upgradeTo.cost))
      end
      act("Move", { moveBuilding = bi })
      if Buildings.hp[bi] < Buildings.maxHp[bi] then
        local repair = Buildings.repairCost(bi)
        act("Repair (" .. costLabel(repair) .. ")", { repairBuilding = bi }, not S.canAfford(repair))
      end
      act("Demolish (+" .. costLabel(Buildings.refundFor(bi)) .. ")", { demolishBuilding = bi })
    else
      act("Cancel construction (+" .. costLabel(Buildings.refundFor(bi)) .. ")", { demolishBuilding = bi })
    end
  end
end

function UI.buildButtons(S)
  buttons = {}
  if S.mode == "playing" then
    buildTabs(S)
    buildPalette(S)
    buildActions(S)
    buildGlobals(S)
    buildRoster(S)
  else
    local w, h = love.graphics.getWidth(), love.graphics.getHeight()
    local items = {}
    if S.mode == "victory" then items[#items + 1] = { "Continue", "continueVictory" } end
    items[#items + 1] = { "New Cult", "newCult" }
    items[#items + 1] = { "Main Menu", "mainmenu" }
    items[#items + 1] = { "Restart", "restart" }
    local bw, bh, gap = 150, 42, 8
    local total = #items * bw + (#items - 1) * gap
    local x = (w - total) / 2
    for i = 1, #items do
      buttons[#buttons + 1] = {
        x = x + (i - 1) * (bw + gap), y = h / 2 + 190, w = bw, h = bh,
        label = items[i][1], action = items[i][2],
      }
    end
  end
  return buttons
end

function UI.handleClick(mx, my, S)
  for _, b in ipairs(UI.buildButtons(S)) do
    if pointInRect(mx, my, b) then
      if b.disabled then
        Audio.play("error")
        return true
      end
      Audio.play("click")
      if b.action == "restart" then
        S.reset()
      elseif b.action == "continueVictory" then
        S.continueAfterVictory()
      elseif b.action == "newCult" then
        S.mode = "menu"
        S.paused = false
        S.settingsOpen = false
        S.helpOpen = false
        S.runSetup = S.newRunConfig()
        S.runSetupOpen = true
      elseif b.action == "mainmenu" then
        S.mode = "menu"
        S.paused = false
        S.settingsOpen = false
        S.runSetupOpen = false
        S.helpOpen = false
      elseif b.tab then
        S.buildCategory = b.tab
      elseif b.checklistToggle then
        S.checklistVisible = not (S.checklistVisible ~= false)
      elseif b.debugToggle then
        S.debug = not S.debug
      elseif b.rosterToggle then
        S.rosterOpen = not S.rosterOpen
      elseif b.helpToggle then
        S.helpOpen = true
      elseif b.rosterVillager then
        if S.selectUnit then S.selectUnit(b.rosterVillager, false) else
          S.selection = { villager = b.rosterVillager }
          S.follow = true
        end
        S.rosterOpen = false
      elseif b.moveBuilding then
        S.moveBuilding = b.moveBuilding
        S.moveGx = Buildings.gx[b.moveBuilding]
        S.moveGy = Buildings.gy[b.moveBuilding]
        S.buildType = Buildings.kind[b.moveBuilding]
        S.buildMode = true
        S.selection = nil
        S.follow = false
      elseif b.repairBuilding then
        S.repairBuilding(b.repairBuilding)
      elseif b.repairWall then
        S.repairWall(b.repairWall)
      elseif b.demolishWall then
        S.demolishWall(b.demolishWall)
        S.clearSelection()
      elseif b.cycleTarget then
        S.cycleTowerTarget(b.cycleTarget)
      elseif b.demolishBuilding then
        S.demolishBuilding(b.demolishBuilding)
      elseif b.ascend then
        Ages.ascend(S)
      elseif b.heartHeal then
        local v = Villagers.pickHeartSacrifice()
        if v then Villagers.startHeartSacrifice(v, "heal") end
      elseif b.bulkJob then
        S.setSelectedJob(b.bulkJob)
      elseif b.villagerJob then
        Villagers.setJob(b.villager, b.villagerJob)
      elseif b.crewAssign then
        Villagers.assignCrew(b.crewAssign)
      elseif b.crewUnassign then
        Villagers.unassignCrew(b.crewUnassign)
      elseif b.raiseWarrior then
        S.raiseWarrior(b.raiseWarrior)
      elseif b.raiseUndead then
        local d = buildingData[Buildings.kind[b.raiseUndead]]
        local cost = (d.raiseCost and d.raiseCost.bone) or 0
        if (S.stock.bone or 0) >= cost then
          S.stock.bone = S.stock.bone - cost
          Villagers.spawnUndead(Buildings.x[b.raiseUndead], Buildings.y[b.raiseUndead])
          Audio.play("ritual")
        end
      elseif b.trainSoldier then
        S.startTraining(b.trainSoldier, b.trainKind)
      elseif b.cancelTraining then
        S.cancelTraining(b.cancelTraining)
      elseif b.trainGolem then
        S.startGolemTraining(b.trainGolem, b.golemKind)
      elseif b.cancelGolem then
        S.cancelGolemTraining(b.cancelGolem)
      elseif b.volunteerSoldier then
        local v = Villagers.pickIdleAdult()
        if v then S.volunteerSoldier(v, b.volunteerKind, b.volunteerSoldier) end
      elseif b.releaseSoldier then
        S.releaseSoldier(b.releaseSoldier)
      elseif b.specialAssign then
        Villagers.assignSpecial(b.specialAssign, b.specialJob)
      elseif b.specialUnassign then
        Villagers.unassignSpecial(b.specialUnassign, b.specialJob)
      elseif b.usePotion then
        Occult.usePotion(b.usePotion, S)
      elseif b.forewarn then
        Occult.forewarn(S)
      elseif b.researchStart then
        Research.start(S, b.researchIndex, b.researchStart)
      elseif b.resAssign then
        Villagers.assignResearcher(b.resAssign)
      elseif b.resUnassign then
        Villagers.unassignResearcher(b.resUnassign)
      elseif b.upgradeBuilding then
        local i = b.upgradeBuilding
        local d = buildingData[Buildings.kind[i]]
        if d and d.upgradeTo and S.canAfford(d.upgradeTo.cost) then
          for res, amt in pairs(d.upgradeTo.cost) do S.stock[res] = (S.stock[res] or 0) - amt end
          Buildings.upgrade(i, d.upgradeTo.kind)
          Audio.play("build_done")
        end
      elseif b.ritualBurn then
        Checklist.burnHarvest(S)
      elseif b.ritualSacrifice then
        local v = Villagers.pickSacrifice(b.ritualSacrifice)
        if v then Villagers.startSacrifice(v, b.ritualSacrifice) end
      elseif b.ritualStart then
        local victim = b.ritualVictim or S.ritualVictim or (S.selection and S.selection.villager)
        if Rites.start(S, b.ritualStart, victim, b.ritualAltar) then S.ritualVictim = nil end
      elseif b.ritualConceive then
        Villagers.startConception(b.ritualConceive)
      elseif b.pickPartner then
        local v = b.pickPartner
        local pp = S.pairPick or {}
        if pp.a == v then
          pp.a = nil
        elseif pp.b == v then
          pp.b = nil
        elseif not pp.a then
          pp.a = v
        elseif not pp.b then
          pp.b = v
        else
          pp.a, pp.b = v, nil
        end
        S.pairPick = pp
      elseif b.bindPair then
        local pp = S.pairPick or {}
        if Villagers.bindCoupleTo(b.bindPair, pp.a, pp.b) then S.pairPick = {} end
      elseif b.bindCouple then
        Villagers.bindCouple(b.bindCouple)
      elseif b.unbindCouple then
        Villagers.unbind(b.unbindCouple)
      elseif b.chooseCouple then
        local c = Villagers.coupleAt(b.chooseCouple)
        if c and c.chosen then
          Villagers.unchoose(b.chooseCouple)
        else
          Villagers.choose(b.chooseCouple)
        end
      elseif b.makeChild then
        Villagers.makeChild(b.makeChild, S)
      elseif b.buildType then
        if S.buildMode and S.buildType == b.buildType then
          S.buildMode = false
        else
          S.setBuildType(b.buildType)
        end
      end
      return true
    end
  end
  return false
end

-- ---------------------------------------------------------------------------
-- Shared drawing helpers
-- ---------------------------------------------------------------------------

local function drawButton(b)
  local bg = b.active and { 0.45, 0.25, 0.55 } or { 0.16, 0.13, 0.22 }
  local fg = b.active and { 0.75, 0.5, 0.85 } or { 0.45, 0.42, 0.55 }
  if b.disabled then
    bg = { 0.10, 0.09, 0.13 }
    fg = { 0.28, 0.26, 0.33 }
  end
  love.graphics.setColor(bg[1], bg[2], bg[3])
  love.graphics.rectangle("fill", b.x, b.y, b.w, b.h, 4)
  love.graphics.setColor(fg[1], fg[2], fg[3])
  love.graphics.setLineWidth(1)
  love.graphics.rectangle("line", b.x, b.y, b.w, b.h, 4)
  love.graphics.setFont(debugFont)
  if b.label then
    if b.sub then
      love.graphics.print(b.label, b.x + 8, b.y + 5)
      love.graphics.print(b.sub, b.x + 8, b.y + 24)
    else
      local tw = debugFont:getWidth(b.label)
      love.graphics.print(b.label, b.x + (b.w - tw) / 2, b.y + (b.h - debugFont:getHeight()) / 2)
    end
  end
end

local function villagerHit(S, wx, wy)
  local list = Villagers.list
  for i = 1, #list do
    local v = list[i]
    if not v.dead then
      local dx, dy = v.x - wx, v.y - wy
      if dx * dx + dy * dy < 144 then return v end
    end
  end
  return nil
end

local function worldTooltip(S, mx, my)
  local wx, wy = Camera.toWorld(mx, my)
  local v = villagerHit(S, wx, wy)
  if v then
    if v.age == "child" then
      return ("Child · grows up in %d months"):format(math.max(0, v.growLeft))
    end
    local carry = v.carry > 0 and (" · carrying " .. v.carry .. " " .. v.carryRes) or ""
    return ("Servant · %s%s · hp %d/%d"):format(Villagers.jobLabel(v), carry, math.ceil(v.hp), v.maxHp)
  end
  local gx, gy = Grid.worldToTile(wx, wy)
  local b = Buildings.at(gx, gy)
  if b == 0 then
    for i = 1, Buildings.n do
      local dx, dy = Buildings.x[i] - wx, Buildings.y[i] - wy
      if dx * dx + dy * dy < 324 then b = i; break end
    end
  end
  if b > 0 then
    local kind = Buildings.kind[b]
    if not Buildings.built[b] then
      local d = buildingData[kind]
      return ("%s · building %d%%"):format(kindLabel(kind), math.floor(100 * Buildings.progress[b] / d.buildTime))
    elseif Buildings.isTower[b] then
      local status = Buildings.crewCount[b] >= Buildings.maxCrew[b]
        and ("crew %d/%d"):format(Buildings.crewCount[b], Buildings.maxCrew[b])
        or ("OFFLINE · crew %d/%d"):format(Buildings.crewCount[b], Buildings.maxCrew[b])
      return ("%s · %s"):format(kindLabel(kind), status)
    elseif kind == "house" then
      return "House · +2 population"
    elseif kind == "altar" then
      return Checklist.ritualUnlocked() and "Altar · dark rituals" or "Altar · the rites sleep"
    elseif Buildings.role[b] == "research" then
      local p = Buildings.project[b]
      local def = p and Research.def(p)
      return kindLabel(kind) .. (def and (" · researching " .. def.name) or " · idle")
    elseif Buildings.role[b] == "graveyard" then
      return kindLabel(kind) .. (" · %d graves"):format(Buildings.graves[b] or 0)
    end
  end
  local list = Nodes.list
  for i = 1, #list do
    local nd = list[i]
    local dx, dy = nd.x - wx, nd.y - wy
    if dx * dx + dy * dy < (nd.r + 6) * (nd.r + 6) then
      local names = { tree = "Tree", berry = "Berry bush", rock = "Rock" }
      return ("%s · %d %s"):format(names[nd.kind], math.floor(nd.amount), nd.res)
    end
  end
  return nil
end

local function drawTooltip(text, mx, my)
  love.graphics.setFont(debugFont)
  local tw = debugFont:getWidth(text)
  local w, h = love.graphics.getWidth(), love.graphics.getHeight()
  local tx, ty = math.min(mx + 14, w - tw - 16), math.min(my + 18, h - 28)
  love.graphics.setColor(0, 0, 0, 0.65)
  love.graphics.rectangle("fill", tx - 6, ty - 3, tw + 12, 20, 3)
  love.graphics.setColor(0.9, 0.87, 0.95)
  love.graphics.print(text, tx, ty)
end

-- ---------------------------------------------------------------------------
-- Top status bar
-- ---------------------------------------------------------------------------

local function drawHordeTimer(S)
  local w = love.graphics.getWidth()
  local wl = S.waves
  local cx = w / 2
  if wl.phase == "wave" then
    love.graphics.setFont(medFont)
    love.graphics.setColor(0.95, 0.35, 0.35)
    local t = wl.calendar.apocalypse
      and ("THE END TIMES — enemies %d"):format(S.enemies.n)
      or ("UNDER ATTACK — enemies %d"):format(S.enemies.n)
    love.graphics.print(t, cx - medFont:getWidth(t) / 2, 44)
  else
    local pv = wl:preview()
    local secs = math.max(0, math.floor(pv.secs))
    local t = ("HORDE IN %d:%02d"):format(math.floor(secs / 60), secs % 60)
    love.graphics.setFont(bigFont)
    love.graphics.setColor(secs <= 30 and { 0.95, 0.4, 0.4 } or { 0.84, 0.55, 0.95 })
    love.graphics.print(t, cx - bigFont:getWidth(t) / 2, 24)
  end
  love.graphics.setColor(0.9, 0.86, 0.95)
end

local function drawTopBar(S)
  local w = love.graphics.getWidth()
  love.graphics.setColor(0.055, 0.045, 0.085, 1.0)
  love.graphics.rectangle("fill", 0, 0, w, TOP_H)
  love.graphics.setColor(0.30, 0.22, 0.40)
  love.graphics.setLineWidth(1)
  love.graphics.line(0, TOP_H, w, TOP_H)

  local wl = S.waves
  local cal = wl.calendar
  love.graphics.setFont(debugFont)
  love.graphics.setColor(0.9, 0.86, 0.95)
  love.graphics.print(("%s · Year %d · Month %d%s")
    :format(Ages.age().name, cal.year, cal.month, cal.apocalypse and "  ·  THE END TIMES" or ""), 16, 10)

  -- Heart hp bar (left)
  local v = S.village
  local hbW, hbH = 240, 16
  love.graphics.setColor(0.10, 0.10, 0.13)
  love.graphics.rectangle("fill", 16, 32, hbW, hbH, 3)
  love.graphics.setColor(0.62, 0.28, 0.72)
  love.graphics.rectangle("fill", 16, 32, hbW * (v.hp / v.maxHp), hbH, 3)
  love.graphics.setColor(0.9, 0.86, 0.95)
  love.graphics.print(("Heart  %d / %d"):format(v.hp, v.maxHp), 22, 33)

  -- Resources (right)
  local res = ("Wood %d   Food %d   Stone %d   Clay %d   Bones %d   Faith %d   Corpses %d   Servants %d/%d   Army %d/%d   Golems %d   Idle %d   Devotion %d")
    :format(S.stock.wood, S.stock.food, S.stock.stone, S.stock.clay or 0, S.stock.bone or 0, math.floor(S.stock.faith or 0),
      math.floor(S.stock.corpse or 0), Villagers.population(), Buildings.popCap(),
      Villagers.countArmy(), S.armyCap(), Villagers.countGolems(), Villagers.idleAdults(),
      math.floor(Villagers.devotion or 50))
  love.graphics.print(res, w - 16 - debugFont:getWidth(res), 10)

  drawHordeTimer(S)

  -- Next-horde preview (centred, under the clock)
  if wl.phase == "village" then
    local pv = wl:preview()
    local parts = {}
    for _, kind in ipairs(pv.order) do
      local d = enemyData[kind]
      parts[#parts + 1] = pv.counts[kind] .. "× " .. (d and d.name or kind)
    end
    if pv.boss then
      local d = enemyData[pv.boss]
      parts[#parts + 1] = (d and d.name or pv.boss):upper()
    end
    local from = {}
    for _, e in ipairs({ "N", "E", "S", "W" }) do
      if pv.edges[e] then from[#from + 1] = e end
    end
    local line = "Next: " .. table.concat(parts, " · ")
    if #from > 0 and #from < 4 then line = line .. "  —  from " .. table.concat(from, ", ") end
    love.graphics.setFont(debugFont)
    love.graphics.setColor(0.95, 0.75, 0.55)
    love.graphics.print(line, w / 2 - debugFont:getWidth(line) / 2, 82)
    love.graphics.setColor(0.9, 0.86, 0.95)
  end

  -- Boss bar (just below the top bar)
  if wl.bossKind and wl.phase == "wave" then
    local E = S.enemies
    local ki = Enemies.kindIndex[wl.bossKind]
    local hp, mx = 0, 0
    for i = 1, E.n do
      if E.kind[i] == ki then hp = hp + E.hp[i]; mx = mx + E.maxHp[i] end
    end
    if mx > 0 then
      local bw, bh = 400, 12
      local bx, by = w / 2 - bw / 2, TOP_H + 6
      love.graphics.setColor(0.10, 0.10, 0.13)
      love.graphics.rectangle("fill", bx, by, bw, bh, 3)
      love.graphics.setColor(0.85, 0.15, 0.2)
      love.graphics.rectangle("fill", bx, by, bw * (hp / mx), bh, 3)
      love.graphics.setColor(0.95, 0.85, 0.9)
      love.graphics.setFont(smallFont)
      local d = enemyData[wl.bossKind]
      local bl = (d and d.name or wl.bossKind):upper()
      love.graphics.print(bl, w / 2 - smallFont:getWidth(bl) / 2, by + bh + 2)
    end
  end
end

-- ---------------------------------------------------------------------------
-- Bottom command bar
-- ---------------------------------------------------------------------------

local function drawCommandBarBg()
  local w, h = love.graphics.getWidth(), love.graphics.getHeight()
  local by = h - BOTTOM_H
  love.graphics.setColor(0.055, 0.045, 0.085, 1.0)
  love.graphics.rectangle("fill", 0, by, w, BOTTOM_H)
  local splitX = math.floor(w * 0.54)
  love.graphics.setColor(0.30, 0.22, 0.40)
  love.graphics.setLineWidth(1)
  love.graphics.line(splitX, by + 6, splitX, h - 6)
  love.graphics.setFont(debugFont)
  love.graphics.setColor(0.85, 0.78, 0.95)
  love.graphics.print(actionTitle, splitX + 12, by + 24)
end

local function drawRosterPanel(S)
  if not S.rosterOpen then return end
  local rows, total = rosterRows()
  local h = 36 + math.max(1, #rows) * ROSTER_ROW + 12
  love.graphics.setColor(0.08, 0.06, 0.12, 0.94)
  love.graphics.rectangle("fill", ROSTER_X, ROSTER_Y, ROSTER_W, h, 4)
  love.graphics.setColor(0.55, 0.32, 0.68)
  love.graphics.setLineWidth(1)
  love.graphics.rectangle("line", ROSTER_X, ROSTER_Y, ROSTER_W, h, 4)
  love.graphics.setFont(debugFont)
  love.graphics.setColor(0.85, 0.7, 0.95)
  local groups = {}
  if S.groups then
    for i = 1, 9 do
      local g = S.groups[i]
      if g and #g > 0 then groups[#groups + 1] = i .. ":" .. #g end
    end
  end
  local groupText = #groups > 0 and (" · groups " .. table.concat(groups, " ")) or ""
  love.graphics.print(("FLOCK — %d servants · %d army · %d golems · %d idle · Devotion %d%s")
    :format(Villagers.population(), Villagers.countArmy(), Villagers.countGolems(), Villagers.idleAdults(),
      math.floor(Villagers.devotion or 50), groupText),
    ROSTER_X + 10, ROSTER_Y + 8)
  if #rows == 0 then
    love.graphics.setColor(0.62, 0.55, 0.7)
    love.graphics.print("No servants remain.", ROSTER_X + 10, ROSTER_Y + 34)
  elseif total > #rows then
    love.graphics.setColor(0.62, 0.55, 0.7)
    love.graphics.print(("showing %d of %d"):format(#rows, total), ROSTER_X + 10, ROSTER_Y + h - 16)
  end
end

local HELP_LINES = {
  "GOAL",
  "Grow a cult, survive the yearly hordes, and birth the Antichrist.",
  "Gather wood, food, stone, and bones. Build houses, defenses, and research.",
  "The horde arrives in month 12. Clear it early to reclaim the rest of the year.",
  "",
  "CONTROLS",
  "Left click a servant, building, or the Heart to select it. Shift-click adds to the selection.",
  "Ctrl+1-9 stores a control group; Alt+1-9 recalls it. Group sizes appear in the roster.",
  "Multi-selected workers get bulk job buttons. Selected army units form up on right-click.",
  "Right click a tree, berry bush, rock, or building to assign the selected servant.",
  "Hold Shift while placing to keep building. Gates let your servants pass; enemies must break them.",
  "1-9 build from the active category · B toggles build mode · Tab opens the roster.",
  "Space summons the horde early · C customs · H help · Esc pause.",
  "WASD or arrows pan · mouse wheel zooms · F3 debug.",
  "Late game: the Coven brews potions, the Black Chapel raises Faith, the Spire delays hordes.",
  "The Catacomb lets a necromancer raise corpses into undead warriors.",
  "The Blood age unlocks Light Brainwash research; it opens the Barracks and Archery Range.",
  "Train brainwashed recruits with food and wood. They are army, not population.",
  "Release a recruit into the flock when housing is free, or volunteer an idle servant.",
  "Clay deposits feed Clay Pits and Kilns. Kilns fire clay golems; Rammed Earth hardens walls.",
  "Forester's Groves and Quarries renew wood and stone for long games.",
  "The Clay Idol gives passive Faith, and Kiln Firing unlocks ranged Fired Golems.",
  "Sappers break walls, summoners call grunts, and shieldbearers resist arrows; use catapults or golems.",
  "Wraiths pass through walls, and shamans heal nearby enemies; focus them first.",
  "Servants have names and traits. Devotion rises from sacrifices and horde survival, and falls with deaths.",
  "Select a servant, then open the Altar to choose that specific offering for a rite.",
  "",
  "FIRST STEPS",
  "1. Select a servant and right-click a resource node to gather.",
  "2. Build a house before making children (Economy tab).",
  "3. Mark two free adults as partners at a house, bind them, then Make a child.",
  "4. Build a tower, select it, and assign crew. Only staffed towers fire.",
  "5. Click the Heart to ascend. Complete customs and use the Altar rituals.",
}

function UI.drawHelp()
  local w, h = love.graphics.getWidth(), love.graphics.getHeight()
  love.graphics.setColor(0, 0, 0, 0.76)
  love.graphics.rectangle("fill", 0, 0, w, h)
  local pw = math.min(720, w - 40)
  local ph = math.min(h - 60, 44 + #HELP_LINES * 22 + 34)
  local px, py = (w - pw) / 2, (h - ph) / 2
  love.graphics.setColor(0.09, 0.07, 0.13, 0.98)
  love.graphics.rectangle("fill", px, py, pw, ph, 8)
  love.graphics.setColor(0.55, 0.32, 0.68)
  love.graphics.setLineWidth(1)
  love.graphics.rectangle("line", px, py, pw, ph, 8)
  love.graphics.setFont(medFont)
  love.graphics.setColor(0.85, 0.6, 0.95)
  local title = "HOW TO PLAY"
  love.graphics.print(title, px + (pw - medFont:getWidth(title)) / 2, py + 14)
  love.graphics.setFont(debugFont)
  local y = py + 48
  for i = 1, #HELP_LINES do
    local line = HELP_LINES[i]
    if i == 1 or line == "CONTROLS" or line == "FIRST STEPS" then
      love.graphics.setColor(0.95, 0.75, 0.55)
    else
      love.graphics.setColor(0.86, 0.82, 0.92)
    end
    love.graphics.print(line, px + 22, y)
    y = y + 22
  end
  love.graphics.setColor(0.62, 0.55, 0.7)
  local close = "H or Esc to close"
  love.graphics.print(close, px + pw - debugFont:getWidth(close) - 18, py + ph - 22)
end

-- ---------------------------------------------------------------------------
-- Objectives panel / toasts / debug
-- ---------------------------------------------------------------------------

local function drawChecklist(S)
  if S.checklistVisible == false then return 0 end
  local entries, stateOf = Checklist.list()
  local cur = Ages.age()
  local rows = {}
  for i = 1, #entries do
    local e = entries[i]
    local st = stateOf[e.id]
    if (st == "done" or st == "active") and (e.age == cur.id or e.age == nil) then
      rows[#rows + 1] = e
    end
  end
  local x = love.graphics.getWidth() - 244
  local y = TOP_H + 8
  local h = 30 + #rows * 32 + 22
  love.graphics.setColor(0.08, 0.06, 0.12, 0.9)
  love.graphics.rectangle("fill", x, y, 228, h, 4)
  love.graphics.setColor(0.55, 0.32, 0.68)
  love.graphics.setLineWidth(1)
  love.graphics.rectangle("line", x, y, 228, h, 4)
  love.graphics.setFont(debugFont)
  love.graphics.setColor(0.85, 0.7, 0.95)
  love.graphics.print(cur.name:upper(), x + 10, y + 6)
  local ry = y + 28
  for i = 1, #rows do
    local e = rows[i]
    local done = stateOf[e.id] == "done"
    love.graphics.setColor(done and 0.45 or 0.92, done and 0.7 or 0.86, done and 0.5 or 0.95)
    love.graphics.print((done and "✓ " or "· ") .. e.name, x + 10, ry)
    if not done then
      love.graphics.setColor(0.62, 0.55, 0.7)
      local line = e.desc
      if e.progress then
        local a, b = e.progress(S)
        line = line .. ("  %d/%d"):format(a, b)
      end
      love.graphics.print(line, x + 18, ry + 13)
    end
    ry = ry + 32
  end
  love.graphics.setColor(0.95, 0.75, 0.55)
  local foot
  if Ages.isEnd() then
    foot = "the end times await"
  elseif Ages.objectivesDone(cur.id) then
    foot = "Ascend at the Heart  ->  " .. Ages.next().name:gsub("Age of ", "")
  else
    foot = "Next: " .. Ages.next().name
  end
  love.graphics.print(foot, x + 10, y + h - 18)
  return h
end

local function drawToasts()
  local list = Checklist.toasts
  if #list == 0 then return end
  local w = love.graphics.getWidth()
  love.graphics.setFont(smallFont)
  local y = TOP_H + 12
  for i = 1, #list do
    local t = list[i]
    local a = math.min(1, t.t)
    love.graphics.setColor(0.72, 0.4, 0.85, a)
    love.graphics.print(t.text, w / 2 - smallFont:getWidth(t.text) / 2, y)
    if t.sub then
      love.graphics.setFont(debugFont)
      love.graphics.setColor(0.9, 0.82, 0.95, a)
      love.graphics.print(t.sub, w / 2 - debugFont:getWidth(t.sub) / 2, y + 20)
      love.graphics.setFont(smallFont)
      y = y + 40
    else
      y = y + 22
    end
  end
end

local function drawDebug(S, y0)
  love.graphics.setFont(debugFont)
  local x = love.graphics.getWidth() - 230
  local lines = {
    ("fps: %d"):format(love.timer.getFPS()),
    ("date: year %d, month %d%s"):format(S.waves.calendar.year, S.waves.calendar.month,
      S.waves.calendar.apocalypse and " (end times)" or ""),
    ("wave phase: %s"):format(S.waves.phase),
    ("enemies: %d"):format(S.enemies.n),
    ("servants: %d / %d"):format(Villagers.population(), Buildings.popCap()),
    ("army: %d / %d"):format(Villagers.countArmy(), S.armyCap()),
    ("buildings: %d"):format(S.buildings.n),
    ("walls: %d"):format(S.walls.n),
    ("projectiles: %d"):format(S.projectiles.n),
    ("particles: %d"):format(Particles.n),
    ("shots: %d"):format(S.towers.shots),
    ("step: %.2f ms"):format(S.stats.stepMs),
    ("sim: %.2f ms"):format(S.stats.simMs),
    ("draw: %.2f ms"):format(S.stats.drawMs),
    ("flow rebakes: %d"):format(S.flow.rebakes),
  }
  local top = y0 or 8
  love.graphics.setColor(0, 0, 0, 0.55)
  love.graphics.rectangle("fill", x - 8, top, 226, #lines * 16 + 12)
  love.graphics.setColor(0.7, 0.95, 0.7)
  for i, l in ipairs(lines) do
    love.graphics.print(l, x, top + 6 + (i - 1) * 16)
  end
  love.graphics.setColor(0.6, 0.6, 0.65)
  love.graphics.print("K +1k  shift+K +10k  F3 close", x, top + 6 + #lines * 16)
end

-- ---------------------------------------------------------------------------

function UI.draw(S)
  local w, h = love.graphics.getWidth(), love.graphics.getHeight()
  if S.flash and S.flash > 0 then
    love.graphics.setColor(0.55, 0.05, 0.10, S.flash)
    love.graphics.rectangle("fill", 0, 0, w, h)
  end

  local bs = UI.buildButtons(S)
  if S.mode == "playing" then
    drawTopBar(S)
    drawCommandBarBg()
    drawRosterPanel(S)
  end
  for _, b in ipairs(bs) do
    if b.buildType then b.active = S.buildMode and S.buildType == b.buildType end
    drawButton(b)
  end

  if S.mode == "playing" then
    local panelH = drawChecklist(S)
    drawToasts()
    if S.buildMode then
      love.graphics.setFont(debugFont)
      love.graphics.setColor(0.9, 0.86, 0.95)
      local hint = "Click to place " .. (buildingData[S.buildType] and buildingData[S.buildType].name or S.buildType)
        .. "  ·  hold Shift to keep building  ·  right-click to cancel"
      love.graphics.print(hint, w / 2 - debugFont:getWidth(hint) / 2, h - BOTTOM_H - 22)
    end
    if S.debug then drawDebug(S, TOP_H + 8 + panelH + 8) end
  elseif S.mode == "gameover" or S.mode == "victory" then
    love.graphics.setColor(0, 0, 0, 0.62)
    love.graphics.rectangle("fill", 0, 0, w, h)
    local rs = S.resultStats and S.resultStats() or {}
    love.graphics.setFont(bigFont)
    if S.mode == "gameover" then
      love.graphics.setColor(0.9, 0.2, 0.22)
      local titles = {
        fallen = "THE VILLAGE HAS FALLEN",
        extinct = "THE BLOODLINE ENDS",
        vessel = "THE VESSEL IS LOST",
        no_vessel = "NO VESSEL REMAINS",
      }
      local subs = {
        extinct = "No servant draws breath. The cult dies with them.",
        vessel = "The chosen one perished. The Antichrist will not come.",
        no_vessel = "The custom demands a couple, but none remain.",
      }
      local t = titles[S.ending] or titles.fallen
      love.graphics.print(t, w / 2 - bigFont:getWidth(t) / 2, h / 2 - 160)
      local sub = subs[S.ending]
      if sub then
        love.graphics.setFont(smallFont)
        love.graphics.setColor(0.85, 0.78, 0.9)
        love.graphics.print(sub, w / 2 - smallFont:getWidth(sub) / 2, h / 2 - 110)
      end
    else
      love.graphics.setColor(0.72, 0.4, 0.85)
      local born = S.ending == "birth"
      local t = born and "THE ANTICHRIST IS BORN" or "THE HORDE IS SATED... FOR NOW"
      love.graphics.print(t, w / 2 - bigFont:getWidth(t) / 2, h / 2 - 160)
      love.graphics.setFont(smallFont)
      love.graphics.setColor(0.8, 0.75, 0.9)
      local sub = born and "Nine months of fire. The prophecy is fulfilled." or "The horde years are survived... the prophecy stirs"
      if born and (S.victoryPower or 0) > 0 then
        sub = sub .. (" The vessel bore " .. S.victoryPower .. " pacts.")
      end
      love.graphics.print(sub, w / 2 - smallFont:getWidth(sub) / 2, h / 2 - 110)
    end
    local run = S.runConfig or {}
    local diff = modesData.difficulties[run.difficulty] and modesData.difficulties[run.difficulty].name or "Normal"
    local mode = modesData.modes[run.mode] and modesData.modes[run.mode].name or "Standard"
    local lines = {
      ("%s · %s · seed %s"):format(mode, diff, tostring(run.seed or "?")),
      ("Years survived: %d"):format(rs.years or 0),
      ("Hordes survived: %d"):format(rs.hordes or 0),
      ("Enemies killed: %d"):format(rs.kills or 0),
      ("Servants lost: %d"):format(rs.deaths or 0),
      ("Births: %d"):format(rs.births or 0),
      ("Sacrifices: %d"):format(rs.sacrifices or 0),
      ("Peak population: %d"):format(rs.peakPopulation or 0),
      ("Buildings built: %d"):format(rs.buildingsBuilt or 0),
      ("Final Devotion: %d"):format(rs.devotion or 0),
      ("Antichrist pacts: %d"):format(rs.pacts or 0),
    }
    love.graphics.setFont(debugFont)
    love.graphics.setColor(0.82, 0.76, 0.92)
    local startY = h / 2 - 75
    for i = 1, #lines do
      love.graphics.print(lines[i], w / 2 - debugFont:getWidth(lines[i]) / 2, startY + (i - 1) * 19)
    end
  end

  if S.mode == "playing" then
    local mx, my = love.mouse.getPosition()
    local text = worldTooltip(S, mx, my)
    if text then drawTooltip(text, mx, my) end
  end
end

return UI
