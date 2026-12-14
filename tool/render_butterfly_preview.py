"""Build the review GIF and contact sheet from native Flutter-rendered frames."""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
REVIEW = ROOT / ".impeccable/review/butterfly-visitor"
FONT = ROOT / "fonts/Roboto-Bold.ttf"


def on_mint(source, size):
    source = source.convert("RGBA").resize((size, size), Image.Resampling.LANCZOS)
    canvas = Image.new("RGB", (size, size), "#EDF7F8")
    canvas.paste(source, (0, 0), source)
    return canvas


def main():
    poses = [(0, "Waiting"), (96, "Watching"), (138, "Tiny wave"), (210, "Back to learning")]
    sheet = Image.new("RGB", (1280, 365), "#EDF7F8")
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.truetype(str(FONT), 20)
    for index, (frame, label) in enumerate(poses):
        with Image.open(REVIEW / f"frames/frame-{frame:03}.png") as source:
            sheet.paste(on_mint(source, 320), (index * 320, 0))
        draw.text((index * 320 + 160, 332), label, fill="#203B35", font=font, anchor="mm")
    sheet.save(REVIEW / "timeline.png")
    palette = sheet.quantize(colors=256)
    frames = []
    for frame in range(0, 300, 2):
        with Image.open(REVIEW / f"frames/frame-{frame:03}.png") as source:
            frames.append(on_mint(source, 384).quantize(palette=palette, dither=Image.Dither.NONE))
    frames[0].save(REVIEW / "butterfly-visitor.gif", save_all=True,
                   append_images=frames[1:], duration=[70, 70, 60] * 50,
                   loop=0, disposal=2, optimize=False)
    print(f"Rendered {len(frames)} native frames into the ten-second GIF and timeline.")


if __name__ == "__main__":
    main()
