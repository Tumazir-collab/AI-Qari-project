"""Compare all Dart source in two lib directories using Python 3.10+."""

import argparse
import hashlib
import json
import re
from pathlib import Path

LITERALS = re.compile(r"""'(?:\\.|[^'\\])*'|"(?:\\.|[^"\\])*"|\b\d+(\.\d+)?\b""")


def repeated_lines(files, width, mask):
    """Count the union of later occurrences, including intervening whitespace."""
    seen = set()
    covered = 0
    for lines in files.values():
        code = [(i, s.strip()) for i, s in enumerate(lines) if is_code(s)]
        if mask:
            code = [(i, LITERALS.sub('#', s)) for i, s in code]
        repeated = set()
        for start in range(len(code) - width + 1):
            window = code[start : start + width]
            key = tuple(line for _, line in window)
            if sum(map(len, key)) < 50:
                continue
            if key in seen:
                repeated.update(range(window[0][0], window[-1][0] + 1))
            seen.add(key)
        covered += len(repeated)
    return covered


def is_code(line):
    return bool(line.strip()) and not line.lstrip().startswith('//')


def measure(folder):
    files = {}
    digest = hashlib.sha256()
    size = 0
    for path in sorted(folder.rglob('*.dart')):
        name = path.relative_to(folder).as_posix()
        text = path.read_text(encoding='utf-8')
        data = text.encode('utf-8')
        size += len(data)
        digest.update(name.encode() + b'\0' + hashlib.sha256(data).digest())
        files[name] = text.splitlines()
    if not files:
        raise ValueError(f'No Dart files in {folder}')
    return {
        'files': len(files),
        'sha256': digest.hexdigest(),
        'physical': sum(map(len, files.values())),
        'nonblank_excluding_line_comments': sum(
            is_code(line) for lines in files.values() for line in lines
        ),
        'utf8_bytes_lf': size,
        'lessons': sum(len(v) for k, v in files.items() if k.startswith('features/lessons/')),
        'repeated_physical_lines': {
            width: {
                'exact': repeated_lines(files, width, False),
                'mask_literals': repeated_lines(files, width, True),
            }
            for width in (4, 6, 10)
        },
    }


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('roots', nargs='*', type=Path, default=[Path('lib')])
    args = parser.parse_args()
    print(json.dumps({p.as_posix(): measure(p) for p in args.roots}, indent=2))
