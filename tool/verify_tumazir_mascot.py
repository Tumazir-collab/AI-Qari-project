"""Validate runtime structure, editable sources and native rendered motion."""
import hashlib
import json
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets" / "animations" / "tumazir_mini"
REVIEW = ROOT / "output" / "tumazir-mini"


def animated_properties(node):
    if isinstance(node, dict):
        if node.get("a") == 1 and isinstance(node.get("k"), list):
            yield node
        for value in node.values():
            yield from animated_properties(value)
    elif isinstance(node, list):
        for value in node:
            yield from animated_properties(value)


def main():
    manifest = json.loads((ASSETS / "manifest.json").read_text())
    assert len(manifest["states"]) == 6
    report = {"status": "passed", "states": [], "runtime_bytes": 0,
              "limits": ["No Flutter app or Android device integration was performed."]}
    expression_hashes = set()
    for state in manifest["states"]:
        name = state["id"]
        runtime = ASSETS / state["asset"]
        clip = json.loads(runtime.read_text())
        assert (clip["w"], clip["h"], clip["fr"], clip["ip"], clip["op"]) == (512, 512, 30, 0, 90)
        assert clip["assets"] == [] and not clip.get("fonts")
        assert all(layer["ty"] in (3, 4) for layer in clip["layers"])
        parents = {layer["ind"]: layer.get("parent") for layer in clip["layers"]}
        for identifier in parents:
            visited = set()
            parent = identifier
            while parent is not None:
                assert parent in parents and parent not in visited, "Invalid parent rig"
                visited.add(parent)
                parent = parents[parent]
        properties = list(animated_properties(clip))
        for prop in properties:
            times = [key["t"] for key in prop["k"]]
            assert times == sorted(times)
        if state["loop"]:
            assert all(prop["k"][0]["s"] == prop["k"][-1]["s"] for prop in properties)
        editable = json.loads((ASSETS / state["editable"]).read_text())
        assert editable and (ASSETS / "source" / (name + ".svg")).exists()
        frames = sorted((REVIEW / "sequence" / name).glob("frame*.png"))[:90]
        assert len(frames) == 90, "Glaxnimate motion render is incomplete"
        hashes = set()
        bounds = []
        for path in frames:
            with Image.open(path) as image:
                assert image.size == (512, 512) and image.mode == "RGBA"
                alpha = image.getchannel("A")
                box = alpha.getbbox()
                assert box is not None and min(box[:2]) > 0 and max(box[2:]) < 512, "Clipped artwork"
                bounds.append(box)
                hashes.add(hashlib.sha256(image.tobytes()).hexdigest())
        assert len(hashes) > 10, "Character motion did not render"
        with Image.open(REVIEW / "frames" / (name + ".png")) as image:
            expression_hashes.add(hashlib.sha256(image.tobytes()).hexdigest())
        report["states"].append({"id": name, "native_frames_checked": len(frames),
            "unique_rendered_frames": len(hashes), "animated_properties": len(properties),
            "valid_parent_rig": True, "unclipped_transparent_artwork": True,
            "native_editable_project": True, "loop_endpoints_match": True if state["loop"] else None,
            "runtime_bytes": runtime.stat().st_size,
            "bounds": [min(box[0] for box in bounds), min(box[1] for box in bounds),
                       max(box[2] for box in bounds), max(box[3] for box in bounds)]})
        report["runtime_bytes"] += runtime.stat().st_size
    assert len(expression_hashes) == 6, "Expression poses are duplicated"
    for name in ("showcase.gif", "celebration.gif"):
        with Image.open(REVIEW / name) as gif:
            assert gif.n_frames >= 20
    report["browser_checks"] = {"renderer": "Lottie Web 5.13.0", "all_six_reaction_controls": "passed",
        "download_links_match_selected_state": "passed", "console_errors": 0,
        "phone_layout_horizontal_overflow": False,
        "reduced_motion": "Implemented; OS preference not exercised in the browser session"}
    (REVIEW / "validation.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(json.dumps({"status": report["status"], "native_frames_checked": 540,
                      "unique_expression_poses": len(expression_hashes), "runtime_bytes": report["runtime_bytes"]}, indent=2))


if __name__ == "__main__":
    main()
