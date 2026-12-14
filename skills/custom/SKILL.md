---
name: custom
description: Trace a Python agent that has no supported framework integration (its own agent loop, or direct calls to OpenAI, Gemini, Bedrock, Mistral or a local model) with axonpush's OpenTelemetry-native `axonpush.telemetry` module, recording each model and tool call as a standard gen_ai span with content and token usage. Also covers `events.publish` for one-off agent events. Use when the code calls a model directly and no other axonpush skill fits.
---

# Trace custom Python agent code

Docs: https://docs.axonpush.xyz/sdk/telemetry/

`axonpush.telemetry` reuses the app's own OpenTelemetry `TracerProvider` (or creates one), adds a batch processor and exports standard OTLP to `{AXONPUSH_BASE_URL}/v1/traces`. Spans follow the OpenTelemetry GenAI conventions, so they also work with any other OTLP backend.

Do not double-instrument: if a framework integration or an OpenTelemetry instrumentation library already records a model call, do not also wrap it.

## Install and configure

Install `axonpush[otel]`. Environment: `AXONPUSH_API_KEY` (a key with `events:publish`), optional `AXONPUSH_BASE_URL` (self-host), `AXONPUSH_CHANNEL_ID` (optional: without it, spans land in the app's `otlp-traces` channel). No tenant id is needed.

## Configure once at startup

```python
from axonpush.telemetry import configure_telemetry

telemetry = configure_telemetry(service_name="my-agent", environment="prod")
tracer = telemetry.tracer()
```

Every keyword is optional (`base_url`, `api_key`, `channel_id`, `service_name`, `environment`, `service_version`, `tracer_provider`, `client`, `redact_keys`). It attaches to an existing SDK `TracerProvider` instead of replacing it, and calling it twice for the same endpoint and channel is a no-op.

## Wrap each model call

```python
from axonpush.telemetry import genai_span, record_genai_content, record_genai_response

with genai_span(tracer, operation="chat", request_model="gpt-4o", system="openai", agent_name="support-agent") as span:
    response = openai_client.chat.completions.create(model="gpt-4o", messages=messages, tools=tools)
    usage = response.usage
    record_genai_response(
        span,
        response_model=response.model,
        finish_reasons=[c.finish_reason for c in response.choices],
        input_tokens=usage.prompt_tokens,
        output_tokens=usage.completion_tokens,
    )
    record_genai_content(
        span,
        input_messages=messages,
        output_messages=[response.choices[0].message.model_dump()],
        tool_definitions=tools,
        handle=telemetry,
    )
```

`genai_span` starts a CLIENT span named `"{operation} {request_model}"` with `gen_ai.operation.name`, `gen_ai.request.model`, `gen_ai.provider.name` (from `system`) and `gen_ai.agent.name`. `record_genai_response` also takes `reasoning_tokens`, `cache_read_tokens` and `cache_write_tokens`. Map the provider's response fields to these arguments; the example uses the OpenAI client.

## Tool calls and the agent run

Use the same tracer. Wrap the whole run in one span so model and tool calls nest under it:

```python
with tracer.start_as_current_span("invoke_agent support-agent") as run:
    run.set_attribute("gen_ai.operation.name", "invoke_agent")
    run.set_attribute("gen_ai.agent.name", "support-agent")
    ...
    with tracer.start_as_current_span(f"execute_tool {name}") as tool_span:
        tool_span.set_attribute("gen_ai.operation.name", "execute_tool")
        tool_span.set_attribute("gen_ai.tool.name", name)
        result = run_tool(name, args)
        record_genai_content(tool_span, tool_call_arguments=args, tool_call_result=result, handle=telemetry)
```

## Content

`record_genai_content` records content in full. Only credentials (secret-named keys, Bearer tokens, JWTs, `ak_` keys, private keys, secret URL query values) and keys in `redact_keys` are masked. Ask the user before recording fields that hold personal data they do not want stored, and add those keys to `redact_keys`.

## Flush

The processor batches spans. Call `telemetry.flush()` at the end of each serverless invocation or script, and `telemetry.shutdown()` on exit.

## One-off events

For a discrete agent event that is not a span (a decision, a hand-off note), publish to the events API. It joins the active OpenTelemetry trace automatically:

```python
import os
from axonpush import AxonPush

client = AxonPush()
client.events.publish(
    "refund.decided",
    {"amount": 40, "reason": "duplicate charge"},
    os.environ["AXONPUSH_CHANNEL_ID"],
    agent_name="support-agent",
    event_type="agent.message",
)
```

`agent_name` is sent as `gen_ai.agent.name`, which groups the event under that agent. It is newer than the 0.0.22 changelog: if the installed `events.publish` has no `agent_name` parameter, pass `agent_id=` instead.

## Verify

Run one request, then `traces_list` with `agent=support-agent` and `traces_get`; `spans_list` with `kind: "model"` should show the model, token counts and messages.
