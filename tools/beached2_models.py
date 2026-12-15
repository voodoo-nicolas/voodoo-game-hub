"""Beached 2: copies the 3D models the game uses from the owner's library (D:/dev/3d) into
games/beached2/models/<kit>/ (reproducible; run again after changing the lists).

  python tools/beached2_models.py [library folder]

Kits (all CC0, proofs in media/licenses/models/):
  ksurv  Kenney Survival Kit        kpir  Kenney Pirate Kit       knat  Kenney Nature Kit
  qpir   Quaternius Pirate Kit      chars Quaternius Universal Base Characters + Modular Character
                                          Outfits (Fantasy) + hairstyles
Character textures are 2K-4K in the library: base colour is shrunk to 1024 px, normal / roughness maps
are dropped (the game shades them softly anyway), so the pack stays small.
The animations come from tools/beached2_anims.gd (Universal Animation Library 1 + 2).
"""
import glob
import json
import os
import shutil
import sys

from PIL import Image

LIB = sys.argv[1] if len(sys.argv) > 1 else "D:/dev/3d"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "games", "beached2", "models")

KSURV = """barrel barrel-open bedroll bedroll-frame bottle bottle-large box box-large box-large-open box-open bucket
campfire-pit campfire-stand campfire-fishing-stand chest fence fish fish-large floor-hole floor-old resource-planks
resource-stone resource-stone-large resource-wood rock-a rock-b rock-c rock-sand-a rock-sand-b rock-sand-c rock-flat
signpost structure structure-canvas structure-roof structure-floor tent tent-canvas tent-canvas-half tool-axe
tool-hammer tool-shovel tool-hoe tool-pickaxe tree-log tree-log-small tree-trunk workbench workbench-grind metal-panel
patch-grass grass grass-large""".split()
KPIR = """boat-row-small boat-row-large crate flag flag-high mast palm-bend palm-detailed-bend palm-detailed-straight
palm-straight platform-planks platform ship-wreck ship-ghost structure-platform structure-platform-small structure-roof
tool-paddle tower-watch tower-complete-small rocks-a rocks-b rocks-c rocks-sand-a rocks-sand-b rocks-sand-c
patch-sand-foliage patch-sand grass-plant grass chest bottle barrel""".split()
KNAT = """canoe canoe_paddle cliff_cave_rock cliff_large_rock cliff_block_rock cliff_rock cliff_top_rock
cliff_blockSlope_rock cliff_corner_rock campfire_stones campfire_logs crops_bambooStageA crops_bambooStageB
crops_dirtDoubleRow crops_leafsStageA crops_leafsStageB crops_cornStageA crops_cornStageB crops_cornStageC
crops_cornStageD crop_melon crop_pumpkin plant_bush plant_bushLarge plant_bushDetailed plant_bushSmall
plant_flatTall plant_flatShort grass_leafs grass_leafsLarge flower_redA flower_yellowA flower_purpleA log log_stack
stump_round stump_old stump_roundDetailed pot_large pot_small rock_smallA rock_smallB rock_smallC rock_smallFlatA
stone_smallA stone_smallB stone_smallC stone_tallA stone_tallB stone_tallC stone_largeA stone_largeB stone_largeC
statue_head statue_obelisk statue_ring lily_large bed tent_smallOpen sign tree_palm tree_palmBend tree_palmShort
tree_palmTall tree_palmDetailedShort tree_palmDetailedTall rock_largeA rock_largeB rock_largeC rock_tallA rock_tallB""".split()
QPIR = """Environment_PalmTree_1 Environment_PalmTree_2 Environment_PalmTree_3 Environment_Rock_1 Environment_Rock_2
Environment_Rock_3 Environment_Rock_4 Environment_Rock_5 Environment_Cliff1 Environment_Cliff2 Environment_Cliff3
Environment_Cliff4 Environment_LargeBones Environment_Skulls Environment_Dock_Broken Prop_Barrel Prop_Bottle_1
Prop_Bucket_Fishes Prop_Chest_Closed Prop_Fish_Mackerel Prop_Fish_Tuna Prop_Skull Characters_Shark
Characters_Skeleton Ship_Small Prop_Anchor""".split()

CHAR_BASE = "quaternius/universalbasecharacters/Base Characters/Godot - UE"
CHAR_HAIR = "quaternius/universalbasecharacters/Hairstyles/Rigged to Head Bone/glTF (Godot -Unreal)"
CHAR_OUTFIT = "quaternius/modularcharacteroutfitsfantasy/Exports/glTF (Godot-Unreal)/Outfits"
CHARS = [(CHAR_BASE, "Superhero_Female_FullBody"), (CHAR_BASE, "Superhero_Male_FullBody"),
         (CHAR_OUTFIT, "Female_Peasant"), (CHAR_OUTFIT, "Male_Peasant"), (CHAR_OUTFIT, "Female_Ranger"),
         (CHAR_OUTFIT, "Male_Ranger"),
         (CHAR_HAIR, "Hair_Long"), (CHAR_HAIR, "Hair_Buns"), (CHAR_HAIR, "Hair_Buzzed"),
         (CHAR_HAIR, "Hair_BuzzedFemale"), (CHAR_HAIR, "Hair_SimpleParted"), (CHAR_HAIR, "Hair_Beard")]
