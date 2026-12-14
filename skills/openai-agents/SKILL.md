---
name: openai-agents
description: Trace a Python OpenAI Agents SDK app (`openai-agents` package, `from agents import Agent, Runner`) with axonpush using `AxonPushRunHooks`. Records agent runs, every model call with messages and tokens, tool calls and hand-offs between agents on one trace. Async, uses `AsyncAxonPush`. Use when the project calls `Runner.run`.
---

# axonpush + OpenAI Agents SDK (Python)

Docs: https://docs.axonpush.xyz/sdk/integrations/openai-agents/

## Install and configure

Install `axonpush[openai-agents]` (tested with `openai-agents>=0.1.0,<2.0`). Environment: `AXONPUSH_API_KEY` (a key with `events:publish`), `AXONPUSH_CHANNEL_ID` (the default channel works; `apps_list` then `channels_list`), optional `AXONPUSH_BASE_URL` for self-host. No tenant id is needed.

## Wire it

```python
import os

from agents import Agent, Runner
from axonpush import AsyncAxonPush
from axonpush.integrations.openai_agents import AxonPushRunHooks

axonpush_client = AsyncAxonPush()
agent = Agent(name="research-agent", instructions="You are a research assistant.")


async def run(question: str):
    hooks = AxonPushRunHooks(axonpush_client, os.environ["AXONPUSH_CHANNEL_ID"])
    result = await Runner.run(agent, question, hooks=hooks)
    await hooks.flush(timeout=2.0)
    return result
```

`AxonPushRunHooks` subclasses the SDK's `RunHooks`, so it goes wherever `hooks=` is accepted (`Runner.run`, `Runner.run_streamed`). It needs an `AsyncAxonPush`; `mode="sync"` drops events. Build hooks per run so each run gets its own trace (they adopt the active OpenTelemetry trace when one is running). `client` and `channel_id` are positional; `agent_id` (fallback for unnamed agents), `trace_id`, `mode`, `max_pending` are keyword-only. Events carry each agent's own `name`, so multi-agent runs separate without configuration.

## What gets recorded

`agent.run.start/end`, `llm.start/end` (messages, system instructions, tool definitions, response id, output and token usage), `tool.<name>.start/end` with arguments and results, and `agent.handoff` with `from_agent` and `to_agent`. Content is sent in full; only credentials and `redact_keys` are masked.

## Flush

`await hooks.flush(timeout=2.0)` before returning from a serverless handler; `await hooks.close()` and `await axonpush_client.close()` on shutdown.

## Verify

Run once, then `traces_list` with `agent=research-agent` and `traces_get`; check model calls with `spans_list` and `kind: "model"`.
