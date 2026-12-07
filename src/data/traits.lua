-- One or two traits per servant. Traits are intentionally small multipliers so
-- they matter without turning the game into a spreadsheet.
return {
  hardy = { name = "Hardy", desc = "+20% max hp", hp = 0.20 },
  swift = { name = "Swift", desc = "+10% work speed", work = 0.10 },
  industrious = { name = "Industrious", desc = "+15% work speed", work = 0.15 },
  cruel = { name = "Cruel", desc = "+15% combat damage", combat = 0.15 },
  devout = { name = "Devout", desc = "Sacrifices raise more Devotion", sacrifice = 2 },
  zealous = { name = "Zealous", desc = "+10% combat damage", combat = 0.10 },
  frail = { name = "Frail", desc = "-10% work speed, -15% max hp", work = -0.10, hp = -0.15 },
  sickly = { name = "Sickly", desc = "-15% max hp", hp = -0.15 },
  silver_tongue = { name = "Silver-tongued", desc = "+15% work speed", work = 0.15 },
}
