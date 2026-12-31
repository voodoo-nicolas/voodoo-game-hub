# Options of every game (python tools/hub.py options-scan)

## The shared menu (tools/templates/home_kit.gd `_show_options`), same in every game

- **Display** / Pantalla
  - Classic / Clásico (choice_row)
  - Reduce motion / Menos movimiento (opt_switch)
  - Keep screen on / Mantener la pantalla encendida (opt_switch)
  - Fullscreen / Pantalla completa (opt_switch)
  - 🔄 Rotate Screen / 🔄 Girar pantalla (opt_button)
- **Text & buttons** / Texto y botones
- **Audio** / Sonido y música
  - Sound / Sonido (opt_switch)
  - Volume / Volumen (opt_slider)
  - Vibration / Vibración (opt_switch)
  - More / Más (choice_row)
  - Show song names / Mostrar el nombre de la canción (opt_switch)
- **Controls** / Controles
  - Show joystick / Mostrar joystick (opt_switch)
  - Show buttons / Mostrar botones (opt_switch)
  - Opacity (0 = invisible, still works) / Opacidad (0 = invisible, sigue funcionando) (opt_slider)
  - Size / Tamaño (opt_slider)
  - Dead zone / Zona muerta (opt_slider)
  - Reset controls / Restablecer controles (opt_button)
- **Profile & social** / Perfil y amigos

Sections a game has nothing in stay hidden. Below: what each game adds in the last section, named after it.

## 2048 (`g2048`)
- Tile colours / Colores de las fichas (section) `scripts/games/g2048/g2048_game.gd:434`
- (built in code) /  (choice_row) `scripts/games/g2048/g2048_game.gd:437`

## Air Hockey (`air_hockey`)
- Your mallet / Tu mazo (section) `scripts/games/air_hockey/air_hockey_game.gd:496`
- (built in code) /  (choice_row) `scripts/games/air_hockey/air_hockey_game.gd:500`
- 🎥 View / 🎥 Vista (section) `scripts/games/air_hockey/air_hockey_game.gd:519`
- First person / Primera persona (choice_row) `scripts/games/air_hockey/air_hockey_game.gd:520`

## Alien Attack (`alien_attack`)
- only the shared menu

## Amazonia (`ancient_assassins`)
- Your amazon / Tu amazona (section) `scripts/games/ancient_assassins/ancient_assassins_game.gd:769`
- (built in code) /  (neon_button) `scripts/games/ancient_assassins/ancient_assassins_game.gd:779`
- Single player difficulty / Dificultad para un jugador (section) `scripts/games/ancient_assassins/ancient_assassins_game.gd:748`
- 🙂 Easy / 🙂 Fácil (choice_row) `scripts/games/ancient_assassins/ancient_assassins_game.gd:749`

## Anagrams (`anagrams`)
- only the shared menu

## Archery Clash 2D (`sky_archers`)
- Controls / Controles (section) `scripts/games/sky_archers/sky_archers_game.gd:905`
- (built in code) /  (HSlider) `scripts/games/sky_archers/sky_archers_game.gd:910`

## Archery Master (`archery`)
- 🏹 Bow / 🏹 Arco (section) `scripts/games/archery/archery_game.gd:747`
- (built in code) /  (neon_button) `scripts/games/archery/archery_game.gd:754`
- Arrow feathers / Plumas de las flechas (section) `scripts/games/archery/archery_game.gd:776`

## Arrow Cube (`arrow_cube`)
- only the shared menu

## Arrow Pop (`arrow_pop`)
- only the shared menu

## Arrows (`arrows`)
- Arrow colors / Colores de las flechas (section) `scripts/games/arrows/arrows_game.gd:365`
- Ink / Tinta (choice_row) `scripts/games/arrows/arrows_game.gd:366`

## Backgammon (`backgammon`)
- only the shared menu

## Ball Climb (`bouncy_ball`)
- only the shared menu

