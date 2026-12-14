import hashlib
import json
import unittest
import uuid
from pathlib import Path
from unittest.mock import patch

from catalog import verify_catalog
from server import create_server
import test_evaluator as harness
from contextlib import closing


class CatalogValidationTests(unittest.TestCase):
    def test_exact_hash_schema_and_unique_targets(self):
        item = dict(id='target', reference_text='word', takhti_number=1)
        text = json.dumps(dict(schema_version=1, items=[item]))
        envelope = dict(id=str(uuid.uuid4()), manifest_text=text,
                        sha256=hashlib.sha256(text.encode()).hexdigest(), target_versions={'target': 'a'*64})
        self.assertEqual(verify_catalog(envelope)[1]['target'], item)
        with self.assertRaises(ValueError): verify_catalog(dict(envelope, manifest_text=text+' '))
        for manifest in [dict(schema_version=2,items=[item]), dict(schema_version=1,items=[item,item])]:
            text = json.dumps(manifest)
            with self.assertRaises(ValueError):
                verify_catalog(dict(envelope,manifest_text=text,sha256=hashlib.sha256(text.encode()).hexdigest()))


class VersionedServerTests(unittest.TestCase):
    request = harness.ServerTests.request
    tearDown = harness.ServerTests.tearDown
    def setUp(self):
        harness.ServerTests.setUp(self)
        self.engine.catalog_target = lambda item_id, record: record
        original = self.engine.assess
        self.engine.assess = lambda item_id, audio, target=None: original(item_id,audio)
        item = dict(id=self.payload['item_id'],reference_text='target',takhti_number=1)
        text=json.dumps(dict(schema_version=1,items=[item]))
        self.payload.update(catalog=dict(id=str(uuid.uuid4()),manifest_text=text,
            sha256=hashlib.sha256(text.encode()).hexdigest(),target_versions={item['id']:'a'*64}),
            target_version='a'*64,policy_version=str(uuid.uuid4()))

    def test_policy_versions_do_not_share_a_cached_decision(self):
        self.assertEqual(self.request()[0],200)
        self.assertTrue(self.request()[1]['recovered'])
        changed=dict(self.payload,policy_version=str(uuid.uuid4()))
        self.assertFalse(self.request(payload=changed)[1]['recovered'])
        self.assertEqual(self.engine.calls,2)

    def test_target_mismatch_is_rejected_before_inference(self):
        self.assertEqual(self.request(payload=dict(self.payload,target_version='b'*64))[0],422)
        self.assertEqual(self.engine.calls,0)


class HostedPrivacyTests(unittest.TestCase):
    request = harness.ServerTests.request
    tearDown = harness.ServerTests.tearDown
    def setUp(self):
        with patch('test_evaluator.create_server',side_effect=lambda engine,folder,port:
                   create_server(engine,folder,port,persist_recordings=False)):
            harness.ServerTests.setUp(self)

    def test_hosted_workers_do_not_persist_audio_or_results(self):
        self.assertEqual(self.request()[0],200)
        self.assertFalse(self.request()[1]['recovered'])
        self.assertEqual(list(Path(self.tmp.name).glob('*.wav')),[])
        import sqlite3
        with closing(sqlite3.connect(Path(self.tmp.name)/'checks.sqlite3')) as db:
            self.assertEqual(db.execute('select count(*) from checks').fetchone()[0],0)


if __name__=='__main__': unittest.main()
