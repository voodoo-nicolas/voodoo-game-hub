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
  - Off / No (choice_row)
- **Controls** / Controles
  - Show joystick / Mostrar joystick (opt_switch)
  - Show buttons / Mostrar botones (opt_switch)
  - Opacity (0 = invisible, still works) / Opacidad (0 = invisible, sigue funcionando) (opt_slider)
  - Size / Tamaño (opt_slider)
  - Dead zone / Zona muerta (opt_slider)
  - Reset controls / Restablecer controles (opt_button)
- **Profile & social** / Perfil y amigos
- **General** / General
  - Sign In / Iniciar sesión (opt_button)
  - Account and credits (hub) / Cuenta y créditos (hub) (opt_button)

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
- only the shared menu

## Archery Master (`archery`)
- 🏹 Bow / 🏹 Arco (section) `scripts/games/archery/archery_game.gd:749`
- (built in code) /  (neon_button) `scripts/games/archery/archery_game.gd:756`
- Arrow feathers / Plumas de las flechas (section) `scripts/games/archery/archery_game.gd:778`

## Arrow Cube (`arrow_cube`)
- only the shared menu

## Arrow Pop (`arrow_pop`)
- only the shared menu

## Arrows (`arrows`)
- Arrow colors / Colores de las flechas (section) `scripts/games/arrows/arrows_game.gd:366`
- Ink / Tinta (choice_row) `scripts/games/arrows/arrows_game.gd:367`

## Backgammon (`backgammon`)
- only the shared menu

## Ball Climb (`bouncy_ball`)
- only the shared menu

## Ball Drop (`tower_drop`)
- only the shared menu

## Ball Run (`ball_run`)
- only the shared menu

## Barrel Climb (`barrel_climb`)
- Outfit / Atuendo (section) `scripts/games/barrel_climb/barrel_climb_game.gd:629`
- (built in code) /  (choice_row) `scripts/games/barrel_climb/barrel_climb_game.gd:633`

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
- Colour-blind shapes / Formas para daltónicos (section) `scripts/games/block_escape/block_escape_game.gd:1153`
- Off / No (choice_row) `scripts/games/block_escape/block_escape_game.gd:1154`

## Bolt Towers (`bolt_towers`)
- Color-blind shapes / Formas para daltónicos (section) `scripts/games/bolt_towers/bolt_towers_game.gd:348`
- Off / No (choice_row) `scripts/games/bolt_towers/bolt_towers_game.gd:349`
- Nut finish / Acabado de las tuercas (section) `scripts/games/bolt_towers/bolt_towers_game.gd:352`
- (built in code) /  (choice_row) `scripts/games/bolt_towers/bolt_towers_game.gd:356`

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
- Bubble colours / Colores de las burbujas (section) `scripts/games/bubble_pop/bubble_pop_game.gd:551`
- (built in code) /  (choice_row) `scripts/games/bubble_pop/bubble_pop_game.gd:555`

## Bug Chain (`bug_chain`)
- Launcher / Lanzador (section) `scripts/games/bug_chain/bug_chain_game.gd:919`
- (built in code) /  (choice_row) `scripts/games/bug_chain/bug_chain_game.gd:923`

## Bunco (`bunco`)
- only the shared menu

## Calcudoku (`calcudoku`)
- only the shared menu

## Camera Hunter (`hue_hunt`)
- only the shared menu

## Cannon Duel (`cannon_duel`)
- Your cannon / Tu cañón (section) `scripts/games/cannon_duel/cannon_duel_game.gd:518`
- (built in code) /  (choice_row) `scripts/games/cannon_duel/cannon_duel_game.gd:522`

## Charades (`charades`)
- only the shared menu

## Checkers (`checkers`)
- only the shared menu

## Chess (`chess`)
- Show / Mostrar (section) `scripts/games/chess/chess_game.gd:495`
- On / Sí (choice_row) `scripts/games/chess/chess_game.gd:498`
- On / Sí (choice_row) `scripts/games/chess/chess_game.gd:500`

