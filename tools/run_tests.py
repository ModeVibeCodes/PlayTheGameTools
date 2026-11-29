"""Run the mock test suite in parallel; each test file runs in its own Python
process exactly as `python tests/<name>.py < /dev/null` would.

    python tools/run_tests.py              all tests, one process per CPU core
    python tools/run_tests.py guild smoke  only tests whose file name contains a word
    python tools/run_tests.py -j 1         one at a time
    python tools/run_tests.py -v           print every test's output, not only failures

Exit status is 0 only when every selected test passes. Slowest tests start
first, from the durations of the last run (tests/__pycache__, git-ignored).
"""
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path
import argparse
import json
import os
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[1]
TESTS = ROOT / 'tests'
TIMES = TESTS / '__pycache__' / 'run_tests_times.json'
# Shared setup imported by the tests; they hold no assertions of their own.
HELPERS = {'harness.py'}


def discover(words):
    found = [p for p in sorted(TESTS.glob('*.py'))
             if p.name not in HELPERS and not p.name.endswith('_fixture.py')]
    if words:
        found = [p for p in found if any(w in p.stem for w in words)]
    return found


def run(path, timeout):
    start = time.perf_counter()
    try:
        done = subprocess.run([sys.executable, str(path)], cwd=ROOT, stdin=subprocess.DEVNULL,
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout)
        code, output = done.returncode, done.stdout.decode('utf-8', 'replace')
    except subprocess.TimeoutExpired as expired:
        code = 'timeout'
        output = (expired.stdout or b'').decode('utf-8', 'replace') + f'\nTimed out after {timeout}s\n'
    return path, code, output, time.perf_counter() - start


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument('words', nargs='*', help='run only tests whose file name contains one of these')
    # Half the logical CPUs: SMT siblings contend (8 cores/16 threads measured
    # 11.9s with 8 jobs, 12.8-15s with 16).
    parser.add_argument('-j', '--jobs', type=int, default=max(1, (os.cpu_count() or 2) // 2))
    parser.add_argument('-v', '--verbose', action='store_true', help='print the output of passing tests too')
    parser.add_argument('--timeout', type=float, default=600, help='seconds allowed per test file')
    args = parser.parse_args()

    tests = discover(args.words)
    if not tests:
        sys.exit('No test matches ' + ' '.join(args.words))
    try:
        previous = json.loads(TIMES.read_text(encoding='utf-8'))
    except (OSError, ValueError):
        previous = {}
    tests.sort(key=lambda p: -previous.get(p.name, 0))

    start = time.perf_counter()
    results = []
    with ThreadPoolExecutor(max_workers=max(1, args.jobs)) as pool:
        for future in as_completed([pool.submit(run, p, args.timeout) for p in tests]):
            path, code, output, seconds = future.result()
            results.append((path, code, output, seconds))
            print(f'{"PASS" if code == 0 else "FAIL"} {seconds:6.2f}s  tests/{path.name}', flush=True)
            if args.verbose and code == 0 and output.strip():
                print('    ' + output.strip().replace('\n', '\n    '), flush=True)
    wall = time.perf_counter() - start

    failed = sorted((r for r in results if r[1] != 0), key=lambda r: r[0].name)
    for path, code, output, _ in failed:
        print(f'\n===== FAIL tests/{path.name} (exit {code}) =====\n{output.rstrip()}')
    try:
        TIMES.parent.mkdir(exist_ok=True)
        previous.update({p.name: round(s, 3) for p, _, _, s in results})
        TIMES.write_text(json.dumps(previous, indent=1, sort_keys=True), encoding='utf-8')
    except OSError:
        pass
    slowest = sorted(results, key=lambda r: -r[3])[:5]
    print('\nSlowest: ' + ', '.join(f'{p.stem} {s:.1f}s' for p, _, _, s in slowest))
    total = sum(r[3] for r in results)
    print(f'{len(results) - len(failed)} passed, {len(failed)} failed, {len(results)} files '
          f'in {wall:.1f}s ({total:.1f}s of test time, {args.jobs} jobs)')
    if failed:
        print('Failed: ' + ' '.join(f'tests/{p.name}' for p, *_ in failed))
    sys.exit(1 if failed else 0)


if __name__ == '__main__':
    main()
