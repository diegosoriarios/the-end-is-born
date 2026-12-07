local Grid = require("src.sim.grid")
local Enemies = require("src.sim.enemies")

local Projectiles = {
  n = 0,
  x = {}, y = {},
  vx = {}, vy = {},
  damage = {},
  life = {},
  splash = {},
  dtype = {},
  hits = 0,
}

function Projectiles.resetCounters()
  Projectiles.hits = 0
end

local function spawn(x, y, tx, ty, speed, damage, splash, damageType)
  local dx, dy = tx - x, ty - y
  local d = math.sqrt(dx * dx + dy * dy)
  if d < 0.001 then
    dx, dy, d = 1, 0, 1
  end
  Projectiles.n = Projectiles.n + 1
  local i = Projectiles.n
  Projectiles.x[i] = x
  Projectiles.y[i] = y
  Projectiles.vx[i] = dx / d * speed
  Projectiles.vy[i] = dy / d * speed
  Projectiles.damage[i] = damage
  Projectiles.life[i] = 2
  Projectiles.splash[i] = splash
  Projectiles.dtype[i] = damageType or "projectile"
end

local hitX, hitY, hitBest, hitBestD = 0, 0, 0, math.huge
local sx, sy, sr, sexclude, sdamage = 0, 0, 0, 0, 0
local function splashCallback(j)
  if j ~= sexclude and Enemies.hp[j] > 0 then
    local dx = sx - Enemies.x[j]
    local dy = sy - Enemies.y[j]
    if dx * dx + dy * dy <= sr * sr then Enemies.damage(j, sdamage, "splash") end
  end
end

local function hitCallback(j)
  local dx = hitX - Enemies.x[j]
  local dy = hitY - Enemies.y[j]
  local d2 = dx * dx + dy * dy
  local rr = Enemies.r[j] + 4
  if d2 <= rr * rr and d2 < hitBestD and Enemies.hp[j] > 0 then
    hitBestD = d2
    hitBest = j
  end
end

local function update(dt, hash)
  local P = Projectiles
  local i = 1
  while i <= P.n do
    P.x[i] = P.x[i] + P.vx[i] * dt
    P.y[i] = P.y[i] + P.vy[i] * dt
    P.life[i] = P.life[i] - dt
    local dead = P.life[i] <= 0
    if not dead then
      hitX = P.x[i]
      hitY = P.y[i]
      hitBest = 0
      hitBestD = math.huge
      hash:queryCircle(hitX, hitY, 12, hitCallback)
      if hitBest > 0 then
        Enemies.damage(hitBest, P.damage[i], P.dtype[i])
        if P.splash[i] and P.splash[i] > 0 then
          sx, sy, sr, sexclude, sdamage = P.x[i], P.y[i], P.splash[i], hitBest, P.damage[i] * 0.6
          hash:queryCircle(sx, sy, sr, splashCallback)
        end
        P.hits = P.hits + 1
        dead = true
      end
    end
    if dead then
      local last = P.n
      P.x[i] = P.x[last]
      P.y[i] = P.y[last]
      P.vx[i] = P.vx[last]
      P.vy[i] = P.vy[last]
      P.damage[i] = P.damage[last]
      P.life[i] = P.life[last]
      P.splash[i] = P.splash[last]
      P.dtype[i] = P.dtype[last]
      P.n = P.n - 1
    else
      i = i + 1
    end
  end
end

function Projectiles.load(list, hits)
  local P = Projectiles
  P.n = 0
  P.hits = hits or 0
  for i = 1, #(list or {}) do
    local r = list[i]
    P.n = P.n + 1
    P.x[i] = r.x
    P.y[i] = r.y
    P.vx[i] = r.vx
    P.vy[i] = r.vy
    P.damage[i] = r.damage
    P.life[i] = r.life
    P.splash[i] = r.splash
    P.dtype[i] = r.dtype or "projectile"
  end
end

Projectiles.spawn = spawn
Projectiles.update = update

return Projectiles
