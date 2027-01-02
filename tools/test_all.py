#!/usr/bin/env python3
"""Builds and tests every runtime of the given families (default: all).

    test_all.py [--build-only] [-j JOBS] [FAMILY...]

For each profile and each entry of "variants" in families/<family>.toml, the
runtime is built and checked for completeness, and every test of tests/ that is
meant for the profile is built and, where there is a simulator, run. Prints a
table, and also writes it to the summary of a GitHub job.
A variant may name tests that do not fit into its memory: "without"; and the
only "profile" it is for. A test may have "settings" for the runtime, and more
of them for some families: "settings_for".

A test with the key "compilers" runs only with these compilers.
A test with the key "compiler_fault" is expected to fail; if it passes, that is
an error, so that the key gets removed when the compiler is corrected.

Then once more for each profile with RTS_BUILD=checked, that is with the checks
and assertions of the runtime itself, and only the tests of CHECKED. "checked"
in the family file has settings for it.

Each entry of "refused" in the family file is a set of values that nothing
implements, with the "message" of the compiler: it must not build.
"""
import argparse
import os
import subprocess
import sys
import tomllib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import gen_leaves  # noqa: E402
import rts  # noqa: E402

ROOT = os.path.dirname(HERE)
CHECKED = ('allocation', 'allocation_size', 'calendar', 'console', 'contracts_interfaces', 'contracts_numerics',
           'contracts_own', 'contracts_strings', 'contracts_strings_embedded',
           'contracts_tasking', 'contracts_tasking_embedded', 'float_value', 'heap',
           'heap_light', 'library', 'tasking')


def call(*words, checked=False):
    env = dict(os.environ, RTS_BUILD='checked') if checked else None
    r = subprocess.run([sys.executable, *words], capture_output=True, text=True, env=env)
    return r.returncode, (r.stdout + r.stderr).strip()


def main():
    p = argparse.ArgumentParser(description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('--build-only', action='store_true')
    p.add_argument('-j', '--jobs', default=str(os.cpu_count()))
    p.add_argument('families', nargs='*')
    args = p.parse_args()
    families = args.families or gen_leaves.family_names()
    tests = sorted(t for t in os.listdir(f'{ROOT}/tests')
                   if os.path.exists(f'{ROOT}/tests/{t}/test.toml'))
    compiler = os.environ.get('RTS_COMPILER', 'llvm')
    rows, bad = [], 0
    for name in families:
        family = gen_leaves.load(f'families/{name}.toml')
        if os.environ.get('RTS_COMPILER') == 'gcc' and family['arch'] not in gen_leaves.GCC:
            print(f'{name}: not for GCC')
            continue
        known = gen_leaves.variables(family)
        for profile in family['profiles']:
            if compiler == 'gcc' and profile not in gen_leaves.GCC[family['arch']].get('profiles', gen_leaves.PROFILES):
                print(f'{profile}_{name}: not for GCC')
                continue
            leaf = f'{profile}_{name}'
            variants = [(v, False) for v in family.get('variants', [{}])]
            for variant, checked in variants + [(family.get('checked', {}), True)]:
                if variant.get('profile', profile) != profile:
                    continue
                settings = [f'{k}={v}' for k, v in variant.items()
                            if k in known and profile in known[k]['profiles']]
                label = ' '.join(settings + ['checked'] * checked) or 'defaults'
                code, text = call(f'{HERE}/rts.py', 'lib', leaf, *settings, '-j', args.jobs,
                                  checked=checked)
                tag = '-'.join([leaf] + [s.replace('=', '_') for s in sorted(settings)]
                               + ['checked'] * checked
                               + [os.environ[x] for x in ('RTS_COMPILER',) if x in os.environ])
                if not code:
                    code, text = call(f'{HERE}/check_closure.py', rts.adalib(
                        f'{rts.OUT}/{tag}/runtime', leaf, dict(s.split('=', 1) for s in settings),
                        'checked' if checked else 'release'))
                result = {'runtime': 'FAIL' if code else 'ok'}
                if code:
                    bad += 1
                    print(f'--- {leaf} {label}\n{text}')
                for t in tests:
                    spec = gen_leaves.load(f'tests/{t}/test.toml')
                    if code or profile not in spec.get('profiles', gen_leaves.PROFILES) \
                            or name in spec.get('not_for', []) \
                            or compiler not in spec.get('compilers', [compiler]) \
                            or t in variant.get('without', []) \
                            or checked and t not in CHECKED \
                            or name not in spec.get('families', [name]):
                        result[t] = ''
                        continue
                    more = spec.get('settings', []) + spec.get('settings_for', {}).get(name, [])
                    c, text = call(f'{HERE}/rts.py', 'build' if args.build_only else 'run',
                                   leaf, t, *settings, *more, '-j', args.jobs,
                                   checked=checked)
                    last = text.splitlines()[-1] if text else ''
                    result[t] = ('FAIL' if c else 'built' if args.build_only or last.startswith('SKIP')
                                 else 'passed')
                    if spec.get('compiler_fault') and result[t] in ('FAIL', 'passed'):
                        #  Fails until the compiler is corrected; then it has to pass
                        c = result[t] == 'passed'
                        result[t] = 'passed: remove compiler_fault' if c else 'compiler fault'
                    if c:
                        bad += 1
                        print(f'--- {leaf} {label} {t}\n{text}')
                rows.append((leaf, label, result))
                print(leaf, label, *(f'{k}:{v}' for k, v in result.items() if v), flush=True)
        for entry in family.get('refused', []):
            settings = [f'{k}={v}' for k, v in entry.items() if k not in ('message', 'profile')]
            leaf = f"{entry.get('profile', family['profiles'][0])}_{name}"
            code, text = call(f'{HERE}/rts.py', 'lib', leaf, *settings, '-j', args.jobs)
            refused = code != 0 and entry['message'] in text
            print(leaf, *settings, 'refused' if refused else 'NOT REFUSED', flush=True)
            if not refused:
                bad += 1
                print(f'--- {leaf} {" ".join(settings)}: no "{entry["message"]}"\n{text}')
    head = ['runtime'] + tests
    table = ['| Runtime | Settings | ' + ' | '.join(head) + ' |', '|---' * (len(head) + 2) + '|']
    table += [f'| {leaf} | {label} | ' + ' | '.join(r.get(h, '') for h in head) + ' |'
              for leaf, label, r in rows]
    print('\n'.join(table))
    if 'GITHUB_STEP_SUMMARY' in os.environ:
        with open(os.environ['GITHUB_STEP_SUMMARY'], 'a') as f:
            f.write('\n'.join(table) + '\n')
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
