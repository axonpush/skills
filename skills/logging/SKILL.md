---
name: logging
description: Forward Python stdlib `logging` records (including Django `LOGGING` dict-config, Flask and FastAPI/Uvicorn loggers) to axonpush as OpenTelemetry-shaped app.log events that join the active trace. Attaches `AxonPushLoggingHandler` so existing `logger.info(...)` calls are captured without rewrites. Use when a Python project logs through the `logging` module.
---

# axonpush + Python `logging`

`axonpush.integrations.logging_handler.AxonPushLoggingHandler` ships each log record as an `app.log` event (`agent.log` with `source="agent"`), shaped like an OpenTelemetry log record: `body`, `severityNumber`/`severityText`, `attributes` (code location, logger name, process, thread, plus everything in `extra={...}`) and `resource` (`service.name`, `service.version`, `deployment.environment`). Records logged inside a traced request carry that trace id, so they sit on the run's timeline. axonpush's own loggers are excluded so the handler cannot feed back on itself.

Docs: https://docs.axonpush.xyz/sdk/integrations/logging/

## Install and configure

`pip install axonpush` (no extra needed). Environment:

- `AXONPUSH_API_KEY`: a key with `events:publish`
- `AXONPUSH_CHANNEL_ID`: the channel to publish to (the default channel works; find it with `apps_list` then `channels_list`, or in the dashboard)
- optional `AXONPUSH_BASE_URL` (self-host), `AXONPUSH_ENVIRONMENT` (an existing environment slug)

## Attach the handler

Reuse the app's `AxonPush` client if it has one:

```python
import logging
import os

from axonpush import AxonPush
from axonpush.integrations.logging_handler import AxonPushLoggingHandler

client = AxonPush()
handler = AxonPushLoggingHandler(
    client=client,
    channel_id=os.environ["AXONPUSH_CHANNEL_ID"],
    service_name="my-api",
)
root = logging.getLogger()
root.addHandler(handler)
root.setLevel(logging.INFO)
```

Every argument is keyword-only. Pass either `client=` or the credential keywords (`api_key`, `tenant_id`, `base_url`), not both. With neither, the handler builds its own client from `AXONPUSH_API_KEY`, `AXONPUSH_TENANT_ID` and `AXONPUSH_BASE_URL`, which is what makes dict-config work. On that path `AXONPUSH_TENANT_ID` is required (the organisation id, from `user_me` or the dashboard) even though the rest of the SDK does not need it; passing `client=` avoids it. Other options: `source` (`"app"` or `"agent"`), `service_version`, `environment`, `agent_id`, `level`, `exclude_loggers`, `mode` (`"background"` default, or `"sync"`), `queue_size`, `shutdown_timeout`.

## Django

Dict-config passes extra keys as constructor arguments. The handler builds its own client here, so set `AXONPUSH_TENANT_ID` as well:

```python
LOGGING = {
    "version": 1,
    "disable_existing_loggers": False,
    "handlers": {
        "axonpush": {
            "class": "axonpush.integrations.logging_handler.AxonPushLoggingHandler",
            "channel_id": os.environ["AXONPUSH_CHANNEL_ID"],
            "service_name": "my-django-app",
            "level": "INFO",
        },
        "console": {"class": "logging.StreamHandler", "level": "INFO"},
    },
    "root": {"handlers": ["console", "axonpush"], "level": "INFO"},
}
```

`axonpush` does not need to be in `INSTALLED_APPS`.

## Flush

Background mode queues records and a daemon thread publishes them. On serverless hosts or short scripts call `handler.flush(timeout=2.0)` before the process ends; `handler.close()` (or `logging.shutdown()`) drains the queue.

## Verify

Log one line inside a traced request, then find it with `events_search` or on the run in `traces_get`.
