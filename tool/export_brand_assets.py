"""Export platform-size renditions of the supplied emblem's cleaned master.

Only resamples existing artwork; does not redraw or alter the brand design.
Run: python tool/export_brand_assets.py
"""
from pathlib import Path
import hashlib
import json
import io
import os
import tempfile
from PIL import Image, ImageDraw, ImageOps

ROOT = Path(__file__).resolve().parents[1]
MASTER = ROOT / "assets/images/qari-mint-master.png"
master = Image.open(MASTER).convert("RGBA")
# Crop just inside the antialiased disk to remove the mint surround.
assert master.size == (1254, 1254)
master = master.crop((84, 84, 1170, 1170))
disk = Image.new("L", master.size)
ImageDraw.Draw(disk).ellipse((0, 0, master.width - 1, master.height - 1), fill=255)
master.putalpha(disk)
BACKGROUND = (237, 247, 248, 255)
exports = {}


def save_image(image, path, **options):
    """Publish each export atomically, so readers never see a partial icon."""
    assert path.resolve().is_relative_to(ROOT.resolve())
    data = io.BytesIO()
    image.save(data, format="ICO" if path.suffix == ".ico" else "PNG", **options)
    with tempfile.NamedTemporaryFile(dir=path.parent, suffix=".tmp", delete=False) as pending:
        pending.write(data.getvalue())
        temporary = Path(pending.name)
    try:
        os.replace(temporary, path)
    finally:
        temporary.unlink(missing_ok=True)


def rendition(size, coverage=.9, opaque=True):
    canvas = Image.new("RGBA", (size, size), BACKGROUND if opaque else (0, 0, 0, 0))
    edge = round(size * coverage)
    mark = ImageOps.contain(master, (edge, edge), Image.Resampling.LANCZOS)
    canvas.alpha_composite(mark, ((size - mark.width) // 2, (size - mark.height) // 2))
    return canvas.convert("RGB") if opaque else canvas


def export(relative, size, coverage=.9, opaque=True):
    # Equivalent iOS size/scale pairs share a filename.
    if relative in exports:
        assert exports[relative]["size"] == [size, size]
        return
    path = ROOT / relative
    path.parent.mkdir(parents=True, exist_ok=True)
    image = rendition(size, coverage, opaque)
    save_image(image, path, optimize=True)
    exports[relative] = {
        "size": [size, size],
        "mode": image.mode,
        "emblem_coverage": coverage,
        "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
    }


export("assets/images/qari-mint-mark.png", 256, .96, False)
export("assets/images/splash-mint-mark.png", 512, .96, False)
for density, size, foreground in [
    ("mdpi", 48, 108), ("hdpi", 72, 162), ("xhdpi", 96, 216),
    ("xxhdpi", 144, 324), ("xxxhdpi", 192, 432),
]:
    export(f"android/app/src/main/res/mipmap-{density}/ic_launcher.png", size, opaque=False)
    # Adaptive icons crop the outer third.
    export(f"android/app/src/main/res/mipmap-{density}/ic_launcher_foreground.png", foreground, .6, False)
export("android/app/src/main/res/drawable-nodpi/launch_mark.png", 192, .85, False)
export("android/app/src/main/res/drawable-nodpi/launch_emblem_padded.png", 864, .50, False)
export("web/favicon.png", 32, .96)
for size in [192, 512]:
    for suffix in ["", "-maskable"]:
        export(f"web/icons/Icon{suffix}-{size}.png", size)
for platform in ["ios", "macos"]:
    folder = ROOT / platform / "Runner/Assets.xcassets/AppIcon.appiconset"
    for spec in json.loads((folder / "Contents.json").read_text())["images"]:
        if "filename" in spec:
            size = round(float(spec["size"].split("x")[0]) * float(spec.get("scale", "1x")[:-1]))
            export((folder / spec["filename"]).relative_to(ROOT).as_posix(), size)
for scale in [1, 2, 3]:
    suffix = "" if scale == 1 else f"@{scale}x"
    export(f"ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage{suffix}.png", 168 * scale, .85, False)
icon = ROOT / "windows/runner/resources/app_icon.ico"
save_image(rendition(256), icon,
    sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
exports[icon.relative_to(ROOT).as_posix()] = {
    "sizes": sorted(Image.open(icon).ico.sizes()),
    "sha256": hashlib.sha256(icon.read_bytes()).hexdigest(),
}
for relative, spec in exports.items():
    if "size" in spec:
        image = Image.open(ROOT / relative)
        assert list(image.size) == spec["size"]
        assert image.mode == spec["mode"], relative
report = ROOT / "docs/evidence/mint-brand-assets.json"
report.parent.mkdir(parents=True, exist_ok=True)
report.write_text(json.dumps({"master": MASTER.relative_to(ROOT).as_posix(),
    "master_sha256": hashlib.sha256(MASTER.read_bytes()).hexdigest(),
    "exports": exports}, indent=2) + "\n", encoding="utf-8")
print(f"Verified {len(exports)} brand asset exports.")
