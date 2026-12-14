"""Serve only the mascot preview, animation assets and two bundled fonts locally."""
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import unquote, urlsplit

ROOT = Path(__file__).resolve().parents[1]
PREVIEW = ROOT / "output" / "tumazir-mini"
ASSETS = ROOT / "assets" / "animations" / "tumazir_mini"


class Handler(SimpleHTTPRequestHandler):
    def translate_path(self, request):
        path = unquote(urlsplit(request).path)
        if path.startswith("/animations/"):
            root, relative = ASSETS, path.removeprefix("/animations/")
        elif path.startswith("/fonts/"):
            root, relative = ROOT / "fonts", path.removeprefix("/fonts/")
            if relative not in ("Roboto-Regular.ttf", "Roboto-Bold.ttf"):
                return str(PREVIEW / "not-found")
        elif path == "/README.md":
            return str(ASSETS / "README.md")
        else:
            root, relative = PREVIEW, path.lstrip("/") or "index.html"
        resolved = (root / relative).resolve()
        if not resolved.is_relative_to(root.resolve()):
            return str(PREVIEW / "not-found")
        return str(resolved)


if __name__ == "__main__":
    print("Tumazir Mini preview: http://127.0.0.1:8793", flush=True)
    ThreadingHTTPServer(("127.0.0.1", 8793), Handler).serve_forever()
