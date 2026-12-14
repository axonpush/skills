---
name: crewai
description: Trace a Python CrewAI project (`crewai` package) with axonpush using `AxonPushCrewCallbacks` as the crew's step and task callbacks. Records crew start and end, agent steps, tool calls with arguments and results, and task outputs on one trace. Use when the project imports `crewai` and calls `crew.kickoff()`.
---

# axonpush + CrewAI (Python)

Docs: https://docs.axonpush.xyz/sdk/integrations/crewai/

## Install and configure

Install `axonpush[crewai]` (`uv add "axonpush[crewai]"` or equivalent). CrewAI needs Python 3.11 or newer; tested with `crewai>=0.50.0,<2.0`.

Environment: `AXONPUSH_API_KEY` (a key with `events:publish`), `AXONPUSH_CHANNEL_ID` (the default channel works; `apps_list` then `channels_list`), optional `AXONPUSH_BASE_URL` for self-host. No tenant id is needed.

## Wire it

```python
import os

from crewai import Crew
from axonpush import AxonPush
from axonpush.integrations.crewai import AxonPushCrewCallbacks

axonpush_client = AxonPush()


def run_crew(inputs: dict):
    callbacks = AxonPushCrewCallbacks(axonpush_client, os.environ["AXONPUSH_CHANNEL_ID"], agent_id="crew")
    crew = Crew(
        agents=[...],
        tasks=[...],
        step_callback=callbacks.on_step,
        task_callback=callbacks.on_task_complete,
    )
    callbacks.on_crew_start()
    result = crew.kickoff(inputs=inputs)
    callbacks.on_crew_end(result)
    callbacks.flush(timeout=2.0)
    return result
```

CrewAI has no crew-level hook, so `on_crew_start()` and `on_crew_end(result)` bracket the run yourself. Build one callbacks object per kickoff so each run is its own trace. The integration is sync-only and takes an `AxonPush`. `client` and `channel_id` are positional; `agent_id` (a fallback; steps are attributed to the step's own agent name), `trace_id`, `mode`, `queue_size` and `shutdown_timeout` are keyword-only.

## What gets recorded

`crew.start`, `agent.step` (thoughts), `tool.<name>.start` and `tool.<name>.end` with arguments and results, `task.complete` with the task output, and `crew.end`. Content is sent in full; only credentials and `redact_keys` are masked.

## Verify

Kick off the crew once, then `traces_list` with `agent=crew` (or the agent role names) and `traces_get`.
