---
name: structlog
description: Forward structlog events to axonpush as OpenTelemetry-shaped app.log events that join the active trace, by adding the non-destructive `axonpush_structlog_processor` before the renderer. Use when a Python project logs with structlog (`structlog` in pyproject.toml or requirements.txt).
---

# axonpush + structlog

Docs: https://docs.axonpush.xyz/sdk/integrations/structlog/

## Install and configure

`pip install "axonpush[structlog]"` (tested with `structlog>=24.0,<26`). Environment: `AXONPUSH_API_KEY` (a key with `events:publish`) and `AXONPUSH_CHANNEL_ID` (the default channel works; find it with `apps_list` then `channels_list`). Optional `AXONPUSH_BASE_URL` for self-host.

## Add the processor

```python
import os

import structlog
from axonpush import AxonPush
from axonpush.integrations.structlog import axonpush_structlog_processor

client = AxonPush()
forwarder = axonpush_structlog_processor(
    client=client,
    channel_id=os.environ["AXONPUSH_CHANNEL_ID"],
    service_name="my-api",
)

structlog.configure(
    processors=[
        structlog.processors.add_log_level,
        structlog.processors.TimeStamper(fmt="iso"),
        forwarder,
        structlog.processors.JSONRenderer(),
    ],
)
```

Place it after the processors that enrich the event dict and before the renderer (`JSONRenderer`, `KeyValueRenderer`, `ConsoleRenderer`), which collapse the dict to a string. The processor returns the event dict unchanged. Every argument is keyword-only; `client` and `channel_id` are required. Other options: `source`, `service_version`, `environment`, `agent_id`, `mode`, `queue_size`, `shutdown_timeout`.

## Flush

On serverless hosts or short scripts call `forwarder.flush()` before exit, and `forwarder.close()` on shutdown.

## Verify

`structlog.get_logger().info("hello from structlog", user="alice")` then check `events_search` or the run's trace for `user` in the attributes.