## Chess 3D (`chess_3d`)
- Your color / Tu color (section) `scripts/games/chess_3d/chess_3d_game.gd:375`
- Fights / Peleas (section) `scripts/games/chess_3d/chess_3d_game.gd:377`
- Full / Completo (choice_row) `scripts/games/chess_3d/chess_3d_game.gd:378`
- Fight camera / Cámara de pelea (section) `scripts/games/chess_3d/chess_3d_game.gd:379`
- Off / No (choice_row) `scripts/games/chess_3d/chess_3d_game.gd:380`
- Piece signs / Símbolos de las piezas (section) `scripts/games/chess_3d/chess_3d_game.gd:381`
- Off / No (choice_row) `scripts/games/chess_3d/chess_3d_game.gd:382`

## Chinchón (`chinchon`)
- only the shared menu

## City Defense (`city_defense`)
- Burst colour / Color de los disparos (section) `scripts/games/city_defense/city_defense_game.gd:533`
- (built in code) /  (choice_row) `scripts/games/city_defense/city_defense_game.gd:537`

## Code Breaker (`code_breaker`)
- only the shared menu

## Color Clash (`color_clash`)
- Background / Fondo (section) `scripts/games/color_clash/color_clash_game.gd:467`
- (built in code) /  (choice_row) `scripts/games/color_clash/color_clash_game.gd:471`

## Color Flood (`flood_it`)
- only the shared menu

## Color Sort (`color_sort`)
- Colors / Colors (section) `scripts/games/color_sort/color_sort_game.gd:382`
- Standard / Estándar (choice_row) `scripts/games/color_sort/color_sort_game.gd:383`
- Color-blind shapes / Formas para daltónicos (section) `scripts/games/color_sort/color_sort_game.gd:384`
- On / Sí (choice_row) `scripts/games/color_sort/color_sort_game.gd:385`
- Color names / Nombres de colores (section) `scripts/games/color_sort/color_sort_game.gd:386`
- No names / Sin nombres (choice_row) `scripts/games/color_sort/color_sort_game.gd:387`

## Crazy Eights (`crazy_eights`)
- only the shared menu

## Creation (`creation`)
- Auto / Auto (choice_row) `scripts/games/creation/creation_game.gd:1596`
- Auto / Auto (choice_row) `scripts/games/creation/creation_game.gd:1600`
- Unlock the Full Game / Desbloquear el juego completo (opt_button) `scripts/games/creation/creation_game.gd:1605`
- Reset progress / Reiniciar progreso (opt_button) `scripts/games/creation/creation_game.gd:1606`

## Crossword (`crossword`)
- only the shared menu

## Crypt Crawler (`crypt_crawler`)
- Torchlight / Luz de antorcha (section) `scripts/games/crypt_crawler/crypt_crawler_game.gd:1745`
- (built in code) /  (choice_row) `scripts/games/crypt_crawler/crypt_crawler_game.gd:1749`

## Cryptogram (`cryptogram`)
- only the shared menu

## Deadly Divas (`sniper_shot`)
- Bullet film / Película de la bala (section) `scripts/games/sniper_shot/sniper_shot_game.gd:1123`
- On / Sí (choice_row) `scripts/games/sniper_shot/sniper_shot_game.gd:1124`

## DEATH (`death`)
- only the shared menu

## Digit Danger (`digit_danger`)
- Board colours / Colores del tablero (section) `scripts/games/digit_danger/digit_danger_game.gd:532`

## Digit Recall (`digit_recall`)
- Background / Fondo (section) `scripts/games/digit_recall/digit_recall_game.gd:583`
- (built in code) /  (choice_row) `scripts/games/digit_recall/digit_recall_game.gd:587`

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
- Disc colours / Colores de las fichas (section) `scripts/games/connect4/connect4_game.gd:547`
- (built in code) /  (choice_row) `scripts/games/connect4/connect4_game.gd:551`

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
- Shape helper / Ayuda de formas (section) `scripts/games/rectangles/rectangles_game.gd:258`
- On / Sí (choice_row) `scripts/games/rectangles/rectangles_game.gd:259`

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
- Account / Cuenta (section) `scripts/games/ink_ninja/ink_ninja_game.gd:510`