## Ball Drop (`tower_drop`)
- Reloaded controls / Controles de Reloaded (section) `scripts/games/tower_drop/tower_drop_game.gd:461`
- Turn the pillar / Girar el pilar (choice_row) `scripts/games/tower_drop/tower_drop_game.gd:462`

## Ball Run (`ball_run`)
- only the shared menu

## Barrel Climb (`barrel_climb`)
- Outfit / Atuendo (section) `scripts/games/barrel_climb/barrel_climb_game.gd:628`
- (built in code) /  (choice_row) `scripts/games/barrel_climb/barrel_climb_game.gd:632`

## Beached (`beached2`)
- only the shared menu

## Beached 2D (`wilson`)
- only the shared menu

## Binary Grid (`binary_grid`)
- only the shared menu

## Bird Hop (`bird_hop`)
- only the shared menu

## Blackjack (`blackjack`)
- only the shared menu

## Block Collapse (`same_game`)
- only the shared menu

## Block Drop (`block_drop`)
- only the shared menu

## Block Escape (`block_escape`)
- Colour-blind shapes / Formas para daltónicos (section) `scripts/games/block_escape/block_escape_game.gd:1152`
- Off / No (choice_row) `scripts/games/block_escape/block_escape_game.gd:1153`

## Bolt Towers (`bolt_towers`)
- Color-blind shapes / Formas para daltónicos (section) `scripts/games/bolt_towers/bolt_towers_game.gd:347`
- Off / No (choice_row) `scripts/games/bolt_towers/bolt_towers_game.gd:348`
- Nut finish / Acabado de las tuercas (section) `scripts/games/bolt_towers/bolt_towers_game.gd:351`
- (built in code) /  (choice_row) `scripts/games/bolt_towers/bolt_towers_game.gd:355`

## Bop the Mole (`whack_a_mole`)
- Mole / Topo (section) `scripts/games/whack_a_mole/whack_a_mole_game.gd:597`
- (built in code) /  (choice_row) `scripts/games/whack_a_mole/whack_a_mole_game.gd:601`

## Box Pusher (`box_pusher`)
- only the shared menu

## Brick Breaker (`brick_breaker`)
- only the shared menu

## Bridge Master (`bridge_master`)
- only the shared menu

## Bubble Pop (`bubble_pop`)
- Bubble colours / Colores de las burbujas (section) `scripts/games/bubble_pop/bubble_pop_game.gd:550`
- (built in code) /  (choice_row) `scripts/games/bubble_pop/bubble_pop_game.gd:554`

## Bug Chain (`bug_chain`)
- Launcher / Lanzador (section) `scripts/games/bug_chain/bug_chain_game.gd:918`
- (built in code) /  (choice_row) `scripts/games/bug_chain/bug_chain_game.gd:922`

## Bunco (`bunco`)
- only the shared menu

## Calcudoku (`calcudoku`)
- only the shared menu

## Camera Hunter (`hue_hunt`)
- only the shared menu

## Cannon Duel (`cannon_duel`)
- Your cannon / Tu cañón (section) `scripts/games/cannon_duel/cannon_duel_game.gd:517`
- (built in code) /  (choice_row) `scripts/games/cannon_duel/cannon_duel_game.gd:521`

## Charades (`charades`)
- only the shared menu

## Checkers (`checkers`)
- only the shared menu

## Chess (`chess`)
- Show / Mostrar (section) `scripts/games/chess/chess_game.gd:473`
- On / Sí (choice_row) `scripts/games/chess/chess_game.gd:476`
- On / Sí (choice_row) `scripts/games/chess/chess_game.gd:478`

## Chinchón (`chinchon`)
- only the shared menu

## City Defense (`city_defense`)
- Burst colour / Color de los disparos (section) `scripts/games/city_defense/city_defense_game.gd:531`
- (built in code) /  (choice_row) `scripts/games/city_defense/city_defense_game.gd:535`

## Code Breaker (`code_breaker`)
- only the shared menu

## Color Clash (`color_clash`)
- Background / Fondo (section) `scripts/games/color_clash/color_clash_game.gd:466`
- (built in code) /  (choice_row) `scripts/games/color_clash/color_clash_game.gd:470`

