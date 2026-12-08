-- Run modes and difficulty presets. Difficulty affects new runs only; loaded
-- saves keep the configuration stored in the snapshot.
return {
  difficulties = {
    easy = { name = "Easy", hpMul = 0.80, damageMul = 0.80, countMul = 0.85,
      startResMul = 1.50, hpGrowthMul = 0.75 },
    normal = { name = "Normal", hpMul = 1.00, damageMul = 1.00, countMul = 1.00,
      startResMul = 1.00, hpGrowthMul = 1.00 },
    hard = { name = "Hard", hpMul = 1.20, damageMul = 1.20, countMul = 1.15,
      startResMul = 0.75, hpGrowthMul = 1.25 },
  },
  modes = {
    standard = { name = "Standard", endless = false },
    endless = { name = "Endless", endless = true },
  },
  difficultyOrder = { "easy", "normal", "hard" },
  modeOrder = { "standard", "endless" },
}
