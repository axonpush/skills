---
name: anthropic
description: Trace Anthropic SDK calls in a Python app (`anthropic` package, `client.messages.create`) with axonpush using `AxonPushAnthropicTracer`. Records each request (messages, system prompt, tool definitions), the response, tool use blocks and token usage on one trace. Use when Python code calls Claude through the `anthropic` package directly, without an agent framework.
---

# axonpush + Anthropic SDK (Python)

Docs: https://docs.axonpush.xyz/sdk/integrations/anthropic/

## Install and configure

Install `axonpush[anthropic]` (tested with `anthropic>=0.30.0,<2.0`). Environment: `AXONPUSH_API_KEY` (a key with `events:publish`), `AXONPUSH_CHANNEL_ID` (the default channel works; `apps_list` then `channels_list`), optional `AXONPUSH_BASE_URL` for self-host. No tenant id is needed.

## Wire it

The tracer does not patch the Anthropic client; it makes the call for you and returns the response unchanged. Swap each call site:

```python
import os

import anthropic
from axonpush import AxonPush
from axonpush.integrations.anthropic import AxonPushAnthropicTracer

anthropic_client = anthropic.Anthropic()
tracer = AxonPushAnthropicTracer(AxonPush(), os.environ["AXONPUSH_CHANNEL_ID"], agent_id="support-bot")

response = tracer.create_message(
    anthropic_client,
    model="claude-sonnet-5-5",
    max_tokens=1024,
    messages=[{"role": "user", "content": "Summarise this ticket."}],
)
```

Every keyword is forwarded to `messages.create`. Async code uses `AsyncAxonPush`, `anthropic.AsyncAnthropic()` and `await tracer.acreate_message(...)`. Keep the model names the project already uses.

When the agent runs a tool and sends its result back, report it so the tool call closes: `tracer.send_tool_result(tool_use_id, result)` (async: `await tracer.asend_tool_result(...)`).

`client` and `channel_id` are positional; `agent_id` (default `"claude"`), `trace_id`, `mode`, `queue_size`, `shutdown_timeout`, `max_pending` are keyword-only. Calls made inside an active OpenTelemetry span share its trace.

## What gets recorded

`conversation.turn` (request: model, messages, system instructions, tool definitions), `agent.response` (response, stop reason, token usage), `tool.<name>.start` per `tool_use` block and `tool.result` when you report the result. Content is sent in full under the OpenTelemetry GenAI names; only credentials and `redact_keys` are masked.

## Flush

`tracer.flush(timeout=2.0)` (async: `await tracer.aflush(timeout=2.0)`) before a serverless function or script returns; `close()` / `aclose()` on shutdown.

## Verify

Make one call, then `spans_list` with `kind: "model"` or `traces_get` for the run, and check the model, token counts and messages.
