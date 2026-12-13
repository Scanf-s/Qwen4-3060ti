"""Run the bfcl CLI with a qwen4 entry that sends OpenAI-format tool calls to llama-server.

BFCL's own Qwen entries build prompts with the Qwen3 chat template and call /v1/completions,
which would bypass the Qwen4 template that llama-server applies with --jinja.
"""

import os
import sys

from bfcl_eval.constants.model_config import MODEL_CONFIG_MAPPING, ModelConfig
from bfcl_eval.model_handler.api_inference.openai_completion import OpenAICompletionsHandler


MODEL_ID = 'qwen4-local-FC'

MODEL_CONFIG_MAPPING[MODEL_ID] = ModelConfig(
    model_name=os.environ.get('QWEN4_MODEL_ALIAS', 'qwen4'),
    display_name='Qwen4-35B-A3B Q4_K_M via llama.cpp (FC)',
    url='https://huggingface.co/ggml-org/Qwen4-35B-A3B-GGUF',
    org='Qwen',
    license='See the model card',
    model_handler=OpenAICompletionsHandler,
    input_price=None,
    output_price=None,
    is_fc_model=True,
    underscore_to_dot=True,
)

os.environ.setdefault('OPENAI_BASE_URL', 'http://127.0.0.1:8080/v1')
os.environ.setdefault('OPENAI_API_KEY', 'local')

from bfcl_eval.__main__ import cli  # noqa: E402

if __name__ == '__main__':
    sys.exit(cli())
