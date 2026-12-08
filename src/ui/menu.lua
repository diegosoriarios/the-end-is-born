-- Main menu, pause overlay, and settings screen. Layout is shared between
-- drawing and click hit-testing so the two never drift.
local Settings = require("src.core.settings")
local Persistence = require("src.core.persistence")
local Checklist = require("src.sim.checklist")
local modesData = require("src.data.modes")

local Menu = {}

local fonts = {}
local BTN_BG = { 0.16, 0.13, 0.22 }
local BTN_BG_HOVER = { 0.30, 0.18, 0.40 }
local BTN_FG = { 0.80, 0.72, 0.92 }

function Menu.load()
  fonts.title = love.graphics.newFont(72)
  fonts.big = love.graphics.newFont(26)
  fonts.med = love.graphics.newFont(19)
  fonts.small = love.graphics.newFont(14)
end

local function pointInRect(px, py, r)
  return px >= r.x and px <= r.x + r.w and py >= r.y and py <= r.y + r.h
end

local function vmenu(items)
  local w, h = love.graphics.getWidth(), love.graphics.getHeight()
  local bw, bh, gap = 300, 56, 16
  local total = #items * bh + (#items - 1) * gap
  local y = h / 2 - total / 2 + 40
  local btns = {}
  for i = 1, #items do
    btns[#btns + 1] = { x = w / 2 - bw / 2, y = y, w = bw, h = bh, label = items[i][1], action = items[i][2] }
    y = y + bh + gap
  end
  return btns
end

local CONFIRM_TEXT = {
  start = "Start a new cult?\nUnsaved progress will be lost.",
  restart = "Restart this cult?\nUnsaved progress will be lost.",
  mainmenu = "Return to the main menu?\nUnsaved progress will be lost.",
  quit = "Quit the game?\nUnsaved progress will be lost.",
}

function Menu.confirm(S, action)
  S.confirm = { action = action, text = CONFIRM_TEXT[action] or "Are you sure?" }
end

local function confirmButtons(S)
  local w, h = love.graphics.getWidth(), love.graphics.getHeight()
  local bw, bh = 180, 48
  return {
    { x = w / 2 - bw - 8, y = h / 2 + 58, w = bw, h = bh, label = "Confirm", action = "confirm" },
    { x = w / 2 + 8, y = h / 2 + 58, w = bw, h = bh, label = "Cancel", action = "cancel" },
  }
end

function Menu.mainButtons()
  local items = {}
  if Persistence.exists() then
    items[#items + 1] = { "Continue", "continue" }
  end
  items[#items + 1] = { "New Cult", "setup" }
  items[#items + 1] = { "How to Play", "help" }
  items[#items + 1] = { "Settings", "settings" }
  items[#items + 1] = { "Quit", "quit" }
  return vmenu(items)
end

function Menu.pauseButtons()
  return vmenu({
    { "Resume", "resume" },
    { "Save", "save" },
    { "Help", "help" },
    { "Settings", "settings" },
    { "Restart", "restart" },
    { "Main Menu", "mainmenu" },
  })
end

function Menu.settingsButtons()
  local w, h = love.graphics.getWidth(), love.graphics.getHeight()
  local pw = 480
  local px = w / 2 - pw / 2
  local rowH = 46
  local y0 = h / 2 - 150
  local btns = {}
  local function stepper(i, key)
    local y = y0 + i * rowH
    btns[#btns + 1] = { x = px + pw - 92, y = y - 17, w = 34, h = 34, label = "-", action = "vol_" .. key .. "_down", small = true }
    btns[#btns + 1] = { x = px + pw - 52, y = y - 17, w = 34, h = 34, label = "+", action = "vol_" .. key .. "_up", small = true }
  end
  stepper(0, "master")
  stepper(1, "sfx")
  stepper(2, "music")
  btns[#btns + 1] = { x = px + pw - 130, y = y0 + 3 * rowH - 17, w = 120, h = 34, label = Settings.shake and "ON" or "OFF", action = "toggle_shake", small = true }
  btns[#btns + 1] = { x = px + pw - 130, y = y0 + 4 * rowH - 17, w = 120, h = 34, label = Settings.fullscreen and "ON" or "OFF", action = "toggle_fullscreen", small = true }
  btns[#btns + 1] = { x = w / 2 - 90, y = y0 + 5 * rowH + 14, w = 180, h = 46, label = "Back", action = "back" }
  Menu._rows = { px = px, pw = pw, y0 = y0, rowH = rowH }
  return btns
end

function Menu.openRunSetup(S)
  S.runSetup = S.newRunConfig and S.newRunConfig() or {
    mode = "standard", difficulty = "normal", seed = love.math.random(100000, 999999), postVictory = false,
  }
  S.runSetupOpen = true
end

local function cycle(list, value)
  for i = 1, #list do
    if list[i] == value then return list[(i % #list) + 1] end
  end
  return list[1]
end

function Menu.runSetupButtons(S)
  local w, h = love.graphics.getWidth(), love.graphics.getHeight()
  local bw, bh, gap = 420, 46, 10
  local total = 5 * bh + 4 * gap
  local x = (w - bw) / 2
  local y = h / 2 - total / 2 + 30
  local setup = S.runSetup or S.newRunConfig()
  local diff = modesData.difficulties[setup.difficulty] or modesData.difficulties.normal
  local mode = modesData.modes[setup.mode] or modesData.modes.standard
  local btns = {}
  local function add(label, action)
    btns[#btns + 1] = { x = x, y = y, w = bw, h = bh, label = label, action = action }
    y = y + bh + gap
  end
  add("Difficulty: " .. diff.name, "cycle_difficulty")
  add("Mode: " .. mode.name, "cycle_mode")
  add("Seed: " .. tostring(setup.seed) .. "  (reroll)", "reroll_seed")
  add("Start Cult", "begin_run")
  add("Back", "setup_back")
  return btns
end

function Menu.layout(S)
  if S.confirm then return confirmButtons(S) end
  if S.runSetupOpen then return Menu.runSetupButtons(S) end
  if S.settingsOpen then return Menu.settingsButtons() end
  if S.mode == "menu" then return Menu.mainButtons() end
  return Menu.pauseButtons()
end

function Menu.handleClick(mx, my, S)
  if S.confirm then
    for _, b in ipairs(confirmButtons(S)) do
      if pointInRect(mx, my, b) then
        if b.action == "confirm" then
          local target = S.confirm.action
          S.confirm = nil
          if target == "start" then
            S.reset()
          elseif target == "restart" then
            S.paused = false
            S.settingsOpen = false
            S.reset()
          elseif target == "mainmenu" then
            S.paused = false
            S.settingsOpen = false
            S.helpOpen = false
            S.selection = nil
            S.buildMode = false
            S.mode = "menu"
          elseif target == "quit" then
            love.event.quit()
          end
        else
          S.confirm = nil
        end
        return true
      end
    end
    return true
  end
  for _, b in ipairs(Menu.layout(S)) do
    if pointInRect(mx, my, b) then
      local a = b.action
      if a == "setup" then
        Menu.openRunSetup(S)
      elseif a == "cycle_difficulty" then
        S.runSetup.difficulty = cycle(modesData.difficultyOrder, S.runSetup.difficulty)
      elseif a == "cycle_mode" then
        S.runSetup.mode = cycle(modesData.modeOrder, S.runSetup.mode)
      elseif a == "reroll_seed" then
        S.runSetup.seed = love.math.random(100000, 999999)
      elseif a == "begin_run" then
        S.pendingRunConfig = S.runSetup
        Menu.confirm(S, "start")
      elseif a == "setup_back" then
        S.runSetupOpen = false
      elseif a == "start" then
        Menu.confirm(S, "start")
      elseif a == "continue" then
        local ok = Persistence.load(S)
        if ok then
          S.paused = false
          S.settingsOpen = false
          S.mode = "playing"
          S.menuNotice = nil
          if S.loadedFromBackup then
            Checklist.notice("SAVE RECOVERED", "loaded the most recent backup")
          end
        else
          S.menuNotice = "SAVE UNREADABLE — progress could not be loaded"
        end
      elseif a == "save" then
        if Persistence.save(S) then
          Checklist.notice("THE CULT ENDURES", "progress carved into the dark")
        else
          Checklist.notice("THE RITE FAILS", "the world is not ready to be saved")
        end
      elseif a == "help" then
        S.helpOpen = true
      elseif a == "quit" then
        Menu.confirm(S, "quit")
      elseif a == "settings" then
        S.settingsOpen = true
      elseif a == "back" then
        S.settingsOpen = false
      elseif a == "resume" then
        S.paused = false
        S.settingsOpen = false
      elseif a == "restart" then
        Menu.confirm(S, "restart")
      elseif a == "mainmenu" then
        Menu.confirm(S, "mainmenu")
      elseif a == "vol_master_down" then Settings.adjust("master", -0.1)
      elseif a == "vol_master_up" then Settings.adjust("master", 0.1)
      elseif a == "vol_sfx_down" then Settings.adjust("sfx", -0.1)
      elseif a == "vol_sfx_up" then Settings.adjust("sfx", 0.1)
      elseif a == "vol_music_down" then Settings.adjust("music", -0.1)
      elseif a == "vol_music_up" then Settings.adjust("music", 0.1)
      elseif a == "toggle_shake" then Settings.toggle("shake")
      elseif a == "toggle_fullscreen" then Settings.toggle("fullscreen")
      end
      return true
    end
  end
  return false
end

local function drawButtons(btns)
  local mx, my = love.mouse.getPosition()
  for i = 1, #btns do
    local b = btns[i]
    local hover = pointInRect(mx, my, b)
    love.graphics.setColor(hover and BTN_BG_HOVER or BTN_BG)
    love.graphics.rectangle("fill", b.x, b.y, b.w, b.h, 6)
    love.graphics.setColor(hover and { 0.85, 0.6, 0.95 } or { 0.5, 0.4, 0.6 })
    love.graphics.setLineWidth(1)
    love.graphics.rectangle("line", b.x, b.y, b.w, b.h, 6)
    love.graphics.setColor(BTN_FG)
    local f = b.small and fonts.med or fonts.big
    love.graphics.setFont(f)
    love.graphics.print(b.label, b.x + (b.w - f:getWidth(b.label)) / 2, b.y + (b.h - f:getHeight()) / 2)
  end
end

local function drawConfirm(S)
  if not S.confirm then return end
  local w, h = love.graphics.getWidth(), love.graphics.getHeight()
  love.graphics.setColor(0, 0, 0, 0.72)
  love.graphics.rectangle("fill", 0, 0, w, h)
  local pw, ph = 520, 230
  local px, py = (w - pw) / 2, (h - ph) / 2
  love.graphics.setColor(0.10, 0.08, 0.14, 0.98)
  love.graphics.rectangle("fill", px, py, pw, ph, 8)
  love.graphics.setColor(0.55, 0.32, 0.68)
  love.graphics.setLineWidth(1)
  love.graphics.rectangle("line", px, py, pw, ph, 8)
  love.graphics.setFont(fonts.big)
  love.graphics.setColor(0.85, 0.6, 0.95)
  love.graphics.print("CONFIRM", px + (pw - fonts.big:getWidth("CONFIRM")) / 2, py + 22)
  love.graphics.setFont(fonts.med)
  love.graphics.setColor(0.9, 0.86, 0.95)
  local lines = {}
  for line in (S.confirm.text or ""):gmatch("[^\n]+") do lines[#lines + 1] = line end
  for i = 1, #lines do
    love.graphics.print(lines[i], px + (pw - fonts.med:getWidth(lines[i])) / 2, py + 92 + (i - 1) * 28)
  end
  drawButtons(confirmButtons(S))
end

function Menu.drawTitle(S)
  local w, h = love.graphics.getWidth(), love.graphics.getHeight()
  love.graphics.clear(0.05, 0.03, 0.07)
  love.graphics.setFont(fonts.title)
  love.graphics.setColor(0.62, 0.28, 0.72)
  local t = "antic"
  love.graphics.print(t, w / 2 - fonts.title:getWidth(t) / 2, h / 2 - 210)
  love.graphics.setFont(fonts.small)
  love.graphics.setColor(0.7, 0.6, 0.8)
  local sub = "grow the flock  ·  feed the dark  ·  birth the end"
  love.graphics.print(sub, w / 2 - fonts.small:getWidth(sub) / 2, h / 2 - 110)
  if S.runSetupOpen then
    local pw, ph = 560, 430
    local px, py = (w - pw) / 2, (h - ph) / 2
    love.graphics.setColor(0.08, 0.06, 0.12, 0.98)
    love.graphics.rectangle("fill", px, py, pw, ph, 8)
    love.graphics.setColor(0.55, 0.32, 0.68)
    love.graphics.rectangle("line", px, py, pw, ph, 8)
    love.graphics.setFont(fonts.big)
    love.graphics.setColor(0.85, 0.6, 0.95)
    local title = "NEW CULT"
    love.graphics.print(title, w / 2 - fonts.big:getWidth(title) / 2, py + 26)
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(0.72, 0.64, 0.82)
    local sub = "Choose a difficulty and a mode. The seed changes the world."
    love.graphics.print(sub, w / 2 - fonts.small:getWidth(sub) / 2, py + 62)
    drawButtons(Menu.runSetupButtons(S))
  elseif not S.settingsOpen then
    drawButtons(Menu.mainButtons())
  end
  if S.menuNotice then
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(0.95, 0.45, 0.5)
    love.graphics.print(S.menuNotice, w / 2 - fonts.small:getWidth(S.menuNotice) / 2, h - 72)
  end
  drawConfirm(S)
end

function Menu.drawPause(S)
  local w, h = love.graphics.getWidth(), love.graphics.getHeight()
  love.graphics.setColor(0, 0, 0, 0.62)
  love.graphics.rectangle("fill", 0, 0, w, h)
  love.graphics.setFont(fonts.big)
  love.graphics.setColor(0.72, 0.4, 0.85)
  local t = "PAUSED"
  love.graphics.print(t, w / 2 - fonts.big:getWidth(t) / 2, h / 2 - 230)
  if not S.settingsOpen then
    drawButtons(Menu.pauseButtons())
  end
  drawConfirm(S)
end

function Menu.drawSettings(S)
  local w, h = love.graphics.getWidth(), love.graphics.getHeight()
  love.graphics.setColor(0, 0, 0, 0.72)
  love.graphics.rectangle("fill", 0, 0, w, h)
  local btns = Menu.settingsButtons()
  local r = Menu._rows
  love.graphics.setColor(0.10, 0.08, 0.14, 0.98)
  love.graphics.rectangle("fill", r.px, r.y0 - 56, r.pw, 5 * r.rowH + 176, 8)
  love.graphics.setColor(0.5, 0.3, 0.6)
  love.graphics.setLineWidth(1)
  love.graphics.rectangle("line", r.px, r.y0 - 56, r.pw, 5 * r.rowH + 176, 8)
  love.graphics.setFont(fonts.big)
  love.graphics.setColor(0.85, 0.6, 0.95)
  local t = "SETTINGS"
  love.graphics.print(t, w / 2 - fonts.big:getWidth(t) / 2, r.y0 - 48)
  love.graphics.setFont(fonts.med)
  local labels = { "Master volume", "Sound volume", "Music volume", "Screen shake", "Fullscreen" }
  for i = 1, #labels do
    love.graphics.setColor(0.85, 0.82, 0.92)
    love.graphics.print(labels[i], r.px + 24, r.y0 + (i - 1) * r.rowH - 8)
  end
  local vals = { Settings.master, Settings.sfx, Settings.music }
  for i = 1, #vals do
    local s = ("%d%%"):format(math.floor(vals[i] * 100 + 0.5))
    love.graphics.setColor(0.9, 0.75, 0.95)
    love.graphics.print(s, r.px + r.pw - 100 - fonts.med:getWidth(s), r.y0 + (i - 1) * r.rowH - 8)
  end
  drawButtons(btns)
end

return Menu
