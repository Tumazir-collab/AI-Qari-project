"""Compose Glaxnimate-rendered expression frames into a review sheet."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
REVIEW = ROOT / "output" / "tumazir-mini"
FONT = ROOT / "fonts" / "Roboto-Regular.ttf"
BOLD = ROOT / "fonts" / "Roboto-Bold.ttf"
STATES = [("idle", "Ready to learn"), ("happy", "Happy"), ("excited", "Excited"),
          ("celebration", "Celebration"), ("sad", "A little sad"), ("encouraging", "Try together")]


def sheet(width, cell, gutter, filename):
    header, row_height = 125, cell + 48
    canvas = Image.new("RGB", (width, header + 2 * row_height + 45), "#EDF7F8")
    draw = ImageDraw.Draw(canvas)
    draw.text((gutter, 25), "Tumazir Mini", fill="#126B5B", font=ImageFont.truetype(str(BOLD), 34 if width > 700 else 27))
    draw.text((gutter, 73), "AI.QARI's little study companion", fill="#53645D", font=ImageFont.truetype(str(FONT), 18 if width > 700 else 14))
    for number, (state, label) in enumerate(STATES):
        column, row = number % 3, number // 3
        left = gutter + column * cell
        top = header + row * row_height
        image = Image.open(REVIEW / "frames" / (state + ".png")).convert("RGBA")
        image.thumbnail((cell, cell), Image.Resampling.LANCZOS)
        canvas.paste(image, (left + (cell - image.width) // 2, top), image)
        font = ImageFont.truetype(str(BOLD), 18 if width > 700 else 13)
        draw.text((left + cell / 2, top + cell + 13), label, fill="#203B35", font=font, anchor="mm")
    canvas.save(REVIEW / filename)


def showcase():
    # Sample the 30 fps source at 10 fps for the preview.
    directories = {state: sorted((REVIEW / "sequence" / state).glob("frame*.png"))
                   for state, _ in STATES}
    if not all(len(paths) >= 90 for paths in directories.values()):
        return
    palette = Image.open(REVIEW / "expression-sheet.png").convert("RGB").quantize(colors=256)
    frames = []
    single = []
    for frame_number in range(0, 90, 3):
        canvas = Image.new("RGB", (640, 590), "#EDF7F8")
        draw = ImageDraw.Draw(canvas)
        draw.text((20, 18), "Tumazir Mini", fill="#126B5B", font=ImageFont.truetype(str(BOLD), 28))
        draw.text((20, 58), "AI.QARI · Six little reactions", fill="#53645D", font=ImageFont.truetype(str(FONT), 15))
        for number, (state, label) in enumerate(STATES):
            left, top = 20 + (number % 3) * 200, 94 + (number // 3) * 244
            source = Image.open(directories[state][frame_number]).convert("RGBA")
            image = source.resize((200, 200), Image.Resampling.LANCZOS)
            canvas.paste(image, (left, top), image)
            draw.text((left + 100, top + 215), label, fill="#203B35", font=ImageFont.truetype(str(BOLD), 14), anchor="mm")
            if state == "celebration":
                individual = Image.new("RGB", (384, 384), "#EDF7F8")
                source = source.resize((384, 384), Image.Resampling.LANCZOS)
                individual.paste(source, (0, 0), source)
                single.append(individual.quantize(palette=palette, dither=Image.Dither.NONE))
        frames.append(canvas.quantize(palette=palette, dither=Image.Dither.NONE))
    for images, filename in ((frames, "showcase.gif"), (single, "celebration.gif")):
        images[0].save(REVIEW / filename, save_all=True, append_images=images[1:],
                       duration=100, loop=0, disposal=2, optimize=False)


if __name__ == "__main__":
    sheet(1024, 320, 32, "expression-sheet.png")
    sheet(390, 120, 15, "expression-sheet-phone.png")
    showcase()
    print("Rendered desktop and phone expression sheets from Glaxnimate frames.")
