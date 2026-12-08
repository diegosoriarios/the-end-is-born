local Grid = require("src.sim.grid")
local SpatialHash = require("src.sim.spatialhash")
local Enemies = require("src.sim.enemies")
local Towers = require("src.sim.towers")
local Projectiles = require("src.sim.projectiles")
local EnemyShots = require("src.sim.enemyShots")
local Village = require("src.sim.village")
local Waves = require("src.sim.waves")
local Walls = require("src.sim.walls")
local Buildings = require("src.sim.buildings")
local Villagers = require("src.sim.villagers")
local Military = require("src.sim.military")
local Constructs = require("src.sim.constructs")
local Rites = require("src.sim.rites")
local Checklist = require("src.sim.checklist")
local Ages = require("src.sim.ages")
local Research = require("src.sim.research")
local Occult = require("src.sim.occult")
local Stats = require("src.sim.stats")
local Nodes = require("src.sim.nodes")
local Flow = require("src.sim.flowfield")
local Camera = require("src.core.camera")
local Particles = require("src.fx.particles")
local Audio = require("src.audio.audio")
local Persistence = require("src.core.persistence")
local Save = require("src.core.save")
local Render = require("src.render.render")
local UI = require("src.ui.ui")
local resData = require("src.data.resources")
local vData = require("src.data.villagers")
local buildingData = require("src.data.buildings")
local modesData = require("src.data.modes")

local State = {}

State.CORPSE_CAP = 40

function State.addCorpse(n)
  State.stock.corpse = math.min(State.CORPSE_CAP, (State.stock.corpse or 0) + (n or 1))
end

function State.canAfford(cost)
  if not cost then return true end
  for res, amt in pairs(cost) do
    if (State.stock[res] or 0) < amt then return false end
  end
  return true
end

local function pay(cost)
  for res, amt in pairs(cost) do
    State.stock[res] = State.stock[res] - amt
  end
end

local function spawnBurst(count)
  local W, H = Grid.pixelWidth(), Grid.pixelHeight()
  local m = 24
  for _ = 1, count do
    local edge = love.math.random(0, 3)
    local x, y
    if edge == 0 then
      x, y = love.math.random(m, W - m), m
    elseif edge == 1 then
      x, y = love.math.random(m, W - m), H - m
    elseif edge == 2 then
      x, y = m, love.math.random(m, H - m)
    else
      x, y = W - m, love.math.random(m, H - m)
    end
    Enemies.spawn(x, y, "grunt", 1)
  end
end

local function buildStressWalls(v)
  local cx, cy = Grid.worldToTile(v.x, v.y)
  local R = 7
  for gx = cx - R, cx + R do
    if not (gx >= cx - 1 and gx <= cx + 1) and Walls.canPlace(gx, cy - R) then
      Walls.place(gx, cy - R)
    end
    if not (gx >= cx - 1 and gx <= cx + 1) and Walls.canPlace(gx, cy + R) then
      Walls.place(gx, cy + R)
    end
  end
  for gy = cy - R + 1, cy + R - 1 do
    if not (gy >= cy - 1 and gy <= cy + 1) and Walls.canPlace(cx - R, gy) then
      Walls.place(cx - R, gy)
    end
    if not (gy >= cy - 1 and gy <= cy + 1) and Walls.canPlace(cx + R, gy) then
      Walls.place(cx + R, gy)
    end
  end
end

function State.newRunConfig()
  return {
    mode = "standard",
    difficulty = "normal",
    seed = love.math.random(100000, 999999),
    postVictory = false,
  }
end

function State.applyRunConfig(cfg)
  cfg = cfg or State.newRunConfig()
  cfg.mode = modesData.modes[cfg.mode] and cfg.mode or "standard"
  cfg.difficulty = modesData.difficulties[cfg.difficulty] and cfg.difficulty or "normal"
  cfg.seed = cfg.seed or love.math.random(100000, 999999)
  cfg.postVictory = cfg.postVictory or false
  State.runConfig = cfg
  local diff = modesData.difficulties[cfg.difficulty]
  if State.waves then
    State.waves.difficulty = diff
    State.waves.countMul = diff.countMul or 1
    State.waves.mode = cfg.mode
    State.waves.victoryEnabled = cfg.mode ~= "endless" and not cfg.postVictory
  end
  Enemies.setDamageMultiplier(diff.damageMul or 1)
  State.postVictory = cfg.postVictory
end

function State.startRun(config)
  State.pendingRunConfig = config or State.newRunConfig()
  State.reset()
end

function State.continueAfterVictory()
  if State.mode ~= "victory" then return false end
  State.postVictory = true
  State.runConfig.mode = "endless"
  State.runConfig.postVictory = true
  State.waves.mode = "endless"
  State.waves.victoryEnabled = false
  State.mode = "playing"
  State.paused = false
  State.ending = nil
  return true
end

function State.resultStats()
  local cal = State.waves and State.waves.calendar or { year = 0 }
  local rs = State.runStats or {}
  return {
    years = cal.year or 0,
    hordes = State.waves and State.waves.hordesSurvived or 0,
    kills = Enemies.kills or 0,
    deaths = Villagers.deaths or 0,
    births = rs.births or 0,
    sacrifices = Checklist.sacrifices or 0,
    peakPopulation = rs.peakPopulation or Villagers.population(),
    buildingsBuilt = rs.buildingsBuilt or 0,
    devotion = math.floor(Villagers.devotion or 50),
    pacts = State.victoryPower or 0,
  }
end

function State.reset()
  UI.load()
  local cfg = State.pendingRunConfig or State.runConfig or State.newRunConfig()
  State.pendingRunConfig = nil
  State.mode = "playing"
  State.runSetupOpen = false
  State.runConfig = cfg
  State.postVictory = cfg.postVictory or false
  State.runStats = { births = 0, buildingsBuilt = 0, peakPopulation = 0 }
  State.helpOpen = false
  State.confirm = nil
  State.rosterOpen = false
  State.menuNotice = nil
  State.loadedFromBackup = false
  State.moveBuilding = nil
  State.moveGx = nil
  State.moveGy = nil
  State.buildMode = false
  State.buildType = "arrow_tower"
  State.buildCategory = "defense"
  State.debug = false
  State.accumulator = 0
  State.selection = nil
  State.selectedUnits = {}
  State.groups = {}
  State.ritualVictim = nil
  State.pairPick = {}
  State.follow = false
  State.checklistVisible = true
  Grid.resetOccupancy()
  Particles.clear()
  Stats.reset()
  State.flash = 0
  State._prevHp = nil
  State._devotionHorde = 0
  State.hash = SpatialHash.new(Grid.TILE)
  Enemies.n = 0
  Towers.clear()
  Projectiles.n = 0
  EnemyShots.n = 0
  Walls.clear()
  Buildings.clear()
  Villagers.clear()
  Nodes.clear()
  State.stock = {
    wood = resData.starting.wood,
    food = resData.starting.food,
    stone = resData.starting.stone,
    clay = resData.starting.clay or 0,
    bone = resData.starting.bone or 0,
    faith = resData.starting.faith or 0,
    corpse = resData.starting.corpse or 0,
  }
  local startDiff = modesData.difficulties[cfg.difficulty] or modesData.difficulties.normal
  local startMul = startDiff.startResMul or 1
  for res, amt in pairs(State.stock) do
    State.stock[res] = math.floor((amt or 0) * startMul)
  end
  State.village = Village.new(Grid.pixelWidth() / 2, Grid.pixelHeight() / 2)
  State.enemies = Enemies
  State.towers = Towers
  State.projectiles = Projectiles
  State.enemyShots = EnemyShots
  State.walls = Walls
  State.buildings = Buildings
  State.villagers = Villagers
  State.nodes = Nodes
  State.flow = Flow
  State.waves = Waves.new()
  State.applyRunConfig(cfg)
  State.checklist = Checklist
  State.occult = Occult
  Checklist.reset()
  Ages.reset()
  Research.reset()
  Occult.reset()
  Villagers.onSacrificed = function(v)
    Checklist.sacrifices = Checklist.sacrifices + 1
    if v and v.ritual then
      Rites.apply(v.ritual, State, v)
    else
      Villagers.addDevotion(1 + Villagers.traitSacrifice(v))
    end
  end
  Villagers.onHeartSacrifice = function(v)
    if v and v.ritual == "heal" then
      local d = buildingData.village_center
      State.village.hp = math.min(State.village.maxHp, State.village.hp + (d.sacrificeHeal or 40))
      Villagers.addDevotion(2)
      Checklist.notice("THE HEART ENDURES", "+" .. (d.sacrificeHeal or 40) .. " hp")
    else
      Villagers.addDevotion(2)
      Ages.onVictim(State)
    end
  end
  Villagers.onDeath = function()
    Villagers.addDevotion(-0.5)
    State.addCorpse(1)
    if not Buildings.hasRole("graveyard") then return end
    State.stock.bone = (State.stock.bone or 0) + (buildingData.graveyard.bonesPerDeath or 0)
    for i = 1, Buildings.n do
      if Buildings.kind[i] == "graveyard" and Buildings.built[i] then
        Buildings.graves[i] = (Buildings.graves[i] or 0) + 1
        break
      end
    end
  end
  Villagers.onUndeadDeath = function(v)
    if v and v.warrior then State.addCorpse(1) end
  end
  Villagers.onSoldierDeath = function()
    Villagers.addDevotion(-0.25)
    State.addCorpse(1)
  end
  Villagers.onNotice = function(text, sub)
    Checklist.notice(text, sub)
  end
  Enemies.onDeath = function(kind)
    State.addCorpse(kind == "behemoth" and 3 or 1)
  end
  State.ending = nil
  State.victoryPower = nil
  State.stats = { simMs = 0, drawMs = 0, frameMs = 0, stepMs = 0 }
  State.villageCells = Grid.cellsInCircle(State.village.x, State.village.y, State.village.r)
  for _, c in ipairs(State.villageCells) do
    Grid.occupancy[c] = Grid.OCC_VILLAGE
  end
  local rebake = function() Flow.rebake(State.villageCells) end
  Walls.setRebuildHook(rebake)
  Buildings.setRebuildHook(rebake)
  Buildings.setRemoveHook(function(destroyed, movedFrom, movedTo, wx, wy)
    Villagers.onBuildingRemoved(destroyed, movedFrom, movedTo)
    if wx then Nodes.removeAt(wx, wy) end
  end)
  Buildings.setBuiltHook(function(i)
    if State.runStats then State.runStats.buildingsBuilt = (State.runStats.buildingsBuilt or 0) + 1 end
    local d = buildingData[Buildings.kind[i]]
    if d and d.role == "farm" and d.food then
      Nodes.add(d.food, Buildings.x[i], Buildings.y[i])
    elseif d and d.node then
      Nodes.add(d.node, Buildings.x[i], Buildings.y[i])
    end
  end)
  Flow.rebake(State.villageCells)
  Nodes.generate(State.village, State.runConfig.seed)
  for f = 1, vData.startFamilies do
    Villagers.spawn(State.village.x + 30 + (f - 1) * 16, State.village.y - 20, "m", f)
    Villagers.spawn(State.village.x + 30 + (f - 1) * 16, State.village.y + 20, "f", f)
  end
  State.runStats.peakPopulation = Villagers.population()
  State.smoke = nil
  State.stress = nil
  State.menu = nil
  if love.filesystem.getInfo("menu.flag") then
    State.menu = 300
    State.settingsOpen = false
  elseif love.filesystem.getInfo("shot.flag") then
    State.shot = 300
    State.shotAction = 240
  elseif love.filesystem.getInfo("save.flag") then
    State.save = 400
    State.saveAction = 340
  elseif love.filesystem.getInfo("content.flag") then
    State.content = 10
  elseif love.filesystem.getInfo("ages.flag") then
    State.ages = 600
    State.agesAction = 540
    State.agesDone = false
  elseif love.filesystem.getInfo("research.flag") then
    State.research = 900
    State.researchAction = 840
    State.researchDone = false
    State.researchSchool = nil
  elseif love.filesystem.getInfo("farm.flag") then
    State.farm = 5
    State.farmAction = 3
  elseif love.filesystem.getInfo("grave.flag") then
    State.grave = 40
    State.graveAction = 30
  elseif love.filesystem.getInfo("war.flag") then
    State.war = 700
    State.warAction = 640
    State.warPhase = "setup"
    State.warMob, State.warHealOk, State.warConfOk = false, false, false
  elseif love.filesystem.getInfo("assign.flag") then
    State.assign = 20
    State.assignAction = 10
  elseif love.filesystem.getInfo("path.flag") then
    State.path = 900
    State.pathAction = 840
    State.pathReached = false
    State.pathSolid = false
    State.pathWallCount = 0
  elseif love.filesystem.getInfo("spit.flag") then
    State.spit = 600
    State.spitAction = 540
    State.spitOk = false
  elseif love.filesystem.getInfo("pair.flag") then
    State.pair = 10
    State.pairAction = 5
  elseif love.filesystem.getInfo("ux.flag") then
    State.ux = 10
    State.uxAction = 6
  elseif love.filesystem.getInfo("occult.flag") then
    State.occ = 10
    State.occAction = 6
  elseif love.filesystem.getInfo("necro.flag") then
    State.necro = 40
    State.necroAction = 34
    State.necroPhase = "setup"
    State.necroWarrior = nil
    State.necroEnemy = nil
    State.necroCorpse = 0
  elseif love.filesystem.getInfo("company.flag") then
    State.company = 70
    State.companyAction = 60
    State.companyPhase = "setup"
    State.companyEnemy = nil
    State.companySword = nil
    State.companyArcher = nil
  elseif love.filesystem.getInfo("controls.flag") then
    State.controls = 4
    State.controlsAction = 3
  elseif love.filesystem.getInfo("gates.flag") then
    State.gates = 4
    State.gatesAction = 3
  elseif love.filesystem.getInfo("resources.flag") then
    State.resources = 4
    State.resourcesAction = 3
  elseif love.filesystem.getInfo("enemies.flag") then
    State.enemyTest = 4
    State.enemyHarnessAction = 3
  elseif love.filesystem.getInfo("identity.flag") then
    State.identity = 4
    State.identityAction = 3
  elseif love.filesystem.getInfo("rites.flag") then
    State.ritesTest = 4
    State.ritesAction = 3
  elseif love.filesystem.getInfo("modes.flag") then
    State.modeTest = 4
    State.modeAction = 3
  elseif love.filesystem.getInfo("seed.flag") then
    State.seedTest = 4
    State.seedAction = 3
  elseif love.filesystem.getInfo("results.flag") then
    State.resultsTest = 4
    State.resultsAction = 3
  elseif love.filesystem.getInfo("smoke.flag") then
    State.smoke = 2600
    State.smokeAction = 2570
  elseif love.filesystem.getInfo("stress.flag") then
    State.stress = 3600
    State.stressAction = 3540
    State.stressFrames = 0
    State.stressT0 = nil
  elseif love.filesystem.getInfo("stress2.flag") then
    State.stress2 = 1800
    State.stress2Action = 1740
    State.stressFrames = 0
    State.stressT0 = nil
  elseif love.filesystem.getInfo("test.flag") then
    State.test = 900
    State.testAction = 840
  elseif love.filesystem.getInfo("life.flag") then
    State.life = 900
    State.lifeAction = 840
    State.lifePhase = "setup"
    State.lifeGestate = nil
  end
  State.harness = (State.smoke or State.stress or State.stress2 or State.test or State.life or State.menu or State.shot or State.save or State.content or State.ages or State.research or State.farm or State.grave or State.war or State.assign or State.path or State.spit or State.pair or State.ux or State.occ or State.necro or State.company
    or State.controls or State.gates or State.resources or State.enemyTest or State.identity or State.ritesTest
    or State.modeTest or State.seedTest or State.resultsTest) and true or false
  State.paused = false
  State._savedYear = State.waves.calendar.year
  State._pendingSave = false
  if State.harness then
    Audio.setEnabled(false)
  end
  Camera.reset()
