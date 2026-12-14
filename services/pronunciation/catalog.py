"""Verify the versioned catalog supplied by the authenticated assessment gateway."""
import hashlib
import json
import re
import uuid


def verify_catalog(envelope):
    release = str(uuid.UUID(envelope['id']))
    text = envelope['manifest_text']
    if not isinstance(text, str) or len(text) > 1500000:
        raise ValueError('Invalid catalog manifest.')
    if hashlib.sha256(text.encode()).hexdigest() != envelope['sha256']:
        raise ValueError('Catalog hash mismatch.')
    manifest = json.loads(text)
    if manifest.get('schema_version') != 1:
        raise ValueError('Unsupported catalog version.')
    items = {}
    versions = envelope['target_versions']
    for item in manifest['items']:
        key = item['id']
        if (not isinstance(key, str) or key in items or
                not isinstance(item['reference_text'], str) or
                not item['reference_text'].strip() or len(item['reference_text']) > 2048 or
                type(item['takhti_number']) is not int or not 1 <= item['takhti_number'] <= 16 or
                not re.fullmatch('[0-9a-f]{64}', versions.get(key, ''))):
            raise ValueError('Invalid curriculum target.')
        items[key] = item
    if not items:
        raise ValueError('Catalog is empty.')
    return release, items, versions
