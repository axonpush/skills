---
name: pino
description: Ship pino log records to axonpush as OpenTelemetry-shaped app.log events through a non-blocking destination stream from `createAxonPushPinoStream`. Use when a Node.js or TypeScript project logs with pino (`pino` in package.json).
---

# axonpush + pino

Docs: https://docs.axonpush.xyz/sdk-ts/integrations/pino/

## Install and configure

`npm install @axonpush/sdk pino` (pino 9 or later; an optional peer dependency). Environment: `AXONPUSH_API_KEY` (a key with `events:publish`) and `AXONPUSH_CHANNEL_ID` (the default channel works; find it with `apps_list` then `channels_list`). Optional `AXONPUSH_BASE_URL` for self-host.

## Build the stream

```ts
import pino from "pino";
import { AxonPush } from "@axonpush/sdk";
import { createAxonPushPinoStream } from "@axonpush/sdk/integrations/pino";

const client = new AxonPush();
const stream = createAxonPushPinoStream({
  client,
  channelId: process.env.AXONPUSH_CHANNEL_ID!,
  serviceName: "my-api",
});

const log = pino({ level: "info" }, stream);
log.info({ userId: 42 }, "user signed in");
```

To keep stdout output as well, combine streams with `pino.multistream([{ stream: process.stdout }, { stream }])`. Options beyond `client` and `channelId`: `serviceName`, `serviceVersion`, `environment`, `agentId`, `mode` (`"background"` default, `"sync"` or `"bullmq"`), `queueSize`, `overflowPolicy`, `shutdownTimeoutMs`.

Structured fields become OpenTelemetry `attributes`; pino levels map to OTel severities. Records logged inside a traced request carry its trace id.

## Flush

`write()` only enqueues. On serverless hosts, `await stream.flush()` at the end of each invocation (or wrap the handler with `flushAfterInvocation(stream, handler)` from the same module); `await stream.close()` on shutdown.

## Verify

Log one line, then check `events_search` or the run's trace.
