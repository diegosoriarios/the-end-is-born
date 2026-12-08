local enemyData = require("src.data.enemies")
local Grid = require("src.sim.grid")
local Flow = require("src.sim.flowfield")
local Walls = require("src.sim.walls")
local Buildings = require("src.sim.buildings")
local Villagers = require("src.sim.villagers")
local Shots = require("src.sim.enemyShots")
local Particles = require("src.fx.particles")
local Audio = require("src.audio.audio")

local floor = math.floor
local sqrt = math.sqrt

local W, H = Grid.WIDTH, Grid.HEIGHT
local INV_TILE = 1 / Grid.TILE
local OCC_WALL = Grid.OCC_WALL
local OCC_BUILD = Grid.OCC_BUILD
local OCC_GATE = Grid.OCC_GATE

local Enemies = {
  n = 0,
  x = {}, y = {},
  hx = {}, hy = {},
  hp = {}, maxHp = {},
  speed = {}, r = {},
  dmg = {}, attackTimer = {},
  hitFlash = {},
  kind = {},
  blk = {},
  summonTimer = {},
  summoned = {},
  healTimer = {},
  kills = 0,
  damageMul = 1,
}

local KINDS = {}
local kindIndex = {}
for name in pairs(enemyData) do
  KINDS[#KINDS + 1] = name
end
table.sort(KINDS)
for i, name in ipairs(KINDS) do kindIndex[name] = i end

local attackInterval, wallMul, rangeOf, projSpeed = {}, {}, {}, {}
local summonEvery, summonKind, summonCount, summonLimit = {}, {}, {}, {}
local armorOf, structureSeek, structureRange = {}, {}, {}
local flyingOf, healEvery, healRadiusOf, healAmountOf = {}, {}, {}, {}
for i, name in ipairs(KINDS) do
  local d = enemyData[name]
  attackInterval[i] = d.attackInterval
  wallMul[i] = d.wallDamageMul or 1
  rangeOf[i] = d.range or 0
  projSpeed[i] = d.projectileSpeed or 0
  summonEvery[i] = d.summonInterval or 0
  summonKind[i] = d.summonKind
  summonCount[i] = d.summonCount or 1
  summonLimit[i] = d.summonLimit or 0
  armorOf[i] = d.armor or 0
  structureSeek[i] = d.structureSeek or false
  structureRange[i] = d.structureRange or 0
  flyingOf[i] = d.flying or false
  healEvery[i] = d.healInterval or 0
  healRadiusOf[i] = d.healRadius or 0
  healAmountOf[i] = d.healAmount or 0
end

local flowX, flowY = Flow.flowX, Flow.flowY

local function spawn(x, y, kind, hpMul)
  local d = enemyData[kind]
  Enemies.n = Enemies.n + 1
  local i = Enemies.n
  Enemies.x[i] = x
  Enemies.y[i] = y
  local a = love.math.random() * math.pi * 2
  Enemies.hx[i] = math.cos(a)
  Enemies.hy[i] = math.sin(a)
  Enemies.hp[i] = d.hp * (hpMul or 1)
  Enemies.maxHp[i] = Enemies.hp[i]
  Enemies.speed[i] = d.speed
  Enemies.r[i] = d.r
  Enemies.dmg[i] = d.damage * (Enemies.damageMul or 1)
  Enemies.attackTimer[i] = d.attackInterval
  Enemies.hitFlash[i] = 0
  Enemies.kind[i] = kindIndex[kind]
  Enemies.blk[i] = 0
  Enemies.summonTimer[i] = d.summonInterval or 0
  Enemies.summoned[i] = 0
  Enemies.healTimer[i] = d.healInterval or 0
  return i
end

local function damage(i, amount, damageType)
  if Enemies.hp[i] <= 0 then return end
  local armor = armorOf[Enemies.kind[i]]
  if armor > 0 and damageType ~= "siege" and damageType ~= "splash" then
    amount = amount * (1 - armor)
  end
  Enemies.hp[i] = Enemies.hp[i] - amount
  Enemies.hitFlash[i] = 0.08
  Particles.blood(Enemies.x[i], Enemies.y[i], 1)
  Audio.play("hit")
end

local function explode(i)
  local d = enemyData[KINDS[Enemies.kind[i]]]
  local radius = d and d.explodeRadius
  if not radius then return end
  local x, y = Enemies.x[i], Enemies.y[i]
  local damage = d.explodeDamage or 0
  local r2 = radius * radius
  for w = Walls.n, 1, -1 do
    local wx, wy = Grid.tileToWorld(Walls.gx[w], Walls.gy[w])
    local dx, dy = wx - x, wy - y
    if dx * dx + dy * dy <= r2 then Walls.damage(w, damage) end
  end
  for b = Buildings.n, 1, -1 do
    local dx, dy = Buildings.x[b] - x, Buildings.y[b] - y
    if dx * dx + dy * dy <= r2 then Buildings.damage(b, damage) end
  end
  Particles.dust(x, y, 12)
  Particles.flame(x, y, 8)
  Audio.play("squelch", { pitch = 0.65 })
end

local function compact()
  local E = Enemies
  local i = 1
  while i <= E.n do
    if E.hp[i] <= 0 then
      explode(i)
      if Enemies.onDeath then Enemies.onDeath(KINDS[E.kind[i]], E.x[i], E.y[i]) end
      Particles.blood(E.x[i], E.y[i], 3)
      if love.math.random() < 0.5 then Audio.play("squelch") end
      local last = E.n
      E.x[i] = E.x[last]
      E.y[i] = E.y[last]
      E.hx[i] = E.hx[last]
      E.hy[i] = E.hy[last]
      E.hp[i] = E.hp[last]
      E.maxHp[i] = E.maxHp[last]
      E.speed[i] = E.speed[last]
      E.r[i] = E.r[last]
      E.dmg[i] = E.dmg[last]
      E.attackTimer[i] = E.attackTimer[last]
      E.hitFlash[i] = E.hitFlash[last]
      E.kind[i] = E.kind[last]
      E.blk[i] = E.blk[last]
      E.summonTimer[i] = E.summonTimer[last]
      E.summoned[i] = E.summoned[last]
      E.healTimer[i] = E.healTimer[last]
      E.n = E.n - 1
      E.kills = E.kills + 1
    else
      i = i + 1
    end
  end
end

local function wallAdjacent(i)
  local E = Enemies
  local T = Grid.TILE
  local px = E.x[i] + E.hx[i] * (E.r[i] + 12)
  local py = E.y[i] + E.hy[i] * (E.r[i] + 12)
  local w = Walls.at(floor(px / T), floor(py / T))
  if w > 0 then return w end
  local gx = floor((E.x[i] + E.hx[i] * 2) / T)
  local gy = floor((E.y[i] + E.hy[i] * 2) / T)
  local best, bd = 0, math.huge
  for k = 0, 3 do
    local ox = (k == 0 and 1) or (k == 1 and -1) or 0
    local oy = (k == 2 and 1) or (k == 3 and -1) or 0
    local wi = Walls.at(gx + ox, gy + oy)
    if wi > 0 then
      local wx, wy = Grid.tileToWorld(Walls.gx[wi], Walls.gy[wi])
      local dx, dy = wx - E.x[i], wy - E.y[i]
      local d = dx * dx + dy * dy
      if d < bd then
        bd = d
        best = wi
      end
    end
  end
  return best
end

local function buildingAdjacent(i)
  local E = Enemies
  local T = Grid.TILE
  local gx = floor((E.x[i] + E.hx[i] * 2) / T)
  local gy = floor((E.y[i] + E.hy[i] * 2) / T)
  local b = Buildings.at(gx, gy)
  if b > 0 then return b end
  for k = 0, 3 do
    local ox = (k == 0 and 1) or (k == 1 and -1) or 0
    local oy = (k == 2 and 1) or (k == 3 and -1) or 0
    b = Buildings.at(gx + ox, gy + oy)
    if b > 0 then return b end
  end
  return 0
end

local pvX, pvY, pvRange = 0, 0, 0
local function villagerNear(ctx)
  local list = ctx.villagers.list
  local best, bd = nil, pvRange * pvRange
  for k = 1, #list do
    local v = list[k]
    if not v.dead then
      local dx = v.x - pvX
      local dy = v.y - pvY
      local d2 = dx * dx + dy * dy
      if d2 < bd then
        bd = d2
        best = v
      end
    end
  end
  return best
end

local function nearestStructure(x, y, range)
  local bestX, bestY, bestD = nil, nil, range * range
  for w = 1, Walls.n do
    local wx, wy = Grid.tileToWorld(Walls.gx[w], Walls.gy[w])
    local dx, dy = wx - x, wy - y
    local d2 = dx * dx + dy * dy
    if d2 < bestD then
      bestD, bestX, bestY = d2, wx, wy
    end
  end
  for b = 1, Buildings.n do
    local dx, dy = Buildings.x[b] - x, Buildings.y[b] - y
    local d2 = dx * dx + dy * dy
    if d2 < bestD then
      bestD, bestX, bestY = d2, Buildings.x[b], Buildings.y[b]
    end
  end
  return bestX, bestY
end

local function update(dt, ctx)
  local E = Enemies
  local v = ctx.village
  local sepHash = ctx.sepHash or ctx.hash
  local buckets = sepHash.buckets
  local cols = sepHash.cols
  local cell = sepHash.cell
  local occ = Grid.occupancy
  local n = E.n
  for i = 1, n do
    if E.hitFlash[i] > 0 then E.hitFlash[i] = E.hitFlash[i] - dt end
    local xi = E.x[i]
    local yi = E.y[i]
    local kindI = E.kind[i]
    if summonEvery[kindI] > 0 then
      E.summonTimer[i] = E.summonTimer[i] - dt
      if E.summonTimer[i] <= 0 then
        local limit = summonLimit[kindI]
        local count = summonCount[kindI]
        for k = 1, count do
          if E.summoned[i] < limit and E.n < 600 then
            local a = love.math.random() * math.pi * 2
            local rr = 18 + love.math.random() * 18
            spawn(xi + math.cos(a) * rr, yi + math.sin(a) * rr, summonKind[kindI], 1)
            E.summoned[i] = E.summoned[i] + 1
          end
        end
        E.summonTimer[i] = summonEvery[kindI]
      end
    end
    if healEvery[kindI] > 0 then
      E.healTimer[i] = (E.healTimer[i] or healEvery[kindI]) - dt
      if E.healTimer[i] <= 0 then
        local best, bestD = 0, (healRadiusOf[kindI] or 0) ^ 2
        for j = 1, E.n do
          if j ~= i and E.hp[j] > 0 and E.hp[j] < E.maxHp[j] then
            local dx, dy = E.x[j] - xi, E.y[j] - yi
            local d2 = dx * dx + dy * dy
            if d2 < bestD then bestD, best = d2, j end
          end
        end
        if best > 0 then
          E.hp[best] = math.min(E.maxHp[best], E.hp[best] + (healAmountOf[kindI] or 0))
          Particles.ritual(E.x[best], E.y[best])
        end
        E.healTimer[i] = healEvery[kindI]
      end
    end
    local dxv = v.x - xi
    local dyv = v.y - yi
    local d2v = dxv * dxv + dyv * dyv
    local stop = v.r + E.r[i]
    local rng = rangeOf[kindI]
    local pv = nil
    if rng > 0 then
      pvX, pvY, pvRange = xi, yi, rng
      pv = villagerNear(ctx)
    end
    if rng > 0 and (pv or d2v < (rng + v.r) * (rng + v.r)) then
      E.blk[i] = 0
      E.attackTimer[i] = E.attackTimer[i] - dt
      if E.attackTimer[i] <= 0 then
        E.attackTimer[i] = attackInterval[kindI]
        local tx, ty
        if pv then
          tx, ty = pv.x, pv.y
        else
          tx, ty = v.x, v.y
          local best, bd = 0, rng * rng
          for b = 1, Buildings.n do
            local dx = Buildings.x[b] - xi
            local dy = Buildings.y[b] - yi
            local d2 = dx * dx + dy * dy
            if d2 < bd then
              bd = d2
              best = b
            end
          end
          if best > 0 then
            tx, ty = Buildings.x[best], Buildings.y[best]
          end
        end
        Shots.spawn(xi, yi, tx, ty, projSpeed[kindI], E.dmg[i])
      end
    elseif d2v < stop * stop then
      E.blk[i] = 0
      E.attackTimer[i] = E.attackTimer[i] - dt
      if E.attackTimer[i] <= 0 then
        E.attackTimer[i] = attackInterval[kindI]
        pvX, pvY = xi, yi
        pvRange = E.r[i] + 12
        local pv = villagerNear(ctx)
        if pv then
          Villagers.damage(pv, E.dmg[i])
        else
          v.hp = math.max(0, v.hp - E.dmg[i])
          Particles.blood(xi, yi, 2)
        end
      end
    else
      local sx, sy = 0, 0
      if E.blk[i] == 0 then
        local reach = E.r[i] * 2
        local reach2 = reach * reach
        local gx0 = floor((xi - reach) / cell)
        local gx1 = floor((xi + reach) / cell)
        local gy0 = floor((yi - reach) / cell)
        local gy1 = floor((yi + reach) / cell)
        if gx0 < 0 then gx0 = 0 end
        if gy0 < 0 then gy0 = 0 end
        if gx1 >= cols then gx1 = cols - 1 end
        if gy1 >= cols then gy1 = cols - 1 end
        local seen, count = 0, 0
        for gy = gy0, gy1 do
          local row = gy * cols
          for gx = gx0, gx1 do
            local b = buckets[row + gx + 1]
            for k = 1, b.n do
              seen = seen + 1
              if seen > 24 then break end
              local j = b[k]
              if j ~= i then
                local dx = xi - E.x[j]
                local dy = yi - E.y[j]
                local d2 = dx * dx + dy * dy
                if d2 > 0.0001 and d2 < reach2 then
                  local d = sqrt(d2)
                  local push = (reach - d) / reach
                  sx = sx + dx / d * push
                  sy = sy + dy / d * push
                  count = count + 1
                end
              end
            end
            if seen > 24 or count >= 6 then break end
          end
          if seen > 24 or count >= 6 then break end
        end
        sx = sx * 60
        sy = sy * 60
      end
      local tx, ty = 0, 0
      local targetX, targetY
      if flyingOf[kindI] then
        local dx, dy = v.x - xi, v.y - yi
        local len = sqrt(dx * dx + dy * dy)
        if len > 0.001 then tx, ty = dx / len, dy / len end
      elseif structureSeek[kindI] then
        targetX, targetY = nearestStructure(xi, yi, structureRange[kindI])
        if targetX then
          local dx = targetX - xi
          local dy = targetY - yi
          local len = sqrt(dx * dx + dy * dy)
          if len > 0.001 then
            tx, ty = dx / len, dy / len
          end
        end
      end
      if tx == 0 and ty == 0 then
        local fgx = floor(xi * INV_TILE)
        local fgy = floor(yi * INV_TILE)
        if fgx >= 0 and fgy >= 0 and fgx < W and fgy < H then
          local c = fgy * W + fgx + 1
          tx = flowX[c]
          ty = flowY[c]
        end
      end
      tx = tx + sx
      ty = ty + sy
      local k = math.min(1, 6 * dt)
      local nhx = E.hx[i] + (tx - E.hx[i]) * k
      local nhy = E.hy[i] + (ty - E.hy[i]) * k
      local len = sqrt(nhx * nhx + nhy * nhy)
      if len > 0.0001 then
        nhx = nhx / len
        nhy = nhy / len
      end
      E.hx[i] = nhx
      E.hy[i] = nhy
      local sp = E.speed[i] * dt
      local blocked = false
      local nx = xi + nhx * sp
      local ngx = floor(nx * INV_TILE)
      local ngy = floor(yi * INV_TILE)
      local oc = ngx < 0 or ngy < 0 or ngx >= W or ngy >= H
      if not oc and not flyingOf[kindI] then
        local occv = occ[ngy * W + ngx + 1]
        oc = occv == OCC_WALL or occv == OCC_BUILD or occv == OCC_GATE
      end
      if oc then
        nx = xi
        blocked = true
      end
      E.x[i] = nx
      local ny = E.y[i] + nhy * sp
      ngx = floor(E.x[i] * INV_TILE)
      ngy = floor(ny * INV_TILE)
      oc = ngx < 0 or ngy < 0 or ngx >= W or ngy >= H
      if not oc and not flyingOf[kindI] then
        local occv = occ[ngy * W + ngx + 1]
        oc = occv == OCC_WALL or occv == OCC_BUILD or occv == OCC_GATE
      end
      if oc then
        ny = E.y[i]
        blocked = true
      end
      E.y[i] = ny
      E.blk[i] = blocked and 1 or 0
      if blocked then
        E.attackTimer[i] = E.attackTimer[i] - dt
        if E.attackTimer[i] <= 0 then
          pvX, pvY = xi, yi
          pvRange = E.r[i] + 12
          local pv = villagerNear(ctx)
          if pv then
            E.attackTimer[i] = attackInterval[kindI]
            Villagers.damage(pv, E.dmg[i])
          else
            local w = wallAdjacent(i)
            if w > 0 then
              E.attackTimer[i] = attackInterval[kindI]
              Walls.damage(w, E.dmg[i] * wallMul[kindI])
            else
              local b = buildingAdjacent(i)
              if b > 0 then
                E.attackTimer[i] = attackInterval[kindI]
                Buildings.damage(b, E.dmg[i] * wallMul[kindI])
              end
            end
          end
        end
      end
    end
  end
end

function Enemies.load(list, kills)
  local E = Enemies
  E.n = 0
  E.kills = kills or 0
  for i = 1, #(list or {}) do
    local r = list[i]
    local kindI = kindIndex[r.kind]
    local d = enemyData[r.kind]
    if kindI and d then
      E.n = E.n + 1
      local j = E.n
      E.x[j] = r.x
      E.y[j] = r.y
      E.hx[j] = r.hx or 1
      E.hy[j] = r.hy or 0
      E.hp[j] = r.hp
      E.maxHp[j] = r.maxHp or r.hp
      E.speed[j] = d.speed
      E.r[j] = d.r
      E.dmg[j] = d.damage * (Enemies.damageMul or 1)
      E.attackTimer[j] = r.attackTimer or d.attackInterval
      E.hitFlash[j] = 0
      E.kind[j] = kindI
      E.blk[j] = r.blk or 0
      E.summonTimer[j] = r.summonTimer or d.summonInterval or 0
      E.summoned[j] = r.summoned or 0
      E.healTimer[j] = r.healTimer or d.healInterval or 0
    end
  end
end

function Enemies.setDamageMultiplier(mul)
  Enemies.damageMul = mul or 1
  for i = 1, Enemies.n do
    local d = enemyData[KINDS[Enemies.kind[i]]]
    if d then Enemies.dmg[i] = d.damage * Enemies.damageMul end
  end
end

Enemies.spawn = spawn
Enemies.damage = damage
Enemies.compact = compact
Enemies.update = update
Enemies.KINDS = KINDS
Enemies.kindIndex = kindIndex

return Enemies