## Color Flood (`flood_it`)
- only the shared menu

## Color Sort (`color_sort`)
- Colors / Colors (section) `scripts/games/color_sort/color_sort_game.gd:381`
- Standard / Estándar (choice_row) `scripts/games/color_sort/color_sort_game.gd:382`
- Color-blind shapes / Formas para daltónicos (section) `scripts/games/color_sort/color_sort_game.gd:383`
- On / Sí (choice_row) `scripts/games/color_sort/color_sort_game.gd:384`
- Color names / Nombres de colores (section) `scripts/games/color_sort/color_sort_game.gd:385`
- No names / Sin nombres (choice_row) `scripts/games/color_sort/color_sort_game.gd:386`

## Crazy Eights (`crazy_eights`)
- only the shared menu

## Creation (`creation`)
- only the shared menu

## Crossword (`crossword`)
- only the shared menu

## Crypt Crawler (`crypt_crawler`)
- Torchlight / Luz de antorcha (section) `scripts/games/crypt_crawler/crypt_crawler_game.gd:946`
- (built in code) /  (choice_row) `scripts/games/crypt_crawler/crypt_crawler_game.gd:950`

## Cryptogram (`cryptogram`)
- only the shared menu

## Deadly Divas (`sniper_shot`)
- Aim speed / Velocidad de la mira (section) `scripts/games/sniper_shot/sniper_shot_game.gd:1121`
- Slow / Lenta (choice_row) `scripts/games/sniper_shot/sniper_shot_game.gd:1122`
- Bullet film / Película de la bala (section) `scripts/games/sniper_shot/sniper_shot_game.gd:1123`
- On / Sí (choice_row) `scripts/games/sniper_shot/sniper_shot_game.gd:1124`
- Mouse aim / Apuntar con el ratón (section) `scripts/games/sniper_shot/sniper_shot_game.gd:1126`
- On / Sí (choice_row) `scripts/games/sniper_shot/sniper_shot_game.gd:1127`

## DEATH (`death`)
- Controls / Controles (section) `scripts/games/death/death_game.gd:725`
- (built in code) /  (HSlider) `scripts/games/death/death_game.gd:730`

## Digit Danger (`digit_danger`)
- Board colours / Colores del tablero (section) `scripts/games/digit_danger/digit_danger_game.gd:531`

## Digit Recall (`digit_recall`)
- Background / Fondo (section) `scripts/games/digit_recall/digit_recall_game.gd:582`
- (built in code) /  (choice_row) `scripts/games/digit_recall/digit_recall_game.gd:586`

## Dominoes (`dominoes`)
- only the shared menu

## Dots and Boxes (`dots_boxes`)
- only the shared menu

## El 9 (`el_9`)
- only the shared menu

## Emoji Guess (`emoji_guess`)
- only the shared menu

## Evolution (`evolution`)
- only the shared menu

## Farkle (`farkle`)
- only the shared menu

## Fastest Finger (`fastest_finger`)
- only the shared menu

## Five in a Row (`five_in_row`)
- only the shared menu

## Five Letters (`wordle`)
- only the shared menu

## Fortune Ball (`fortune_ball`)
- only the shared menu

## Four in a Row (`connect4`)
- Disc colours / Colores de las fichas (section) `scripts/games/connect4/connect4_game.gd:546`
- (built in code) /  (choice_row) `scripts/games/connect4/connect4_game.gd:550`

## FreeCell (`freecell`)
- only the shared menu

## Gem Match (`gem_match`)
- Gem colours / Colores de las gemas (section) `scripts/games/gem_match/gem_match_game.gd:534`
- (built in code) /  (choice_row) `scripts/games/gem_match/gem_match_game.gd:538`

## Gin Rummy (`gin_rummy`)
- only the shared menu

## Go Fish (`go_fish`)
- only the shared menu

