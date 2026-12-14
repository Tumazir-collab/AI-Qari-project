"""Private hosted model review: modal deploy services/pronunciation/modal_app.py.

Proxy credentials belong in a trusted backend, never in the Flutter APK.
Recordings and review SQLite are ephemeral; model weights use a persistent cache.
"""
from pathlib import Path
import os

import modal

SOURCE = Path(__file__).resolve().parent
ROOT = SOURCE.parent.parent
ZIP_CACHE = ROOT / 'build/pronunciation-model-cache/zipformer-v3-3da514fc'
ZIP_FILES = ('zipformer_p_arabic_v3.onnx', 'tokens.txt', 'LICENSE')
GPU = os.environ.get('QAIDA_MODAL_GPU', 'L4,A10')
GPU_TYPES = GPU.split(',')
EXPECTED_DEVICE = 'cpu' if GPU == 'cpu' else 'cuda'

app = modal.App('ai-qari-pronunciation-review')
cache = modal.Volume.from_name('ai-qari-model-cache', create_if_missing=True)
image = (
    modal.Image.debian_slim(python_version='3.12')
    .apt_install('libsndfile1')
    .pip_install('torch==2.8.0', index_url='https://download.pytorch.org/whl/cu128')
    .pip_install_from_requirements(str(SOURCE / 'requirements.txt'))
    .pip_install_from_requirements(str(SOURCE / 'requirements-zipformer.txt'))
    .env({'HF_HOME': '/model-cache', 'HF_HUB_DISABLE_TELEMETRY': '1',
          'OMP_NUM_THREADS': '4', 'TOKENIZERS_PARALLELISM': 'false',
          'QAIDA_MODAL_GPU': GPU})
)
if modal.is_local():
    for name in ('evaluator.py', 'zipformer.py', 'server.py', 'catalog.py', 'noise.py',
                 'takhti_1_10_references.json', 'takhti_11_16_references.json'):
        image = image.add_local_file(SOURCE / name, '/service/' + name)
    for name in ZIP_FILES:
        image = image.add_local_file(ZIP_CACHE / name, '/zipformer/' + name)


@app.function(image=image, gpu=None if GPU == 'cpu' else GPU_TYPES, cpu=4, memory=8192,
              secrets=[modal.Secret.from_name('ai-qari-openrouter-noise', required_keys=['OPENROUTER_API_KEY'])],
              volumes={'/model-cache': cache}, min_containers=0, buffer_containers=0, max_containers=4,
              scaledown_window=300, timeout=300, startup_timeout=600)
@modal.concurrent(max_inputs=4, target_inputs=1)
@modal.web_server(8765, startup_timeout=600, requires_proxy_auth=True)
def web():
    import sys
    import threading

    sys.path.insert(0, '/service')
    import zipformer
    from evaluator import Evaluator
    from server import create_server

    zipformer.LOCAL_CACHE = Path('/zipformer')
    print(f'Loading pinned Muaalem model on {EXPECTED_DEVICE}...', flush=True)
    engine = Evaluator()
    if engine.device != EXPECTED_DEVICE:
        raise RuntimeError(f'The hosted service requires {EXPECTED_DEVICE}; refusing a silent device change.')
    if engine.device == 'cuda':
        print(f'Allocated GPU: {engine.torch.cuda.get_device_name(0)}', flush=True)
    print('Loading pinned Zipformer model on CPU...', flush=True)
    comparison = zipformer.Zipformer(engine.lesson_items)
    cache.commit()
    # Modal authenticates proxy requests before they reach the worker.
    server = create_server(engine, '/tmp/ai-qari-review', zipformer=comparison,
                           bind_host='0.0.0.0', allowed_hosts=None, web_origins=(), persist_recordings=False)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    print('Both pronunciation models are ready.', flush=True)
