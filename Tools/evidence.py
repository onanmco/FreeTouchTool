"""Decide what the observer established, independently of app-reported success."""
import json
import sys


def evaluate(row, build):
    required = ('build', 'input', 'processing', 'observer', 'before', 'after',
                'target', 'expected', 'events', 'alive', 'enabled', 'access', 'pid_before', 'pid_after')
    if any(k not in row or row[k] is None for k in required):
        return 'NOT TESTED', 'incomplete evidence'
    if row['build'] != build or row['observer'] not in ('computer control', 'Skydive'):
        return 'NOT TESTED', 'wrong build or no independent observer'
    if not row['alive'] or row.get('pid_before') != row.get('pid_after'):
        return 'FAILED', 'app exited'
    target = row['target']
    before, after = row['before'], row['after']
    if len(before) < 2 or not row['input'] or not row['processing'] or target not in before or target not in after:
        return 'NOT TESTED', 'missing input, processing or window identity'
    for other in before.keys() | after.keys():
        if other != target and after.get(other) != before.get(other):
            return 'FAILED', f'expected {target}, other window {other} changed'
    if not row['enabled'] or row['access'] == 'denied':
        if before != after or row['events']:
            return 'FAILED', 'unexpected action'
        if row['access'] == 'denied':
            return 'BLOCKED', 'permission denied'
        if row['access'] != 'allowed' or not row.get('positive_control'):
            return 'NOT TESTED', 'missing authorized positive control'
        if row.get('simulated'):
            return 'SIMULATED ONLY', 'simulated input'
        return 'PASSED', 'disabled, no effects'
    if row['access'] != 'allowed':
        return 'NOT TESTED', 'unknown permission'
    if before[target] == row['expected'] or after[target] != row['expected']:
        return 'FAILED', 'target did not transition'
    if row['events'] != [target]:
        return 'FAILED', 'wrong action count or destination'
    if row.get('simulated'):
        return 'SIMULATED ONLY', 'simulated input'
    return 'PASSED', 'one observed outcome'


def calibrate():
    # Challenge the evaluator with intentionally misleading observation records.
    base = dict(build='candidate', pid_before=4, pid_after=4, input='Test Action', processing='reported success',
                observer='computer control', before={'A': 'visible', 'B': 'visible'},
                after={'A': 'minimized', 'B': 'visible'}, target='A', expected='minimized',
                events=['A'], alive=True, enabled=True, access='allowed')
    unchanged = dict(after=base['before'], events=[])
    trials = [
        ('no effect', unchanged, 'FAILED'),
        ('wrong window', dict(after={'A':'visible','B':'minimized'}, events=['B']), 'FAILED'),
        ('two targets', dict(after={'A':'minimized','B':'minimized'},events=['A','B']), 'FAILED'),
        ('restart',dict(pid_before=4,pid_after=5), 'FAILED'),
        ('disabled denied',dict(unchanged,enabled=False,access='denied'), 'BLOCKED'),
        ('disabled no control',dict(unchanged,enabled=False), 'NOT TESTED'),
        ('duplicate', dict(events=['A','A']), 'FAILED'),
        ('permission', dict(unchanged, access='denied'), 'BLOCKED'),
        ('crash', dict(alive=False), 'FAILED'),
        ('disabled leak', dict(enabled=False), 'FAILED'),
        ('stale build', dict(build='previous'), 'NOT TESTED'),
        ('missing evidence', dict(after=None), 'NOT TESTED'),
        ('simulation', dict(simulated=True), 'SIMULATED ONLY'),
        ('positive control', {}, 'PASSED'),
    ]
    for label, change, expected in trials:
        result, reason = evaluate(dict(base, **change), 'candidate')
        print('Evaluator fixture:', label, result, reason)
        if result != expected:
            raise SystemExit('Unreliable evaluator')


if __name__ == '__main__':
    if len(sys.argv) == 1:
        calibrate()
    else:
        print(evaluate(json.load(open(sys.argv[1])), sys.argv[2]))
