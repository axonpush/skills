---
name: langchain
description: Trace a Python LangChain or LangGraph app with axonpush using `AxonPushCallbackHandler` (or `AsyncAxonPushCallbackHandler`). Captures chain, model and tool calls in full (messages, tool arguments and results, tokens) on one trace, joined to the active OpenTelemetry request span. Use when the project imports `langchain`, `langchain_core` or `langgraph` and calls `.invoke()`/`.ainvoke()`/`.stream()`. For `create_deep_agent` use the deepagents skill.
---

# axonpush + LangChain / LangGraph (Python)

Docs: https://docs.axonpush.xyz/sdk/integrations/langchain/

## Install and configure

Install `axonpush[langchain]` with the project's package manager (`uv add "axonpush[langchain]"`, `pip install`, `poetry add`). Tested with `langchain-core>=0.1,<0.4`.

Environment (git-ignored env file):

- `AXONPUSH_API_KEY`: a key with `events:publish` (see `axonpush-integrate` for the claim-link flow)
- `AXONPUSH_CHANNEL_ID`: the channel to publish to; the default channel works (`apps_list` then `channels_list`, or the dashboard)
- optional `AXONPUSH_BASE_URL` (self-host only; defaults to `https://api.axonpush.xyz`) and `AXONPUSH_ENVIRONMENT` (an existing environment slug)

No tenant or organisation id is needed: the key names its organisation.

## Wire it

Create one client in a shared module the project already uses for infrastructure (for example `app/observability.py`), and a small factory that builds a handler per invocation:

```python
import os

from axonpush import AxonPush
from axonpush.integrations.langchain import AxonPushCallbackHandler

axonpush_client = AxonPush()


def axonpush_handler(agent_id: str = "my-agent") -> AxonPushCallbackHandler:
    return AxonPushCallbackHandler(
        axonpush_client,
        os.environ["AXONPUSH_CHANNEL_ID"],
        agent_id=agent_id,
    )
```

At each call site:

```python
result = chain.invoke(inputs, config={"callbacks": [axonpush_handler("researcher")]})
```

Rules:

- Build the handler per invocation (`[axonpush_handler()]`, with parentheses). A handler binds its trace when constructed, adopting the active OpenTelemetry span's trace id when there is one, so a module-level handler would pin every run to one trace.
- One `agent_id` per logical agent (`"researcher"`, `"writer"`) so runs and lanes separate in the dashboard.
- Async code uses `AsyncAxonPush` with `AsyncAxonPushCallbackHandler`; a mismatched client drops events with a warning. `get_langchain_handler(client, channel_id, **kwargs)` picks the right class.
- `client` and `channel_id` are positional; the rest (`agent_id`, `trace_id`, `metadata`, `mode` of `"background"`, `"sync"` or `"rq"`, `queue_size`, `shutdown_timeout`) are keyword-only.

## What gets recorded

`chain.start/end/error`, `llm.start/end` (with `gen_ai.input.messages`, `gen_ai.output.messages`, system instructions, tool definitions, finish reasons, model and token usage), `llm.token` when streaming, and `tool.<name>.start` / `tool.end` / `tool.error` with arguments and results. LangChain run ids become span ids with parent links, so nested chains, LangGraph nodes (named from `langgraph_node`, with `langgraph_step` and `thread_id` in metadata) and sub-agents keep their hierarchy. Content is sent in full; only credentials and keys listed in `redact_keys` are masked.

When the app also exports OpenTelemetry (the `otel-python` skill), handlers built inside a request share the request's trace, so the HTTP span and the agent's model and tool calls render as one run.

## Flush

The handler publishes from a background queue. In serverless functions, scripts and tests, call `handler.flush(timeout=2.0)` (async: `await handler.aflush(timeout=2.0)`) before returning.

## Verify

Invoke the chain once, then `traces_list` with `agent=<agent_id>` and `traces_get` for the run. The SDK is fail-open: if axonpush is unreachable, the chain still runs.
