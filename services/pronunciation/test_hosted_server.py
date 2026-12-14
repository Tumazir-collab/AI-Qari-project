"""Check the explicit hosted transport without loading models or calling Modal."""
import json
import ast
from pathlib import Path
import tempfile
import threading
import unittest
import urllib.error
import urllib.request
from types import SimpleNamespace

from server import create_server
from test_evaluator import FakeEngine, stub_noise_provider


class HostedTransportTests(unittest.TestCase):
    def test_gpu_fallback_keeps_explicit_device_and_idle_settings(self):
        recipe = ast.parse(Path(__file__).with_name('modal_app.py').read_text(encoding='utf-8'))
        assignments = [node for node in recipe.body if isinstance(node, ast.Assign)
                       and any(isinstance(target, ast.Name) and target.id in
                               ('GPU', 'GPU_TYPES', 'EXPECTED_DEVICE') for target in node.targets)]
        for env, expected, device in (({}, ['L4', 'A10'], 'cuda'),
                                     ({'QAIDA_MODAL_GPU': 'L4'}, ['L4'], 'cuda'),
                                     ({'QAIDA_MODAL_GPU': 'cpu'}, None, 'cpu')):
            values = {'os': SimpleNamespace(environ=env)}
            exec(compile(ast.Module(body=assignments, type_ignores=[]), 'gpu_config', 'exec'), values)
            function = next(node for node in recipe.body if isinstance(node, ast.FunctionDef) and node.name == 'web')
            options = next(node for node in function.decorator_list if isinstance(node, ast.Call)
                           and isinstance(node.func, ast.Attribute) and node.func.attr == 'function')
            args = {keyword.arg: keyword.value for keyword in options.keywords}
            gpu = eval(compile(ast.Expression(args['gpu']), 'gpu_option', 'eval'), values)
            self.assertEqual(gpu, expected)
            self.assertEqual(values['EXPECTED_DEVICE'], device)
            self.assertEqual(ast.literal_eval(args['min_containers']), 0)
            self.assertEqual(ast.literal_eval(args['buffer_containers']), 0)
            self.assertEqual(ast.literal_eval(args['max_containers']), 4)

    def test_modal_bundle_contains_local_server_dependencies(self):
        source = Path(__file__).parent
        recipe = ast.parse((source / 'modal_app.py').read_text(encoding='utf-8'))
        uploaded = next(set(ast.literal_eval(node.iter)) for node in ast.walk(recipe)
                        if isinstance(node, ast.For) and isinstance(node.iter, ast.Tuple)
                        and 'server.py' in ast.literal_eval(node.iter))
        for filename in uploaded:
            if not filename.endswith('.py'):
                continue
            for node in ast.walk(ast.parse((source / filename).read_text(encoding='utf-8'))):
                modules = ([node.module] if isinstance(node, ast.ImportFrom) else
                           [item.name for item in node.names] if isinstance(node, ast.Import) else [])
                for module in modules:
                    local = (module or '').split('.')[0] + '.py'
                    if (source / local).is_file():
                        self.assertIn(local, uploaded, f'{filename} imports missing {local}')

    def test_hosted_host_allowed_but_browser_origins_blocked(self):
        stub_noise_provider(self)
        with tempfile.TemporaryDirectory() as folder:
            server = create_server(FakeEngine(), folder, port=0, bind_host='127.0.0.1',
                                   allowed_hosts=None, web_origins=())
            thread = threading.Thread(target=server.serve_forever, daemon=True)
            thread.start()
            try:
                url = f'http://127.0.0.1:{server.server_port}/health'
                request = urllib.request.Request(url, headers={'Host': 'review.modal.run'})
                with urllib.request.urlopen(request) as response:
                    health = json.load(response)
                    self.assertTrue(health['ready'])
                    self.assertEqual(health['browser_origins'], [])
                    self.assertNotIn('Access-Control-Allow-Origin', response.headers)
                request.add_header('Origin', 'http://127.0.0.1:8766')
                with self.assertRaises(urllib.error.HTTPError) as error:
                    urllib.request.urlopen(request)
                self.assertEqual(error.exception.code, 403)
            finally:
                server.shutdown()
                server.server_close()
                thread.join()


if __name__ == '__main__':
    unittest.main()
