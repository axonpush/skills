---
name: print-capture
description: Capture Python `print()` output and stderr from agent code into axonpush, one app or agent log event per line, without changing what the terminal shows. Uses `setup_print_capture`. Use when a Python agent narrates its work with print statements instead of a logging library.
---

# axonpush print capture

`setup_print_capture` tees `sys.stdout` and `sys.stderr`: it writes to the real stream first, then publishes each completed line as an `agent.log` event (default `source="agent"`; `"app"` gives `app.log`), so narration appears on the run's timeline next to traced model and tool calls. Prefer `logging`, `loguru` or `structlog` when the project already uses one.

Docs: https://docs.axonpush.xyz/sdk/integrations/print-capture/

## Install and configure

`pip install axonpush` (stdlib only). Environment: `AXONPUSH_API_KEY` (a key with `events:publish`) and `AXONPUSH_CHANNEL_ID` (the default channel works; find it with `apps_list` then `channels_list`).

## Set it up

```python
import os

from axonpush import AxonPush
from axonpush.integrations.print_capture import setup_print_capture

client = AxonPush()

with setup_print_capture(client, os.environ["AXONPUSH_CHANNEL_ID"], agent_id="my-agent", service_name="my-agent"):
    run_agent()
```

`client` and `channel_id` are positional; `agent_id`, `source`, `service_name`, `mode`, `queue_size` and `shutdown_timeout` are keyword-only. Without the `with` block, keep the returned handle and call `handle.flush()` and `handle.unpatch()` when done. Restore the streams before spawning subprocesses or tearing down tests; an `atexit` hook unpatches anything left at exit.

Every printed line is sent as is. Make sure the agent does not print secrets or personal data the user does not want stored.

## Verify

Print a line inside a run, then check `events_search` or the run's trace.
