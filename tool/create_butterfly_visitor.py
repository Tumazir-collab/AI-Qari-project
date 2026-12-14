"""Author the journey-only butterfly visit from the existing Tumazir vector rig.

Rebuilds only butterfly.json and its editable Lottie authoring source. The six
existing reaction clips and native projects are preserved. Render its poster and
preview frames with flutter test tool/render_butterfly_visitor_test.dart.
"""

from __future__ import annotations

import json
from pathlib import Path

from create_tumazir_mascot import Scene, curve, ellipse, group, keyed, make_scene, path

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets/animations/tumazir_mini"
END = 300


def vector_keys(points, third=0):
    return keyed([(frame, [*value, third]) for frame, value in points])


def make_butterfly_scene():
    clip = make_scene("idle")
    clip["nm"] = "AI.QARI / Tumazir Mini / Butterfly visitor"
    clip["op"] = END
    clip["markers"] = [
        {"tm": 0, "cm": "Waiting", "dr": 60},
        {"tm": 60, "cm": "Follow the visitor", "dr": 55},
        {"tm": 115, "cm": "Tiny wave", "dr": 60},
        {"tm": 175, "cm": "Return to learning", "dr": 35},
        {"tm": 210, "cm": "Waiting", "dr": 90},
    ]
    layers = {layer["nm"]: layer for layer in clip["layers"]}
    layers["Rig / whole character"]["ks"]["p"] = vector_keys([
        (0, [256, 434]), (40, [256, 431]), (85, [256, 434]),
        (130, [256, 431]), (175, [256, 434]), (220, [256, 431]),
        (265, [256, 434]), (300, [256, 434]),
    ])
    layers["Rig / head and scarf"]["ks"]["r"] = keyed([
        (0, -2), (60, -2), (84, -7), (120, -3), (152, -6),
        (176, -8), (210, -2), (300, -2),
    ])
    layers["Right arm / shoulder pivot"]["ks"]["r"] = keyed([
        (0, -13), (110, -13), (124, -126), (136, -113),
        (148, -136), (160, -122), (180, -13), (300, -13),
    ])
    gaze = keyed([
        (0, [0, 0]), (60, [0, 0]), (84, [4, -4]), (120, [5, -1]),
        (152, [4, -4]), (176, [5, -5]), (195, [0, 3]),
        (210, [0, 0]), (300, [0, 0]),
    ])
    for side in ("Left", "Right"):
        eye = layers[side + " eye / blink"]
        eye["ks"]["s"] = vector_keys([
            (0, [100, 100]), (44, [100, 100]), (46, [100, 8]),
            (50, [100, 100]), (224, [100, 100]), (226, [100, 8]),
            (230, [100, 100]), (300, [100, 100]),
        ], third=100)
        for shape in eye["shapes"]:
            if shape["nm"] in (side + " iris", side + " pupil", side + " eye gleam", side + " tiny gleam"):
                shape["it"][-1]["p"] = gaze

    visitor = Scene("butterfly")
    visitor.next_index = max(layer["ind"] for layer in clip["layers"]) + 1
    flight = visitor.add("Visitor / flight path", position=keyed([
        (0, [440, 105]), (60, [440, 105]), (84, [395, 138]),
        (108, [374, 160]), (130, [397, 177]), (152, [387, 128]),
        (176, [435, 101]), (195, [466, 66]), (210, [440, 105]),
        (300, [440, 105]),
    ]), rotation=keyed([
        (0, -12), (60, -12), (84, -20), (108, 8), (130, -8),
        (152, 18), (176, 8), (195, -12), (300, -12),
    ]))
    visibility = keyed([
        (0, 0), (60, 0), (72, 100), (178, 100), (195, 0), (300, 0),
    ])
    flap = keyed([(frame, [100 if (frame // 5) % 2 == 0 else 30, 100])
                  for frame in range(0, END + 1, 5)])
    upper = path([[0, 0], [12, -24], [32, -28], [38, -14], [30, 2], [14, 11], [0, 6]],
                 [[0, 0], [-5, 6], [-10, -4], [0, -9], [7, -6], [8, 3], [5, 3]],
                 [[2, -8], [7, -10], [8, 1], [0, 9], [-7, 6], [-8, -3], [0, -4]])
    for side, mirror in (("Left", -100), ("Right", 100)):
        visitor.add("Visitor / " + side + " fluttering wings", [
            group(side + " lower wing", ellipse((26, 25), (14, 13)),
                  fill="coral", stroke="dark", width=2, scale=(mirror, 100)),
            group(side + " upper wing", upper, fill="gold", stroke="dark",
                  width=2, scale=(mirror, 100)),
            group(side + " wing spot", ellipse((10, 12), (24, -13)),
                  fill="gold_light", scale=(mirror, 100)),
        ], parent=flight, scale=flap)
    visitor.add("Visitor / body and antennae", [
        group("Butterfly body", ellipse((7, 30)), fill="dark"),
        group("Butterfly head", ellipse((9, 9), (0, -14)), fill="dark"),
        group("Left antenna", curve([[-2, -16], [-8, -24]],
              [([0, 0], [-2, -7]), ([1, -3], [0, 0])]), stroke="dark", width=2),
        group("Right antenna", curve([[2, -16], [8, -24]],
              [([0, 0], [2, -7]), ([-1, -3], [0, 0])]), stroke="dark", width=2),
    ], parent=flight)
    # Lottie child layers inherit transforms but need their own opacity.
    for layer in visitor.layers:
        layer["ks"]["o"] = visibility
    clip["layers"] = list(reversed(visitor.layers)) + clip["layers"]
    for layer in clip["layers"]:
        layer["op"] = END
    return clip


def main():
    clip = make_butterfly_scene()
    payload = json.dumps(clip, separators=(",", ":")) + "\n"
    (ASSETS / "source").mkdir(parents=True, exist_ok=True)
    (ASSETS / "butterfly.json").write_text(payload, encoding="utf-8")
    (ASSETS / "source/butterfly.authoring.json").write_text(payload, encoding="utf-8")
    manifest_path = ASSETS / "manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    scenes = [scene for scene in manifest.get("scenes", []) if scene["id"] != "butterfly"]
    scenes.append({
        "id": "butterfly", "label": "Butterfly visitor",
        "description": "A small visitor passes; Tumazir follows it, waves, then returns to learning.",
        "asset": "butterfly.json", "editable": "source/butterfly.authoring.json",
        "loop": True, "duration_seconds": 10, "rest_frame": 0,
        "expression_frame": 120, "bytes": len(payload.encode("utf-8")),
    })
    manifest["scenes"] = scenes
    manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"scene": "butterfly", "frames": END, "duration_seconds": 10,
                      "bytes": len(payload.encode("utf-8"))}))


if __name__ == "__main__":
    main()
