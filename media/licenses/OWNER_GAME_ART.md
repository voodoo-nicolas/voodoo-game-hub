# Owner-provided game art (Viral) — licence record

Covers every `media/CREDITS.json` entry whose `proof` is this file.

- **Owner**: Viral (the developer of Viral Game Hub). All rights reserved.
- **Made with AI**: ChatGPT, Free plan (owner, 2026-10-07). OpenAI's Terms of
  Use give the user ownership of outputs ("we hereby assign to you all our
  right, title, and interest, if any, in and to Output") on every plan,
  free included, so commercial use is allowed (STANDARDS §10). AI output may
  not be protectable by copyright everywhere -- the art is ours to use, not
  necessarily exclusive.
- **Sources** kept unchanged in `reference/art/games/` (never shipped):
  - `neon_blast_bg_src.jpg` (1266x832): cyan / red nebula with a black hole.
    Shipped as the Landing background of Neon Blast
    (`games/geometry_wars/landing_bg.jpg`) and Sky Strike
    (`games/sky_raider/landing_bg.jpg`), re-saved as JPEG quality 84.
  - `neon_blast_map_sun_src.webp` (1547x1017) and
    `neon_blast_map_blackhole_src.webp` (1672x941): the Campaign's two star
    maps, `games/geometry_wars/map_sun.jpg` / `map_blackhole.jpg` (JPEG q84).
    Star positions measured by bright-spot detection (OpenCV).
  - `neon_blast_ship_src.png` (274x396): the horned demon skull. Not shipped
    as an image: its outline was traced (OpenCV contours) into vector data in
    `scripts/games/geometry_wars/geometry_wars_ship.gd`, drawn in code.
- Processing by Claude Code, 2026-10-06/07.

## Last Shift (2026-10-14)
- `last_shift_key_art_src.jpg` (1200x896): Nash Kovac with a coolant sprayer in
  front of the burning Ascend office building (comic style). The key art of the
  standalone prototype (`D:/Dev/claudius_prequel/assets/art/key_art.jpg`).
  Shipped as the Landing background of Last Shift
  (`games/last_shift/landing_bg.jpg`), re-saved as JPEG quality 84.
  Also the Landing background of Last Shift 3D (`games/last_shift2/landing_bg.jpg`, a copy).
  AI-generated for the owner; **the tool and plan were not recorded -- owner to
  confirm** (if it is not ChatGPT, the terms quoted above may not apply).
  Fictional character, no real person or company.

## Turned (2026-10-23)
- `turned_landing_src.webp` (1024x1536): close-up of a neck with two bite marks
  in front of a gothic city at night (the mirror moment of the story). Shipped as
  the Landing background of Turned (`games/turned/landing_bg.jpg`): cropped to a
  1024x576 landscape band and mirrored (so the marks sit right of the Landing's
  text column), JPEG quality 86. AI-generated for the owner; **the tool and plan
  were not recorded -- owner to confirm**. Fictional, no real person.

## Turned paintings, cards, player bust (2026-10-24)
- Made by the owner with **Google Gemini** (his own account; **plan not stated --
  owner to confirm**) from the prompts in `docs/turned/ART_PROMPTS_V2_READY.md`;
  originals in `D:/dev/RPG/turned`, copies as `reference/art/turned/gen/<id>.jpg`
  (1264x848 scenes, 1024x1024 cards and busts). Google's terms for Gemini do not
  claim ownership of generated images; they carry Google's invisible SynthID mark
  (no visible watermark on these). Fictional places and people, no real person,
  no brand, no readable text.
- Shipped, re-saved as WebP: `games/turned/art/scenes/SC-01..SC-05.webp`,
  `games/turned/art/cards/CD-01.webp`, `CD-02.webp`, `CD-05.webp`, and
  `games/turned/art/ui/portrait_player.webp` (a 320x320 crop of the neutral bust
  in `CS-01_busts.jpg`, 256x256).
- Kept unshipped in `gen/`: the player's sheets (`CS-01a_v1`..`e_v1` in the first
  look, outfits `CS-01f`..`j`), the bust sheet, and redo candidates
  (`SC-06_v1`, `SC-07_v1`, `CD-03_v1`).

## Chess (2026-10-24)
- `chess_landing_src.png` (992x1586, owner's `D:/dev/Minigame Art/chess.png`,
  also sent in chat): dark and ivory Staunton pieces facing off on a polished
  stone board in a candle-lit gothic hall, a castle in the moonlit window.
  Shipped as the Landing background of Chess (`games/chess/landing_bg.jpg`) and,
  under a dark veil, its play background in the Classic look; JPEG quality 86.
  AI-generated for the owner; **the tool and plan were not recorded -- owner to
  confirm**. IP check (owner, 2026-10-24): the red banner with a gold lion is
  ordinary heraldry (a lion rampant); no name, logo or crest of any franchise --
  kept as is.

