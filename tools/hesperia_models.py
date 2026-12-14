"""Copies the 3D models Hesperia uses out of the owner's kit folder (D:/dev/3d, all Quaternius CC0) into
games/hesperia/models, made small for a game pack:
- Pirate Kit: the single-file .glb as it is (vertex colours, no textures);
- Fantasy Props MegaKit: .gltf + .bin with only the base-colour sheets, shrunk to 512 px and shared by
  every prop (the kit's 2048 px normal / roughness sheets are left out);
- Modular Dungeon: .obj + .mtl as they are (flat colours, no textures), into models/dungeon/;
- trees and a bush: copied from games/wolf_pack/models (Ultimate Nature, already in the repo);
- people (models/chars/): Modular Character Outfits - Fantasy (peasant + ranger), the Universal Base Characters
  bodies (light skin) and hair, base-colour sheets only, shrunk; monsters: the cave bat (Animated Monster
  Pack), frog, snake, spider (Easy Enemy Pack), pigeon (Ultimate Monsters); models/pickups/: heart and coin
  (Kenney Platformer Kit).
  Their animations are baked apart by tools/hesperia_anims.gd (see its header).
  Since 2026-12-14 the game shows cartoon people instead (tools/hesperia_toons.gd -> models/toons); the old
  people, their anims.res and the bronze sword / wooden shield were taken out of the repo the same day (owner:
  "remove them"). PEOPLE = False keeps them from being copied again; the monsters and pickups still are.
Run:  python tools/hesperia_models.py [D:/dev/3d]      then  python tools/hub.py sync  (imports them)."""
import json, os, shutil, sys
from pathlib import Path
from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parent.parent
SRC = Path(sys.argv[1] if len(sys.argv) > 1 else "D:/dev/3d")
OUT = ROOT / "games/hesperia/models"
PIRATE = ["Environment_PalmTree_1", "Environment_PalmTree_2", "Environment_PalmTree_3", "Environment_Rock_1",
          "Environment_Rock_2", "Environment_Rock_3", "Environment_Rock_4", "Environment_Rock_5", "Environment_Cliff1",
          "Environment_Cliff3", "Environment_Dock_Pole", "Ship_Small", "Prop_Chest_Closed", "Prop_Barrel",
          "Prop_Anchor", "Prop_Bucket_Fishes"]
PEOPLE = False                     # True copies the old people (+ their sword / shield) again
OLD_GEAR = ["Sword_Bronze", "Shield_Wooden"]
PROPS = (OLD_GEAR if PEOPLE else []) + ["Crate_Wooden", "Vase_2", "Vase_4", "Table_Large", "Bench", "Bed_Twin1", "Shelf_Simple", "Stall_Empty",
         "Barrel", "Cauldron", "Bookcase_2", "Stool"]
DUNGEON = ["Wall_Modular", "Floor_Modular", "Column", "Column2", "Torch", "Woodfire", "Arch", "Arch_Door", "Arch_bars",
           "Chest", "Chest_Gold", "Brick", "Skull", "Cobweb", "Banner_wall", "Pedestal", "Trap_spikes", "Barrel", "Crate",
           "Vase", "Statue_Horse", "Decorative_Wall", "Coin_Pile", "Bag_Coins"]
NATURE = ["CommonTree_1", "CommonTree_2", "Bush_1"]
SHEET = 512
OUTFITS = ["Male_Peasant", "Female_Peasant", "Male_Ranger", "Female_Ranger"]
BODIES = ["Superhero_Male_FullBody", "Superhero_Female_FullBody"]
HAIR = ["Hair_Long", "Hair_Buns", "Hair_SimpleParted", "Hair_Buzzed", "Hair_Beard"]
# picture a model names -> (file used instead, size): the light skins, and everything small
SKIN = {"T_Superhero_Male_Dark.png": "T_Superhero_Male_Ligh.png",
        "T_Superhero_Female_Dark_BaseColor.png": "T_Superhero_Female_Light_BaseColor.png"}
CHAR_SHEET = {"T_Peasant_BaseColor.png": 1024, "T_Ranger_BaseColor.png": 1024, "T_Eye_Brown.png": 64}

def slim(src_dir, name, out_dir):
    """Copies <name>.gltf + its .bin keeping only the base-colour pictures; returns the picture names it uses."""
    g = json.load(open(src_dir / (name + ".gltf"), encoding="utf-8"))
    keep = []                                  # texture indices still used (base colour only)
    for m in g.get("materials", []):
        for k in ("normalTexture", "occlusionTexture", "emissiveTexture"):
            m.pop(k, None)
        pbr = m.setdefault("pbrMetallicRoughness", {})
        pbr.pop("metallicRoughnessTexture", None)
        pbr["metallicFactor"] = 0.0
        pbr["roughnessFactor"] = 0.9
        bt = pbr.get("baseColorTexture")
        if bt is not None:
            if bt["index"] not in keep:
                keep.append(bt["index"])
            bt["index"] = keep.index(bt["index"])
    texs = [g["textures"][i] for i in keep]
    imgs = []
    for t in texs:
        im = g["images"][t["source"]]
        if im not in imgs:
            imgs.append(im)
        t["source"] = imgs.index(im)
    g["textures"], g["images"] = texs, imgs
    json.dump(g, open(out_dir / (name + ".gltf"), "w", encoding="utf-8"), separators=(",", ":"))
    for b in g["buffers"]:
        shutil.copyfile(src_dir / b["uri"], out_dir / b["uri"])
    return [im["uri"] for im in imgs]

