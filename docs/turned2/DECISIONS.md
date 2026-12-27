# Turned (3D, id `turned2`): decisions for the big game

The story itself and its canon: `docs/turned/` (HANDOFF_STORY_GROWTH.md wins over older notes). Here: what was decided while building the 3D game.

## Phase 1: the house in the vines to the hunter (owner OK and script approved 2026-12-26)
- **P1-1** The words are `PHASE1_SCRIPT.md`; nothing else may be shown. `python tools/turned2_script.py --check` compares the game with it.
- **P1-2** The owner's three open points, my picks: she leaves the old man at dusk; garlic is the first ingredient, aloe vera the second; the hunter lies in an old iron-and-glass greenhouse in the park on her own street. There is no save from just before the choice.
- **P1-3** Seven additions, approved with the script: the old man sees that the bite was interrupted; she tells the man from the bar the truth or says that she is ill (flags `told_truth` / `said_ill`); the shopkeeper gave her the water on purpose; he looks at her coat too long; the hunter let the vampire go because she was cold; "stay away from anyone who is bleeding"; if she feeds she never learns that he was a hunter.
- **P1-4** The path (`engine.path`: "", "fight", "embrace") is set once and never changes. Saved the moment it is made.
- **P1-5** She wears the stranger's coat everywhere but at home, from the moment she has found it: the hunter says "You are still wearing it." (Before, the coat stayed behind after the harbor.)
- **P1-6** Every place has to look like an old Victorian city (owner). Gate, fence, lamps, greenhouse and hall are built that way; the street in front of the city gate since 2026-12-27 (P1-12).
- **P1-7** The list card shows seven lines; the last is "over the page", so the list can grow. Used ones are crossed out.
- **P1-8** Spanish that differs from the 2D game because she is a woman here: `tools/i18n/es_games.json`.
- **P1-9** Not built, on purpose (tagged SUGGESTION or OPEN): hunger meter, dose timer, quest cards, side quests, other ingredients, the rest of the city.
- **P1-10** Looking away from the blood (balance, `gaze.*` in the tuning file): somebody who pulls the view back within about a second hears him out in 50 to 85 s; the thirst never settles completely and settles less with every line; doing nothing ends in the feeding after about 18 s. What he has said is kept: Resume goes on at the same line.
- **P1-11** In the greenhouse the man from the bar comes in behind her and stays behind her until the wounded man speaks. The thoughts wait until the name of the place has gone.
- **P1-12** The city gate at the end of the houses comes from the owner's own painting (`city_gate_night_2`, SC-21, PL-14) and stays. The timber houses in front of it were mine; the owner had them rebuilt (2026-12-27): twelve brick and stone town houses from the same builder as her street, three floors on the city's side, two in front of the gate so that it stays the biggest thing in view, and the arch from her street behind her. Picture: `games/turned2/review/way_out_of_town.jpg`.
