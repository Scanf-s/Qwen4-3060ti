# Tool-calling and coding benchmarks

These scripts run fixed subsets of two public benchmarks against a local `qwen4` server:

- [BFCL](https://github.com/ShishirPatil/gorilla/tree/main/berkeley-function-call-leaderboard) checks whether the model calls the right functions with the right arguments.
- [Aider Polyglot](https://github.com/Aider-AI/polyglot-benchmark) checks whether the model can solve coding exercises in six languages and pass their unit tests.

Results are in [Benchmark subsets](../docs/results.md#benchmark-subsets-bfcl-and-aider-polyglot).

## Files

| File | Purpose |
| --- | --- |
| `make_subsets.py` | Writes the fixed subsets with a fixed random seed |
| `subsets/bfcl_test_case_ids.json` | 170 BFCL cases in six categories |
| `subsets/aider_exercises.txt` | 30 Aider Polyglot exercises, 5 per language |
| `bfcl_qwen4.py` | Runs the `bfcl` CLI with a `qwen4-local-FC` model entry |
| `run_aider.sh` | Runs the Aider benchmark in Docker against the local server |
| `run_all.sh` | Starts one server for each setting and runs both benchmarks |

Downloaded tools and results go to `work/`, which Git ignores.

## Why these choices

- **Subsets:** A full run of both benchmarks would take days on this GPU. The subset run takes about 2.5 hours for each setting with reasoning on.
- **BFCL categories:** The six categories cover single, multiple, and parallel calls, refusing irrelevant calls, and multi-turn use. The agentic categories are not included because they need web search or memory backends.
- **`qwen4-local-FC` entry:** BFCL's own Qwen entries build Qwen3 prompts and call `/v1/completions`. This entry sends OpenAI tool calls to `/v1/chat/completions`, so `llama-server` applies the Qwen4 chat template, as it does for real clients.
- **Aider `whole` edit format:** The model returns each whole file, so the score does not depend on whether the model writes diff syntax correctly.
- **`--host 172.17.0.1`:** The Aider container reaches the server through the default Docker bridge. The server does not listen on the LAN address, so other machines cannot reach it by default.
- **Two identical `fast16k` runs:** The answers vary between runs, so `fast16k-a` and `fast16k-b` show how much a score changes with no setting changed.

## Setup

Tested with `bfcl-eval` 2026.3.23, Aider commit `5dc9490bb`, and polyglot-benchmark commit `7e0611e`. Setup needs `uv`, `git`, and Docker.

1. Create the BFCL environment.

   ```bash
   uv venv --python 3.10 benchmarks/work/bfcl/.venv
   VIRTUAL_ENV=benchmarks/work/bfcl/.venv uv pip install bfcl-eval==2026.3.23 soundfile
   ```

2. Clone Aider.

   ```bash
   git clone https://github.com/Aider-AI/aider.git benchmarks/work/aider/aider
   ```

3. Clone the exercises.

   ```bash
   git clone https://github.com/Aider-AI/polyglot-benchmark benchmarks/work/aider/aider/tmp.benchmarks/polyglot-benchmark
   ```

4. Build the Aider benchmark image (about 7.8 GB).

   ```bash
   (cd benchmarks/work/aider/aider && ./benchmark/docker_build.sh)
   ```

`bfcl-eval` imports `soundfile` through one of its dependencies but does not install it, so step 1 installs it.

## Run

1. Run all four settings.

   ```bash
   benchmarks/run_all.sh
   ```

2. To run only some settings, name them.

   ```bash
   benchmarks/run_all.sh fast16k-noreason fast16k-b
   ```

Logs and scores are written to `work/results/<setting>/`. Aider prints its summary at the end of `aider.log`.

## Limits

- `bfcl evaluate` runs with `--partial-eval`, so its overall scores are not comparable to the BFCL leaderboard. Compare the category scores only.
- Aider cancels a request after 600 seconds. With a 64K context, answers with long reasoning take longer than that, so the `long64k` setting cannot complete Aider.
- The Aider container runs as root. `run_aider.sh` gives the files back to your user when the container exits.

Remove `work/` and run `docker rmi aider-benchmark` to undo the setup.
