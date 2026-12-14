"""Author the original Tumazir Mini vector rig and six Lottie reactions.

Standard-library only. Export through Glaxnimate using --glaxnimate to also
produce editable .rawr projects. No fonts, external images, or online assets.
"""

from __future__ import annotations

import argparse
import copy
import json
import os
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "animations" / "tumazir_mini"
REVIEW = ROOT / "output" / "tumazir-mini"
FPS, END = 30, 90
COLORS = {
    "emerald": "#126B5B", "dark": "#0B4E42", "light": "#328F7B",
    "mint": "#EDF7F8", "fold": "#D3E9EA", "ink": "#203B35",
    "gold": "#D9A441", "gold_light": "#FFE4A0", "skin": "#F6BF96",
    "skin_light": "#FFD5B4", "skin_shadow": "#EAA77F",
    "coral": "#EE8B83", "white": "#FFFFFF", "mouth": "#703F43",
}
STATES = {
    "idle": ("Ready to learn", "A soft breath, blink and attentive tilt.", True),
    "happy": ("Happy", "A warm smile and a little appreciative nod.", True),
    "excited": ("Excited", "Bright eyes, lifted hands and two eager little bounces.", False),
    "celebration": ("Celebration", "A small hop, raised hands and golden starlets.", False),
    "sad": ("A little sad", "A brief gentle droop, without tears or blame.", False),
    "encouraging": ("Try together", "A wink, friendly wave and reassuring nod.", False),
}


def rgb(value):
    value = COLORS.get(value, value).lstrip("#")
    return [int(value[i:i + 2], 16) / 255 for i in (0, 2, 4)] + [1]


def fixed(value):
    return {"a": 0, "k": value}


def keyed(points):
    frames = []
    for n, (time, value) in enumerate(points):
        start = value if isinstance(value, list) else [value]
        frame = {"t": time, "s": start}
        if n < len(points) - 1:
            following = points[n + 1][1]
            frame.update({"e": following if isinstance(following, list) else [following],
                          "i": {"x": [0.65], "y": [1]},
                          "o": {"x": [0.35], "y": [0]}})
        frames.append(frame)
    return {"a": 1, "k": frames}


def transform(position=(0, 0), anchor=(0, 0), rotation=0, scale=(100, 100), opacity=100):
    return {"o": fixed(opacity), "r": rotation if isinstance(rotation, dict) else fixed(rotation),
            "p": position if isinstance(position, dict) else fixed(list(position)),
            "a": fixed(list(anchor)),
            "s": scale if isinstance(scale, dict) else fixed(list(scale))}


def path(points, incoming=None, outgoing=None, closed=True, name="Contour"):
    count = len(points)
    return {"ty": "sh", "nm": name, "ks": fixed({"v": points,
        "i": incoming or [[0, 0] for _ in range(count)],
        "o": outgoing or [[0, 0] for _ in range(count)], "c": closed})}


def ellipse(size, position=(0, 0), name="Ellipse"):
    return {"ty": "el", "nm": name, "p": fixed(list(position)), "s": fixed(list(size)), "d": 1}


def rect(size, position=(0, 0), radius=0, name="Rectangle"):
    return {"ty": "rc", "nm": name, "p": fixed(list(position)), "s": fixed(list(size)), "r": fixed(radius), "d": 1}


def group(name, shape, fill=None, stroke=None, width=3, position=(0, 0), rotation=0, scale=(100, 100), opacity=100):
    items = shape if isinstance(shape, list) else [shape]
    items = copy.deepcopy(items)
    if fill:
        items.append({"ty": "fl", "nm": name + " colour", "c": fixed(rgb(fill)), "o": fixed(100), "r": 1})
    if stroke:
        items.append({"ty": "st", "nm": name + " outline", "c": fixed(rgb(stroke)), "o": fixed(100),
                      "w": fixed(width), "lc": 2, "lj": 2, "ml": 4})
    items.append({"ty": "tr", "nm": name + " pivot", **transform(position=position, rotation=rotation, scale=scale, opacity=opacity)})
    return {"ty": "gr", "nm": name, "it": items}


def curve(points, handles, name="Curve"):
    return path(points, incoming=[h[0] for h in handles], outgoing=[h[1] for h in handles], closed=False, name=name)


