"""Export the Explore picture-book cutouts into the existing mobile image slots.

The editable SVG contains reusable ink drawings and a composition for every cutout.
Run with python tool/export_explore_storybook.py (PyMuPDF and Pillow).
"""
import argparse
import io
import json
from pathlib import Path
from xml.etree import ElementTree as ET

import fitz
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "tool/art/explore-storybook.svg"
NS = "{http://www.w3.org/2000/svg}"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Compare the bundled images to fresh renders.")
    args = parser.parse_args()
    ET.register_namespace("", "http://www.w3.org/2000/svg")
    ET.register_namespace("xlink", "http://www.w3.org/1999/xlink")
    source = ET.parse(SOURCE).getroot()
    drawings = ET.tostring(source.find(f"{NS}defs"), encoding="unicode")
    groups = source.findall(f"{NS}g")
    folder = ROOT / "assets/explore"
    if args.check:
        expected = {p.stem for p in folder.glob("explore-*.png")} | {p.stem for p in (folder / "duas").glob("*.webp")}
        if expected != {group.attrib["id"] for group in groups}:
            raise ValueError("Explore image catalog differs from the editable illustrations")
    for group in groups:
        name = group.attrib["id"]
        feature = name.startswith("explore-")
        width = 768 if feature else 384
        contents = ET.tostring(group, encoding="unicode")
        svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 160 144" width="160" height="144">{drawings}{contents}</svg>'
        with fitz.open(stream=svg.encode(), filetype="svg") as doc:
            pix = doc[0].get_pixmap(matrix=fitz.Matrix(width / 80, width / 80), alpha=True)
            image = Image.open(io.BytesIO(pix.tobytes("png"))).convert("RGBA")
        image = image.resize((width, round(width * .9)), Image.Resampling.LANCZOS)
        thumb = image.resize((40, 36))
        pixels = [thumb.getpixel((x, y)) for y in range(thumb.height) for x in range(thumb.width)]
        silhouette = sum(a > 128 for _, _, _, a in pixels)
        ink = sum(a > 128 and min(r, g, b) < 168 for r, g, b, a in pixels)
        if not (.30 < silhouette / len(pixels) < .80 and ink / len(pixels) > .02):
            raise ValueError(f"{name}: missing illustration or foreground ink in SVG render")
        path = folder / f"{name}.png" if feature else folder / "duas" / f"{name}.webp"
        if args.check:
            with Image.open(path) as bundled:
                if bundled.size != image.size or bundled.convert("RGBa").tobytes() != image.convert("RGBa").tobytes():
                    raise ValueError(f"{name}: bundled artwork differs from its editable source")
        elif feature:
            image.save(path, optimize=True)
        else:
            image.save(path, lossless=True, method=6)
            path.with_suffix(".webp.json").write_text(json.dumps({
                "source": "tool/art/explore-storybook.svg",
                "illustration": name,
            }, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
