"""Add speech mouth layers and an eight-second peek/wave rig without regenerating existing art."""
import copy
import json
from pathlib import Path
from create_tumazir_mascot import make_scene, group, ellipse, fixed, keyed

OUT = Path(__file__).resolve().parents[1] / 'assets/animations/tumazir_mini'

def speech(scene):
    layers = scene['layers']
    if any(l['nm'] == 'Speech mouth' for l in layers):
        return
    original = next(l for l in layers if l['nm'].startswith('Mouth /'))
    mouth = copy.deepcopy(original)
    mouth['ind'] = max(l['ind'] for l in layers) + 1
    mouth['nm'] = 'Speech mouth'
    mouth['ks']['o'] = fixed(0)
    mouth['shapes'] = [group('Speaking oval', ellipse((27, 24), (0, 4)), fill='mouth')]
    layers.insert(0, mouth)

def write(path, data):
    path.write_text(json.dumps(data, separators=(',', ':')), encoding='utf-8')

def main():
    for state in ['idle', 'happy', 'excited', 'celebration', 'sad', 'encouraging']:
        for path in [OUT / f'{state}.json', OUT / 'source' / f'{state}.authoring.json']:
            scene = json.loads(path.read_text(encoding='utf-8'))
            speech(scene)
            write(path, scene)
    scene = make_scene('encouraging')
    scene['nm'] = 'Tumazir Mini / peek and wave'
    scene['op'] = 240
    scene['markers'] = [{'tm': 0, 'cm': 'peek', 'dr': 240}]
    for layer in scene['layers']:
        layer['op'] = 240
        if layer['nm'] == 'Ground / soft contact':
            layer['ks']['o'] = fixed(0)
        if layer['nm'] == 'Rig / whole character':
            layer['ks']['p'] = keyed([(0,[256,950,0]), (30,[256,950,0]),
                (60,[256,384,0]), (165,[256,384,0]), (195,[256,950,0]), (240,[256,950,0])])
        if layer['nm'] == 'Right arm / shoulder pivot':
            layer['ks']['r'] = keyed([(0,-13),(60,-13),(80,-134),(96,-112),
                (112,-145),(128,-112),(144,-134),(165,-13),(240,-13)])
    write(OUT / 'peek.json', scene)
    write(OUT / 'source/peek.authoring.json', scene)
    manifest_path = OUT / 'manifest.json'
    manifest = json.loads(manifest_path.read_text())
    scenes = manifest.setdefault('scenes', [])
    scenes[:] = [s for s in scenes if s['id'] != 'peek']
    scenes.append(dict(id='peek', asset='peek.json', duration_seconds=8,
        description='Hidden pause, rise, two waves, hide; foreground bush is a Flutter SVG layer.',
        expression_frame=96, editable='source/peek.authoring.json'))
    for name, description in (
        ('listening', 'Leans in with raised brows and a hand beside her ear.'),
        ('thinking', 'Looks up and to the side with her book lifted.'),
        ('greeting', 'A quick welcome wave and open smile.'),
    ):
        clip = make_scene(name)
        speech(clip)
        write(OUT / f'{name}.json', clip)
        write(OUT / 'source' / f'{name}.authoring.json', clip)
        scenes[:] = [entry for entry in scenes if entry['id'] != name]
        scenes.append(dict(id=name, asset=f'{name}.json', duration_seconds=clip['op']/clip['fr'],
            description=description, loop=name != 'greeting', expression_frame=int(clip['op']*.4),
            editable=f'source/{name}.authoring.json', bytes=(OUT / f'{name}.json').stat().st_size))
    for state in manifest['states']:
        state['bytes'] = (OUT / state['asset']).stat().st_size
    manifest_path.write_text(json.dumps(manifest, indent=2) + '\n')

if __name__ == '__main__':
    main()