## Poker (2026-10-27)
- Made by the owner with **Google Gemini** (his own account; **plan not stated --
  owner to confirm**) from short prompts written in chat. Originals in
  `D:/dev/minigame art/poker/<look>/game art/` and Google Drive > Viral Game Hub >
  poker (never shipped, not in the repo: ~1 MB each). Google's terms for Gemini do not
  claim ownership of generated images; they carry Google's invisible SynthID mark.
  Fictional people and symbols, no real person, no brand.
- Shipped (Classic look), cut out of the photos and re-saved as WebP by
  `tools/poker_art_import.py`: `games/video_poker/art/classic/` -- `card_back`,
  `card_face` (the card back with its crest painted out), 16 court-card and ace faces
  `face_<A|J|Q|K>_<s|h|d|c>`, 6 chips `chip_1..6`, `dealer`, `table_portrait`, `crest` (the skull-in-V cut out of the table picture as silver linework on transparent).
- Not used: `ERROR TREBLE CLEF QUEEN` (the owner's reject), `queen spades2` (an alternate
  Queen of Spades; `queen spades` is used), the third row of the chip sheet (spares).
- The text inside the art (banners, rings) is decoration made up by the AI, not meant to be read.

## Pool (2026-10-29)
Given by the owner in chat; AI-generated for the owner, **tool and plan not
recorded -- owner to confirm** (if it is not ChatGPT, the terms quoted above may
not apply). Generic pool hall and tables, no brand on them.
- `pool_landing_src.jpg` (1408x768): pool table with a racked set of balls and
  two cues in a dim pool hall. Shipped as the Landing background of Pool
  (`games/pool/landing_bg.jpg`), re-saved as JPEG quality 86.
- `pool_table_classic_src.jpg` (1024x1024) and `pool_table_voodoo_src.jpg`
  (1195x896): top-down tables, green cloth with the owner's skull "V" logo in
  grey-green / navy cloth with the neon skull "V" logo. Not at a pool table's
  2:1 shape and with one side pocket each, so `tools/pool_table_art.py` cut them
  into pieces (corner, clean rail, side pocket, diamond, cloth weave, logo) and
  laid them out again at 2:1 with six pockets and regulation diamonds:
  `games/pool/table_classic.jpg`, `games/pool/table_voodoo.jpg` (934x1734,
  JPEG q86).

- **2026-10-31 Landing backgrounds** (owner, from `D:/dev/minigame art/`; AI tool: Gemini or ChatGPT, owner does not record which per picture): Star Runner, Sky Strike (replaces the nebula), Bird Hop, Block Drop, Barrel Climb. Sources kept in `reference/art/games/<id>_landing_src.jpg`; shipped as `games/<id>/landing_bg.jpg` (JPEG q84; Barrel Climb = middle panel of the 3-panel picture, upscaled 2x).

## The Runner (2026-11-02)
- 26 pictures in `games/the_runner/art/` (landing, prologue, docks, worlds, system maps, galaxy views,
  hazards, ship layout), from the owner's folder `D:/dev/minigame art/runner/` (originals stay there,
  not in the repo). Made by the owner with ChatGPT / Google Gemini (see each `ai_tool`); same terms as
  above. `system_star` and `system_blackhole` are the same pictures as Neon Blast's campaign maps.

## Beached (codename wilson, 2026-11-08)
- Owner's Gemini pictures in `D:/dev/Wilson/` (1376x768; Drive "viral game hub/wilson" README calls
  them ref_01..ref_06): `5.jpg` = clean plate (permanent background), `6.jpg` = debris sheet on green,
  `4.jpg` = Day 1 scene, plus `landing screen.jpg`, `menu layout for reference.jpg`, `preview.jpg`,
  `thumbnail.jpg` (not shipped yet).
- Shipped in `games/wilson/art/`: `plate.webp` (sky and painted sun made transparent, palms C and D
  removed and the sea behind them in-painted), `palm_C.webp` / `palm_D.webp`, `debris_*.webp` (keyed
  off the green sheet), `landing.webp` (= 4.jpg). `cloud_1/2.webp` were drawn by Claude Code (PIL) in
  the plate's style. Design data in `games/wilson/data/` is the owner's (Drive).
