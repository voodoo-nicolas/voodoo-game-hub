# Beached (id `wilson`, castaway sim, Adventure, landscape)

Owner's game, started 2026-11-08 (M0-M5 + Grand Projects built, **published as pack v1 (2026-11-08)**, not phone-tested). Design on Drive "viral game hub/wilson" (README, KICKOFF with the milestone list M0-M8 and acceptance tests, design/GDD.md, CRAFTING.md, QUESTS.md (121 quests), DIALOGUE.md, art/ART_PROMPTS.md). Data copied to `games/wilson/data/*.json` (read at runtime; since 2026-11-09 it also holds 10 items, 8 recipes and quests T13-T20 that the Drive copies do not have). Decisions and what is not built: `docs/wilson/DECISIONS.md`; history: `docs/wilson/CHANGELOG.md`. Never ship the word "Wilson" (README); "Johnny" is code-only (DECISIONS W-3).

## Files (`scripts/games/wilson/`)
| File | What |
|---|---|
| `wilson_data.gd` | JSON loader (cached) + the game's own tuning: island layout in plate pixels (lanes, palms, debris, spots, camp), action times / costs, food values, fishing table, lines (DIALOGUE.md), quest hints, bottle notes |
| `wilson_quests.gd` | side quests (S, W, A): data + the counter each watches; engine `bump()` / `_check_side()` |
| `wilson_projects.gd` | Grand Projects data (12), radio / ship / beacon lines; engine `start_project` / `project_block` / `_projects_tick`, effects read `structures.has(key)`; 🏗 panel in the game |
| `wilson_pastimes.gd` | odd jobs (5-25 s) + pastimes: data (labels, minutes, loot tables, lines); engine `pastime_block` / `_finish_pastime`; menus "⚡ Odd jobs" / "🧘 Pastimes" in the castaway menu |
| `wilson_sky.gd` | sun times, keyframe colours, star fade, sun / moon arcs, moon phase (static) |
| `wilson_engine.gd` | the rules (RefCounted): `advance(to, online)` in 10-min steps; bars + offline floor; queue (`enqueue` / `action_block` / `cancel`, absolute end times); sleep / naps / buffs; fire; crafting (tiers 1-4, `combine` / `discovered`, `recipe_known`), tool wear (`_wear`), spoilage, water structures + fish trap, skills (`skill_level`); weather controller (`weather_at`, `weather_auto`, seeded) + tides (`tide_level`, `is_low_tide`) + barometer `forecast()`; shore delivery; tutorial quests (`_emit` events); journal (`log_entry` args: `@id` item, `%id` debris, `#text` / `~text` sentence); `to_dict` / `from_dict` |
| `wilson_world.gd` | the island node: wide plate (2087x768) + sea shader, six palm sprites A-F (sway), debris, props, fire, Johnny, foreground waves; `hit(p)` tap targets |
| `wilson_skyview.gd` | sky gradient, stars, sun, moon with phase, clouds (screen pixels, own layer) |
| `wilson_fire.gd` / `wilson_castaway.gd` / `wilson_props.gd` | campfire (owner's pit + flame sprites), the castaway (8 looks x 19 poses (female2 dropped 2026-11-10) from `art/chars/`, walk cycle, fidgets, `play_once`), structures (camp sprites or placeholders) and piles |
| `wilson_slot.gd` | a bag slot: icon, tap, drag onto another slot = `engine.combine(a, b)` |
| `wilson_debug.gd` | debug panel (F9 / 5 taps on the clock; Ctrl+9 cycles the speed without it): time x1 / x60 / x3600, jump to an hour, away hours, bars, items, weather, hemisphere, reset |
| `wilson_game.gd` | Landing kit, layers (sky -3, world -2 with CanvasModulate, glow -1, HUD), clock (real + debug offset), catch-up, HUD, context menus, bag / craft / journal panels, save, help "⏩ Hurry up" |

## Tests and tools
- `godot --headless --path . --script res://tools/test_wilson.gd`: 1277 checks (KICKOFF acceptance tests, every recipe made, combine / discovery, wear, spoilage, structures, skills, queue / offline, inventory, shore + pity, a full T01-T12 run, save round trip, every material has a source, garden, spear / bait, story T13-T20). Pure engine, no saves touched.
- `tools/test_wilson_review.gd` (26, real scene: garden menu + sprouts, spear, campfire / rack menus, reasons in Spanish, the action list keeping its buttons, rain loop), `test_wilson_opening.gd` (19), `test_wilson_pad.gd` (12). These three touch the desktop save (they back it up).
- `godot --path . --resolution 1280x720 --script res://tools/shot_wilson.gd -- <dir> [en|es]`: screenshots (backs up and restores the save + debug files).
- `python tools/wilson_art.py [sheets]`: rebuilds `games/wilson/art/` from `D:/dev/Wilson` (reproducible; `sheets` skips the slow plate step). New sheet = anchors (source pixels of each sprite) + `cut_sheet()`.

## Easter eggs (owner, 2026-11-20)
- `engine.egg()`: the blonde (female5) named Heather or Emilia (any case) gets secret odd jobs (`egg` field in `wilson_pastimes.gd`, `say` = speech bubble; Emilia's labels are Spanish in both languages); a white man (male1-3) named Nicolas is drawn with his own sheet (`shown_look()` = "nicolas", `Castaway.SPECIAL`).
- Job frames: `castaway.job` (action kind / pastime id) cycles `<look>_job_<id>_<n>.webp` or `job_<id>_<n>.webp` while working (`JOB_ALIAS` lends frames). Art: `python tools/wilson_art_eggs.py` (special1/2, heather1-3, Emilia, blondecry in D:/dev/Wilson; slow, a few minutes).
- Action pictures for all 7 castaways (owner's People folder, 2026-11-20): `python tools/wilson_art_people.py` -> `<look>_job_<job>_<n>.webp` (splash, seawater, spear, fish, skip_stone, search_sand, dig, shake, haul, fan_fire, roast, catch_crab, tally, carve, sandcastle, peek, yoga, rest, drum, swim, float), each scaled to a height per job (`H`). The picker shows 7 looks (`Castaway.PICK`: male1/3/4, female1/3/4/5); male2 only for old saves.
- Fishing: tapping works again (root Control was swallowing clicks, fix had never shipped until v18), A reaches the water (`shallows` interactable), "Catch a fish" also in ⚡ Odd jobs. Grand Projects hidden until Carpentry and Tinkering reach `D.PROJECT_SKILL_LEVEL` (5).
- Skill drills show the skill they raise in the menu: "Study the plants (+Foraging)".

## Guided opening (2026-11-09)
`engine.tut` (index into `D.TUT`, -1 = off): the HUD parts appear step by step (`wilson_game.gd` `_apply_tut`, Pad parts via `pad.reveal` / `set_hidden`); `tut_event("walk" / "ab" / "bag" / "journal")` from the game, `tut_ack()` for the "Got it" cards. New island = `tut 0`; the look and name are locked after the picker. Tests `tools/test_wilson_opening.gd`.

## Rules to keep
- Timers are absolute timestamps; never tick counters. New actions: `action_block` + `_finish` + `D.ACT` + `_stand_spot` in the game.
- Engine messages are English templates + args, translated on screen (`format_entry`); every new string through es.json.
- Single lowercase words are skipped by the i18n extractor: use two words for anything shown (`"wrecked crate"`).
- Craft list is Terraria-style (`craft_visible`: every material held or made before; Grand Projects follow the same rule, no previews; tier 2 after two tier-1 makes); Grand Projects are inside the craft panel; the focus glow (`world.set_focus`, a shader glow, no boxes or rings) and the Pad's A share `nearest_interactable`. Streak `checkin()`, sky events `is_eclipse_day` / `is_tropical` / `is_full_moon`, recipe bottles in `open_bottle`.
- Controls: taps + the shared Pad (stick walks, A uses nearest, B back, X nap, Y sleep); `wilson_game.gd` "the Viral Pad" section; test `tools/test_wilson_pad.gd`.
- Packs: no autoloads; GameInfo / Music / Sfx guarded.
- Review round 2026-11-09 (CHANGELOG, DECISIONS W-36): story T13-T20; garden (`plant` / `harvest`, `garden_state()`); `spear` action; bait on the hook; knife goes blunt (`D.BLUNT`); `bottle_post` is thrown, not kept; mood changes speed; combine finds before it makes. Engine reasons go through `_why()` in the game, never bare `tr()`. The action list (`_refresh_queue`) rebuilds only when `_queue_sig` changes. Recorded sounds: `SoundLib` ids as full literals in `wilson_game.gd`.
- New content checklist: an item needs a source (the "every material has a source" test fails otherwise); a pastime may `give` items and `wear` a tool; a side quest only needs a counter (`bump`, `_emit`, `got:`).

## Visual pass (2026-11-17, owner brief "visual quality overhaul")
- **Glow** (`wilson_world.gd`): a halo traced from the object's own silhouette (a mask rendered in a small own-world `SubViewport` per glowing slot, half resolution, redrawn ~2.5x/s, outline shader `GLOW_SHADER`). Only quest objectives glow, plus what a button press would hit (close AND directly facing: `nearest_interactable(reach, true)`). No source node (cave, shallows, Johnny, fire) = arrow only. Godot 4.7 has no `own_world_2d`: use `world_2d = World2D.new()`.
- **Facing**: she turns to the work on arrival (`_face_point`) and on A. **A dispatches by id**, never through `hit()` at the probe (it returned Johnny when she stood in front of the crate).
- **Light** (`wilson_grade.gd`, layer under the HUD): warm horizon band at sunrise/sunset, night vignette, slow motes (dust by day, fireflies at night). Sky clouds take the horizon colour at dusk (`wilson_skyview.gd`).
- **Feel**: contact shadows (`World._add_shadow`), breathing idle, `World.burst` (dust / spark / chips) from `_fx_event`, toast pill, bubble pop-in, HUD button squash.
- Not done: goal line and bag / craft / journal panel restyle, foreground water still a static pattern, nothing phone-tested, pack not bumped.
- Screenshots: `python`-free, `godot --path . --resolution 1280x720 --audio-driver Dummy --script res://tools/shot_wilson.gd -- <dir>` (Dummy audio = silent). Run one Godot at a time: a stale one made `hub.py test` hang.
- 2026-11-30 (owner): the ⏸ pause/menu button shows from the very start of the opening (was revealed by the tutorial step); `_apply_tut` forces vis.pause.

## Skull mode + cloud save (2026-12-02)
- Skull mode (`voodoo_on`, `_set_voodoo`): `_cursed_sky()` pulls the sky to purple / blood red, the CanvasModulate gets a red cast; `wilson_skyview.gd` `_draw_curse` (blood moon instead of the real moon, ghost ship on the horizon, Hesperia bats, skull wisps); `wilson_curse.gd` (canvas layer -1, inside the sky layer) sends a giant spider across the shore every 9-20 s. Art: `games/wilson/art/curse/` cut from `D:/dev/Hesperia/hesperia/art_src/6_cave.jpg`.
- Cloud save: the whole `wilson_save.json`; the copy with the later island clock (`engine.t`) wins, so a new island started on purpose is never replaced by an older one.
- Crabs on the sand (owner idea, built 2026-12-02): `wilson_crabs.gd` in `world.sorted`, up to 2 by day (none at night), art `games/wilson/art/crab_0..6.png` from Hesperia's `6_rock_crab.jpg`. Tap one = pastime `grab_crab` (group "beach", in no menu; loot 75% a raw crab), standing at `_crab_spot`; the crab leaves when the grab finished (`stats["pastime:grab_crab"]` went up), runs on when cancelled. Not saved.

Landing picture (2026-12-30): placed from its top edge by `wilson_landing.gd` `_place_art()`, so the painted title keeps its air; upright, the whole title fits and the sky goes on above it.
