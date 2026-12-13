"""Copies the 3D models Hesperia uses out of the owner's kit folder (D:/dev/3d, all Quaternius CC0) into
games/hesperia/models, made small for a game pack:
- Pirate Kit: the single-file .glb as it is (vertex colours, no textures);
- Fantasy Props MegaKit: .gltf + .bin with only the base-colour sheets, shrunk to 512 px and shared by
  every prop (the kit's 2048 px normal / roughness sheets are left out);
- Modular Dungeon: .obj + .mtl as they are (flat colours, no textures), into models/dungeon/;
- trees and a bush: copied from games/wolf_pack/models (Ultimate Nature, already in the repo).
Run:  python tools/hesperia_models.py [D:/dev/3d]      then  python tools/hub.py sync  (imports them)."""
import json, os, shutil, sys
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = Path(sys.argv[1] if len(sys.argv) > 1 else "D:/dev/3d")
OUT = ROOT / "games/hesperia/models"
PIRATE = ["Environment_PalmTree_1", "Environment_PalmTree_2", "Environment_PalmTree_3", "Environment_Rock_1",
          "Environment_Rock_2", "Environment_Rock_3", "Environment_Rock_4", "Environment_Rock_5", "Environment_Cliff1",
          "Environment_Cliff3", "Environment_Dock_Pole", "Ship_Small", "Prop_Chest_Closed", "Prop_Barrel",
          "Prop_Anchor", "Prop_Bucket_Fishes"]
PROPS = ["Crate_Wooden", "Vase_2", "Vase_4", "Table_Large", "Bench", "Bed_Twin1", "Shelf_Simple", "Stall_Empty",
         "Barrel", "Cauldron", "Bookcase_2", "Stool"]
DUNGEON = ["Wall_Modular", "Floor_Modular", "Column", "Column2", "Torch", "Woodfire", "Arch", "Arch_Door", "Arch_bars",
           "Chest", "Chest_Gold", "Brick", "Skull", "Cobweb", "Banner_wall", "Pedestal", "Trap_spikes", "Barrel", "Crate",
           "Vase", "Statue_Horse", "Decorative_Wall", "Coin_Pile", "Bag_Coins"]
NATURE = ["CommonTree_1", "CommonTree_2", "Bush_1"]
SHEET = 512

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
        g = json.load(open(src / (n + ".gltf"), encoding="utf-8"))
        keep = []                                  # texture indices still used (base colour only)
        for m in g.get("materials", []):
            for k in ("normalTexture", "occlusionTexture", "emissiveTexture"):
                m.pop(k, None)
            pbr = m.get("pbrMetallicRoughness", {})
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
        for im in imgs:
            sheets.add(im["uri"])
        json.dump(g, open(OUT / (n + ".gltf"), "w", encoding="utf-8"), separators=(",", ":"))
        for b in g["buffers"]:
            shutil.copyfile(src / b["uri"], OUT / b["uri"])
    for s in sorted(sheets):
        Image.open(src / s).convert("RGB").resize((SHEET, SHEET), Image.LANCZOS).save(OUT / s, optimize=True)
    total = sum(f.stat().st_size for f in OUT.rglob("*") if f.is_file() and f.suffix != ".import")
    print(f"{len(PIRATE) + len(NATURE)} glb, {len(PROPS)} gltf, {len(DUNGEON)} obj, {len(sheets)} sheets -> {OUT} ({total / 2**20:.1f} MiB)")

if __name__ == "__main__":
    main()
