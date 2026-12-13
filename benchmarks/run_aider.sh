#!/usr/bin/env bash
# Run the Aider Polyglot benchmark in the aider-benchmark container against a qwen4 server
# that listens on the Docker bridge address (python3 -m qwen4 serve --host 172.17.0.1).
#
# Usage: benchmarks/run_aider.sh RUN_NAME [EXERCISE ...]
# Without exercises, the run uses every exercise in benchmarks/subsets/aider_exercises.txt.
set -euo pipefail

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
aider="$here/work/aider/aider"
name=${1:?usage: run_aider.sh RUN_NAME [EXERCISE ...]}
shift

if (($#)); then
  exercises=("$@")
else
  mapfile -t exercises < "$here/subsets/aider_exercises.txt"
fi
keywords=$(IFS=,; echo "${exercises[*]}")

# The container runs model-written code, so it gets only the aider clone and a memory limit.
# It runs as root to install aider, so it returns file ownership to the caller on exit.
docker run --rm \
  --memory=12g --memory-swap=12g \
  --add-host=host.docker.internal:host-gateway \
  -v "$aider":/aider \
  -v "$aider/tmp.benchmarks":/benchmarks \
  -e OPENAI_API_BASE=http://host.docker.internal:8080/v1 \
  -e OPENAI_API_KEY=local \
  -e AIDER_DOCKER=1 \
  -e AIDER_BENCHMARK_DIR=/benchmarks \
  -e HOST_OWNER="$(id -u):$(id -g)" \
  aider-benchmark \
  bash -c 'trap "chown -R \$HOST_OWNER /aider" EXIT
    pip install --quiet -e .[dev] && ./benchmark/benchmark.py "$0" \
    --model openai/qwen4 --edit-format whole --threads 1 --tries 2 \
    --exercises-dir polyglot-benchmark --keywords "$1" --new' "$name" "$keywords"