def gull(src, out):
    """The kit's pigeon is purple; its colours sit in a small palette picture inside the file. That picture
    is taken out and its purples turned white / grey, so the bird reads as a gull (beak and feet keep theirs)."""
    import base64, colorsys, io
    g = json.load(open(src, encoding="utf-8"))
    img = g["images"][0]
    bv = g["bufferViews"][img.pop("bufferView")]
    img.pop("mimeType", None)
    raw = base64.b64decode(g["buffers"][bv["buffer"]]["uri"].split(",", 1)[1])
    im = Image.open(io.BytesIO(raw[bv.get("byteOffset", 0):bv.get("byteOffset", 0) + bv["byteLength"]])).convert("RGB")
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            h, sat, v = colorsys.rgb_to_hsv(*[c / 255 for c in px[x, y]])
            if 0.6 < h < 0.9:
                px[x, y] = tuple(int(c * 255) for c in colorsys.hsv_to_rgb(0.6, sat * 0.08, min(1.0, 0.35 + v * 0.75)))
    im.save(out / "Pigeon_palette.png")
    img["uri"] = "Pigeon_palette.png"
    json.dump(g, open(out / "Pigeon.gltf", "w", encoding="utf-8"), separators=(",", ":"))

def chars():
    out = OUT / "chars"
    out.mkdir(exist_ok=True)
    q = SRC / "quaternius"
    places = [(q / "modularcharacteroutfitsfantasy/Exports/glTF (Godot-Unreal)/Outfits", OUTFITS),
              (q / "universalbasecharacters/Base Characters/Godot - UE", BODIES),
              (q / "universalbasecharacters/Hairstyles/Rigged to Head Bone/glTF (Godot -Unreal)", HAIR)]
    n = 0
    for src, names in (places if PEOPLE else []):
        for name in names:
            for uri in slim(src, name, out):
                from_dir = q / "universalbasecharacters/Base Characters/Textures" if uri in SKIN else src
                size = CHAR_SHEET.get(uri, SHEET)
                im = Image.open(from_dir / SKIN.get(uri, uri)).convert("RGB").resize((size, size), Image.LANCZOS)
                if uri.startswith("T_Hair"):       # hair in light grey: the game tints it to each person's colour
                    im = ImageOps.autocontrast(ImageOps.grayscale(im), cutoff=1).point(lambda v: 110 + v * 145 // 255).convert("RGB")
                im.save(out / uri, optimize=True)
            n += 1
    shutil.copyfile(q / "animatedmonster/FBX/Bat.fbx", out / "Bat.fbx")
    for name in ("Frog", "Snake", "Spider"):       # Easy Enemy Pack (animated .fbx)
        shutil.copyfile(q / "easyenemy/FBX" / (name + ".fbx"), out / (name + ".fbx"))
    # Ultimate Monsters: the pigeon stands in for the giant gull (one file, picture inside)
    gull(q / "ultimatemonsters/Flying/glTF/Pigeon.gltf", out)
    pick = OUT / "pickups"                         # Kenney Platformer Kit: dropped hearts and coins
    (pick / "Textures").mkdir(parents=True, exist_ok=True)
    k = SRC / "kenney/platformer-kit/Models/GLB format"
    for name in ("heart", "coin-gold"):
        shutil.copyfile(k / (name + ".glb"), pick / (name + ".glb"))
    shutil.copyfile(k / "Textures/colormap.png", pick / "Textures/colormap.png")
    return n + 7

def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for n in PIRATE:
        shutil.copyfile(SRC / "quaternius/piratekit/glb" / (n + ".glb"), OUT / (n + ".glb"))
    for n in NATURE:
        shutil.copyfile(ROOT / "games/wolf_pack/models" / (n + ".glb"), OUT / (n + ".glb"))
    (OUT / "dungeon").mkdir(exist_ok=True)
    for n in DUNGEON:
        for ext in (".obj", ".mtl"):
            shutil.copyfile(SRC / "quaternius/modulardungeon/OBJ" / (n + ext), OUT / "dungeon" / (n + ext))
    src = SRC / "quaternius/fantasypropsmegakit/Exports/glTF"
    sheets = set()
    for n in PROPS:
        sheets.update(slim(src, n, OUT))
    for s in sorted(sheets):
        Image.open(src / s).convert("RGB").resize((SHEET, SHEET), Image.LANCZOS).save(OUT / s, optimize=True)
    people = chars()
    total = sum(f.stat().st_size for f in OUT.rglob("*") if f.is_file() and f.suffix != ".import")
    print(f"{len(PIRATE) + len(NATURE)} glb, {len(PROPS)} gltf, {len(DUNGEON)} obj, {len(sheets)} sheets, {people} people models -> {OUT} ({total / 2**20:.1f} MiB)")

if __name__ == "__main__":
    main()
