"""Run independent checks and prepare a build-specific work list for the agents."""
import collections
import datetime
import hashlib
import json
import os
from pathlib import Path
import plistlib
import subprocess
import sys

APP = Path('build/FreeTouchTool.app')
ROOT = Path('build/verification')
SANITY = set('permission-01 permission-02 permission-09 window-01 window-05 shortcut-01 settings-01 settings-02 settings-03 settings-06 settings-08 lifecycle-01 lifecycle-02 lifecycle-03 lifecycle-04 lifecycle-07 gesture-09 verify-01 verify-08'.split())


def run(folder, label, *args):
    proc = subprocess.run(args, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    (folder / (label + '.log')).write_text(proc.stdout)
    if proc.returncode:
        raise SystemExit(f'{label} failed. See {folder}')
    return proc.stdout


def replay_expectations(cases):
    keys = ['Tap 3','Tap 4','Tap 5','Double 3','Double 4','Left 3','Right 3','Up 3','Down 3',
            'Left 4','Right 4','Up 4','Down 4','In','Out','Clockwise','Counterclockwise']
    expected = {}
    for i, key in enumerate(keys, 1):
        cid = f'gesture-{i:02}'
        expected[cid] = (key, cases[cid]['title'], 1)
    expected.update({
        'accuracy-01': ('Low', '', 0),
        'accuracy-02': ('High', 'Three-finger swipe right', 1),
        'accuracy-03': ('Tap 3', 'Three-finger tap', 1),
        'accuracy-04': ('Four disabled then three','Four-finger tap, Three-finger tap',1),
        'accidental-01': ('Quiet','',0)})
    return expected


def specification():
    spec = hashlib.sha256(Path('Tests/catalog.json').read_bytes())
    for case in json.loads(Path('Tests/catalog.json').read_text()):
        location = Path('Tests/catalog') / case['id']
        for key in ('prompt', 'expectations'):
            spec.update((location / (key + '.txt')).read_bytes())
            spec.update(b'\0')
    return spec.hexdigest()


def suite(name):
    folder = ROOT / (datetime.datetime.now().strftime('%Y%m%d-%H%M%S-%f') + '-' + name)
    folder.mkdir(parents=True)
    data = json.loads(Path('Tests/catalog.json').read_text())
    cases = {item['id']: item for item in data}
    if len(cases) < 124 or len(cases) != len(data) or not SANITY <= cases.keys():
        raise SystemExit('Invalid catalog')
    binary = APP / 'Contents/MacOS/FreeTouchTool'
    digest = hashlib.sha256(binary.read_bytes()).hexdigest()
    run(folder, 'signature', 'codesign', '--verify','--deep','--strict',str(APP))
    info = plistlib.loads((APP / 'Contents/Info.plist').read_bytes())
    meta = dict(path=str(APP.resolve()), sha256=digest, version=info['CFBundleShortVersionString'],
                system=run(folder,'os','sw_vers'), suite=name, run=folder.name)
    run(folder, 'calibration', sys.executable, 'Tools/evidence.py')
    replay = run(folder, 'replay', 'make', 'replay')
    if name == 'regression':
        session = run(folder,'session','make','session')
        if session.count('Requested ⌘ M') != 3 or session.count('Requested Zoom window') != 1 or not all(
                part in session for part in ['Simulated wake: Listening', 'Simulated wake: Paused',
                                             'Resumed: Listening','Disabled\nPaused']):
            raise SystemExit(f'Unexpected simulation. See {folder}')
    expected = replay_expectations(cases)
    results = []
    for cid, case in cases.items():
        location = Path('Tests/catalog') / cid
        prompt, criteria = [(location / (key + '.txt')).read_text().strip()
                            for key in ('prompt','expectations')]
        if not prompt or not criteria:
            raise SystemExit(f'Empty case {cid}')
        if name == 'sanity' and cid not in SANITY:
            continue
        status, reason = 'Not tested', 'Needs computer control and independent review'
        if cid in expected:
            key, event, count = expected[cid]
            lines = [line for line in replay.splitlines() if line.startswith(key + ' → ')]
            status = 'Simulated only' if lines == [f'{key} → {event} [{count} enabled matches]'] else 'Failed'
            reason = 'replay.log ' + str(lines)
        elif case['mode'] == 'physical':
            status, reason = 'Blocked', 'No unattended physical trackpad input'
        elif case['mode'] == 'verification':
            reason = 'calibration.log requires independent review'
        results.append(dict(case, expected=criteria, status=status, observed=reason))
    meta['spec'] = specification()
    meta['results'] = results
    (folder / 'report.json').write_text(json.dumps(meta, indent=2, ensure_ascii=False))
    print(folder, digest, dict(collections.Counter(r['status'] for r in results)))
    return meta


def reconcile(reports, path):
    # An independent reviewer supplies case verdicts bound to these exact runs.
    review = json.loads(Path(path).read_text())
    if not review.get('tester') or not review.get('judge') or review['tester'] == review['judge']:
        raise SystemExit('Separate tester and judge required')
    if len(reports) != 2 or {r['suite'] for r in reports} != {'sanity','regression'}:
        raise SystemExit('Review must cover both suites')
    binary = APP / 'Contents/MacOS/FreeTouchTool'
    current = hashlib.sha256(binary.read_bytes()).hexdigest()
    catalog = {case['id']: case for case in json.loads(Path('Tests/catalog.json').read_text())}
    # Validate both suites before writing either verdict. Empty input would
    # otherwise satisfy all(), and a duplicate could hide a missing case.
    for report in reports:
        expected = SANITY if report['suite'] == 'sanity' else set(catalog)
        rows = report['results']
        if len(rows) != len(expected) or {row['id'] for row in rows} != expected:
            raise SystemExit('Incomplete or duplicate case list')
        for row in rows:
            if any(row.get(key) != value for key, value in catalog[row['id']].items()):
                raise SystemExit('Case differs from catalog')
        if (review['sha256'] != current or report['sha256'] != current
                or review['spec'] != specification() or review['spec'] != report['spec'] or report['run'] not in review['runs']):
            raise SystemExit('Stale review, case list or binary')
    for report in reports:
        for result in report['results']:
            item = review['cases'].get(result['id'])
            if not item:
                continue
            state = item['status']
            if state not in ('Passed','Failed','Simulated only','Blocked','Not tested'):
                raise SystemExit('Invalid verdict')
            if not item.get('observed') or not item.get('evidence'):
                raise SystemExit('Missing observation or evidence')
            evidence = Path(path).parent / item['evidence']
            if not evidence.is_file() or not evidence.stat().st_size:
                raise SystemExit(f'Missing evidence file {evidence}')
            if result['status'] == 'Failed' and state != 'Failed':
                raise SystemExit('Cannot override a failed run')
            if state == 'Passed':
                if result['mode'] in ('physical','simulation'):
                    raise SystemExit('Physical and simulated coverage must remain separate')
                if result['mode'] == 'action' and not item.get('independent_outcome'):
                    raise SystemExit('A real action requires an independently verified outcome')
            result.update(status=state, observed=item['observed'], evidence=item['evidence'])
        counts = collections.Counter(r['status'] for r in report['results'])
        print(report['suite'], dict(counts))
        out = ROOT / report['run'] / ('reviewed-' + datetime.datetime.now().strftime('%H%M%S%f') + '.json')
        out.write_text(json.dumps(report, indent=2, ensure_ascii=False))
    return all((r['status'] == 'Passed' and r['id'] in review['cases']) or
               (r['mode'] == 'simulation' and r['status'] == 'Simulated only' and r['id'] in review['cases'])
               for report in reports for r in report['results'])


if __name__ == '__main__':
    names = ['sanity','regression'] if sys.argv[1] == 'verify' else [sys.argv[1]]
    if sys.argv[1] == 'verify' and os.getenv('REVIEW'):
        path = os.environ['REVIEW']
        reports = []
        for run_id in json.loads(Path(path).read_text())['runs']:
            if Path(run_id).name != run_id or run_id in ('', '..'):
                sys.exit('Invalid run folder')
            report = json.loads((ROOT / run_id / 'report.json').read_text())
            if report['run'] != run_id:
                sys.exit('Report from another run')
            reports.append(report)
        if not reconcile(reports, path):
            print('INCOMPLETE. See reviewed reports.')
            sys.exit(2)
        print('All required observations independently reviewed.')
        sys.exit(0)
    reports = [suite(name) for name in names]
    if any(r['status'] == 'Failed' for report in reports for r in report['results']):
        sys.exit('Failed replay. Retain this attempt.')
    print('INCOMPLETE. Review reports with the tester and independent judge. No product pass implied.')
    if sys.argv[1] == 'verify':
        sys.exit(2)
