---
name: loguru
description: Forward Loguru records to axonpush as OpenTelemetry-shaped app.log events that join the active trace, with `create_axonpush_loguru_sink` and `logger.add(sink, serialize=True)`. Use when a Python project logs with loguru (`loguru` in pyproject.toml or requirements.txt).
---

# axonpush + Loguru

Docs: https://docs.axonpush.xyz/sdk/integrations/loguru/

## Install and configure

`pip install "axonpush[loguru]"` (tested with `loguru>=0.7,<1.0`). Environment: `AXONPUSH_API_KEY` (a key with `events:publish`) and `AXONPUSH_CHANNEL_ID` (the default channel works; find it with `apps_list` then `channels_list`). Optional `AXONPUSH_BASE_URL` for self-host.

## Add the sink

```python
import os

from loguru import logger
from axonpush import AxonPush
from axonpush.integrations.loguru import create_axonpush_loguru_sink

client = AxonPush()
sink = create_axonpush_loguru_sink(
    client=client,
    channel_id=os.environ["AXONPUSH_CHANNEL_ID"],
    service_name="my-api",
)
logger.add(sink, serialize=True)
```

`serialize=True` is required: the sink parses Loguru's JSON record and cannot recover structured fields from a formatted message. Every argument is keyword-only; `client` and `channel_id` are required. Other options: `source` (`"app"` gives `app.log`, `"agent"` gives `agent.log`), `service_version`, `environment`, `agent_id`, `mode` (`"background"` default or `"sync"`), `queue_size`, `shutdown_timeout`.

Keyword arguments and `logger.bind(...)` context become `attributes`; exceptions add `exception.type` and `exception.message`. Records logged inside a traced request carry its trace id.

## Flush

`logger.remove()` closes the sink and drains its queue. On serverless hosts or short scripts, call it (or `sink.flush()`) before exit. The client stays owned by the caller.

## Verify

`logger.info("hello from loguru", user_id=42)` then check `events_search` or the run's trace.