- M3 (2026-11-08): the owner's second batch from art/ART_PROMPTS.md (Gemini, magenta backgrounds):
  character sheets `male1-4.jpg`, `female1.jpg`, `demale2.jpg` (female 2), `female3-4.jpg`;
  `inventory.jpg`, `rare materials.jpg`, `camp builds.jpg`, `fire1/2/3.jpg`, `hud.jpg`, `horizon.jpg`,
  `grand.jpg`, `sky layer.jpg`, `sea layer.jpg`, `front waves.jpg`, `sea foam1/2.jpg`,
  `island only.jpg`. Shipped so far: cut-outs in `games/wilson/art/chars|icons|camp|fire|hud/`.

## DEATH (2026-12-14)
- `death_landing_src.jpg` (1344x756): smoky black background, red "Death"
  title top-centre, a cartoon skeleton holding a grenade on the right. Shipped
  as the Landing background `games/death/landing_bg.webp` (thin grey frame
  line cropped off, 1288x703, WebP q80).
- `death_thumbnail_src.webp` (1672x941): skeleton bust holding a grenade over
  the red "Death" title. Shipped as the hub tile and preview
  (`media/hub/game_art/death/tile.webp` 320x180, `hero.webp` 960x540; proof
  `HUB_GAME_ART.md`).
- Owner's AI art (Gemini or ChatGPT), sent in chat 2026-12-14.
- Maps `games/death/maps/*.png` (Bone Hill, Twin Crypts; M2: Lantern Cliffs,
  Ossuary Steps, Drowned Chapel, Bell Tower): drawn from code by
  `tools/death_maps.py` (shapes + seeded noise), no outside art; own work.
- `road_rage_landing_src.jpg` (1344x756): metal-and-flame "Road Rage" title over go-karts drifting
  round a canyon track with rockets and item crates. Shipped unchanged as the Landing background
  `games/road_rage/landing_bg.jpg`, and scaled whole (no crop) as the hub tile and preview
  (`media/hub/game_art/road_rage/tile.webp` 320x180, `hero.webp` 960x540; proof `HUB_GAME_ART.md`).
  Owner's AI art (Gemini or ChatGPT), sent in chat 2026-12-23.

## Mini Golf 3D (2026-12-23)
- `mini_golf_3d_landing_src.png` (1536x1024): a putter and a golf ball on a garden course (red
  bridge, pagoda, waterfall, a flag in the cup), "Minigolf 3D" painted across the top. The owner's
  picture `D:/Dev/Minigame Art/minigolf3d.png` (2026-12-07), the one the hub tile and preview were
  cut from. Shipped whole as the Landing picture `games/mini_golf_3d/landing_bg.jpg` (JPEG q84,
  not cropped), on the owner's request of 2026-12-23 ("put my artwork back as the landing screen").
- Owner's AI art (Gemini or ChatGPT).

## Throttle, Wave King, Rust Pilot (2026-12-30)
- `throttle_landing_src.png`, `wave_kings_landing_src.png`, `techwars_landing_src.png` (1672x941 each): dirt bikes on a
  mountain trail, two race boats before a grandstand, two robots fighting in a ruined city; each with its name painted in.
  The owner's pictures `D:/dev/minigame art/` `Throttle.png`, `waveking.png`, `rust pilot.png`. Shipped whole as the Landing
  pictures `games/<id>/landing_bg.jpg` (JPEG q88, not cropped) and scaled whole as hub tile (320x180) and preview (960x540)
  in `media/hub/game_art/<id>/` (proof `HUB_GAME_ART.md`).
- Owner's AI art (Gemini or ChatGPT).

## Muddy Throttle (2027-01-01)
- `muddy_throttle_landing_src.png` (1672x941): a dirt-bike rider on a mountain trail, "Muddy Throttle" painted in. The owner's
  picture `D:/dev/minigame art/road rage/muddy.png`. Replaces Throttle's pictures of 2026-12-30: Landing
  `games/throttle/landing_bg.jpg` (JPEG q88, not cropped), hub tile (320x180) and preview (960x540) scaled whole.
- Owner's AI art (Gemini or ChatGPT).

## Karting Chaos (2027-01-01)
- `karting_chaos_landing_src.png` (1672x941): karts with items on a coast track, "Karting Chaos" painted in. The owner's
  picture `D:/dev/minigame art/road rage/karting.png`. Replaces Road Rage's pictures: Landing
  `games/road_rage/landing_bg.jpg` (JPEG q88, not cropped), hub tile (320x180) and preview (960x540) scaled whole.
- Owner's AI art (Gemini or ChatGPT).