end

local function stressUpdate()
  local v = State.village
  if State.stress == State.stressAction then
    State.waves:skip()
    v.hp = 1e9
    v.maxHp = 1e9
    local spots = { { 3, 0 }, { -3, 0 }, { 0, 3 }, { 0, -3 } }
    for _, s in ipairs(spots) do
      local gx, gy = Grid.worldToTile(v.x + s[1] * Grid.TILE, v.y + s[2] * Grid.TILE)
      if Towers.canPlace(gx, gy, v) then
        local b = Towers.place(gx, gy)
        Villagers.assignCrew(b)
      end
    end
    buildStressWalls(v)
    print("[stress] towers + wall ring placed, spawning 10000 enemies")
  elseif State.stress < State.stressAction and Enemies.n < 10000 then
    spawnBurst(100)
  end
  if Enemies.n >= 10000 and not State.stressT0 then
    State.stressT0 = love.timer.getTime()
    State.stressFrames = 0
    print("[stress] full swarm spawned, measuring...")
  end
  if State.stressT0 then
    State.stressFrames = State.stressFrames + 1
    if State.stressFrames % 300 == 0 then
      print(("[stress] %5.1fs: enemies=%d frameMs=%.1f stepMs=%.1f drawMs=%.1f kills=%d shots=%d hits=%d")
        :format(State.stressFrames / 60, Enemies.n, State.stats.frameMs, State.stats.stepMs, State.stats.drawMs, Enemies.kills, Towers.shots, Projectiles.hits))
    end
  end
  if State.stress <= 0 then
    if State.stressT0 then
      local elapsed = love.timer.getTime() - State.stressT0
      print(("[stress] done: frames=%d elapsed=%.1fs avgFps=%.1f enemies=%d villageHp=%d wallsLeft=%d rebakes=%d")
        :format(State.stressFrames, elapsed, State.stressFrames / elapsed, Enemies.n, State.village.hp, Walls.n, Flow.rebakes))
    else
      print("[stress] done: swarm never fully spawned")
    end
    love.event.quit()
    State.stress = nil
  end
end

local function stress2Update()
  local v = State.village
  if State.stress2 == State.stress2Action then
    State.waves:skip()
    v.hp = 1e9
    v.maxHp = 1e9
    local spots = { { 3, 0 }, { -3, 0 }, { 0, 3 }, { 0, -3 } }
    for _, s in ipairs(spots) do
      local gx, gy = Grid.worldToTile(v.x + s[1] * Grid.TILE, v.y + s[2] * Grid.TILE)
      if Towers.canPlace(gx, gy, v) then
        local b = Towers.place(gx, gy)
        Villagers.assignCrew(b)
      end
    end
    print("[stress2] 4 towers, no walls, spawning 2000 enemies")
  elseif State.stress2 < State.stress2Action and Enemies.n < 2000 then
    spawnBurst(50)
  end
  if Enemies.n >= 2000 and not State.stressT0 then
    State.stressT0 = love.timer.getTime()
    State.stressFrames = 0
  end
  if State.stressT0 then
    State.stressFrames = State.stressFrames + 1
  end
  if State.stress2 <= 0 then
    if State.stressT0 then
      local elapsed = love.timer.getTime() - State.stressT0
      print(("[stress2] done: frames=%d elapsed=%.1fs avgFps=%.1f enemies=%d kills=%d shots=%d hits=%d stepMs=%.1f")
        :format(State.stressFrames, elapsed, State.stressFrames / elapsed, Enemies.n, Enemies.kills, Towers.shots, Projectiles.hits, State.stats.stepMs))
    else
      print("[stress2] done: swarm never fully spawned")
    end
    love.event.quit()
    State.stress2 = nil
  end
end

local function testUpdate()
  local v = State.village
  if State.test == State.testAction then
    State.waves:skip()
    v.hp = 1e9
    v.maxHp = 1e9
    local gx, gy = Grid.worldToTile(v.x + 3 * Grid.TILE, v.y)
    local b = Towers.place(gx, gy)
    Villagers.assignCrew(b)
    for k = 0, 11 do
      Enemies.spawn(v.x + 150 + (k % 4) * 18, v.y - 40 + math.floor(k / 4) * 30, "grunt", 1)
    end
    print("[test] tower + 12 enemies spawned")
  end
  if State.test <= 0 then
    print(("[test] done: enemies=%d kills=%d shots=%d hits=%d villageHp=%d")
      :format(Enemies.n, Enemies.kills, Towers.shots, Projectiles.hits, State.village.hp))
    love.event.quit()
    State.test = nil
  end
end