def shaded(name, shape, start, end, stops, **style):
    """Fill the existing vector paths with light falling from the upper left."""
    result = group(name, shape, fill=stops[0][1], **style)
    fill = next(item for item in result["it"] if item["ty"] == "fl")
    values = [value for offset, color in stops for value in (offset, *rgb(color)[:3])]
    fill.clear()
    fill.update(ty="gf", nm=name + " shading", t=1, r=1, o=fixed(100),
                s=fixed(list(start)), e=fixed(list(end)), g={"p": len(stops), "k": fixed(values)})
    return result


class Scene:
    def __init__(self, state):
        self.state = state
        self.layers = []
        self.next_index = 1

    def add(self, name, shapes=None, parent=None, **properties):
        index = self.next_index
        self.next_index += 1
        layer = {"ddd": 0, "ind": index, "ty": 3 if shapes is None else 4, "nm": name,
                 "sr": 1, "ks": transform(**properties), "ip": 0, "op": END,
                 "st": 0, "bm": 0, "ao": 0}
        # Lottie layer transforms need 3D vectors, even in 2D compositions.
        for key, third in (("p", 0), ("a", 0), ("s", 100)):
            prop = layer["ks"][key]
            if prop["a"] == 0:
                prop["k"] = list(prop["k"]) + [third]
            else:
                for frame in prop["k"]:
                    for field in ("s", "e"):
                        if field in frame:
                            frame[field] = list(frame[field]) + [third]
        if parent is not None:
            layer["parent"] = parent
        if shapes is not None:
            # Lottie stores shape groups front-to-back.
            layer["shapes"] = list(reversed(shapes))
        self.layers.append(layer)
        return index

    def export(self):
        return {"v": "5.7.4", "fr": FPS, "ip": 0, "op": END, "w": 512, "h": 512,
                "nm": "AI.QARI / Tumazir Mini / " + self.state, "ddd": 0,
                "assets": [], "layers": list(reversed(self.layers)),
                "markers": [{"tm": 0, "cm": self.state, "dr": END}]}


