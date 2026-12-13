"""Write the fixed BFCL and Aider Polyglot test subsets used for quick comparisons."""

import argparse
import json
from pathlib import Path
import random


HERE = Path(__file__).resolve().parent
SEED = 20261213
BFCL_COUNTS = {
    'simple_python': 30,
    'multiple': 30,
    'parallel': 30,
    'parallel_multiple': 30,
    'irrelevance': 30,
    'multi_turn_base': 20,
}
AIDER_PER_LANGUAGE = 5
AIDER_LANGUAGES = ('cpp', 'go', 'java', 'javascript', 'python', 'rust')


def bfcl_subset(data_dir: Path, rng: random.Random) -> dict[str, list[str]]:
    subset = {}
    for category, count in BFCL_COUNTS.items():
        lines = (data_dir / f'BFCL_v4_{category}.json').read_text().splitlines()
        ids = sorted(json.loads(line)['id'] for line in lines if line.strip())
        subset[category] = sorted(rng.sample(ids, count))
    return subset


def aider_subset(exercises_dir: Path, rng: random.Random) -> list[str]:
    names = []
    for language in AIDER_LANGUAGES:
        practice = exercises_dir / language / 'exercises' / 'practice'
        exercises = sorted(path.name for path in practice.iterdir() if path.is_dir())
        names.extend(f'{language}/exercises/practice/{name}'
                     for name in sorted(rng.sample(exercises, AIDER_PER_LANGUAGE)))
    all_names = [f'{path.parent.parent.parent.name}/exercises/practice/{path.name}'
                 for path in exercises_dir.glob('*/exercises/practice/*') if path.is_dir()]
    # benchmark.py selects tests by substring, so each name must match only itself.
    for name in names:
        matches = [candidate for candidate in all_names if name in candidate]
        if matches != [name]:
            raise ValueError(f'{name} matches more than one exercise: {matches}')
    return names


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--bfcl-data', type=Path, required=True,
                        help='The bfcl_eval/data directory of the installed bfcl-eval package')
    parser.add_argument('--polyglot', type=Path, required=True,
                        help='A clone of Aider-AI/polyglot-benchmark')
    args = parser.parse_args()

    rng = random.Random(SEED)
    out = HERE / 'subsets'
    out.mkdir(exist_ok=True)
    bfcl = bfcl_subset(args.bfcl_data, rng)
    (out / 'bfcl_test_case_ids.json').write_text(json.dumps(bfcl, indent=2) + '\n')
    aider = aider_subset(args.polyglot, rng)
    (out / 'aider_exercises.txt').write_text('\n'.join(aider) + '\n')
    print(f'BFCL: {sum(len(ids) for ids in bfcl.values())} cases, Aider: {len(aider)} exercises')


if __name__ == '__main__':
    main()