TEX_MAX = 1024

# Quaternius Survival Pack (added 2026-12-13): raft, radio, cooking pots, backpack.
# Quaternius Ultimate Animated Character Pack: the cartoon castaways (one self-contained file each, 17 clips).
TOON = "Casual_Male Casual2_Male Casual3_Male Casual_Female Casual2_Female Casual3_Female Pirate_Male".split()

QSURV = "Raft Raft_Paddle Radio Pot Pot_Small Pan Backpack Compass_Open Knife".split()


def copy_glbs(kit, folder, names, texture_dir=None, ext=".glb"):
    dst = os.path.join(OUT, kit)
    os.makedirs(dst, exist_ok=True)
    missing = []
    for n in names:
        hits = glob.glob(os.path.join(LIB, folder, "**", n + ext), recursive=True)
        hits = [h for h in hits if "Isometric" not in h and "Side" not in h]
        if not hits:
            missing.append(n)
            continue
        shutil.copyfile(hits[0], os.path.join(dst, n + ext))
    if texture_dir:
        src = os.path.join(LIB, folder, texture_dir)
        os.makedirs(os.path.join(dst, "Textures"), exist_ok=True)
        for f in os.listdir(src):
            shutil.copyfile(os.path.join(src, f), os.path.join(dst, "Textures", f))
    print(f"{kit}: {len(names) - len(missing)} models" + (f", MISSING {missing}" if missing else ""))


def copy_char(folder, name):
    """A .gltf + .bin + pictures: keeps only the base-colour maps (shrunk), drops the rest."""
    dst = os.path.join(OUT, "chars")
    os.makedirs(dst, exist_ok=True)
    src = os.path.join(LIB, folder)
    j = json.load(open(os.path.join(src, name + ".gltf"), encoding="utf-8"))
    for b in j["buffers"]:
        shutil.copyfile(os.path.join(src, b["uri"]), os.path.join(dst, b["uri"]))
    keep_tex = set()
    for m in j.get("materials", []):
        m.pop("normalTexture", None)
        m.pop("occlusionTexture", None)
        pbr = m.setdefault("pbrMetallicRoughness", {})
        pbr.pop("metallicRoughnessTexture", None)
        pbr["metallicFactor"] = 0.0
        pbr["roughnessFactor"] = 0.85
        if "baseColorTexture" in pbr:
            keep_tex.add(pbr["baseColorTexture"]["index"])
    keep_img = {j["textures"][t]["source"] for t in keep_tex}
    blank = os.path.join(dst, "blank.png")
    if not os.path.exists(blank):
        Image.new("RGB", (4, 4), (128, 128, 128)).save(blank)
    for i, im in enumerate(j.get("images", [])):
        if i not in keep_img:
            im["uri"] = "blank.png"
            continue
        uri = im["uri"]
        out = os.path.join(dst, uri)
        pic = Image.open(os.path.join(src, uri))
        if max(pic.size) > TEX_MAX:
            k = TEX_MAX / max(pic.size)
            pic = pic.resize((int(pic.width * k), int(pic.height * k)), Image.LANCZOS)
        pic.save(out, optimize=True)
    json.dump(j, open(os.path.join(dst, name + ".gltf"), "w", encoding="utf-8"))


def main():
    copy_glbs("ksurv", "kenney/survival-kit/Models/GLB format", KSURV, "Textures")
    copy_glbs("kpir", "kenney/pirate-kit/Models/GLB format", KPIR, "Textures")
    copy_glbs("knat", "kenney/nature-kit/Models", KNAT)
    copy_glbs("qpir", "quaternius/piratekit/glb", QPIR)
    copy_glbs("qsurv", "quaternius/survival/FBX", QSURV, ext=".fbx")      # FBX only: Godot imports it as it is
    copy_glbs("qships", "quaternius/ships/FBX", ["Lifeboat"], ext=".fbx")
    copy_glbs("toon", "quaternius/ultimateanimatedcharacter/glTF", TOON, ext=".gltf")
    copy_glbs("qfish", "quaternius/animatedfish/FBX", ["Dolphin"], ext=".fbx")
    copy_glbs("kwater", "kenney/watercraft-kit/Models/GLB format", ["buoy", "buoy-flag"], "Textures")
    for folder, name in CHARS:
        copy_char(folder, name)
    print("chars:", len(CHARS), "files")
    total = sum(os.path.getsize(os.path.join(r, f)) for r, _, fs in os.walk(OUT) for f in fs if not f.endswith(".import"))
    print("total %.1f MB" % (total / 1e6))


if __name__ == "__main__":
    main()