## Gridmaster (`rectangles`)
- Shape helper / Ayuda de formas (section) `scripts/games/rectangles/rectangles_game.gd:257`
- On / Sí (choice_row) `scripts/games/rectangles/rectangles_game.gd:258`

## Guess the Person (`guess_person`)
- only the shared menu

## Hangman (`hangman`)
- only the shared menu

## Hearts (`hearts`)
- only the shared menu

## Hesperia (`hesperia`)
- View / Vista (section) `scripts/games/hesperia/hesperia_game.gd:281`
- Flat / Plano (choice_row) `scripts/games/hesperia/hesperia_game.gd:282`

## Hex (`hex`)
- only the shared menu

## Hidato (`hidato`)
- only the shared menu

## Ink Ninja (`ink_ninja`)
- Account / Cuenta (section) `scripts/games/ink_ninja/ink_ninja_game.gd:508`

## IQ Test (`voodoo_iq`)
- ) if iq_mode else T.t( / ) if iq_mode else T.t( (section) `scripts/games/voodoo_iq/voodoo_iq_game.gd:687`
- (built in code) /  (section) `scripts/games/voodoo_iq/voodoo_iq_game.gd:697`

## Kakuro (`kakuro`)
- only the shared menu

## Knot Untie (`knot_untie`)
- only the shared menu

## Last Shift (`last_shift`)
- only the shared menu

## Last Shift 3D (`last_shift2`)
- only the shared menu

## Liar's Dice (`liars_dice`)
- only the shared menu

## Light Flip (`lights_out`)
- only the shared menu

## Lot Escape (`lot_escape`)
- only the shared menu

## Mahjong Solitaire (`mahjong`)
- only the shared menu

## Mancala (`mancala`)
- only the shared menu

## Maze Muncher (`maze_muncher`)
- Controls / Controles (section) `scripts/games/maze_muncher/maze_muncher_game.gd:241`
- Portrait (swipe) / Vertical (deslizar) (choice_row) `scripts/games/maze_muncher/maze_muncher_game.gd:242`
- Muncher / Comilón (section) `scripts/games/maze_muncher/maze_muncher_game.gd:465`
- (built in code) /  (choice_row) `scripts/games/maze_muncher/maze_muncher_game.gd:469`

## Maze Paint (`maze_paint`)
- only the shared menu

## Maze Trail (`maze_trail`)
- only the shared menu

## Memory Grid (`memory_grid`)
- Background / Fondo (section) `scripts/games/memory_grid/memory_grid_game.gd:539`
- (built in code) /  (choice_row) `scripts/games/memory_grid/memory_grid_game.gd:543`

## Memory Lights (`simon`)
- Pad colours / Colores de las luces (section) `scripts/games/simon/simon_game.gd:455`
- (built in code) /  (choice_row) `scripts/games/simon/simon_game.gd:459`

## Memory Match (`memory`)
- only the shared menu

## Mines (`minesweeper`)
- only the shared menu

## Mini Golf (`mini_golf`)
- Ball / Bola (section) `scripts/games/mini_golf/mini_golf_game.gd:1957`
- (built in code) /  (choice_row) `scripts/games/mini_golf/mini_golf_game.gd:1961`

## Mini Golf 3D (`mini_golf_3d`)
- Ball / Bola (section) `scripts/games/mini_golf_3d/mini_golf_3d_game.gd:678`
- (built in code) /  (choice_row) `scripts/games/mini_golf_3d/mini_golf_3d_game.gd:682`

## Moon Lander (`moon_lander`)
- only the shared menu

## Neon Blast (`geometry_wars`)
- only the shared menu

## Nine Men's Morris (`morris`)
- only the shared menu

## Nonogram (`nonogram`)
- only the shared menu

## Number Series (`number_series`)
- Background / Fondo (section) `scripts/games/number_series/number_series_game.gd:564`
- (built in code) /  (choice_row) `scripts/games/number_series/number_series_game.gd:568`

## Ocean Battle (`sea_battle`)
- only the shared menu

## Paddle Ball (`paddle_ball`)
- only the shared menu

## Paint by Numbers (`paint_numbers`)
- only the shared menu

## Party Spinner (`party_spinner`)
- only the shared menu

## Peg Solitaire (`peg_solitaire`)
- only the shared menu

## Pig (`pig`)
- only the shared menu

## Poker (`video_poker`)
- Game / Juego (section) `scripts/games/video_poker/video_poker_game.gd:767`
- (built in code) /  (neon_button) `scripts/games/video_poker/video_poker_game.gd:796`
- Betting / Apuestas (section) `scripts/games/video_poker/video_poker_game.gd:782`
- Table / Mesa (section) `scripts/games/video_poker/video_poker_game.gd:947`
- opps / opps (choice_row) `scripts/games/video_poker/video_poker_game.gd:949`
- level / level (choice_row) `scripts/games/video_poker/video_poker_game.gd:951`
- tstack / tstack (choice_row) `scripts/games/video_poker/video_poker_game.gd:953`
- tspeed / tspeed (choice_row) `scripts/games/video_poker/video_poker_game.gd:955`

## Pool (`pool`)
- 🎥 View / 🎥 Vista (section) `scripts/games/pool/pool_game.gd:455`
- Cue / Taco (choice_row) `scripts/games/pool/pool_game.gd:456`
- Cue / Taco (section) `scripts/games/pool/pool_game.gd:1204`
- (built in code) /  (choice_row) `scripts/games/pool/pool_game.gd:1208`

## Pyramid Solitaire (`pyramid`)
- only the shared menu

## Quick Math (`quick_math`)
- Background / Fondo (section) `scripts/games/quick_math/quick_math_game.gd:607`
- (built in code) /  (choice_row) `scripts/games/quick_math/quick_math_game.gd:611`

## Reaction Test (`reaction_test`)
- Pad / Botón (section) `scripts/games/reaction_test/reaction_test_game.gd:333`
- (built in code) /  (choice_row) `scripts/games/reaction_test/reaction_test_game.gd:337`

## Red Mist (`red_mist`)
- Controls / Controles (section) `scripts/games/red_mist/red_mist_game.gd:2269`
- (built in code) /  (choice_row) `scripts/games/red_mist/red_mist_game.gd:2270`
- Graphics / Gráficos (section) `scripts/games/red_mist/red_mist_game.gd:2274`
- Auto / Auto (choice_row) `scripts/games/red_mist/red_mist_game.gd:2275`
- Hit effect / Efecto del impacto (section) `scripts/games/red_mist/red_mist_game.gd:2276`
- Red mist / Niebla roja (choice_row) `scripts/games/red_mist/red_mist_game.gd:2277`
- Reticle dot / Punto de la retícula (section) `scripts/games/red_mist/red_mist_game.gd:2278`
- (built in code) /  (choice_row) `scripts/games/red_mist/red_mist_game.gd:2284`
- Bullet cam / Cámara de bala (section) `scripts/games/red_mist/red_mist_game.gd:2285`
- On / Sí (choice_row) `scripts/games/red_mist/red_mist_game.gd:2286`
- Look up / down (drag, stick, keys) / Mirar arriba / abajo (arrastre, palanca, teclas) (section) `scripts/games/red_mist/red_mist_game.gd:2287`
- Normal / Normal (choice_row) `scripts/games/red_mist/red_mist_game.gd:2288`
- Hold button and zoom / Botón de aguantar y zoom (section) `scripts/games/red_mist/red_mist_game.gd:2289`
- Right hand / Mano derecha (choice_row) `scripts/games/red_mist/red_mist_game.gd:2290`

## Reversi (`reversi`)
- only the shared menu

## Road Hopper (`frog_crossing`)
- only the shared menu

## Road Rage (`road_rage`)
- Your name / Tu nombre (section) `scripts/games/road_rage/road_rage_game.gd:1446`
- Speed class / Categoría de velocidad (section) `scripts/games/road_rage/road_rage_game.gd:1462`
- speed / speed (choice_row) `scripts/games/road_rage/road_rage_game.gd:1463`
- Accelerate by itself / Acelerar solo (section) `scripts/games/road_rage/road_rage_game.gd:1464`
- On / Sí (choice_row) `scripts/games/road_rage/road_rage_game.gd:1465`
- Ghosts in Time Trial / Fantasmas en Contrarreloj (section) `scripts/games/road_rage/road_rage_game.gd:1466`
- On / Sí (choice_row) `scripts/games/road_rage/road_rage_game.gd:1467`

## Rock Blaster (`rock_blaster`)
- Spaceship / Nave espacial (section) `scripts/games/rock_blaster/rock_blaster_game.gd:406`
- (built in code) /  (choice_row) `scripts/games/rock_blaster/rock_blaster_game.gd:410`

## Rummy (`rummy`)
- only the shared menu

## Rust Pilot (`techwars`)
- Now playing: %s / Suena: %s (section) `scripts/games/techwars/techwars_game.gd:1389`
- Never / Nunca (choice_row) `scripts/games/techwars/techwars_game.gd:1390`
- Look speed / Velocidad al mirar (section) `scripts/games/techwars/techwars_game.gd:1391`
- Slow / Lenta (choice_row) `scripts/games/techwars/techwars_game.gd:1392`
- Right arm fires by itself / El brazo derecho dispara solo (section) `scripts/games/techwars/techwars_game.gd:1394`
- On / Sí (choice_row) `scripts/games/techwars/techwars_game.gd:1395`
- Picture / Imagen (section) `scripts/games/techwars/techwars_game.gd:1396`
- Auto / Auto (choice_row) `scripts/games/techwars/techwars_game.gd:1397`

## Sevens (`sevens`)
- only the shared menu

## Ship, Captain, Crew (`ship_captain_crew`)
- only the shared menu

## Shut the Box (`shut_the_box`)
- only the shared menu

## Sketch It (`sketch_it`)
- only the shared menu

## Sky Hop (`sky_hop`)
- Hopper / Saltarín (section) `scripts/games/sky_hop/sky_hop_game.gd:607`
- (built in code) /  (choice_row) `scripts/games/sky_hop/sky_hop_game.gd:611`

## Sky Strike (`sky_raider`)
- only the shared menu

## Sliding 15-Puzzle (`fifteen_puzzle`)
- only the shared menu

## Snake (`snake`)
- only the shared menu

## Solitaire (`solitaire`)
- only the shared menu

## Speed (`speed`)
- only the shared menu

## Spider Solitaire (`spider`)
- only the shared menu

## Spirit Board (`spirit_board`)
- only the shared menu

## Stack Tower (`stack_tower`)
- Slab colours / Colores de los bloques (section) `scripts/games/stack_tower/stack_tower_game.gd:358`
- (built in code) /  (choice_row) `scripts/games/stack_tower/stack_tower_game.gd:362`

## Star Runner Reloaded (`star_runner`)
- only the shared menu

## Stonewater (`wolf_pack`)
- Camera / Cámara (section) `scripts/games/wolf_pack/wolf_pack_game.gd:372`
- (built in code) /  (choice_row) `scripts/games/wolf_pack/wolf_pack_game.gd:376`
- Zoom / Zoom (section) `scripts/games/wolf_pack/wolf_pack_game.gd:377`
- (built in code) /  (choice_row) `scripts/games/wolf_pack/wolf_pack_game.gd:381`
- Turning / Giro (section) `scripts/games/wolf_pack/wolf_pack_game.gd:382`
- (built in code) /  (choice_row) `scripts/games/wolf_pack/wolf_pack_game.gd:386`
- Display / Pantalla (section) `scripts/games/wolf_pack/wolf_pack_game.gd:388`
- (built in code) /  (choice_row) `scripts/games/wolf_pack/wolf_pack_game.gd:392`
- View distance / Distancia de visión (section) `scripts/games/wolf_pack/wolf_pack_game.gd:396`
- (built in code) /  (choice_row) `scripts/games/wolf_pack/wolf_pack_game.gd:397`
- Controls / Controles (section) `scripts/games/wolf_pack/wolf_pack_game.gd:401`

## Sudoku (`sudoku`)
- Numbers / Números (section) `scripts/games/sudoku/sudoku_game.gd:1485`
- Normal / Normal (choice_row) `scripts/games/sudoku/sudoku_game.gd:1486`

## Tank Clash (`tank_clash`)
- only the shared menu

## Tarot of Destiny (`tarot`)
- only the shared menu

## The Hunt (`sniper_hold`)
- Look speed / Velocidad al mirar (section) `scripts/games/sniper_hold/sniper_hold_game.gd:971`
- Slow / Lenta (choice_row) `scripts/games/sniper_hold/sniper_hold_game.gd:972`
- See-through film / Película por dentro (section) `scripts/games/sniper_hold/sniper_hold_game.gd:973`
- On / Sí (choice_row) `scripts/games/sniper_hold/sniper_hold_game.gd:974`
- Picture / Imagen (section) `scripts/games/sniper_hold/sniper_hold_game.gd:975`
- Auto / Auto (choice_row) `scripts/games/sniper_hold/sniper_hold_game.gd:976`

## The Runner (`runner2`)
- Space / Space (section) `scripts/games/runner2/runner2_game.gd:1962`
- 3D space / Espacio 3D (choice_row) `scripts/games/runner2/runner2_game.gd:1963`
- View / Vista (section) `scripts/games/runner2/runner2_game.gd:1965`
- Outside the ship / Fuera de la nave (choice_row) `scripts/games/runner2/runner2_game.gd:1966`
- Guns / Armas (section) `scripts/games/runner2/runner2_game.gd:1967`
- FIRE button / Botón DISPARAR (choice_row) `scripts/games/runner2/runner2_game.gd:1968`
- Story / Historia (section) `scripts/games/runner2/runner2_game.gd:1970`

## The Runner 2D (`the_runner`)
- Space / Space (section) `scripts/games/the_runner/the_runner_game.gd:982`
- 3D space / Espacio 3D (choice_row) `scripts/games/the_runner/the_runner_game.gd:983`
- View / Vista (section) `scripts/games/the_runner/the_runner_game.gd:985`
- Outside the ship / Fuera de la nave (choice_row) `scripts/games/the_runner/the_runner_game.gd:986`
- Guns / Armas (section) `scripts/games/the_runner/the_runner_game.gd:987`
- FIRE button / Botón DISPARAR (choice_row) `scripts/games/the_runner/the_runner_game.gd:988`

## Throttle (`throttle`)
- Your name / Tu nombre (section) `scripts/games/throttle/throttle_game.gd:1415`
- Race speed / Velocidad (section) `scripts/games/throttle/throttle_game.gd:1431`
- (built in code) /  (choice_row) `scripts/games/throttle/throttle_game.gd:1432`
- Accelerate by itself / Acelerar solo (section) `scripts/games/throttle/throttle_game.gd:1433`
- On / Sí (choice_row) `scripts/games/throttle/throttle_game.gd:1434`
- Balance help in the air / Ayuda de equilibrio en el aire (section) `scripts/games/throttle/throttle_game.gd:1435`
- On / Sí (choice_row) `scripts/games/throttle/throttle_game.gd:1436`
- Ghost in Practice / Fantasma en Práctica (section) `scripts/games/throttle/throttle_game.gd:1437`
- On / Sí (choice_row) `scripts/games/throttle/throttle_game.gd:1438`

## Thrust - Zero-G Duels (`hover_duel`)
- only the shared menu

## Tic-Tac-Toe (`tictactoe`)
- only the shared menu

## Tilt Maze (`tilt_maze`)
- Controls / Controles (section) `scripts/games/tilt_maze/tilt_maze_game.gd:293`
- Tilt the phone / Inclinar el teléfono (choice_row) `scripts/games/tilt_maze/tilt_maze_game.gd:294`
- Tilt sensitivity / Sensibilidad de inclinación (section) `scripts/games/tilt_maze/tilt_maze_game.gd:296`
- sens / sens (choice_row) `scripts/games/tilt_maze/tilt_maze_game.gd:297`
- Left and right / Izquierda y derecha (section) `scripts/games/tilt_maze/tilt_maze_game.gd:298`
- Normal / Normal (choice_row) `scripts/games/tilt_maze/tilt_maze_game.gd:299`
- Up and down / Arriba y abajo (section) `scripts/games/tilt_maze/tilt_maze_game.gd:300`
- Normal / Normal (choice_row) `scripts/games/tilt_maze/tilt_maze_game.gd:301`

## Tower of Hanoi (`hanoi`)
- only the shared menu

## Trace It (`trace_it`)
- only the shared menu

## Tri-Peaks (`tri_peaks`)
- only the shared menu

## Trivia (`trivia`)
- Background / Fondo (section) `scripts/games/trivia/trivia_game.gd:553`
- (built in code) /  (choice_row) `scripts/games/trivia/trivia_game.gd:557`

## Trivia Battle (`trivia_battle`)
- only the shared menu

## Truco Argentino (`truco`)
- only the shared menu

## Truth or Dare (`truth_or_dare`)
- only the shared menu

## Turned (`turned2`)
- Picture / Imagen (section) `scripts/games/turned2/turned2_game.gd:116`
- Auto / Auto (choice_row) `scripts/games/turned2/turned2_game.gd:117`
- View / Vista (section) `scripts/games/turned2/turned2_game.gd:118`
- Over the shoulder / Por encima del hombro (choice_row) `scripts/games/turned2/turned2_game.gd:119`
- Looking around / Mirar alrededor (section) `scripts/games/turned2/turned2_game.gd:120`
- Slow / Lenta (choice_row) `scripts/games/turned2/turned2_game.gd:121`
- Up is up / Arriba es arriba (choice_row) `scripts/games/turned2/turned2_game.gd:122`
- On-screen controls / Controles en pantalla (section) `scripts/games/turned2/turned2_game.gd:124`
- Hide / Esconderse (choice_row) `scripts/games/turned2/turned2_game.gd:125`

## TURNED 2D (`turned`)
- On-screen controls / Controles en pantalla (section) `scripts/games/turned/turned_game.gd:101`
- Show / Mostrar (choice_row) `scripts/games/turned/turned_game.gd:102`

## War (`war`)
- only the shared menu

## Water Flow (`water_flow`)
- only the shared menu

## Wave King (`wave_kings`)
- Your name / Tu nombre (section) `scripts/games/wave_kings/wave_kings_game.gd:1429`
- Race speed / Velocidad (section) `scripts/games/wave_kings/wave_kings_game.gd:1445`
- (built in code) /  (choice_row) `scripts/games/wave_kings/wave_kings_game.gd:1446`
- Accelerate by itself / Acelerar solo (section) `scripts/games/wave_kings/wave_kings_game.gd:1447`
- On / Sí (choice_row) `scripts/games/wave_kings/wave_kings_game.gd:1448`
- Balance help in the air / Ayuda de equilibrio en el aire (section) `scripts/games/wave_kings/wave_kings_game.gd:1449`
- On / Sí (choice_row) `scripts/games/wave_kings/wave_kings_game.gd:1450`
- Ghost in Practice / Fantasma en Práctica (section) `scripts/games/wave_kings/wave_kings_game.gd:1451`
- On / Sí (choice_row) `scripts/games/wave_kings/wave_kings_game.gd:1452`

## Who Am I? (`who_am_i`)
- only the shared menu

## Wire Up (`pipe_flow`)
- only the shared menu

## Word Chain (`word_chain`)
- only the shared menu

## Word Hunt (`word_hunt`)
- only the shared menu

## Word Ladder (`word_ladder`)
- only the shared menu

## Word Search (`word_search`)
- only the shared menu

## Word Wheel (`word_wheel`)
- only the shared menu

## Yacht Dice (`yacht`)
- only the shared menu

