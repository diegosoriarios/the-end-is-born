## What’s missing

> **Plan 1 status:** the shippability pass is implemented. The starting population now fits the Heart cap, help and destructive-action confirmations are in place, saves use a fallback backup with validation and visible errors, buildings can be repaired, moved, demolished, or cancelled for a refund, and the roster/idle count is available in-game.
>
> **Occult progression status:** the first late-game pass is implemented: **Faith**, **Coven** witches and potions, **Black Chapel** cantors, **Prophet's Spire** omens, two late research projects, three new customs, and an `--occult` harness.
>
> **Necromancy status:** the Catacomb, corpse economy, necromancer job, undead warrior combat, two necromancy research projects, two customs, and an `--necro` harness are implemented.
>
> **Cult identity status:** servants have names and traits, village Devotion rises from sacrifices and horde survival, and the Altar offers five rites: Fervor, Warding, Insight, Vessel, and Plenty.

> **Validation status:** new `--controls`, `--gates`, `--resources`, `--enemies`, `--identity`, `--rites`, `--modes`, `--seed`, and `--results` harnesses cover the new systems. Balance pass tuned sapper explosions, summoner limits, shieldbearer armor, and the Devotion work multiplier.

> **Modes status:** run setup now supports difficulty presets, Standard/Endless modes, world seeds, a result/statistics screen, and post-victory endless continuation.

> **Military status:** Barracks swordsmen, Archery Range archers, Catapult splash artillery, three military research projects, two customs, and a `--company` harness are implemented. The Blood-age **Light Brainwash** research unlocks both military buildings; barracks/archery train brainwashed recruits (army cap, not population) and support release or volunteer conversion. Clay adds renewable Clay Pits, Kiln-fired golems, Rammed Earth walls, and Clay Idol Faith.

The core loop is playable and stable, but it is still a polished prototype rather than a finished game. The remaining gaps fall into the later buckets.

### 1. First-run and UX correctness — highest priority

- **Starting population now fits the cap.** The Heart starts at `popCap=6`, matching the 3 starting families (6 servants).
- **Help is in-game.** Press `H`, use **How to Play** on the title, or **Help** in the pause menu. The overlay covers core controls and first steps.
- **Destructive actions now confirm.** `New Cult`, `Restart`, `Main Menu`, `Quit`, `R`, and quitting from the title prompt before discarding progress.
- **No minimap, edge pan, or camera reset.** The world is 64×64 tiles, but navigation is only WASD/arrow keys and zoom (`src/core/camera.lua`).
- **No accessibility or input options:** no key rebinding, gamepad support, UI scaling, minimum window size, colorblind options, or focus-loss pause.

### 2. Save safety and lifecycle

- **Corrupt saves now fail visibly.** `Continue` reports an unreadable save, and valid `save.bak` data is loaded automatically with an in-game notice.
- **One save slot remains, but writes keep a backup.** `save.dat` is backed up to `save.bak` before replacement, and restore validates the snapshot shape. There is still no delete/restore UI.
- **Result flow is in place.** Victory/game-over now show run statistics, New Cult/Main Menu/Restart, and victory offers Continue into endless play.
- **End-game statistics are presented:** years, hordes, kills, deaths, births, sacrifices, peak population, buildings, Devotion, and Antichrist pacts.

### 3. Build and villager management

- **Build management is in place.** Buildings can be repaired, moved, demolished, or cancelled; walls and gates can be selected, repaired, or demolished.
- **Gates are in place.** Friendly units pass through gates; enemies treat them as walls and must break them (`src/sim/walls.lua`).
- **Selection and control groups are in place.** Shift-click multi-selects, Ctrl+1–9 assigns groups, Alt+1–9 recalls them, the roster shows group sizes, and multi-selected workers have bulk job buttons.
- **Construction can be cancelled.** Shift placement queues additional buildings for builders; queued orders still lack a visible queue panel.
- **Tower targeting is in place.** Towers can switch between nearest, strongest, boss, and lowest-HP targets. Tower-specific upgrades are still absent.

### 4. Content depth and long-term play

- **Content roster is growing:** 10 enemy kinds, 21 buildable buildings, 20 research projects, 5 ages, 7 resources, and 19 checklist entries. Most ages are still resource/sacrifice gates rather than new mechanics.
- **Enemy variety is broader:** sappers pressure structures, summoners spawn reinforcements, shieldbearers resist arrows, wraiths bypass walls, and shamans heal the horde.
- **Branching is in place:** doctrine research pairs are mutually exclusive, Barracks/Archery/Kiln have upgrade paths, and the Altar has a Sabbath rite plus a first-rite custom.
- **Villagers have names and traits, but still lack individual needs, morale, equipment, family tree, education, and meaningful childhood behavior.**
- **Rituals are broader:** burn, sacrifice, five Altar rites, conception, and the final birth; the Antichrist still exists mainly as victory text.
- **Standard/Endless modes, difficulty presets, and world seeds are in place.** Sandbox, challenge modifiers, and full deterministic runs are still missing.
- **Wood and stone can be renewed.** Natural trees/rocks are finite, but Forester’s Groves and Quarries create renewable nodes for long games.

### 5. Presentation, release, and technical risks

- **No music.** `assets/music/` is empty, so `Audio` has no track; the Music volume slider controls nothing (`src/audio/audio.lua:57`).
- **Audio is procedural placeholder SFX;** there are no authored sound assets.
- **Art is procedural placeholder geometry.** If that is the intended final style, this is not a gap; otherwise production art is missing.
- **No README, packaging, CI, or lint/format configuration.** `plan.md` is the only documentation.
- **Known performance uncertainty:** the full `--stress` 10k-enemy run previously exceeded 300 seconds (`exit=124`) with `stepMs` around `7–8`; it is not yet isolated as a harness-duration issue or a real regression.

### Recommended order

1. **Shippability pass (done):** starting population, help, confirmations, save backups/validation, build repair/refund/move/cancel, and roster.
2. **Content pass:** expand enemies, buildings, research, rituals, and progression; add difficulty/endless and post-victory play.
3. **Presentation/release pass:** music, art, accessibility, README, packaging, and CI.
4. **Performance pass:** isolate the 10k-enemy stress timeout.

Plan 1 is implemented. The next available bucket is **content**, **presentation/release**, or **performance**.
