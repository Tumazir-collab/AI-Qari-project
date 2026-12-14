"""Summarize tester labels without treating them as expert certification."""
from contextlib import closing
import argparse
import json
from pathlib import Path
import sqlite3

def summarize(rows):
    report = dict(recordings=len(rows), reviewed=0, uncertain=0,
                  incorrect_matches=0, incorrect_rejections=0,
                  zipformer=dict(recordings=0, reviewed=0, uncertain=0,
                                 incorrect_matches=0, incorrect_rejections=0, unavailable=0),
                  paired=dict(recordings=0, verdict_disagreements=0, phoneme_disagreements=0),
                  note='Tester labels; not teacher certification or independent accuracy evidence. Model agreement is not correctness.')
    for _, raw, label in rows:
        result = json.loads(raw)
        report['uncertain'] += result['verdict'] == 'uncertain'
        if label in ('correct', 'incorrect'):
            report['reviewed'] += 1
            report['incorrect_matches'] += label == 'incorrect' and result['verdict'] == 'match'
            report['incorrect_rejections'] += label == 'correct' and result['verdict'] == 'different'
        z = result.get('zipformer')
        if not z:
            continue
        stats = report['zipformer']
        if z.get('status') != 'ok':
            stats['unavailable'] += 1
            continue
        stats['recordings'] += 1
        stats['uncertain'] += z['verdict'] == 'uncertain'
        if label in ('correct', 'incorrect'):
            stats['reviewed'] += 1
            stats['incorrect_matches'] += label == 'incorrect' and z['verdict'] == 'match'
            stats['incorrect_rejections'] += label == 'correct' and z['verdict'] == 'different'
        report['paired']['recordings'] += 1
        report['paired']['verdict_disagreements'] += result['verdict'] != z['verdict']
        report['paired']['phoneme_disagreements'] += result.get('observed_phonemes') != z.get('observed_phonemes')
    return report


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--data-dir', default='build/pronunciation-checks')
    args = parser.parse_args()
    path = Path(args.data_dir) / 'checks.sqlite3'
    with closing(sqlite3.connect(f'{path.resolve().as_uri()}?mode=ro', uri=True)) as db:
        rows = db.execute('select item_id,result_json,tester_verdict from checks').fetchall()
    print(json.dumps(summarize(rows), indent=2))
