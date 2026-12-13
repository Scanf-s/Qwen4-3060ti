#!/usr/bin/env bash
# Run the BFCL and Aider Polyglot subsets for each serving setting, one server at a time.
#
# Usage: benchmarks/run_all.sh [SETTING ...]
# Settings: fast16k-a, fast16k-noreason, long64k, fast16k-b (default: all four, in this order).
# fast16k-a and fast16k-b use identical flags to measure run-to-run variance.
set -euo pipefail

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
root=$(dirname -- "$here")
bfcl="$here/work/bfcl"
results="$here/work/results"
host=172.17.0.1

fast16k=(--cpu-expert-layers 34 --batch-size 1024 --microbatch-size 1024 --threads 8
         --load-mode none --mtp --mtp-draft-tokens 2)
long64k=(--cpu-expert-layers 36 --context 65536 --batch-size 1024 --microbatch-size 512 --threads 8
         --load-mode none --kv-cache-type q8_0 --mtp --mtp-draft-tokens 2)

flags_for() {
  case $1 in
    fast16k-a|fast16k-b) echo "${fast16k[@]}" ;;
    fast16k-noreason) echo "${fast16k[@]} --reasoning off" ;;
    long64k) echo "${long64k[@]}" ;;
    *) echo "unknown setting: $1" >&2; return 1 ;;
  esac
}

run_setting() {
  local setting=$1 flags out pid
  flags=$(flags_for "$setting")
  out="$results/$setting"
  mkdir -p "$out"
  echo "=== $setting $(date '+%F %T')"

  # shellcheck disable=SC2086
  LLAMA_ARG_CACHE_RAM=512 LLAMA_ARG_CTX_CHECKPOINTS=2 \
    python3 -m qwen4 serve --assets "$root" --host "$host" --gpu-layers all $flags \
    > "$out/server.log" 2>&1 &
  pid=$!
  trap 'kill "$pid" 2>/dev/null || true' EXIT
  until curl -s --noproxy '*' -m 2 "http://$host:8080/health" | grep -q '"ok"'; do
    kill -0 "$pid" 2>/dev/null || { echo "server exited, see $out/server.log" >&2; return 1; }
    sleep 3
  done

  cp "$here/subsets/bfcl_test_case_ids.json" "$bfcl/test_case_ids_to_generate.json"
  (cd "$bfcl" && BFCL_PROJECT_ROOT="$bfcl" OPENAI_BASE_URL="http://$host:8080/v1" \
    .venv/bin/python "$here/bfcl_qwen4.py" generate --model qwen4-local-FC --run-ids \
      --num-threads 1 --result-dir "$out/bfcl/result" > "$out/bfcl_generate.log" 2>&1
   BFCL_PROJECT_ROOT="$bfcl" .venv/bin/python "$here/bfcl_qwen4.py" evaluate \
      --model qwen4-local-FC --partial-eval \
      --test-category simple_python,multiple,parallel,parallel_multiple,irrelevance,multi_turn_base \
      --result-dir "$out/bfcl/result" --score-dir "$out/bfcl/score" > "$out/bfcl_evaluate.log" 2>&1)
  echo "BFCL done $(date '+%T')"

  "$here/run_aider.sh" "$setting" > "$out/aider.log" 2>&1
  echo "Aider done $(date '+%T')"

  kill "$pid"
  wait "$pid" 2>/dev/null || true
  trap - EXIT
}

settings=("$@")
((${#settings[@]})) || settings=(fast16k-a fast16k-noreason long64k fast16k-b)
for setting in "${settings[@]}"; do
  flags_for "$setting" > /dev/null
done
for setting in "${settings[@]}"; do
  run_setting "$setting"
done
echo "=== all done $(date '+%F %T')"
