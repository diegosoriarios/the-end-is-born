-- Altar rites. Each rite consumes one living servant and, for most, a handful
-- of resources. Effects are applied when the victim reaches the Altar.
return {
  { id = "fervor", name = "Rite of Fervor", desc = "The flock fights and works faster",
    cost = nil, devotion = 6 },
  { id = "warding", name = "Rite of Warding", desc = "Heal the Heart, walls, and buildings",
    cost = { clay = 20, stone = 20 }, devotion = 6 },
  { id = "insight", name = "Rite of Insight", desc = "Advance research or gain Faith",
    cost = { bone = 20 }, devotion = 6 },
  { id = "vessel", name = "Rite of the Vessel", desc = "Shorten the chosen pregnancy",
    cost = { food = 30, bone = 20 }, devotion = 10 },
  { id = "plenty", name = "Rite of Plenty", desc = "Burst farms, groves, and quarries",
    cost = { food = 50 }, devotion = 6 },
  { id = "sabbath", name = "Rite of the Sabbath", desc = "Heal every living servant",
    cost = { food = 30, faith = 15 }, devotion = 10 },
}
