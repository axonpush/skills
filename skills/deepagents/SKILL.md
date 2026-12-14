---
name: deepagents
description: Trace a Python LangChain Deep Agents project (`deepagents`, `create_deep_agent`) with axonpush using `AxonPushDeepAgentHandler`. Records planning (`write_todos`), sub-agent hand-offs (`task`), virtual filesystem and sandbox tool calls as distinct events, plus every model and tool call in full, on one trace. Use when the project imports `deepagents`.
---

# axonpush + Deep Agents (Python)

Docs: https://docs.axonpush.xyz/sdk/integrations/deepagents/

Deep Agents run on LangGraph, so this is a LangChain callback handler (see the `langchain` skill for the shared behaviour) that also knows what the built-in tools mean.

## Install and configure

Install `axonpush[deepagents]` (`uv add "axonpush[deepagents]"` or equivalent). Python 3.11 or newer.

Environment: `AXONPUSH_API_KEY` (a key with `events:publish`), `AXONPUSH_CHANNEL_ID` (the default channel works; `apps_list` then `channels_list`), optional `AXONPUSH_BASE_URL` for self-host. No tenant id is needed.

## Wire it

```python
import os

from deepagents import create_deep_agent
from axonpush import AxonPush
from axonpush.integrations.deepagents import AxonPushDeepAgentHandler

axonpush_client = AxonPush()

agent = create_deep_agent(
    model="anthropic:claude-sonnet-5-5",
    tools=[my_tool],
    system_prompt="You are a research assistant.",
)


def run(question: str):
    handler = AxonPushDeepAgentHandler(
        axonpush_client,
        os.environ["AXONPUSH_CHANNEL_ID"],
        agent_id="deep-agent",
    )
    return agent.invoke(
        {"messages": [{"role": "user", "content": question}]},
        config={"callbacks": [handler]},
    )
```

Build the handler per run so each run gets its own trace (it adopts the active OpenTelemetry trace when one is running). Async code uses `AsyncAxonPush` with `AsyncAxonPushDeepAgentHandler`; `get_deepagent_handler(client, channel_id, **kwargs)` picks the class from the client. `client` and `channel_id` are positional; `agent_id` (default `"deepagent"`), `trace_id`, `metadata`, `mode`, `queue_size` and `shutdown_timeout` are keyword-only.

## What gets recorded

Chain, model and tool events as in the LangChain handler, with content in full. Built-in tools are classified: `write_todos` gives `planning.update` / `planning.complete`; `task` gives `subagent.spawn` (an `agent.handoff`) / `subagent.complete`; `read_file`, `ls`, `glob`, `grep` give `filesystem.read`; `write_file`, `edit_file` give `filesystem.write`; `execute` gives `sandbox.execute`. Sub-agent, tool and model events nest under the root graph run through parent span ids.

## Flush

Call `handler.flush(timeout=2.0)` (async: `await handler.aflush(timeout=2.0)`) before a serverless function or script returns.

## Verify

Run the agent once, then `traces_list` with `agent=deep-agent` and `traces_get`; check that the sub-agent hand-off and tool calls are nested in the run.