local function lifeUpdate()
  local v = State.village
  if State.lifeAction and State.life == State.lifeAction then
    v.hp, v.maxHp = 1e9, 1e9
    local function tile(dx, dy)
      return Grid.worldToTile(v.x + dx * Grid.TILE, v.y + dy * Grid.TILE)
    end
    local hx, hy = tile(4, 0)
    local houseA = Buildings.place(hx, hy, "house", true)
    local bx, by = tile(-4, 0)
    local houseB = Buildings.place(bx, by, "house", true)
    local ax, ay = tile(0, 4)
    local altar = Buildings.place(ax, ay, "altar", true)
    local okA = Villagers.bindCouple(houseA)
    local okB = Villagers.bindCouple(houseB)
    Villagers.choose(houseA)
    Villagers.makeChild(houseB, State)
    local conc = Villagers.startConception(altar)
    print(("[life] setup: coupleA=%s coupleB=%s conceive=%s"):format(tostring(okA), tostring(okB), tostring(conc)))
    State.lifePhase = "walk"
    State.lifeAction = nil
  end
  if State.lifePhase == "walk" then
    local c = Villagers.chosenCouple()
    if c and c.conceived then
      State.lifePhase = "gestate"
      State.lifeGestate = State.life - 90
      print("[life] conceived — the end times begin")
    end
  elseif State.lifePhase == "gestate" and State.lifeGestate and State.life == State.lifeGestate then
    State.waves.calendar.epoch = State.waves.calendar.epoch + 9
    print("[life] advanced 9 months")
  end
  if State.mode == "victory" or State.mode == "gameover" or State.life <= 0 then
    local children = 0
    for _, vv in ipairs(Villagers.list) do
      if not vv.dead and vv.age == "child" then children = children + 1 end
    end
    print(("[life] done: mode=%s ending=%s conceived=%s apocalypse=%s couples=%d children=%d servants=%d")
      :format(State.mode, tostring(State.ending), tostring(Villagers.conceived), tostring(State.waves.calendar.apocalypse),
        #Villagers.couples, children, Villagers.count()))
    love.event.quit()
    State.life = nil
  end
end

local function shotUpdate()
  local v = State.village
  if State.shotAction and State.shot == State.shotAction then
    v.hp, v.maxHp = 1e9, 1e9
    local function place(dx, dy, kind)
      local gx, gy = Grid.worldToTile(v.x + dx * Grid.TILE, v.y + dy * Grid.TILE)
      if Buildings.canPlace(gx, gy, v) then return Buildings.place(gx, gy, kind, true) end
      return 0
    end
    local tw = place(3, 0, "arrow_tower")
    local ba = place(-3, 0, "ballista")
    local house = place(0, 4, "house")
    place(5, 3, "house")
    place(0, -3, "altar")
    place(4, -4, "farm")
    if tw > 0 then Villagers.assignCrew(tw) end
    if ba > 0 then Villagers.assignCrew(ba) end
    for gx = -3, 3 do
      local wx, wy = Grid.worldToTile(v.x + gx * Grid.TILE, v.y + 6 * Grid.TILE)
      if Walls.canPlace(wx, wy) then Walls.place(wx, wy) end
    end
    local kinds = { "grunt", "runner", "brute", "spitter", "grunt", "grunt" }
    for k = 1, 44 do
      local kind = kinds[(k % #kinds) + 1]
      Enemies.spawn(v.x + 190 + (k % 6) * 18, v.y - 120 + math.floor(k / 6) * 18, kind, 1)
    end
    Camera.zoom = 1.6
    Camera.x = v.x + 120
    Camera.y = v.y - 40
    Camera.clamp()
    -- showcase the house (couple / Make a child) panel + hidden locked tabs
    Checklist.load({ "first_union", "prove_flock", "flock_grows" }, 0, 0)
    Ages.load(1)
    State.stock.wood, State.stock.stone, State.stock.bone, State.stock.food = 300, 300, 60, 120
    place(-4, 4, "graveyard")
    if house > 0 then
      Villagers.bindCouple(house)
      State.selection = { building = house }
    else
      State.selection = { heart = true }
    end
    State.shotAction = nil
  end
  if State.shot and State.shot <= 40 then State.flash = 0 end
  if State.shot <= 0 then
    print("[shot] done: captured shot.png")
    love.event.quit()
    State.shot = nil
  end
end

local function saveUpdate()
  local v = State.village
  if State.saveAction and State.save == State.saveAction then
    v.hp, v.maxHp = 1e9, 1e9
    State.stock.wood, State.stock.food = 777, 555
    State.stock.bone = 42
    State.stock.corpse = 13
    local hx, hy = Grid.worldToTile(v.x + 4 * Grid.TILE, v.y)
    local house = Buildings.place(hx, hy, "house", true)
    local ax, ay = Grid.worldToTile(v.x, v.y + 4 * Grid.TILE)
    Buildings.place(ax, ay, "altar", true)
    local bx, by = Grid.worldToTile(v.x - 4 * Grid.TILE, v.y)
    local tower = Buildings.place(bx, by, "arrow_tower", true)
    local gx, gy = Grid.worldToTile(v.x + 4 * Grid.TILE, v.y + 4 * Grid.TILE)
    local grave = Buildings.place(gx, gy, "graveyard", true)
    Buildings.graves[grave] = 7
    Research.purchased["sharp_bolts"] = true
    Stats.apply(Research.def("sharp_bolts").effect)
    Villagers.bindCouple(house)
    Villagers.choose(house)
    Villagers.spawnUndeadWarrior(v.x + 5 * Grid.TILE, v.y, v.x + 5 * Grid.TILE, v.y)
    State.waves.phase = "wave"
    State.waves.clock = 12.5
    State.waves.ti = 3
    Enemies.n = 0
    local kinds = { "grunt", "spitter", "brute" }
    for k = 1, 3 do
      Enemies.spawn(v.x + 220 + k * 20, v.y - 40 + k * 8, kinds[k], 1)
    end
    Projectiles.n = 0
    EnemyShots.n = 0
    Projectiles.spawn(v.x + 40, v.y - 20, v.x + 120, v.y - 20, 160, 3)
    EnemyShots.spawn(v.x - 40, v.y + 20, v.x - 120, v.y + 20, 120, 2)
    Villagers.mobilized = true
    local mobV = Villagers.list[1]
    if mobV then
      mobV.mob = { job = "wood", state = "toNode", building = nil, altar = nil, buildTarget = 0 }
    end
    State._saveBefore = {
      buildings = Buildings.n, wood = State.stock.wood, couples = #Villagers.couples,
      year = State.waves.calendar.year, month = State.waves.calendar.month,
      villagers = #Villagers.list, nodes = #Nodes.list,
      bone = State.stock.bone, corpse = State.stock.corpse, tower = tower, grave = grave,
      crewCount = Buildings.crewCount[tower], graveCount = 7, warriorCount = Villagers.countWarriors(),
      phase = State.waves.phase, clock = State.waves.clock, ti = State.waves.ti,
      enemies = Enemies.n, projectiles = Projectiles.n, shots = EnemyShots.n,
      enemyKind = Enemies.n > 0 and Enemies.KINDS[Enemies.kind[1]] or "",
      mobilized = Villagers.mobilized, mobId = mobV and mobV.id or nil,
    }
    local b = State._saveBefore
    local ok = Persistence.save(State, true)
    State.stock.wood, State.stock.food, State.stock.bone = 0, 0, 0
    Buildings.clear()
    Walls.clear()
    Villagers.clear()
    Enemies.n, Projectiles.n, EnemyShots.n = 0, 0, 0
    Nodes.list = {}
    print(("[save] wrote=%s before: b=%d wood=%d bone=%d couples=%d y=%d m=%d villagers=%d nodes=%d phase=%s clock=%.1f ti=%d actors=%d/%d/%d")
      :format(tostring(ok), b.buildings, b.wood, b.bone, b.couples, b.year, b.month, b.villagers,
        b.nodes, b.phase, b.clock, b.ti, b.enemies, b.projectiles, b.shots))
    State.saveAction = nil
  elseif State.saveAction == nil and not State._saveDone then
    State._saveDone = true
    local ok = Persistence.load(State)
    local a = {
      buildings = Buildings.n, wood = State.stock.wood, couples = #Villagers.couples,
      year = State.waves.calendar.year, month = State.waves.calendar.month,
      villagers = #Villagers.list, nodes = #Nodes.list,
      bone = State.stock.bone, corpse = State.stock.corpse, warriorCount = Villagers.countWarriors(),
      phase = State.waves.phase, clock = State.waves.clock, ti = State.waves.ti,
      enemies = Enemies.n, projectiles = Projectiles.n, shots = EnemyShots.n,
      enemyKind = Enemies.n > 0 and Enemies.KINDS[Enemies.kind[1]] or "",
      mobilized = Villagers.mobilized,
    }
    local b = State._saveBefore
    local crewOk = Buildings.maxCrew[b.tower] == (buildingData.arrow_tower.crew or 0)
      and Buildings.crewCount[b.tower] == b.crewCount
    local graveOk = Buildings.graves[b.grave] == b.graveCount
    local researchOk = Research.has("sharp_bolts") and Stats.value("towerDamage") > 1.0
    local actorsOk = a.enemies == b.enemies and a.projectiles == b.projectiles and a.shots == b.shots
      and a.enemyKind == b.enemyKind
    local warriorOk = a.warriorCount == b.warriorCount
    local waveOk = a.phase == b.phase and math.abs(a.clock - b.clock) < 1e-6 and a.ti == b.ti
      and a.mobilized == b.mobilized
    local mobOk = false
    for _, vv in ipairs(Villagers.list) do
      if vv.id == b.mobId then
        mobOk = vv.mob ~= nil and vv.mob.job == "wood" and vv.mob.state == "toNode"
      end
    end
    local match = ok and a.buildings == b.buildings and a.wood == b.wood and a.couples == b.couples
      and a.year == b.year and a.month == b.month and a.villagers == b.villagers and a.nodes == b.nodes
      and a.bone == b.bone and a.corpse == b.corpse and warriorOk and crewOk and graveOk and researchOk and actorsOk and waveOk and mobOk
    local backupOk = false
    if match then
      local snap = Persistence.snapshot(State)
      if Save.write(snap) and Save.write(snap) then
        love.filesystem.write(Save.PATH, "{broken")
        local recovered = Save.read()
        backupOk = recovered ~= nil and recovered.version == snap.version
        if backupOk then love.filesystem.write(Save.PATH, love.filesystem.read(Save.BACKUP)) end
      end
    end
    match = match and backupOk
    print(("[save] loaded=%s after: b=%d wood=%d bone=%d couples=%d y=%d m=%d villagers=%d nodes=%d phase=%s clock=%.1f ti=%d actors=%d/%d/%d crew=%s grave=%s research=%s actorsOk=%s waveOk=%s mobOk=%s warrior=%s backup=%s match=%s")
      :format(tostring(ok), a.buildings, a.wood, a.bone, a.couples, a.year, a.month, a.villagers,
        a.nodes, a.phase, a.clock, a.ti, a.enemies, a.projectiles, a.shots,
        tostring(crewOk), tostring(graveOk), tostring(researchOk),
        tostring(actorsOk), tostring(waveOk), tostring(mobOk), tostring(warriorOk), tostring(backupOk), tostring(match)))
    love.event.quit()
    State.save = nil
  end
  if State.save and State.save <= 0 then
    love.event.quit()
    State.save = nil
  end
end

local function contentUpdate()
  if State.content ~= 8 then return end
  local buildingData = require("src.data.buildings")
local modesData = require("src.data.modes")
  local ageData = require("src.data.ages")
  local entries = require("src.data.checklist")
  local ageId = {}
  for i = 1, #ageData do ageId[ageData[i].id] = true end
  local problems, count = 0, 0
  for kind, d in pairs(buildingData) do
    count = count + 1
    if d.role ~= "heart" then
      if not d.name then print("[content] missing name: " .. kind); problems = problems + 1 end
      if not d.role then print("[content] missing role: " .. kind); problems = problems + 1 end
      if not d.render then print("[content] missing render: " .. kind); problems = problems + 1 end
      if d.buildable ~= false and d.cost and not d.order then print("[content] buildable missing order: " .. kind); problems = problems + 1 end
      if d.upgradeTo and not buildingData[d.upgradeTo.kind] then print("[content] bad upgradeTo: " .. kind); problems = problems + 1 end
      if d.age and not ageId[d.age] then print("[content] bad age: " .. kind .. " -> " .. tostring(d.age)); problems = problems + 1 end
    end
  end
  for i = 1, #entries do
    if entries[i].age and not ageId[entries[i].age] then
      print("[content] bad custom age: " .. entries[i].id .. " -> " .. tostring(entries[i].age)); problems = problems + 1
    end
  end
  local researchData = require("src.data.research")
  local rcount = 0
  for id, r in pairs(researchData) do
    rcount = rcount + 1
    if not r.name then print("[content] research missing name: " .. id); problems = problems + 1 end
    if r.age and not ageId[r.age] then print("[content] research bad age: " .. id); problems = problems + 1 end
    if not r.effect then print("[content] research missing effect: " .. id); problems = problems + 1 end
  end
  print(("[content] research=%d"):format(rcount))
  local order = Buildings.buildOrder()
  local names = {}
  for _, e in ipairs(order) do names[#names + 1] = e.kind end
  print(("[content] buildings=%d buildable=%d ages=%d order=%s problems=%d")
    :format(count, #order, #ageData, table.concat(names, ","), problems))
  love.event.quit()
  State.content = nil
end

local function agesUpdate()
  if State.agesAction and State.ages == State.agesAction then
    State.village.hp, State.village.maxHp = 1e9, 1e9
    State.stock.wood, State.stock.stone = 500, 500
    Checklist.load({ "first_union", "prove_flock", "flock_grows" }, 0, 0)
    local ok = Ages.ascend(State)
    print(("[ages] ascend=%s from=%s objectives=%s idleAdults=%d")
      :format(tostring(ok), Ages.age().name, tostring(Ages.objectivesDone("whispers")), Villagers.idleAdults()))
    State.agesAction = nil
  end
  if not State.agesDone and Ages.reached("blood") then
    State.agesDone = true
    print(("[ages] done: age=%d name=%s ballistaUnlocked=%s lockLabel=%s")
      :format(Ages.current, Ages.age().name, tostring(Ages.unlocked("ballista")), tostring(Ages.lockLabel("ballista"))))
    love.event.quit()
    State.ages = nil
  elseif State.ages and State.ages <= 0 then
    if not State.agesDone then
      print(("[ages] FAIL: age=%d ascending=%s (ascension did not complete)")
        :format(Ages.current, tostring(Ages.ascending)))
    end
    love.event.quit()
    State.ages = nil
  end
end

local function researchUpdate()
  if State.researchAction and State.research == State.researchAction then
    State.village.hp, State.village.maxHp = 1e9, 1e9
    State.stock.wood, State.stock.stone = 500, 500
    Ages.load(2) -- Blood: research becomes available
    local gx, gy = Grid.worldToTile(State.village.x + 4 * Grid.TILE, State.village.y)
    local school = Buildings.place(gx, gy, "school", true)
    local a1 = Villagers.assignResearcher(school)
    local a2 = Villagers.assignResearcher(school)
    local ok = Research.start(State, school, "sharp_bolts")
    print(("[research] school=%d assign=%s,%s start=%s researchers=%d")
      :format(school, tostring(a1), tostring(a2), tostring(ok), Buildings.researchers[school] or 0))
    State.researchSchool = school
    State.researchAction = nil
  end
  if not State.researchDone and Research.has("sharp_bolts") then
    State.researchDone = true
    print(("[research] done: purchased=%s towerDamageMul=%.2f")
      :format(tostring(Research.has("sharp_bolts")), Stats.value("towerDamage")))
    love.event.quit()
    State.research = nil
  elseif State.research and State.research <= 0 then
    if not State.researchDone then
      print(("[research] FAIL: project=%s progress=%.1f"):format(
        tostring(State.researchSchool and Buildings.project[State.researchSchool]),
        State.researchSchool and Buildings.rprogress[State.researchSchool] or 0))
    end
    love.event.quit()
    State.research = nil
  end
end

local function nodesAt(x, y)
  local c = 0
  for i = 1, #Nodes.list do
    local nd = Nodes.list[i]
    if nd.x == x and nd.y == y then c = c + 1 end
  end
  return c
end

local function farmUpdate()
  if State.farmAction and State.farm == State.farmAction then
    State.stock.wood = 500
    local gx, gy = Grid.worldToTile(State.village.x + 5 * Grid.TILE, State.village.y + 5 * Grid.TILE)
    local f = Buildings.place(gx, gy, "farm", true)
    Buildings.emitBuilt(f)
    local wx, wy = Buildings.x[f], Buildings.y[f]
    local afterBuild = nodesAt(wx, wy)
    Buildings.damage(f, 1e9)
    local afterDestroy = nodesAt(wx, wy)
    print(("[farm] built nodeAtTile=%d  destroyed nodeAtTile=%d  pass=%s")
      :format(afterBuild, afterDestroy, tostring(afterBuild == 1 and afterDestroy == 0)))
    love.event.quit()
    State.farm = nil
  end
  if State.farm and State.farm <= 0 then
    love.event.quit()
    State.farm = nil
  end
end

local function undeadCount()
  local c = 0
  for i = 1, #Villagers.list do
    local v = Villagers.list[i]
    if not v.dead and v.undead then c = c + 1 end
  end
  return c
end

local function graveUpdate()
  if State.graveAction and State.grave == State.graveAction then
    State.stock.wood, State.stock.stone, State.stock.bone = 500, 500, 0
    local gx, gy = Grid.worldToTile(State.village.x - 5 * Grid.TILE, State.village.y + 5 * Grid.TILE)
    local g = Buildings.place(gx, gy, "graveyard", true)
    local before = State.stock.bone
    local victim
    for i = 1, #Villagers.list do
      local v = Villagers.list[i]
      if not v.dead and not v.undead then victim = v break end
    end
    if victim then Villagers.kill(victim) end
    local afterDeath = State.stock.bone
    local graves = Buildings.graves[g] or 0
    State.stock.bone = 100
    local u0 = undeadCount()
    Villagers.spawnUndead(Buildings.x[g], Buildings.y[g])
    local u1 = undeadCount()
    local pass = afterDeath == (buildingData.graveyard.bonesPerDeath or 0) and graves == 1 and u1 == u0 + 1
    print(("[grave] graveyard=%d bones %d->%d graves=%d undead %d->%d pass=%s")
      :format(g, before, afterDeath, graves, u0, u1, tostring(pass)))
    love.event.quit()
    State.grave = nil
  end
  if State.grave and State.grave <= 0 then
    love.event.quit()
    State.grave = nil
  end
end

local function countJob(job)
  local c = 0
  for i = 1, #Villagers.list do
    local v = Villagers.list[i]
    if not v.dead and v.job == job then c = c + 1 end
  end
  return c
end

local function findConfined()
  for i = 1, #Villagers.list do
    local v = Villagers.list[i]
    if not v.dead and v.confined then return v end
  end
  return nil
end

local function warUpdate()
  if State.warAction and State.war == State.warAction then
    State.stock.wood, State.stock.stone, State.stock.food = 800, 800, 800
    local v = State.village
    local tx, ty = Grid.worldToTile(v.x + 3 * Grid.TILE, v.y)
    local tower = Buildings.place(tx, ty, "arrow_tower", true)
    local hx, hy = Grid.worldToTile(v.x - 4 * Grid.TILE, v.y)
    local house = Buildings.place(hx, hy, "house", true)
    -- Extra housing so the starting population is below the birth cap.
    local ex, ey = Grid.worldToTile(v.x - 4 * Grid.TILE, v.y + 4 * Grid.TILE)
    Buildings.place(ex, ey, "house", true)
    Villagers.bindCouple(house)
    -- 1) mobilize: fill empty tower slots + shelter surplus, then restore
    local before = Buildings.crewCount[tower] or 0
    Villagers.mobilize()
    local mob = Buildings.crewCount[tower] or 0
    local shelter = countJob("shelter")
    Villagers.demobilize()
    local after = Buildings.crewCount[tower] or 0
    local left = countJob("shelter") + countJob("home")
    State.warMob = (before == 0 and mob == 1 and shelter >= 1 and after == 0 and left == 0)
    -- 2) heart heal via sacrifice
    v.hp = v.maxHp - 200
    State.warHealBase = v.hp
    local victim = Villagers.pickHeartSacrifice()
    if victim then Villagers.startHeartSacrifice(victim, "heal") end
    -- 3) confinement: start a pregnancy, jump it to the second half
    local c = Villagers.coupleAt(house)
    if c then
      Villagers.makeChild(house, State)
      c.monthsLeft = math.floor((vData.pregnancyMonths or 9) / 2) + 1
    end
    State.waves.calendar.epoch = State.waves.calendar.epoch + 1
    State.warPhase = "wait"
    State.warAction = nil
  end
  if State.warPhase == "wait" then
    if not State.warHealOk and State.village.hp > (State.warHealBase or 0) then State.warHealOk = true end
    if not State.warConfOk and findConfined() then State.warConfOk = true end
    if State.warHealOk and State.warConfOk then
      print(("[war] mobilize=%s heal=%s confine=%s")
        :format(tostring(State.warMob), tostring(State.warHealOk), tostring(State.warConfOk)))
      love.event.quit()
      State.war = nil
    end
  end
  if State.war and State.war <= 0 then
    print(("[war] TIMEOUT mobilize=%s heal=%s confine=%s")
      :format(tostring(State.warMob), tostring(State.warHealOk), tostring(State.warConfOk)))
    love.event.quit()
    State.war = nil
  end
end

local function assignUpdate()
  if not (State.assignAction and State.assign == State.assignAction) then return end
  State.stock.wood, State.stock.stone, State.stock.food = 800, 800, 800
  local v = State.village
  local vv
  for i = 1, #Villagers.list do
    local x = Villagers.list[i]
    if not x.dead and not x.undead then vv = x break end
  end
  local r = { node = false, tower = false, school = false, build = false }
  local tree
  for i = 1, #Nodes.list do
    if Nodes.list[i].kind == "tree" then tree = Nodes.list[i] break end
  end
  if tree and vv then
    r.node = State.assignTo(vv, tree.x, tree.y) and vv.job == "wood" and vv.node == tree
  end
  local tgx, tgy = Grid.worldToTile(v.x + 3 * Grid.TILE, v.y)
  local tower = Buildings.place(tgx, tgy, "arrow_tower", true)
  if vv then r.tower = State.assignTo(vv, Buildings.x[tower], Buildings.y[tower]) and vv.job == "crew" end
  local sgx, sgy = Grid.worldToTile(v.x - 4 * Grid.TILE, v.y)
  local school = Buildings.place(sgx, sgy, "school", true)
  if vv then r.school = State.assignTo(vv, Buildings.x[school], Buildings.y[school]) and vv.job == "research" end
  if vv then
    State.selection = { villager = vv }
    State.setBuildType("house")
    local hgx, hgy = Grid.worldToTile(v.x, v.y + 5 * Grid.TILE)
    local wx, wy = Grid.tileToWorld(hgx, hgy)
    local mx = (wx - Camera.x) * Camera.zoom + love.graphics.getWidth() / 2
    local my = (wy - Camera.y) * Camera.zoom + love.graphics.getHeight() / 2
    State.tryPlace(mx, my)
    local hb = Buildings.at(hgx, hgy)
    r.build = hb > 0 and (not Buildings.built[hb]) and vv.buildTarget == hb and vv.job == "build"
  end
  print(("[assign] node=%s tower=%s school=%s build=%s"):format(
    tostring(r.node), tostring(r.tower), tostring(r.school), tostring(r.build)))
  love.event.quit()
  State.assign = nil
end

local function pathUpdate()
  if State.pathAction and State.path == State.pathAction then
    local v = State.village
    v.hp, v.maxHp = 1e9, 1e9
    local test
    for _, vv in ipairs(Villagers.list) do
      if not vv.dead and not vv.undead and vv.age ~= "child" then test = vv break end
    end
    if not test then
      print("[path] FAIL: no villager")
      love.event.quit()
      State.path = nil
      return
    end
    Villagers.setJob(test, "idle")
    local wx = v.x + 4 * Grid.TILE
    local bgx, bgy = Grid.worldToTile(wx, v.y)
    for dy = -2, 2 do
      local gx, gy = bgx, bgy + dy
      if Walls.canPlace(gx, gy) then
        Walls.place(gx, gy)
        State.pathWallCount = State.pathWallCount + 1
      end
    end
    local node = Nodes.add({ kind = "tree", res = "wood", amount = 999, regen = 0, r = 12 },
      v.x + 10 * Grid.TILE, v.y)
    Villagers.assignNode(test, node)
    State.pathVillager = test
    State.pathNode = node
    State.pathAction = nil
    print(("[path] setup walls=%d nodeX=%.0f"):format(State.pathWallCount, node.x))
  end
  local vv = State.pathVillager
  if vv and not vv.dead then
    local gx, gy = Grid.worldToTile(vv.x, vv.y)
    if Grid.isSolidTile(gx, gy) then State.pathSolid = true end
    local nd = State.pathNode
    if nd then
      local dx, dy = vv.x - nd.x, vv.y - nd.y
      if dx * dx + dy * dy <= (nd.r + vv.r + 6) * (nd.r + vv.r + 6) then
        State.pathReached = true
      end
    end
  end
  if State.path <= 0 then
    print(("[path] reached=%s solid=%s walls=%d job=%s")
      :format(tostring(State.pathReached), tostring(State.pathSolid),
        State.pathWallCount, vv and vv.job or "none"))
    love.event.quit()
    State.path = nil
  end
end

local function spitUpdate()
  if State.spitAction and State.spit == State.spitAction then
    local v = State.village
    v.hp, v.maxHp = 1e9, 1e9
    Enemies.n = 0
    Projectiles.n = 0
    EnemyShots.n = 0
    local test
    for _, vv in ipairs(Villagers.list) do
      if not test and not vv.dead and not vv.undead and vv.age ~= "child" then
        test = vv
      else
        vv.dead = true
        vv.hp = 0
      end
    end
    if not test then
      print("[spit] FAIL: no villager")
      love.event.quit()
      State.spit = nil
      return
    end
    test.dead, test.hp, test.maxHp = false, 1e6, 1e6
    local gx, gy = Grid.worldToTile(v.x + 5 * Grid.TILE, v.y)
    local house = 0
    if Buildings.canPlace(gx, gy, v) then house = Buildings.place(gx, gy, "house", false) end
    if house > 0 then Villagers.assignBuild(test, house) end
    local e = Enemies.spawn(v.x + 4 * Grid.TILE, v.y, "spitter", 1)
    Enemies.speed[e] = 0
    State.spitTest = test
    State.spitEnemy = e
    State.spitHp = test.hp
    State.spitAction = nil
    print("[spit] setup")
  end
  local test = State.spitTest
  if test then
    local e = State.spitEnemy
    if e and e <= Enemies.n then Enemies.speed[e] = 0 end
    if test.hp < State.spitHp then
      State.spitOk = true
      print(("[spit] hit=true damage=%.1f shotsAlive=%d hits=%d")
        :format(State.spitHp - test.hp, EnemyShots.n, EnemyShots.hits))
      love.event.quit()
      State.spit = nil
      return
    end
  end
  if State.spit <= 0 then
    print(("[spit] hit=%s damage=%.1f shotsAlive=%d hits=%d")
      :format(tostring(State.spitOk), State.spitHp - (test and test.hp or State.spitHp),
        EnemyShots.n, EnemyShots.hits))
    love.event.quit()
    State.spit = nil
  end
end

local function pairUpdate()
  if not (State.pairAction and State.pair == State.pairAction) then return end
  local v = State.village
  v.hp, v.maxHp = 1e9, 1e9
  local men, women = {}, {}
  for _, vv in ipairs(Villagers.list) do
    if not vv.dead and not vv.undead and vv.age ~= "child" then
      if vv.sex == "m" then men[#men + 1] = vv else women[#women + 1] = vv end
    end
  end
  local function tile(dx, dy) return Grid.worldToTile(v.x + dx * Grid.TILE, v.y + dy * Grid.TILE) end
  local hx, hy = tile(4, 0)
  local houseA = Buildings.place(hx, hy, "house", true)
  local bx, by = tile(-4, 0)
  local houseB = Buildings.place(bx, by, "house", true)
  local ax, ay = tile(0, 4)
  local altar = Buildings.place(ax, ay, "altar", true)
  local okSame = Villagers.bindCoupleTo(houseB, men[2], men[3])
  local okFertile = Villagers.bindCoupleTo(houseA, men[1], women[1])
  local cSame = Villagers.coupleAt(houseB)
  local buff = cSame and Villagers.workMul(men[2]) or 0
  local noChild = not Villagers.makeChild(houseB, State)
  local noVessel = not Villagers.choose(houseB)
  local child = Villagers.makeChild(houseA, State)
  local vessel = Villagers.choose(houseA)
  local canConceive = Villagers.canConceive()
  local unbindSame = Villagers.unbind(houseB)
  print(("[pair] fertile=%s same=%s buff=%.2f noChild=%s noVessel=%s child=%s vessel=%s canConceive=%s unbindSame=%s buffAfter=%.2f altar=%d")
    :format(tostring(okFertile), tostring(okSame), buff, tostring(noChild), tostring(noVessel),
      tostring(child), tostring(vessel), tostring(canConceive), tostring(unbindSame),
      Villagers.workMul(men[2]), altar))
  love.event.quit()
  State.pair = nil
end

function State.warriorCap()
  local cap = 0
  for i = 1, Buildings.n do
    if Buildings.built[i] and Buildings.role[i] == "necro" then
      cap = cap + (buildingData[Buildings.kind[i]].warriorCap or 0)
    end
  end
  return cap + Stats.bonus("warriorCap")
end

function State.armyCap()
  return Military.armyCap()
end

function State.armyCount(kind)
  return Villagers.countArmy(kind)
end

function State.armyTotal()
  return Military.total()
end

function State.startTraining(b, kind)
  return Military.start(State, b, kind)
end

function State.cancelTraining(b)
  return Military.cancel(State, b)
end

function State.releaseSoldier(v)
  return Military.release(State, v)
end

function State.volunteerSoldier(v, kind, b)
  return Military.volunteer(State, v, kind, b)
end

function State.startGolemTraining(b, kind)
  return Constructs.start(State, b, kind)
end

function State.cancelGolemTraining(b)
  return Constructs.cancel(State, b)
end

function State.raiseWarrior(b)
  if not b or b > Buildings.n or not Buildings.built[b] or Buildings.role[b] ~= "necro" then return false end
  if Villagers.countAt("necro", b) <= 0 then return false end
  if Villagers.countWarriors() >= State.warriorCap() then return false end
  local d = buildingData[Buildings.kind[b]]
  local cost = d.warriorCost
  if not cost or not State.canAfford(cost) then return false end
  pay(cost)
  Villagers.spawnUndeadWarrior(Buildings.x[b], Buildings.y[b], Buildings.x[b], Buildings.y[b])
  Audio.play("ritual")
  Checklist.notice("THE DEAD RISE", "an undead warrior joins the legion")
  return true
end

function State.repairWall(i)
  if not i or i > Walls.n then return false end
  local cost = Walls.repairCost(i)
  if not cost or not State.canAfford(cost) then return false end
  pay(cost)
  Walls.repair(i)
  Audio.play("build_done")
  return true
end

function State.demolishWall(i)
  if not i or i > Walls.n then return false end
  Walls.remove(i)
  Audio.play("place")
  return true
end

function State.cycleTowerTarget(i)
  if not i or i > Buildings.n or not Buildings.isTower[i] then return false end
  local order = { "nearest", "strongest", "boss", "lowest" }
  local cur = Buildings.targetMode[i] or "nearest"
  local nextMode = "nearest"
  for k = 1, #order do
    if order[k] == cur then nextMode = order[(k % #order) + 1] break end
  end
  Buildings.targetMode[i] = nextMode
  return true
end

function State.repairBuilding(i)
  if not i or i > Buildings.n or not Buildings.built[i] then return false end
  local cost = Buildings.repairCost(i)
  if not cost or not State.canAfford(cost) then return false end
  pay(cost)
  Buildings.hp[i] = Buildings.maxHp[i]
  Audio.play("build_done")
  return true
end

function State.demolishBuilding(i)
  if not i or i > Buildings.n then return false end
  local kind = Buildings.kind[i]
  local built = Buildings.built[i]
  local refund = Buildings.refundFor(i)
  Buildings.remove(i)
  for res, amount in pairs(refund) do
    State.stock[res] = (State.stock[res] or 0) + amount
  end
  State.selection = nil
  State.follow = false
  Audio.play(built and "place" or "click")
  local name = buildingData[kind] and buildingData[kind].name or kind
  if built then
    Checklist.notice("STRUCTURE RAZED", name .. " returns some materials")
  else
    Checklist.notice("CONSTRUCTION CANCELLED", name .. " materials recovered")
  end
  return true
end

local function uxUpdate()
  if State.uxAction and State.ux == State.uxAction then
    local pop = Villagers.population()
    local startOk = pop == vData.startFamilies * 2 and pop <= Buildings.popCap()
    local rosterOk = #Villagers.roster() == Villagers.count()

    State.stock.wood, State.stock.stone = 100, 100
    local gx, gy = Grid.worldToTile(State.village.x + 5 * Grid.TILE, State.village.y + 5 * Grid.TILE)
    local house = Buildings.place(gx, gy, "house", true)
    Buildings.hp[house] = 50
    local beforeRepair = State.stock.wood
    local repaired = State.repairBuilding(house)
    local hpOk = Buildings.hp[house] == Buildings.maxHp[house]
    local afterRepair = State.stock.wood
    local mgx, mgy = Grid.worldToTile(State.village.x + 7 * Grid.TILE, State.village.y + 5 * Grid.TILE)
    local movedOk = Buildings.move(house, mgx, mgy)
      and Buildings.gx[house] == mgx and Buildings.gy[house] == mgy
    local refundExpected = Buildings.refundFor(house).wood or 0
    local demolished = State.demolishBuilding(house)
    local refundOk = demolished and State.stock.wood == afterRepair + refundExpected

    local snap = Persistence.snapshot(State)
    local decoded = Save.decode(Save.encode(snap))
    local saveOk = decoded ~= nil and decoded.version == snap.version

    print(("[ux] start=%s(%d/%d) roster=%s repair=%s hp=%s move=%s refund=%s save=%s")
      :format(tostring(startOk), pop, Buildings.popCap(), tostring(rosterOk),
        tostring(repaired and beforeRepair > afterRepair), tostring(hpOk), tostring(movedOk),
        tostring(refundOk), tostring(saveOk)))
    State.uxAction = nil
  end
  if State.ux <= 0 then
    love.event.quit()
    State.ux = nil
  end
end

local function occultUpdate()
  if State.occAction and State.occ == State.occAction then
    State.stock.wood, State.stock.stone, State.stock.bone = 1000, 1000, 200
    State.stock.faith = 100
    local v = State.village
    local function place(dx, dy, kind)
      local gx, gy = Grid.worldToTile(v.x + dx * Grid.TILE, v.y + dy * Grid.TILE)
      return Buildings.place(gx, gy, kind, true)
    end
    local coven = place(6, 0, "coven")
    local chapel = place(6, 3, "chapel")
    local spire = place(6, -3, "spire")
    local witchA = Villagers.assignSpecial(coven, "witch")
    local witchB = Villagers.assignSpecial(coven, "witch")
    local cantor = Villagers.assignSpecial(chapel, "pray")
    local prophet = Villagers.assignSpecial(spire, "prophet")
    local wounded
    for i = 1, #Villagers.list do
      local x = Villagers.list[i]
      if not x.dead and not x.undead then wounded = x break end
    end
    if wounded then wounded.hp = 1 end
    State.occult.charges = 2
    local blood = State.occult.usePotion("blood", State)
    local healed = wounded and wounded.hp == wounded.maxHp
    local hex = State.occult.usePotion("hex", State)
    local hexOk = hex and State.waves.hexMul ~= nil
    State.waves.calendar.t = 20
    local t0 = State.waves.calendar.t
    local forewarn = State.occult.forewarn(State)
    local forewarnOk = forewarn and State.occult.omens >= 1 and State.stock.faith < 100
      and State.waves.calendar.t <= t0
    local pass = witchA and witchB and cantor and prophet and blood and healed and hexOk and forewarnOk
      and State.occult.faithRateAt(chapel) > 0
    print(("[occult] coven=%d chapel=%d spire=%d witches=%d cantors=%d prophet=%d faithRate=%.2f blood=%s hex=%s forewarn=%s pass=%s")
      :format(coven, chapel, spire, Villagers.jobCount("witch"), Villagers.jobCount("pray"),
        Villagers.jobCount("prophet"), State.occult.faithRateAt(chapel),
        tostring(healed), tostring(hexOk), tostring(forewarnOk), tostring(pass)))
    State.occAction = nil
  end
  if State.occ <= 0 then
    love.event.quit()
    State.occ = nil
  end
end

local function necroUpdate()
  if State.necroAction and State.necro == State.necroAction then
    State.stock.wood, State.stock.stone, State.stock.bone = 1000, 1000, 300
    State.stock.corpse = 10
    local v = State.village
    local gx, gy = Grid.worldToTile(v.x + 6 * Grid.TILE, v.y)
    local catacomb = Buildings.place(gx, gy, "catacomb", true)
    local necro = Villagers.assignSpecial(catacomb, "necro")
    local raised = State.raiseWarrior(catacomb)
    local warrior = Villagers.list[#Villagers.list]
    local cap = State.warriorCap()
    local e = Enemies.spawn(v.x + 8 * Grid.TILE, v.y, "grunt", 1)
    Enemies.speed[e] = 0
    Enemies.hp[e] = 1
    if warrior then
      warrior.x, warrior.y = v.x + 7 * Grid.TILE, v.y
      warrior.guardX, warrior.guardY = warrior.x, warrior.y
    end
    State.necroWarrior = warrior
    State.necroEnemy = e
    State.necroCorpse = State.stock.corpse
    State.necroPhase = "fight"
    print(("[necro] catacomb=%d necro=%s raised=%s warriors=%d cap=%d")
      :format(catacomb, tostring(necro), tostring(raised), Villagers.countWarriors(), cap))
    State.necroAction = nil
  end
  if State.necroPhase == "fight" then
    local e = State.necroEnemy
    if e and e > Enemies.n then
      local corpseOk = State.stock.corpse > State.necroCorpse
      local saveOk = Save.decode(Save.encode(Persistence.snapshot(State))) ~= nil
      local pass = Villagers.countWarriors() == 1 and corpseOk and saveOk
      print(("[necro] warrior=%s enemyDown=true corpses=%d corpseHook=%s save=%s phase=%s pass=%s")
        :format(tostring(State.necroWarrior ~= nil and not State.necroWarrior.dead), State.stock.corpse,
          tostring(corpseOk), tostring(saveOk), tostring(State.necroPhase), tostring(pass)))
      love.event.quit()
      State.necro = nil
    end
  end
  if State.necro and State.necro <= 0 then
    print(("[necro] TIMEOUT phase=%s warriors=%d enemy=%d")
      :format(tostring(State.necroPhase), Villagers.countWarriors(), Enemies.n))
    love.event.quit()
    State.necro = nil
  end
end

local function companyUpdate()
  if State.companyAction and State.company == State.companyAction then
    State.stock.wood, State.stock.stone = 2000, 2000
    local v = State.village
    local function place(dx, dy, kind)
      local gx, gy = Grid.worldToTile(v.x + dx * Grid.TILE, v.y + dy * Grid.TILE)
      return Buildings.place(gx, gy, kind, true)
    end
    local barracks = place(6, 0, "barracks")
    local archery = place(6, 3, "archery")
    local catapult = place(6, -3, "catapult")
    for _ = 1, 3 do Villagers.spawn(v.x, v.y, "m", 0) end
    local swords, archers, crew = 0, 0, 0
    for _ = 1, 3 do
      Villagers.spawnSoldier("sword", Buildings.x[barracks] - 10, Buildings.y[barracks], barracks)
      swords = swords + 1
    end
    for _ = 1, 3 do
      Villagers.spawnSoldier("archer", Buildings.x[archery] - 10, Buildings.y[archery], archery)
      archers = archers + 1
    end
    for _ = 1, 3 do if Villagers.assignCrew(catapult) then crew = crew + 1 end end
    local swordV, archerV
    for i = 1, #Villagers.list do
      local x = Villagers.list[i]
      if x.job == "sword" and not swordV then swordV = x end
      if x.job == "archer" and not archerV then archerV = x end
    end
    if swordV then
      swordV.x, swordV.y = Buildings.x[barracks] - 10, Buildings.y[barracks]
      swordV.path = nil
    end
    if archerV then
      archerV.x, archerV.y = Buildings.x[archery] - 10, Buildings.y[archery]
      archerV.path = nil
    end
    local ein = Enemies.spawn(v.x + 6 * Grid.TILE + 20, v.y, "grunt", 1)
    local earch = Enemies.spawn(v.x + 7 * Grid.TILE, v.y + 3 * Grid.TILE, "grunt", 1)
    local ecat = Enemies.spawn(v.x + 9 * Grid.TILE, v.y - 3 * Grid.TILE, "grunt", 1)
    Enemies.speed[ein], Enemies.speed[earch], Enemies.speed[ecat] = 0, 0, 0
    Enemies.hp[ein], Enemies.hp[earch], Enemies.hp[ecat] = 100, 100, 100
    State.companyEnemy = { ein, earch, ecat }
    State.companySword = swordV
    State.companyArcher = archerV
    State.companyCounts = { swords = swords, archers = archers, crew = crew }
    State.companyPhase = "fight"
    print(("[company] barracks=%d archery=%d catapult=%d swords=%d archers=%d crew=%d")
      :format(barracks, archery, catapult, swords, archers, crew))
    State.companyAction = nil
  end
  if State.companyPhase == "fight" then
    State.companyT = (State.companyT or 0) + 1
    if State.companyT >= 45 then
      local c = State.companyCounts
      local enemyHp = State.companyEnemy and State.companyEnemy[1] <= Enemies.n and Enemies.hp[State.companyEnemy[1]] or 0
      local swordOk = enemyHp < 100
      local archerOk = Projectiles.hits > 0
      local catapultOk = Towers.shots > 0
      local pass = c.swords == 3 and c.archers == 3 and c.crew == 3 and swordOk and archerOk and catapultOk
      print(("[company] swords=%d archers=%d crew=%d shots=%d hits=%d enemyHp=%d sword=%s archer=%s catapult=%s pass=%s")
        :format(c.swords, c.archers, c.crew, Towers.shots, Projectiles.hits, enemyHp,
          tostring(swordOk), tostring(archerOk), tostring(catapultOk), tostring(pass)))
      love.event.quit()
      State.company = nil
    end
  end
  if State.company and State.company <= 0 then
    print(("[company] TIMEOUT phase=%s swords=%d archers=%d crew=%d shots=%d hits=%d")
      :format(tostring(State.companyPhase), State.companyCounts and State.companyCounts.swords or 0,
        State.companyCounts and State.companyCounts.archers or 0, State.companyCounts and State.companyCounts.crew or 0,
        Towers.shots, Projectiles.hits))
    love.event.quit()
    State.company = nil
  end
end


local function harnessDone(name, pass, detail)
  print(("[%s] %s %s"):format(name, pass and "PASS" or "FAIL", detail or ""))
  love.event.quit()
end

local function controlsUpdate()
  if State.controlsAction and State.controls == State.controlsAction then
    local a, b = Villagers.list[1], Villagers.list[2]
    State.selectUnit(a, false)
    State.selectUnit(b, true)
    local multi = #State.selectedUnits == 2
    State.assignGroup(1)
    State.clearSelection()
    local recalled = State.recallGroup(1)
    local soldier = Villagers.spawnSoldier("sword", State.village.x, State.village.y, nil)
    State.selectUnit(soldier, false)
    local ordered = State.commandSelected(State.village.x + 80, State.village.y + 80)
    local orderOk = ordered and soldier.guardX == State.village.x + 80 and soldier.guardY == State.village.y + 80
    local pass = multi and recalled and #State.selectedUnits == 1 and orderOk
    harnessDone("controls", pass, ("multi=%s recall=%s order=%s"):format(
      tostring(multi), tostring(recalled), tostring(orderOk)))
  end
  if State.controls and State.controls <= 0 then
    harnessDone("controls", false, "timeout")
  end
end

local function gatesUpdate()
  if State.gatesAction and State.gates == State.gatesAction then
    local Path = require("src.sim.path")
    local gx, gy = 10, 10
    Walls.place(gx, gy, true)
    local w = Walls.n
    local gate = Walls.gate[w]
    local villagerOpen = not Grid.isSolidTile(gx, gy)
    local enemyBlocked = Grid.isSolidForEnemies(gx, gy)
    local pathOk = Path.find(gx - 1, gy, gx + 1, gy) ~= nil
    local pass = gate and villagerOpen and enemyBlocked and pathOk and Walls.hp[w] > 0
    harnessDone("gates", pass, ("gate=%s villager=%s enemy=%s path=%s"):format(
      tostring(gate), tostring(villagerOpen), tostring(enemyBlocked), tostring(pathOk)))
  end
  if State.gates and State.gates <= 0 then
    harnessDone("gates", false, "timeout")
  end
end

local function resourcesUpdate()
  if State.resourcesAction and State.resources == State.resourcesAction then
    local v = State.village
    local function place(dx, dy, kind)
      local gx, gy = Grid.worldToTile(v.x + dx * Grid.TILE, v.y + dy * Grid.TILE)
      return Buildings.place(gx, gy, kind, true)
    end
    local grove = place(7, 1, "grove")
    local quarry = place(7, -1, "quarry")
    Buildings.emitBuilt(grove)
    Buildings.emitBuilt(quarry)
    local gn = Nodes.atWorld(Buildings.x[grove], Buildings.y[grove])
    local qn = Nodes.atWorld(Buildings.x[quarry], Buildings.y[quarry])
    local regenOk = false
    if gn then
      gn.amount = 1
      Nodes.update(1)
      regenOk = gn.amount > 1
    end
    local worker = Villagers.pickIdleAdult()
    local assignOk = worker and State.assignTo(worker, Buildings.x[grove], Buildings.y[grove])
    local pass = gn and gn.res == "wood" and qn and qn.res == "stone" and regenOk and assignOk
    harnessDone("resources", pass and true or false, ("grove=%s quarry=%s regen=%s assign=%s"):format(
      tostring(gn ~= nil), tostring(qn ~= nil), tostring(regenOk), tostring(assignOk)))
  end
  if State.resources and State.resources <= 0 then
    harnessDone("resources", false, "timeout")
  end
end

local function enemyHarnessUpdate()
  if State.enemyHarnessAction and State.enemyTest == State.enemyHarnessAction then
    local v = State.village
    local summoner = Enemies.spawn(v.x + 200, v.y, "summoner", 1)
    State.hash:rebuild(Enemies)
    for _ = 1, 12 do
      Enemies.update(1, State)
      State.hash:rebuild(Enemies)
      Enemies.compact()
    end
    local summoned = Enemies.n > 1
    local shield = Enemies.spawn(v.x + 300, v.y, "shieldbearer", 1)
    local hp0 = Enemies.hp[shield]
    Enemies.damage(shield, 100, "projectile")
    local physical = hp0 - Enemies.hp[shield]
    local hp1 = Enemies.hp[shield]
    Enemies.damage(shield, 100, "siege")
    local siege = hp1 - Enemies.hp[shield]
    local armored = physical < siege
    local shaman = Enemies.spawn(v.x + 250, v.y + 50, "shaman", 1)
    local hurt = Enemies.spawn(v.x + 255, v.y + 50, "grunt", 1)
    Enemies.hp[hurt], Enemies.maxHp[hurt] = 1, 100
    Enemies.healTimer[shaman] = 0
    Enemies.update(0.1, State)
    local healed = Enemies.hp[hurt] > 1
    local gx, gy = Grid.worldToTile(v.x + 400, v.y)
    Walls.place(gx, gy, true)
    local wi = Walls.n
    local wallHp = Walls.hp[wi]
    local sapper = Enemies.spawn(v.x + 400, v.y, "sapper", 1)
    Enemies.damage(sapper, 999, "physical")
    Enemies.compact()
    local exploded = (Walls.n < wi) or (Walls.hp[wi] and Walls.hp[wi] < wallHp)
    local pass = summoned and armored and healed and exploded
    harnessDone("enemies", pass, ("summon=%s armor=%d/%d heal=%s explode=%s"):format(
      tostring(summoned), physical, siege, tostring(healed), tostring(exploded)))
  end
  if State.enemyTest and State.enemyTest <= 0 then
    harnessDone("enemies", false, "timeout")
  end
end

local function identityUpdate()
  if State.identityAction and State.identity == State.identityAction then
    local a = Villagers.list[1]
    local b = Villagers.list[2]
    local named = a and a.name and b and b.name
    local traitOk = a and Villagers.traitLabel(a) ~= nil
    local work0 = a and Villagers.workMul(a) or 0
    Villagers.addDevotion(25)
    local work1 = a and Villagers.workMul(a) or 0
    local devotionOk = work1 > work0
    local child = Villagers.spawn(State.village.x, State.village.y, "f", 0)
    Villagers.rollTraits(child, a, b)
    local inheritOk = child.traits and #child.traits > 0
    local snap = Persistence.snapshot(State)
    local saveOk = Save.decode(Save.encode(snap)) ~= nil
    local pass = named and traitOk and devotionOk and inheritOk and saveOk
    harnessDone("identity", pass, ("names=%s trait=%s devotion=%s inherit=%s save=%s"):format(
      tostring(named), tostring(traitOk), tostring(devotionOk), tostring(inheritOk), tostring(saveOk)))
  end
  if State.identity and State.identity <= 0 then
    harnessDone("identity", false, "timeout")
  end
end

local function ritesUpdate()
  if State.ritesAction and State.ritesTest == State.ritesAction then
    Checklist.load({ "raise_altar" }, 0, 0)
    State.stock.food, State.stock.wood, State.stock.stone = 1000, 1000, 1000
    State.stock.bone, State.stock.clay = 1000, 1000
    local v = State.village
    local gx, gy = Grid.worldToTile(v.x - 100, v.y)
    local altar = Buildings.place(gx, gy, "altar", true)
    local function victim()
      return Villagers.spawn(v.x - 60, v.y, "m", 0)
    end
    local f = victim()
    local fervor = Rites.start(State, "fervor", f, altar)
    Rites.apply("fervor", State, f)
    local fervorOk = fervor and Villagers.riteFervor > 0
    State.village.hp = 1
    local w = victim()
    local warding = Rites.start(State, "warding", w, altar)
    Rites.apply("warding", State, w)
    local wardingOk = warding and State.village.hp > 1
    State.stock.faith = 0
    local i = victim()
    local insight = Rites.start(State, "insight", i, altar)
    Rites.apply("insight", State, i)
    local insightOk = insight and State.stock.faith > 0
    local hx, hy = Grid.worldToTile(v.x - 140, v.y - 60)
    local house = Buildings.place(hx, hy, "house", true)
    Villagers.bindCouple(house)
    local couple = Villagers.coupleAt(house)
    local vesselOk = false
    if couple then
      Villagers.choose(house)
      couple.pregnant = true
      couple.monthsLeft = 6
      local months = couple.monthsLeft
      local vm = victim()
      local vessel = Rites.start(State, "vessel", vm, altar)
      Rites.apply("vessel", State, vm)
      vesselOk = vessel and couple.monthsLeft < months
    end
    local fx, fy = Grid.worldToTile(v.x + 120, v.y - 40)
    local farm = Buildings.place(fx, fy, "farm", true)
    Buildings.emitBuilt(farm)
    local fn = Nodes.atWorld(Buildings.x[farm], Buildings.y[farm])
    local plentyOk = false
    if fn then
      fn.amount = math.max(0, fn.max - 30)
      local before = fn.amount
      local p = victim()
      local plenty = Rites.start(State, "plenty", p, altar)
      Rites.apply("plenty", State, p)
      plentyOk = plenty and fn.amount > before
    end
    local pass = fervorOk and wardingOk and insightOk and vesselOk and plentyOk
    harnessDone("rites", pass, ("fervor=%s warding=%s insight=%s vessel=%s plenty=%s"):format(
      tostring(fervorOk), tostring(wardingOk), tostring(insightOk), tostring(vesselOk), tostring(plentyOk)))
  end
  if State.ritesTest and State.ritesTest <= 0 then
    harnessDone("rites", false, "timeout")
  end
end


local function modesUpdate()
  if State.modeAction and State.modeTest == State.modeAction then
    State.startRun({ mode = "endless", difficulty = "hard", seed = 424242, postVictory = false })
    local diff = State.waves.difficulty
    local modeOk = State.runConfig.mode == "endless" and State.waves.victoryEnabled == false
    local hardOk = diff and diff.name == "Hard" and Enemies.damageMul == 1.2
    local stockOk = State.stock.wood == math.floor(40 * 0.75)
    local pass = modeOk and hardOk and stockOk
    harnessDone("modes", pass, ("mode=%s hard=%s stock=%d"):format(
      tostring(modeOk), tostring(hardOk), State.stock.wood))
  end
  if State.modeTest and State.modeTest <= 0 then harnessDone("modes", false, "timeout") end
end

local function seedUpdate()
  if State.seedAction and State.seedTest == State.seedAction then
    Nodes.generate(State.village, 12345)
    local first = {}
    for i = 1, #Nodes.list do
      first[i] = { x = Nodes.list[i].x, y = Nodes.list[i].y, kind = Nodes.list[i].kind }
    end
    Nodes.generate(State.village, 12345)
    local same = #first == #Nodes.list
    if same then
      for i = 1, #first do
        if first[i].x ~= Nodes.list[i].x or first[i].y ~= Nodes.list[i].y or first[i].kind ~= Nodes.list[i].kind then
          same = false
          break
        end
      end
    end
    Nodes.generate(State.village, 54321)
    local different = #first ~= #Nodes.list
    if not different then
      for i = 1, #first do
        if first[i].x ~= Nodes.list[i].x or first[i].y ~= Nodes.list[i].y then
          different = true
          break
        end
      end
    end
    harnessDone("seed", same and different, ("same=%s different=%s"):format(tostring(same), tostring(different)))
  end
  if State.seedTest and State.seedTest <= 0 then harnessDone("seed", false, "timeout") end
end

local function resultsUpdate()
  if State.resultsAction and State.resultsTest == State.resultsAction then
    State.runStats.births = 3
    State.runStats.buildingsBuilt = 7
    State.runStats.peakPopulation = 9
    State.victoryPower = 2
    State.mode = "victory"
    State.ending = "birth"
    local rs = State.resultStats()
    local statsOk = rs.births == 3 and rs.buildingsBuilt == 7 and rs.peakPopulation == 9 and rs.pacts == 2
    local continued = State.continueAfterVictory()
    local continueOk = continued and State.mode == "playing" and State.postVictory
      and State.waves.victoryEnabled == false and State.runConfig.mode == "endless"
    harnessDone("results", statsOk and continueOk, ("stats=%s continue=%s"):format(
      tostring(statsOk), tostring(continueOk)))
  end
  if State.resultsTest and State.resultsTest <= 0 then harnessDone("results", false, "timeout") end
end

function State.update(dt)
  if State.controls then
    State.controls = State.controls - 1
    controlsUpdate()
    if not State.controls or State.controls <= 0 then return end
  end
  if State.gates then
    State.gates = State.gates - 1
    gatesUpdate()
    if not State.gates or State.gates <= 0 then return end
  end
  if State.resources then
    State.resources = State.resources - 1
    resourcesUpdate()
    if not State.resources or State.resources <= 0 then return end
  end
  if State.enemyTest then
    State.enemyTest = State.enemyTest - 1
    enemyHarnessUpdate()
    if not State.enemyTest or State.enemyTest <= 0 then return end
  end
  if State.identity then
    State.identity = State.identity - 1
    identityUpdate()
    if not State.identity or State.identity <= 0 then return end
  end
  if State.ritesTest then
    State.ritesTest = State.ritesTest - 1
    ritesUpdate()
    if not State.ritesTest or State.ritesTest <= 0 then return end
  end
  if State.modeTest then
    State.modeTest = State.modeTest - 1
    modesUpdate()
    if not State.modeTest or State.modeTest <= 0 then return end
  end
  if State.seedTest then
    State.seedTest = State.seedTest - 1
    seedUpdate()
    if not State.seedTest or State.seedTest <= 0 then return end
  end
  if State.resultsTest then
    State.resultsTest = State.resultsTest - 1
    resultsUpdate()
    if not State.resultsTest or State.resultsTest <= 0 then return end
  end
  if State.smoke then
    State.smoke = State.smoke - 1
    if State.smoke == State.smokeAction then
      State.smokeAction = nil
      State.waves:skip()
      local gx, gy = Grid.worldToTile(State.village.x + 120, State.village.y)
      if Towers.canPlace(gx, gy, State.village) then
        local b = Towers.place(gx, gy)
        Villagers.assignCrew(b)
      end
      gx, gy = Grid.worldToTile(State.village.x - 120, State.village.y)
      if Towers.canPlace(gx, gy, State.village) then
        local b = Towers.place(gx, gy)
        Villagers.assignCrew(b)
      end
      print("[smoke] wave skipped, 2 towers placed + staffed")
    end
    if State.smoke <= 0 then
      local doneN, totalN = Checklist.doneCount()
      print(("[smoke] done: mode=%s wave=%s phase=%s date=y%d:m%d villageHp=%d buildings=%d villagers=%d enemiesAlive=%d customs=%d/%d")
        :format(State.mode, State.waves.number, State.waves.phase, State.waves.calendar.year, State.waves.calendar.month,
          State.village.hp, Buildings.n, Villagers.count(), Enemies.n, doneN, totalN))
      love.event.quit()
      State.smoke = nil
      return
    end
  end
  if State.stress then
    State.stress = State.stress - 1
    stressUpdate()
    if not State.stress or State.stress <= 0 then return end
  end
  if State.stress2 then
    State.stress2 = State.stress2 - 1
    stress2Update()
    if not State.stress2 or State.stress2 <= 0 then return end
  end
  if State.test then
    State.test = State.test - 1
    testUpdate()
    if not State.test or State.test <= 0 then return end
  end
  if State.life then
    State.life = State.life - 1
    lifeUpdate()
    if not State.life then return end
  end
  if State.shot then
    State.shot = State.shot - 1
    shotUpdate()
    if not State.shot then return end
  end
  if State.save then
    State.save = State.save - 1
    saveUpdate()
    if not State.save then return end
  end
  if State.content then
    State.content = State.content - 1
    contentUpdate()
    if not State.content then return end
  end
  if State.ages then
    State.ages = State.ages - 1
    agesUpdate()
    if not State.ages then return end
  end
  if State.research then
    State.research = State.research - 1
    researchUpdate()
    if not State.research then return end
  end
  if State.farm then
    State.farm = State.farm - 1
    farmUpdate()
    if not State.farm then return end
  end
  if State.grave then
    State.grave = State.grave - 1
    graveUpdate()
    if not State.grave then return end
  end
  if State.war then
    State.war = State.war - 1
    warUpdate()
    if not State.war then return end
  end
  if State.assign then
    State.assign = State.assign - 1
    assignUpdate()
    if not State.assign then return end
  end
  if State.path then
    State.path = State.path - 1
    pathUpdate()
    if not State.path then return end
  end
  if State.spit then
    State.spit = State.spit - 1
    spitUpdate()
    if not State.spit then return end
  end
  if State.pair then
    State.pair = State.pair - 1
    pairUpdate()
    if not State.pair then return end
  end
  if State.ux then
    State.ux = State.ux - 1
    uxUpdate()
    if not State.ux or State.ux <= 0 then return end
  end
  if State.occ then
    State.occ = State.occ - 1
    occultUpdate()
    if not State.occ or State.occ <= 0 then return end
  end
  if State.necro then
    State.necro = State.necro - 1
    necroUpdate()
    if not State.necro or State.necro <= 0 then return end
  end
  if State.company then
    State.company = State.company - 1
    companyUpdate()
    if not State.company or State.company <= 0 then return end
  end
  if State.mode ~= "playing" then return end
  local stepT0 = love.timer.getTime()
  State.hash:rebuild(Enemies)
  State.waves:update(dt, State)
  if (State.waves.hordesSurvived or 0) > (State._devotionHorde or 0) then
    Villagers.addDevotion(5)
    State._devotionHorde = State.waves.hordesSurvived
  end
  Enemies.update(dt, State)
  Towers.update(dt, State.hash, Projectiles)
  Projectiles.update(dt, State.hash)
  EnemyShots.update(dt, State)
  Enemies.compact()
  Villagers.update(dt, State)
  if State.runStats then
    State.runStats.peakPopulation = math.max(State.runStats.peakPopulation or 0, Villagers.population())
  end
  Military.update(dt, State)
  Constructs.update(dt, State)
  Ages.update(dt, State)
  Research.update(dt, State)
  Occult.update(dt, State)
  Checklist.update(dt, State)
  Nodes.update(dt)
  Walls.update(dt)
  Buildings.update(dt)
  local sel = State.selection
  if sel then
    if sel.villager and sel.villager.dead then
      State.selection = nil
    elseif sel.building and sel.building > Buildings.n then
      State.selection = nil
    elseif sel.wall and sel.wall > Walls.n then
      State.selection = nil
    end
  end
  if State.ritualVictim and State.ritualVictim.dead then State.ritualVictim = nil end
  if State.selectedUnits and #State.selectedUnits > 0 then
    local keep = {}
    for i = 1, #State.selectedUnits do
      local v = State.selectedUnits[i]
      if v and not v.dead then keep[#keep + 1] = v end
    end
    if #keep ~= #State.selectedUnits then
      State.selectedUnits = keep
      if #keep == 0 then
        State.selection = nil
        State.follow = false
      elseif State.selection and State.selection.villager and State.selection.villager.dead then
        State.selection = { villager = keep[1] }
      end
    end
  end
  local pp = State.pairPick
  if pp then
    if pp.a and (pp.a.dead or pp.a.coupleId) then pp.a = nil end
    if pp.b and (pp.b.dead or pp.b.coupleId) then pp.b = nil end
  end
  Particles.update(dt)
  if State.flash > 0 then State.flash = math.max(0, State.flash - dt * 1.6) end
  if State._prevHp and State.village.hp < State._prevHp then
    Camera.shake(5, 0.3)
    State.flash = math.min(0.55, State.flash + 0.35)
  end
  State._prevHp = State.village.hp
  if not State.harness and State.mode == "playing" then
    local cal = State.waves.calendar
    if cal.year > State._savedYear then State._pendingSave = true end
    State._savedYear = cal.year
    if State._pendingSave and State.waves.phase == "village" and Persistence.save(State) then
      State._pendingSave = false
      Checklist.notice("THE CULT ENDURES", "progress carved into the dark")
    end
  end
  local stepMs = (love.timer.getTime() - stepT0) * 1000
  State.stats.stepMs = State.stats.stepMs * 0.95 + stepMs * 0.05
  if State.village.hp <= 0 then
    State.ending = "fallen"
    State.mode = "gameover"
  elseif Villagers.failReason then
    State.ending = Villagers.failReason
    State.mode = "gameover"
  elseif Villagers.population() == 0 and Villagers.countArmy() == 0 and Villagers.deaths > 0 then
    State.ending = "extinct"
    State.mode = "gameover"
  elseif Ages.reached("end") and not Villagers.conceived
    and (Villagers.aliveAdults("m") == 0 or Villagers.aliveAdults("f") == 0) then
    State.ending = "no_vessel"
    State.mode = "gameover"
  end
end

function State.tryPlace(mx, my, shift)
  if State.mode ~= "playing" or not State.buildMode then return end
  local wx, wy = Camera.toWorld(mx, my)
  local gx, gy = Grid.worldToTile(wx, wy)
  if State.moveBuilding then
    local i = State.moveBuilding
    if not i or i > Buildings.n or Buildings.gx[i] ~= State.moveGx or Buildings.gy[i] ~= State.moveGy then
      State.moveBuilding = nil
      State.moveGx = nil
      State.moveGy = nil
      State.buildMode = false
      return
    end
    if Buildings.canPlace(gx, gy, State.village) then
      local d = buildingData[Buildings.kind[i]]
      local oldx, oldy = Buildings.x[i], Buildings.y[i]
      local nodeSpec = d and (d.node or (d.role == "farm" and d.food)) or nil
      local oldNode = nodeSpec and Nodes.atWorld(oldx, oldy) or nil
      if Buildings.move(i, gx, gy) then
        if nodeSpec then
          Nodes.removeAt(oldx, oldy)
          local newNode = Nodes.add(nodeSpec, Buildings.x[i], Buildings.y[i])
          if oldNode then
            newNode.amount = oldNode.amount
            newNode.max = oldNode.max
            for _, v in ipairs(Villagers.list) do
              if v.node == oldNode then v.node = newNode end
            end
          end
        end
        for _, v in ipairs(Villagers.list) do
          if not v.dead and v.building == i and (v.job == "crew" or v.job == "research") then
            v.state = "walking"
          end
        end
        State.moveBuilding = nil
        State.moveGx = nil
        State.moveGy = nil
        State.buildMode = false
        State.selection = { building = i }
        State.follow = false
        Audio.play("place")
      end
    else
      Audio.play("error")
    end
    return
  end
  local placed = false
  if State.buildType == "wall" or State.buildType == "gate" then
    local isGate = State.buildType == "gate"
    local d = isGate and buildingData.gate or buildingData.wall
    if State.canAfford(d.cost) and Walls.canPlace(gx, gy) then
      pay(d.cost)
      Walls.place(gx, gy, isGate)
      placed = true
    end
  else
    local d = buildingData[State.buildType]
    if d and Ages.unlocked(State.buildType) and State.canAfford(d.cost) and Buildings.canPlace(gx, gy, State.village) then
      pay(d.cost)
      local bi = Buildings.place(gx, gy, State.buildType, false)
      placed = true
      -- if a villager is selected, send them to build it
      local sel = State.selection
      if sel and sel.villager then
        if shift then
          Villagers.queueBuild(bi)
          if sel.villager.job ~= "build" or not sel.villager.buildTarget or sel.villager.buildTarget == 0 then
            Villagers.assignBuild(sel.villager, bi)
          end
        else
          Villagers.assignBuild(sel.villager, bi)
        end
      end
    end
  end
  if placed and not shift then
    State.buildMode = false
    State.moveBuilding = nil
    State.moveGx = nil
    State.moveGy = nil
  end
  Audio.play(placed and "place" or "error")
end

-- Right-click targeting: assign the selected villager to whatever was clicked.
function State.assignTo(v, wx, wy)
  if not v or v.dead or v.confined or v.age == "child" or v.soldier or v.construct then return false end
  local gx, gy = Grid.worldToTile(wx, wy)
  local b = Buildings.at(gx, gy)
  if b == 0 then
    for i = 1, Buildings.n do
      local dx, dy = Buildings.x[i] - wx, Buildings.y[i] - wy
      if dx * dx + dy * dy < 400 then b = i break end
    end
  end
  if b > 0 then
    local d = buildingData[Buildings.kind[b]]
    if not Buildings.built[b] then return Villagers.assignBuild(v, b) end
    if d.role == "tower" then return Villagers.assignCrewTo(b, v) end
    if d.role == "research" then return Villagers.assignResearcherTo(b, v) end
    if d.role == "farm" or d.role == "claypit" or d.node then
      local node = Nodes.atWorld(Buildings.x[b], Buildings.y[b])
      if node then return Villagers.assignNode(v, node) end
    end
    return false
  end
  for i = 1, #Nodes.list do
    local nd = Nodes.list[i]
    local dx, dy = nd.x - wx, nd.y - wy
    if dx * dx + dy * dy < (nd.r + 6) * (nd.r + 6) then
      return Villagers.assignNode(v, nd)
    end
  end
  return false
end

function State.setBuildType(t)
  State.moveBuilding = nil
  State.moveGx = nil
  State.moveGy = nil
  State.buildType = t
  State.buildMode = true
end

function State.clearSelection()
  State.selectedUnits = {}
  State.selection = nil
  State.follow = false
end

function State.selectObject(sel)
  State.selectedUnits = {}
  State.selection = sel
  State.follow = sel ~= nil and sel.villager ~= nil
end

function State.selectUnit(v, additive)
  if not v or v.dead then return end
  State.ritualVictim = v
  if not additive then
    State.selectedUnits = { v }
    State.selection = { villager = v }
    State.follow = true
    return
  end
  local found = nil
  for i = #State.selectedUnits, 1, -1 do
    if State.selectedUnits[i] == v then
      table.remove(State.selectedUnits, i)
      found = i
      break
    end
  end
  if not found then State.selectedUnits[#State.selectedUnits + 1] = v end
  if #State.selectedUnits == 0 then
    State.selection = nil
    State.follow = false
  else
    local primary = State.selectedUnits[1]
    if State.selection and State.selection.villager and not State.selection.villager.dead then
      primary = State.selection.villager
      if found and primary == v then primary = State.selectedUnits[1] end
    end
    State.selection = { villager = primary }
    State.follow = #State.selectedUnits == 1
  end
end

function State.assignGroup(n)
  local units = {}
  for i = 1, #State.selectedUnits do
    local v = State.selectedUnits[i]
    if v and not v.dead then units[#units + 1] = v end
  end
  if #units == 0 and State.selection and State.selection.villager and not State.selection.villager.dead then
    units[1] = State.selection.villager
  end
  State.groups[n] = units
  return #units > 0
end

function State.recallGroup(n)
  local units = State.groups[n]
  if not units or #units == 0 then return false end
  local live = {}
  for i = 1, #units do
    if units[i] and not units[i].dead then live[#live + 1] = units[i] end
  end
  if #live == 0 then return false end
  State.selectedUnits = live
  State.selection = { villager = live[1] }
  State.follow = false
  return true
end

function State.setSelectedJob(job)
  local units = State.selectedUnits
  if (not units or #units == 0) and State.selection and State.selection.villager then
    units = { State.selection.villager }
  end
  if not units then return 0 end
  local n = 0
  for i = 1, #units do
    local v = units[i]
    if v and not v.dead and not v.soldier and not v.construct then
      Villagers.setJob(v, job)
      n = n + 1
    end
  end
  return n
end

function State.commandSelected(wx, wy)
  if not State.selectedUnits or #State.selectedUnits == 0 then return false end
  local military = {}
  local did = false
  for i = 1, #State.selectedUnits do
    local v = State.selectedUnits[i]
    if v and not v.dead and (v.soldier or v.construct) then
      military[#military + 1] = v
    elseif v and not v.dead and State.assignTo(v, wx, wy) then
      did = true
    end
  end
  if #military > 0 then
    local cols = math.max(1, math.ceil(math.sqrt(#military)))
    local spacing = 18
    for i = 1, #military do
      local v = military[i]
      local col = (i - 1) % cols
      local row = math.floor((i - 1) / cols)
      local ox = (col - (cols - 1) / 2) * spacing
      local oy = (row - (math.ceil(#military / cols) - 1) / 2) * spacing
      v.guardX, v.guardY = wx + ox, wy + oy
      v.orderX, v.orderY = v.guardX, v.guardY
      v.state = "walking"
      v.path, v.pathDone = nil, false
      did = true
    end
  end
  return did
end

function State.draw()
  local panned = false
  if not State.paused and not State.helpOpen then panned = Camera.updateKeyboard(1 / 60) end
  if panned then State.follow = false end
  if State.follow and State.selection and State.selection.villager then
    local v = State.selection.villager
    Camera.x = Camera.x + (v.x - Camera.x) * 0.08
    Camera.y = Camera.y + (v.y - Camera.y) * 0.08
    Camera.clamp()
  end
  Camera.updateShake(love.timer.getDelta())
  Camera.apply()
  Render.draw(State)
  Camera.unapply()
  if State.shot then State.flash = 0 end -- keep harness screenshots clean
  UI.draw(State)
  if State.shot and State.shot == 1 then
    love.graphics.captureScreenshot("shot.png")
  end
end

function State.handleClick(x, y)
  return UI.handleClick(x, y, State)
end

return State