def make_scene(state):
    s = Scene(state)
    root_pos = keyed([(0, [256, 434]), (22, [256, 431]), (48, [256, 434]), (70, [256, 431]), (90, [256, 434])])
    root_rotation = fixed(0)
    if state == "excited":
        root_pos = keyed([(0, [256, 434]), (16, [256, 424]), (28, [256, 434]), (42, [256, 420]), (55, [256, 434]), (90, [256, 434])])
        root_rotation = keyed([(0, 0), (16, -3), (28, 2), (42, -2), (60, 0), (90, 0)])
    elif state == "celebration":
        root_pos = keyed([(0, [256, 434]), (10, [256, 440]), (24, [256, 409]), (38, [256, 434]), (49, [256, 427]), (60, [256, 434]), (90, [256, 434])])
        root_rotation = keyed([(0, 0), (24, -5), (38, 3), (60, 0), (90, 0)])
    elif state == "sad":
        root_pos = keyed([(0, [256, 434]), (25, [256, 438]), (65, [256, 437]), (90, [256, 434])])
    s.add("Ground / soft contact", [
        group("Falloff", ellipse((154, 16)), fill="dark", opacity=7),
        group("Contact", ellipse((104, 9), (3, -1)), fill="dark", opacity=14),
    ], position=(256, 443))
    root = s.add("Rig / whole character", position=root_pos, rotation=root_rotation)
    s.add("Feet / little emerald slippers", [group("Left slipper", ellipse((40, 23), (-24, -2)), fill="dark"),
                                             group("Right slipper", ellipse((40, 23), (24, -2)), fill="dark")], parent=root)
    dress = path([[-48, -155], [48, -155], [65, -37], [53, -10], [-53, -10], [-65, -37]],
                 [[0, 0], [-25, -9], [0, -33], [12, 0], [24, 0], [-6, 16]],
                 [[25, -9], [7, 20], [0, 16], [-24, 0], [-12, 0], [0, -33]])
    s.add("Dress / mint tunic", [shaded("Tunic", dress, (-58, -100), (66, -30),
        [(0,"#BADDD7"), (.29,"#EEF9F3"), (.54,"#F9FBEE"), (.79,"#D9EAE0"), (1,"#A8CAC0")],
        stroke="#87B6AD", width=2.5),
        group("Left fabric fold", curve([[-35, -107], [-42, -35]], [([0, 0], [-1, 35]), ([0, -20], [0, 0])]), stroke="fold", width=5),
        group("Right fabric fold", curve([[34, -109], [41, -32]], [([0, 0], [0, 30]), ([0, -25], [0, 0])]), stroke="fold", width=4),
        group("Hem seam", curve([[-51, -23], [51, -23]], [([0, 0], [30, 4]), ([-30, 4], [0, 0])]), stroke="#A8C9BD", width=3),
        group("Woven hem", curve([[-51, -18], [49, -18]], [([0, 0], [27, 4]), ([-27, 4], [0, 0])]), stroke="#FFF1BF", width=2)], parent=root)

    arm_rigs = {}
    for side in (-1, 1):
        name = "Left" if side == -1 else "Right"
        rest = 13 * side * -1
        angle = fixed(rest)
        if state in ("excited", "celebration"):
            peak = (-100 if state == "excited" else -145) * side
            angle = keyed([(0, rest), (18, peak), (34, peak + 12 * side), (48, peak - 8 * side), (66, rest), (90, rest)])
        elif state == "happy":
            angle = keyed([(0, rest), (24, -30 * side), (52, -30 * side), (90, rest)])
        elif state == "encouraging" and side == 1:
            angle = keyed([(0, rest), (20, -134), (32, -118), (44, -145), (56, -119), (72, rest), (90, rest)])
        elif state == "listening" and side == 1:
            angle = keyed([(0,-125),(22,-144),(56,-139),(76,-127),(90,-125)])
        elif state == "thinking" and side == -1:
            angle = keyed([(0,23),(30,37),(65,37),(90,23)])
        elif state == "greeting" and side == 1:
            angle = keyed([(0,-13),(20,-109),(37,-141),(52,-108),(66,-138),(90,-13)])
        sleeve = path([[-17, -5], [17, -5], [17, 53], [11, 61], [-11, 61], [-17, 53]],
                      [[0, 0], [-8, -7], [0, -12], [6, 0], [6, 0], [-5, 6]],
                      [[8, -7], [0, 12], [0, 6], [-6, 0], [-6, 0], [0, -12]])
        arm_rigs[side] = s.add(name + " arm / shoulder pivot", [shaded(name + " sleeve", sleeve, (-16,-3), (18,52),
                [(0,"#F7F9EA"),(.52,"#E2F1E6"),(1,"#ABC9BE")], stroke="#A0C7BF",width=2),
                group(name + " cuff", rect((30, 9), (0, 51), 4), fill="#8FBDB0"),
                group(name + " cuff piping", rect((29, 3), (0, 49), 1), fill="#ECD499"),
                shaded(name + " palm", ellipse((26, 30), (0, 70)), (-6,56), (8,86),
                       [(0,"skin_light"),(.6,"skin"),(1,"skin_shadow")], stroke="skin_shadow", width=2),
                group(name + " thumb", ellipse((12, 19), (-12 * side, 65)), fill="skin"),
                group(name + " palm fold", curve([[-7*side,66],[-3*side,73]],
                      [([0,0],[3*side,2]),([0,-2],[0,0])]),stroke="#CF9579",width=1.8),
                group(name + " fingers", curve([[8*side,74],[7*side,79]],
                      [([0,0],[0,2]),([0,-2],[0,0])]),stroke="#D9A184",width=1.8)],
              parent=root, position=(58 * side, -142), rotation=angle)

    s.add("Book / little Qaida", [group("Book pages", rect((70, 81), (2, 2), 8), fill="gold_light"),
         shaded("Book cover", rect((70, 80), (-3, -3), 8), (-33,-40), (30,35),
                [(0,"#399983"),(.42,"#186E60"),(1,"#084E45")], stroke="dark", width=3),
         group("Book spine", rect((6, 73), (-29, -3), 2), fill="light"),
         group("Book inset", rect((45, 55), (0, -4), 4), stroke="gold", width=2),
         group("Book emblem", path([[0, -14], [8, -4], [0, 6], [-8, -4]]), fill="gold"),
         group("Bookmark", path([[13, -40], [23, -40], [23, -13], [18, -18], [13, -13]]), fill="coral")],
          parent=arm_rigs[-1], position=(25, 62), rotation=-8)
    s.add("Left hand / book grip", [group("Book-holding palm", ellipse((20, 26), (0, 72)), fill="skin"),
         group("Book-holding thumb", ellipse((12, 20), (12, 69)), fill="skin_light")], parent=arm_rigs[-1])

    head_rotation = keyed([(0, -2), (28, 2), (58, -2), (90, -2)])
    head_pos = fixed([0, -254])
    if state == "happy":
        head_rotation = keyed([(0, -2), (18, 3), (30, 0), (43, 3), (60, -2), (90, -2)])
    elif state == "sad":
        head_rotation = keyed([(0, 0), (23, 7), (62, 7), (90, 0)])
        head_pos = keyed([(0, [0, -254]), (26, [0, -249]), (65, [0, -249]), (90, [0, -254])])
    elif state == "encouraging":
        head_rotation = keyed([(0, -2), (21, -8), (40, 2), (62, -5), (90, -2)])
    elif state == "listening":
        head_rotation = keyed([(0,5),(26,12),(58,9),(90,5)])
    elif state == "thinking":
        head_rotation = keyed([(0,-3),(24,-9),(64,-7),(90,-3)])
    elif state == "greeting":
        head_rotation = keyed([(0,0),(17,-6),(41,4),(65,-3),(90,0)])
    head = s.add("Rig / head and scarf", parent=root, position=head_pos, rotation=head_rotation)
    scarf = path([[0, -106], [86, -69], [91, 25], [102, 107], [0, 125], [-103, 107], [-91, 22], [-85, -68]],
                 [[-46, 0], [-11, -26], [0, -32], [-5, -30], [40, 0], [36, 6], [0, 31], [-13, 26]],
                 [[46, 0], [10, 26], [0, 33], [-37, 6], [-40, 0], [6, -30], [0, -31], [12, -28]])
    s.add("Hijab / emerald silhouette", [shaded("Scarf silhouette", scarf, (-80,-94), (102,98),
        [(0,"#58AD93"),(.22,"#32967D"),(.52,"#19735F"),(.78,"#105746"),(1,"#084236")], stroke="#104D40", width=3),
         group("Scarf soft top fold", curve([[-67, -64], [0, -88], [68, -61]],
             [([0, 0], [17, -23]), ([-34, 0], [34, 0]), ([-17, -20], [0, 0])]), stroke="#68B79C", width=3, opacity=60),
         group("Turned shoulder fold", path([[-97,101],[-72,48],[-28,88],[39,98],[85,58],[41,107],[-31,118]],
             [[0,0],[-12,24],[-18,-6],[-22,6],[-6,16],[25,-6],[18,2]],[[10,-18],[9,16],[26,8],[21,-9],[-12,22],[-27,12],[-21,-1]]),fill="#439A7F",opacity=76),
         group("Scarf lower drape", curve([[-78, 72], [0, 105], [77, 73]],
             [([0, 0], [20, 23]), ([-36, 0], [36, 0]), ([-20, 23], [0, 0])]), stroke="#0B5D4B", width=3),
         group("Trailing selvedge", curve([[-85,108],[-28,117],[57,102]],
             [([0,0],[15,4]),([-24,1],[26,0]),([-25,9],[0,0])]),stroke="#90C4A2",width=2)], parent=head)
    s.add("Face / warm rounded oval", [shaded("Face", ellipse((142,156),(0,-4)),(-50,-52),(63,55),
         [(0,"#E5A57E"),(.2,"#FFE0BC"),(.52,"#FDD4AF"),(.8,"#F4BD9A"),(1,"#DC9679")],stroke="#836D56",width=2),
         group("Left cheek", ellipse((20, 10), (-45, 27)), fill="coral", opacity=36),
         group("Right cheek", ellipse((19, 10), (45, 27)), fill="coral", opacity=40),
         group("Nose shadow", curve([[-2,19],[3,24],[-2,25]],
             [([0,0],[1,2]),([0,-3],[0,2]),([2,1],[0,0])]),stroke="#D29374",width=2.7)], parent=head)
    front = path([[-73, -19], [-63, -63], [4, -82], [68, -41], [40, -54], [-20, -56], [-53, -34]],
                 [[0, 0], [-7, 12], [-25, -10], [-5, -19], [12, 1], [22, -11], [10, -11]],
                 [[0, -12], [20, -24], [28, 2], [-10, -8], [-22, -13], [-16, 7], [-13, 17]])
    s.add("Hijab / forehead sweep", [shaded("Forehead sweep", front,(-71,-77),(62,-34),
         [(0,"#54AA8E"),(.48,"#27856D"),(1,"#125B49")]),
         group("Chin wrap", curve([[-66, 58], [0, 86], [66, 58]],
             [([0, 0], [16, 16]), ([-29, 0], [29, 0]), ([-16, 16], [0, 0])]), stroke="light", width=9),
         shaded("Gold scarf pin", ellipse((14,14),(56,76)),(52,71),(61,82),
                [(0,"#FFEDAC"),(.53,"#E6B454"),(1,"#A77528")],stroke="#786439",width=1.4),
         group("Enamel inlay", path([[56,71],[60,76],[56,81],[52,76]]), fill="#177665"),
         group("Gold scarf pin shine", ellipse((2.4, 2.4), (54, 73)), fill="#FFF6C7")], parent=head)

    for side in (-1, 1):
        name = "Left" if side == -1 else "Right"
        blink = keyed([(0, [100, 100]), (48, [100, 100]), (50, [100, 8]), (53, [100, 100]), (90, [100, 100])])
        if state == "encouraging" and side == 1:
            blink = keyed([(0, [100, 100]), (24, [100, 100]), (28, [100, 6]), (42, [100, 6]), (46, [100, 100]), (90, [100, 100])])
        if state in ("happy", "celebration"):
            eye = [group(name + " smiling eye", curve([[-12, 4], [0, -3], [12, 4]],
                    [([0, 0], [3, -5]), ([-5, 0], [5, 0]), ([-3, -5], [0, 0])]), stroke="ink", width=5)]
            blink = fixed([100, 100])
        else:
            height = 30 if state == "excited" else 25
            gx, gy = (-4,-4) if state == "thinking" else (2,-1) if state == "listening" else (0,3 if state == "sad" else 0)
            eye = [group(name + " eye white", ellipse((29, height + 7)), fill="#FFF8E9"),
                   group(name + " upper lid",curve([[-13,-5],[0,-15],[13,-6]],
                         [([0,0],[2,-6]),([-6,0],[6,0]),([-2,-6],[0,0])]),stroke="#5D5142",width=2.6),
                   shaded(name + " iris", ellipse((19,height-2),(gx,gy)),(0,-11),(2,11),
                          [(0,"#333B36"),(.65,"#506354"),(1,"#8D9673")]),
                   group(name + " pupil", ellipse((11,height-10), (gx,gy)), fill="#263C36"),
                   group(name + " eye gleam", ellipse((6, 7), (gx-3,gy-5)), fill="white"),
                   group(name + " tiny gleam", ellipse((2.6, 2.6), (gx+4,gy+5)), fill="#FFF2CE")]
        s.add(name + " eye / blink", eye, parent=head, position=(29 * side, 7), scale=blink)
        brow_angle = (-15 * side if state == "sad" else 6 * side)
        brow_y = -20 if state in ("excited","listening") or state == "thinking" and side == -1 else -15
        s.add(name + " eyebrow", [group(name + " brow", curve([[-10, 2], [10, 2]],
                 [([0, 0], [6, -5]), ([-6, -5], [0, 0])]), stroke="dark", width=4)],
              parent=head, position=(29 * side, brow_y), rotation=brow_angle)

    if state == "sad":
        mouth = [group("Small sympathetic mouth", curve([[-12, 7], [0, 2], [12, 7]],
                 [([0, 0], [3, -3]), ([-5, 0], [5, 0]), ([-3, -3], [0, 0])]), stroke="mouth", width=4)]
    elif state == "thinking":
        mouth = [group("Reflective half smile",curve([[-9,5],[2,6],[11,2]],
                 [([0,0],[4,1]),([-3,0],[4,-1]),([-2,2],[0,0])]),stroke="mouth",width=4)]
    elif state in ("excited", "celebration", "greeting"):
        mouth_shape = path([[-20, 0], [20, 0], [0, 25]],
                           [[0, 0], [-12, 5], [13, 0]], [[12, 5], [-1, 16], [-13, 0]])
        mouth = [group("Open delighted smile", mouth_shape, fill="mouth"),
                 group("Smile teeth", rect((26, 7), (0, 6), 3), fill="white"),
                 group("Tongue", ellipse((19, 7), (0, 20)), fill="coral")]
    else:
        mouth = [group("Kind smile", curve([[-16, 1], [0, 9], [16, 1]],
                 [([0, 0], [4, 5]), ([-7, 0], [7, 0]), ([-4, 5], [0, 0])]), stroke="mouth", width=4)]
    s.add("Mouth / " + state, mouth, parent=head, position=(0, 40))

    if state in ("celebration", "excited"):
        positions = [(-132, -290), (123, -314), (-120, -186), (144, -212), (18, -378)]
        for number, (x, y) in enumerate(positions):
            if state == "excited" and number > 1:
                continue
            peak = 25 + number * 5
            visibility = keyed([(0, 0), (peak - 6, 100), (peak + 15, 100), (peak + 28, 0), (90, 0)])
            size = keyed([(0, [30, 30]), (peak, [110, 110]), (peak + 20, [75, 75]), (90, [30, 30])])
            star = path([[0, -12], [4, -4], [12, 0], [4, 4], [0, 12], [-4, 4], [-12, 0], [-4, -4]])
            s.add("Reward sparkle " + str(number + 1), [group("Gold starlet", star, fill="gold")],
                  parent=root, position=keyed([(0, [x, y + 20]), (peak, [x, y]), (90, [x, y - 20])]),
                  scale=size, opacity=100)
            s.layers[-1]["ks"]["o"] = visibility
    clip = s.export()
    if state == "greeting":
        clip["op"] = clip["markers"][0]["dr"] = 30
        for layer in clip["layers"]:
            layer["op"] = 30
            for prop in layer["ks"].values():
                if isinstance(prop, dict) and prop.get("a") == 1:
                    for frame in prop["k"]:
                        frame["t"] /= 3
    return clip