## IQ Test (`voodoo_iq`)
- ) if iq_mode else T.t( / ) if iq_mode else T.t( (section) `scripts/games/voodoo_iq/voodoo_iq_game.gd:712`
- I can listen (Musical) / Puedo escuchar (Musical) (opt_switch) `scripts/games/voodoo_iq/voodoo_iq_game.gd:718`
- I can use a touchscreen (Bodily) / Tengo pantalla táctil (Corporal) (opt_switch) `scripts/games/voodoo_iq/voodoo_iq_game.gd:719`
- (built in code) /  (section) `scripts/games/voodoo_iq/voodoo_iq_game.gd:720`
- button / button (opt_button) `scripts/games/voodoo_iq/voodoo_iq_game.gd:723`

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
- Muncher / Comilón (section) `scripts/games/maze_muncher/maze_muncher_game.gd:466`
- (built in code) /  (choice_row) `scripts/games/maze_muncher/maze_muncher_game.gd:470`

## Maze Paint (`maze_paint`)
- only the shared menu

## Maze Trail (`maze_trail`)
- only the shared menu

## Memory Grid (`memory_grid`)
- Background / Fondo (section) `scripts/games/memory_grid/memory_grid_game.gd:540`
- (built in code) /  (choice_row) `scripts/games/memory_grid/memory_grid_game.gd:544`

## Memory Lights (`simon`)
- Pad colours / Colores de las luces (section) `scripts/games/simon/simon_game.gd:455`
- (built in code) /  (choice_row) `scripts/games/simon/simon_game.gd:459`

## Memory Match (`memory`)
- only the shared menu

## Mines (`minesweeper`)
- only the shared menu

## Mini Golf (`mini_golf`)
- Ball / Bola (section) `scripts/games/mini_golf/mini_golf_game.gd:1958`
- (built in code) /  (choice_row) `scripts/games/mini_golf/mini_golf_game.gd:1962`

## Mini Golf 3D (`mini_golf_3d`)
- Ball / Bola (section) `scripts/games/mini_golf_3d/mini_golf_3d_game.gd:679`
- (built in code) /  (choice_row) `scripts/games/mini_golf_3d/mini_golf_3d_game.gd:683`

## Mini Racers (`mini_racers`)
- Your name / Tu nombre (section) `scripts/games/mini_racers/mini_racers_game.gd:1464`
- Speed class / Categoría de velocidad (section) `scripts/games/mini_racers/mini_racers_game.gd:1480`
- speed / speed (choice_row) `scripts/games/mini_racers/mini_racers_game.gd:1481`
- Ghosts in Time Trial / Fantasmas en Contrarreloj (opt_switch) `scripts/games/mini_racers/mini_racers_game.gd:1482`

## Moon Lander (`moon_lander`)
- only the shared menu

## Neon Blast (`geometry_wars`)
- only the shared menu

## Nine Men's Morris (`morris`)
- only the shared menu

## Nonogram (`nonogram`)
- only the shared menu

## Number Series (`number_series`)
- Background / Fondo (section) `scripts/games/number_series/number_series_game.gd:565`
- (built in code) /  (choice_row) `scripts/games/number_series/number_series_game.gd:569`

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
- Game / Juego (section) `scripts/games/video_poker/video_poker_game.gd:768`
- (built in code) /  (neon_button) `scripts/games/video_poker/video_poker_game.gd:797`
- Betting / Apuestas (section) `scripts/games/video_poker/video_poker_game.gd:783`
- Table / Mesa (section) `scripts/games/video_poker/video_poker_game.gd:950`
- opps / opps (choice_row) `scripts/games/video_poker/video_poker_game.gd:952`
- level / level (choice_row) `scripts/games/video_poker/video_poker_game.gd:954`
- tstack / tstack (choice_row) `scripts/games/video_poker/video_poker_game.gd:956`
- tspeed / tspeed (choice_row) `scripts/games/video_poker/video_poker_game.gd:958`

## Pool (`pool`)
- 🎥 View / 🎥 Vista (section) `scripts/games/pool/pool_game.gd:456`
- Cue / Taco (choice_row) `scripts/games/pool/pool_game.gd:457`
- Cue / Taco (section) `scripts/games/pool/pool_game.gd:1205`
- (built in code) /  (choice_row) `scripts/games/pool/pool_game.gd:1209`

## Pyramid Solitaire (`pyramid`)
- only the shared menu

## Quick Math (`quick_math`)
- Background / Fondo (section) `scripts/games/quick_math/quick_math_game.gd:608`
- (built in code) /  (choice_row) `scripts/games/quick_math/quick_math_game.gd:612`

## Reaction Test (`reaction_test`)
- Pad / Botón (section) `scripts/games/reaction_test/reaction_test_game.gd:333`
- (built in code) /  (choice_row) `scripts/games/reaction_test/reaction_test_game.gd:337`

## Red Mist (`red_mist`)
- Graphics / Gráficos (section) `scripts/games/red_mist/red_mist_game.gd:2321`
- Auto / Auto (choice_row) `scripts/games/red_mist/red_mist_game.gd:2322`
- Hit effect / Efecto del impacto (section) `scripts/games/red_mist/red_mist_game.gd:2323`
- Red mist / Niebla roja (choice_row) `scripts/games/red_mist/red_mist_game.gd:2324`
- Reticle dot / Punto de la retícula (section) `scripts/games/red_mist/red_mist_game.gd:2325`
- (built in code) /  (choice_row) `scripts/games/red_mist/red_mist_game.gd:2331`
- Bullet cam / Cámara de bala (section) `scripts/games/red_mist/red_mist_game.gd:2332`
- On / Sí (choice_row) `scripts/games/red_mist/red_mist_game.gd:2333`

## Reversi (`reversi`)
- only the shared menu

## Road Hopper (`frog_crossing`)
- only the shared menu

## Road Rage (`road_rage`)
- Your name / Tu nombre (section) `scripts/games/road_rage/road_rage_game.gd:1541`
- Speed class / Categoría de velocidad (section) `scripts/games/road_rage/road_rage_game.gd:1557`
- speed / speed (choice_row) `scripts/games/road_rage/road_rage_game.gd:1558`
- Ghosts in Time Trial / Fantasmas en Contrarreloj (section) `scripts/games/road_rage/road_rage_game.gd:1559`
- On / Sí (choice_row) `scripts/games/road_rage/road_rage_game.gd:1560`

## Rock Blaster (`rock_blaster`)
- Spaceship / Nave espacial (section) `scripts/games/rock_blaster/rock_blaster_game.gd:407`
- (built in code) /  (choice_row) `scripts/games/rock_blaster/rock_blaster_game.gd:411`

## Rummy (`rummy`)
- only the shared menu

## Rust Pilot (`techwars`)
- Picture / Imagen (section) `scripts/games/techwars/techwars_game.gd:1517`
- Auto / Auto (choice_row) `scripts/games/techwars/techwars_game.gd:1518`

## Sevens (`sevens`)
- only the shared menu

## Ship, Captain, Crew (`ship_captain_crew`)
- only the shared menu

## Shut the Box (`shut_the_box`)
- only the shared menu

## Sketch It (`sketch_it`)
- only the shared menu

## Sky Hop (`sky_hop`)
- Hopper / Saltarín (section) `scripts/games/sky_hop/sky_hop_game.gd:633`
- (built in code) /  (choice_row) `scripts/games/sky_hop/sky_hop_game.gd:637`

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
- Slab colours / Colores de los bloques (section) `scripts/games/stack_tower/stack_tower_game.gd:359`
- (built in code) /  (choice_row) `scripts/games/stack_tower/stack_tower_game.gd:363`

## Star Runner Reloaded (`star_runner`)
- only the shared menu

## Stonewater (`wolf_pack`)
- Camera / Cámara (section) `scripts/games/wolf_pack/wolf_pack_game.gd:401`
- (built in code) /  (choice_row) `scripts/games/wolf_pack/wolf_pack_game.gd:405`
- Zoom / Zoom (section) `scripts/games/wolf_pack/wolf_pack_game.gd:406`
- (built in code) /  (choice_row) `scripts/games/wolf_pack/wolf_pack_game.gd:410`
- Turning / Giro (section) `scripts/games/wolf_pack/wolf_pack_game.gd:411`
- (built in code) /  (choice_row) `scripts/games/wolf_pack/wolf_pack_game.gd:415`
- Display / Pantalla (section) `scripts/games/wolf_pack/wolf_pack_game.gd:417`
- (built in code) /  (choice_row) `scripts/games/wolf_pack/wolf_pack_game.gd:421`
- View distance / Distancia de visión (section) `scripts/games/wolf_pack/wolf_pack_game.gd:425`
- (built in code) /  (choice_row) `scripts/games/wolf_pack/wolf_pack_game.gd:426`
- Controls / Controles (section) `scripts/games/wolf_pack/wolf_pack_game.gd:430`

## Sudoku (`sudoku`)
- Numbers / Números (section) `scripts/games/sudoku/sudoku_game.gd:1487`
- Normal / Normal (choice_row) `scripts/games/sudoku/sudoku_game.gd:1488`

## Tank Clash (`tank_clash`)
- only the shared menu

## Tarot of Destiny (`tarot`)
- only the shared menu

## The Hunt (`sniper_hold`)
- See-through film / Película por dentro (section) `scripts/games/sniper_hold/sniper_hold_game.gd:977`
- On / Sí (choice_row) `scripts/games/sniper_hold/sniper_hold_game.gd:978`
- Picture / Imagen (section) `scripts/games/sniper_hold/sniper_hold_game.gd:979`
- Auto / Auto (choice_row) `scripts/games/sniper_hold/sniper_hold_game.gd:980`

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
- Your name / Tu nombre (section) `scripts/games/throttle/throttle_game.gd:1506`
- Race speed / Velocidad (section) `scripts/games/throttle/throttle_game.gd:1522`
- (built in code) /  (choice_row) `scripts/games/throttle/throttle_game.gd:1523`
- Balance help in the air / Ayuda de equilibrio en el aire (section) `scripts/games/throttle/throttle_game.gd:1524`
- On / Sí (choice_row) `scripts/games/throttle/throttle_game.gd:1525`
- Ghost in Practice / Fantasma en Práctica (section) `scripts/games/throttle/throttle_game.gd:1526`
- On / Sí (choice_row) `scripts/games/throttle/throttle_game.gd:1527`

## Thrust - Zero-G Duels (`hover_duel`)
- only the shared menu

## Tic-Tac-Toe (`tictactoe`)
- only the shared menu

## Tilt Maze (`tilt_maze`)
- only the shared menu

## Tower of Hanoi (`hanoi`)
- only the shared menu

## Trace It (`trace_it`)
- only the shared menu

## Tri-Peaks (`tri_peaks`)
- only the shared menu

## Trivia (`trivia`)
- Background / Fondo (section) `scripts/games/trivia/trivia_game.gd:554`
- (built in code) /  (choice_row) `scripts/games/trivia/trivia_game.gd:558`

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
- Your name / Tu nombre (section) `scripts/games/wave_kings/wave_kings_game.gd:1517`
- Race speed / Velocidad (section) `scripts/games/wave_kings/wave_kings_game.gd:1533`
- (built in code) /  (choice_row) `scripts/games/wave_kings/wave_kings_game.gd:1534`
- Balance help in the air / Ayuda de equilibrio en el aire (section) `scripts/games/wave_kings/wave_kings_game.gd:1535`
- On / Sí (choice_row) `scripts/games/wave_kings/wave_kings_game.gd:1536`
- Ghost in Practice / Fantasma en Práctica (section) `scripts/games/wave_kings/wave_kings_game.gd:1537`
- On / Sí (choice_row) `scripts/games/wave_kings/wave_kings_game.gd:1538`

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

