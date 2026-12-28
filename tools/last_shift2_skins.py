"""Last Shift 3D: the base characters' own pictures (skin, eyes, hair) shrunk into games/last_shift2/people/tex/,
and an .import file beside every picture of the game (smaller mip levels made, transparent pixels left
alone: the alpha of a clothes sheet is its bump map, not see-through).
    python tools/last_shift2_skins.py [library folder]
Pictures: Quaternius, Universal Base Characters (CC0), from the owner's 3D library."""
import sys
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "games" / "last_shift2"
LIB = Path(sys.argv[1] if len(sys.argv) > 1 else "D:/dev/3d") / "quaternius" / "universalbasecharacters" / "Base Characters" / "Textures"
N = "Normals Unity - Godot/"
WANT = {"skin_f": ("T_Superhero_Female_Light_BaseColor", 1024, 88), "skin_m": ("T_Superhero_Male_Ligh", 1024, 84),
        "skin_f_n": (N + "T_Superhero_Female_Normal", 1024, 84), "skin_m_n": (N + "T_Superhero_Male_Normal", 512, 84),
        "eye": ("T_Eye_Brown", 256, 92), "hair1": ("T_Hair_1_BaseColor", 512, 86), "hair2": ("T_Hair_2_BaseColor", 512, 86),
        "hair1_n": (N + "T_Hair_1_Normal", 512, 84), "hair2_n": (N + "T_Hair_2_Normal", 512, 84)}
IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://{path}"

[params]

compress/mode=1
compress/high_quality=false
compress/lossy_quality={q}
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/normal_map=2
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/channel_remap/red=0
process/channel_remap/green=1
process/channel_remap/blue=2
process/channel_remap/alpha=3
process/fix_alpha_border={fix}
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
"""


def main() -> None:
    tex = OUT / "people" / "tex"
    tex.mkdir(parents=True, exist_ok=True)
    for name, (src, px, q) in WANT.items():
        im = Image.open(LIB / (src + ".png")).convert("RGB")
        if im.width > px:
            im = im.resize((px, px), Image.LANCZOS)
        im.save(tex / (name + ".webp"), quality=q, method=4)
    n = 0
    for f in sorted(OUT.rglob("*.webp")):
        side = f.with_name(f.name + ".import")
        if side.exists() or "review" in f.parts:
            continue
        rel = f.relative_to(ROOT).as_posix()
        if "/art/" in rel:
            continue                      # flat pictures of the menus: Godot's own settings
        side.write_text(IMPORT.format(path=rel, q=0.88 if "/people/" in rel else 0.85, fix="true" if f.stem == "leaves" else "false"), encoding="utf-8", newline="\n")
        n += 1
    print("pictures", {f.name: f.stat().st_size // 1024 for f in sorted(tex.glob("*.webp"))}, "import files", n)


if __name__ == "__main__":
    main()