def run_glax(executable, source, destination):
    executable = executable.resolve()
    environment = os.environ.copy()
    # Portable Glaxnimate needs its bundled Python standard library.
    if (executable.parent / "Lib" / "encodings").is_dir():
        environment["PYTHONHOME"] = str(executable.parent)
    result = subprocess.run([str(executable), str(source), "--export", str(destination)],
                            capture_output=True, text=True, timeout=90, env=environment)
    if result.returncode != 0 or not destination.is_file():
        raise RuntimeError(f"Glaxnimate export failed: {result.stdout}\n{result.stderr}")
    return (result.stdout + result.stderr).strip()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--glaxnimate", type=Path, help="Glaxnimate executable; creates editable projects and round-trip exports")
    args = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "source").mkdir(exist_ok=True)
    REVIEW.mkdir(parents=True, exist_ok=True)
    manifest = {"character": "Tumazir Mini", "description": "Original AI.QARI study companion, inspired by the current emerald-hijab Qaria guide.",
                "canvas": [512, 512], "fps": FPS, "duration_seconds": END / FPS,
                "background": "transparent", "palette": COLORS, "states": []}
    manifest_path = OUT / "manifest.json"
    if manifest_path.exists():
        scenes = json.loads(manifest_path.read_text(encoding="utf-8")).get("scenes", [])
        if scenes:
            manifest["scenes"] = scenes
    diagnostics = []
    for state, (label, description, loop) in STATES.items():
        source = OUT / "source" / (state + ".authoring.json")
        destination = OUT / (state + ".json")
        source.write_text(json.dumps(make_scene(state), separators=(",", ":")), encoding="utf-8")
        if args.glaxnimate:
            editable = OUT / "source" / (state + ".rawr")
            diagnostics.append({"state": state, "import": run_glax(args.glaxnimate, source, editable)})
            diagnostics[-1]["export"] = run_glax(args.glaxnimate, editable, destination)
        else:
            destination.write_bytes(source.read_bytes())
        manifest["states"].append({"id": state, "label": label, "description": description,
            "asset": state + ".json", "editable": "source/" + state + (".rawr" if args.glaxnimate else ".authoring.json"),
            "loop": loop, "rest_frame": 0, "expression_frame": 36,
            "bytes": destination.stat().st_size})
    (OUT / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    (REVIEW / "glaxnimate-export-log.json").write_text(json.dumps(diagnostics, indent=2), encoding="utf-8")
    print(json.dumps({"states": len(STATES), "runtime_bytes": sum(v["bytes"] for v in manifest["states"]),
                      "editable_glaxnimate_projects": bool(args.glaxnimate), "output": str(OUT)}, indent=2))


if __name__ == "__main__":
    main()
