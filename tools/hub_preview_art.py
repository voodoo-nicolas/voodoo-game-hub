"""Hub preview art from the owner's preview pictures (2026-11-30): cover-crop to 16:9, then
media/hub/game_art/<id>/tile.webp (320x180) + hero.webp (960x540), with CREDITS entries.
    python tools/hub_preview_art.py            every game in ART
    python tools/hub_preview_art.py <id> ...   only these games (others keep their files and credits)
A plain black frame around the picture is trimmed first (not for entries marked WHOLE).
"""
import sys
import json
from datetime import date
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = Path("D:/Dev/Minigame Art")
WHOLE = "whole"  # third value of an ART entry: skip trim_frame (it cuts the title off some full pictures)
ART = {
    "five_in_row": "5inarow.jpg",
    # "tictactoe": "tictactoe.jpg",
    "tictactoe": ("tictactoe.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    "dots_boxes": "DotsnBoxes.jpg",
    # "mancala": "Mancala.jpg",
    "mancala": ("Mancala.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    # "morris": "ninemen.jpg",
    "morris": ("ninemen.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    # "lights_out": "lightflip.jpg",
    "lights_out": ("lightflip.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    # "fifteen_puzzle": "sliding15.jpg",
    "fifteen_puzzle": ("sliding15.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    # "g2048": "2048.jpg",
    "g2048": ("2048.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    "kakuro": "kakuro.jpg",
    # "mahjong": "mahjongsol.jpg",
    "mahjong": ("mahjongsol.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    "flood_it": "color flood.jpg",
    # "hex": "hex.jpg",
    "hex": ("hex.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    # "maze_paint": "mazepaint.jpg",
    "maze_paint": ("mazepaint.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    # "knot_untie": "knot.jpg",
    "knot_untie": ("knot.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    # "paint_numbers": "Paintbynumber.jpg",
    "paint_numbers": ("Paintbynumber.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    # "water_flow": "Waterflow.jpg",
    "water_flow": ("Waterflow.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    "trivia": "Trivia.jpg",
    "quick_math": "quickmath.jpg",
    "memory_grid": "memorygrid.jpg",
    "color_clash": "color clash.jpg",
    "number_series": "numberseries.jpg",
    # "digit_recall": "digitrecall.jpg",
    "digit_recall": ("digitrecall.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    "sketch_it": "Sketch.jpg",
    "trace_it": "traceit.jpg",
    "trivia_battle": "triviabattle.jpg",
    "hidato": "hidato.jpg",
    "war": "war_cards.jpg",
    # "crazy_eights": "crazyeights.jpg",
    "crazy_eights": ("crazyeights.jpg", 0.1, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    # "go_fish": "gofish.jpg",
    "go_fish": ("gofish.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    "gin_rummy": "ginrummy.jpg",
    "spider": "spidersol.jpg",
    "freecell": "freecell.jpg",
    "pyramid": "pyramidSol.jpg",
    "speed": "Speed_card.jpg",
    "memory": "memorymatch.jpg",
    "tri_peaks": "tripeaks.jpg",
    "hearts": "Hearts.jpg",
    "sevens": "sevens.jpg",
    # "rummy": "Rummy.jpg",
    "rummy": ("Rummy.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    "truco": "trucoargentino.jpg",
    "el_9": "el nuevo.jpg",
    "chinchon": "chinchon_good.jpg",
    "hangman": "Hangman.jpg",
    "wordle": "fiveletters.png",
    "word_search": "Wordsearch.jpg",
    # "crossword": "crossword.jpg",
    "crossword": ("crossword.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    "word_hunt": "Wordhunt.jpg",
    "word_ladder": "wordladder.jpg",
    # "cryptogram": "cryptogram.jpg",
    "cryptogram": ("cryptogram.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    # "word_chain": "Wordchain.jpg",
    "word_chain": ("Wordchain.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    # "word_wheel": "wordwheel.jpg",
    "word_wheel": ("wordwheel.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    "paddle_ball": "paddleball.jpg",
    # "gem_match": "gemmatch.jpg",
    "gem_match": ("gemmatch.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    "simon": "memorylights.jpg",
    "reaction_test": "ReactionTest.jpg",
    # "rock_blaster": "rockblaster.jpg",
    "rock_blaster": ("rockblaster.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    # "moon_lander": "moonlander.jpg",
    "moon_lander": ("moonlander.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    # "stack_tower": "stacktower.jpg",
    "stack_tower": ("stacktower.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    "sky_hop": "skyhop.jpg",
    "hover_duel": "Thrust preview Image.jpg",
    "mini_golf_3d": "minigolf3d.png",
    # "sniper_hold": "The Hunt.png",
    "sniper_hold": ("The Hunt.png", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    "tank_clash": "tankclash2.jpg",
    # "crypt_crawler": "cryptscrawler.jpg",
    "crypt_crawler": ("cryptscrawler.jpg", 0.0),  # owner 2026-12-15: picture down, the whole title shows
    "yacht": "Yacht Dice.png",
    "farkle": "farkle.jpg",
    # "liars_dice": "liarsdice.jpg",
    "liars_dice": ("liarsdice.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    "shut_the_box": "shutthebox.jpg",
    "pig": "pig.jpg",
    "ship_captain_crew": "shipcapt.jpg",
    "party_spinner": "partyspinner.jpg",
    # "truth_or_dare": "truth.jpg",
    "truth_or_dare": ("truth.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    "fastest_finger": "fastestfinger.png",
    "emoji_guess": "Emojiguess.png",
    # "who_am_i": "whoami.jpg",
    "who_am_i": ("whoami.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    # "guess_person": "guesstheperson.jpg",
    "guess_person": ("guesstheperson.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    "rectangles": "Gridmaster.jpg",
    "block_escape": "Block Escape/Preview.png",
    "arrows": "Arrows/Preview Arrows.png",
    # "arrow_cube": "Arrow Cube/landing.png",
    "arrow_cube": ("Arrow Cube/landing.png", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    # "brick_breaker": "Brick Breaker.jpg",
    "brick_breaker": ("Brick Breaker.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    # "red_mist": "Red Mist/Gemini_Generated_Image_rt9lntrt9lntrt9l.jpg",
    "red_mist": ("Red Mist/Gemini_Generated_Image_rt9lntrt9lntrt9l.jpg", 0.42, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    "hue_hunt": "Camera Hunt/CameraHuntPreview.png",
    # "last_shift": "Last Shift Preview Image.jpg",
    "last_shift": ("Last Shift Preview Image.jpg", 0.0),  # owner 2026-12-15: picture down, the whole title shows
    "archery": "3/drive-download-20261130T014148Z-1-001/Archery/Archery Master.jpg",
    "sky_archers": "3/drive-download-20261130T014148Z-1-001/Archery Clash/Archery Clash preview.jpg",
    # "wolf_pack": "Stonewater preview.jpg",
    "wolf_pack": ("Stonewater preview.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    "fortune_ball": "Fortune Ball.jpg",
    "ink_ninja": "ink ninja/Ink Ninja Preview Image.jpg",
    "air_hockey": ("Air Hockey.png", 0.1),  # (file, crop anchor 0 top .. 1 bottom): keep the title
    "alien_attack": ("Alien Attack.png", 0.0),
    "anagrams": "anagrams.jpg",
    "arrow_pop": ("Arrow Pop/arrowpop.jpg", 0.0),
    "barrel_climb": ("Barrel Climb/title.jpg", 0.0),
    "binary_grid": ("binary grid.jpg", 0.0),
    "bird_hop": "Bird Hop.jpg",
    "same_game": "block collapse.jpg",
    "block_drop": "Block Drop.jpg",
    "bubble_pop": "Bubblepop.jpg",
    "bug_chain": "Bug Chain.jpg",
    "bunco": "Bunco.jpg",
    "calcudoku": "Calcudoku.jpg",
    "cannon_duel": "Cannon Duel.jpg",
    "dominoes": "Dominos/dominoes title.jpg",
    # "lot_escape": "Lot Escape/Lot escape.jpg",
    "lot_escape": ("Lot Escape/Lot escape.jpg", 0.0, WHOLE),  # owner 2026-12-30: picture down, the whole title shows
    "city_defense": ("City defense.jpg", 0.0),  # keep the title
    "mini_golf": "Minigolf/minigolf2.jpg",
    "charades": ("charades.jpg", 0.12),
    "box_pusher": "Box Pusher/box pusher 2.jpg",
    "whack_a_mole": ("Bop the Mole/bop the mole.jpg", 0.45),
    "blackjack": ("Poker/blackjack1.jpg", 0.0),
    "tower_drop": ("Ball drop/1.jpg", 0.165),
    "bouncy_ball": ("ball climb/landing.jpg", 0.0),
    "ball_run": ("ball run/2.jpg", 0.0),  # keep the painted title
    # 2026-12-08: games that still showed generated placeholders though the owner's art existed
    "chess": "Previews/Chess.png",
    "sudoku": "Sudoku/Sudoku.jpg",
    "minesweeper": "Battleship/minesweeper.jpg",
    "connect4": "Connect 4/Connect 4.jpg",
    "checkers": "Checkers/checkers2.jpg",
    "reversi": "Reversi/Reversi.jpg",
    "sea_battle": "Battleship/battleship.jpg",
    "backgammon": "Backgammon/Backgammon.jpg",
    "peg_solitaire": "peg solitaire.jpeg",
    "nonogram": "nonogram.jpeg",
    "code_breaker": "Codebreaker/codebreaker.jpg",
    "hanoi": "Tower of Hanoi.jpg",
    "color_sort": ("color sort/color sort.jpg", 0.0),  # keep the title
    "voodoo_iq": ("iq test/IQ test.jpg", 0.25),
    "creation": "Creation/Creation_ banner.png",
    # "evolution": ("evolution/Neon Evolution_ From Cell to Creature.png", 0.0),
    "evolution": ("evolution/Neon Evolution_ From Cell to Creature.png", 0.18),  # owner 2026-12-15: picture up, title centred
    "solitaire": "Solitaire/Solitaire.jpg",
    "video_poker": "Poker/Poker1.jpg",
    "snake": "Snake/snake.png",
    "frog_crossing": "Road Hopper/Frogger.jpg",
    "maze_muncher": "Maze Muncher/Pacman.jpg",
    "pool": "Pool/pool.jpg",
    "star_runner": "Star runner.jpg",
    "sky_raider": "Sky Strike.jpg",
    "the_runner": ("Runner/runner landing.jpg", 0.0),
    "turned": "Turned/characters/thumbnail.jpg",
    "spirit_board": "Spirit Board.jpg",
    "tarot": "tarot/tarot.jpg",
    "bridge_master": "bridge Master/Landing1.jpg",
    "maze_trail": "maze trail/1.jpg",
    "tilt_maze": ("tilt maze/1.jpg", 0.0),
    # "wilson": "D:/dev/Wilson/thumbnail.jpg",
    "wilson": str(ROOT / "games/wilson/art/landing_logo.webp"),  # owner 2026-12-15: show the title (the game's Landing art has it painted)
    "geometry_wars": "neon blast/Neon Blast preview.webp",  # sent in chat 2026-12-08
    "pipe_flow": "Wire Up/WhatsApp Image 2026-11-03 at 03.51.00 (1).jpeg",  # 320x180 only: hero is upscaled  # absolute: Beached art lives in its own folder
}

def _shown_path(p):
    """A source inside the repo is credited by its repo path (no local user folder in a public file)."""
    try:
        return Path(p).resolve().relative_to(ROOT).as_posix()
    except ValueError:
        return Path(p).as_posix()

def trim_frame(im):
    """Drop a plain border (black, grey...: the corner pixel's colour) around the picture,
    plus a few pixels of its rounded / soft edge."""
    from PIL import ImageChops
    bg = Image.new("RGB", im.size, im.getpixel((2, 2)))
    g = ImageChops.difference(im, bg).convert("L").point(lambda v: 255 if v > 30 else 0)
    w, h = im.size
    rows = [g.crop((0, y, w, y + 1)).histogram()[255] / w for y in range(h)]
    cols = [g.crop((x, 0, x + 1, h)).histogram()[255] / h for x in range(w)]
    ys = [y for y, f in enumerate(rows) if f > 0.5]
    xs = [x for x, f in enumerate(cols) if f > 0.5]
    if not ys or not xs or (ys[0] < 3 and xs[0] < 3):
        return im
    if (xs[-1] - xs[0]) < w * 0.9 or (ys[-1] - ys[0]) < h * 0.9:
        return im  # a dark picture, not a frame: keep it whole
    m = max(2, round(min(w, h) * 0.02))  # rounded corners of the frame
    return im.crop((xs[0] + m, ys[0] + m, xs[-1] - m, ys[-1] - m))

def cover(im, w, h, ay=0.5):
    s = max(w / im.width, h / im.height)
    im = im.resize((round(im.width * s), round(im.height * s)), Image.LANCZOS)
    x, y = (im.width - w) // 2, round((im.height - h) * ay)
    return im.crop((x, y, x + w, y + h))

credits_path = ROOT / "media/CREDITS.json"
credits = json.loads(credits_path.read_text(encoding="utf-8"))
items = credits if isinstance(credits, list) else credits["assets"]
only = sys.argv[1:]
for gid, rel in ART.items():
    if only and gid not in only:
        continue
    rel, ay, *flags = rel if isinstance(rel, tuple) else (rel, 0.5)
    src = Image.open(SRC / rel).convert("RGB")
    if WHOLE not in flags:
        src = trim_frame(src)
    out = ROOT / "media/hub/game_art" / gid
    out.mkdir(parents=True, exist_ok=True)
    for name, (w, h) in {"tile.webp": (320, 180), "hero.webp": (960, 540)}.items():
        cover(src, w, h, ay).save(out / name, quality=85)
        f = f"media/hub/game_art/{gid}/{name}"
        items[:] = [e for e in items if e.get("file") != f]
        items.append({"file": f, "what": f"Hub art for {gid} ({'tile' if name[0] == 't' else 'hero'} 16:9)",
                      "source": f"owner preview picture {_shown_path(SRC / rel)}",
                      "author": "Viral (owner art, Gemini/ChatGPT)", "licence": "owner-proprietary",
                      "proof": "media/licenses/HUB_GAME_ART.md", "url": "", "date": str(date.today()),
                      "processed_by": f"cover-cropped to 16:9, {w}x{h} WebP q85 (tools/hub_preview_art.py)"})
    print(gid, src.size)
credits_path.write_text(json.dumps(credits, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
