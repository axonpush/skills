---
name: go
description: Trace a Go AI agent or LLM service with the axonpush Go SDK (`github.com/axonpush/sdks/packages/go`). Records agent runs, model calls with messages and tokens, tool calls and sub-agent hand-offs with `client.Agents.Run`, sends log/slog records on the same trace with `axonpush.NewLogHandler`, and exports OpenTelemetry GenAI spans with the `otel` module (`axonpushotel.Install`, `StartGenAISpan`). Use when the project has a go.mod and calls a model or runs an agent loop in Go.
---

# axonpush + Go

Source and README: `packages/go` in [axonpush/sdks](https://github.com/axonpush/sdks). The core module (`github.com/axonpush/sdks/packages/go`, package `axonpush`, Go 1.24+) uses only the standard library. OpenTelemetry export is the separate module `github.com/axonpush/sdks/packages/go/otel` (package `axonpushotel`, Go 1.26+).

## Install and configure

```bash
go get github.com/axonpush/sdks/packages/go@v0.0.1
go get github.com/axonpush/sdks/packages/go/otel@v0.0.1   # only for OpenTelemetry export
```

If `go get` cannot resolve the version, the module tag is not published yet; tell the user rather than pointing at a fork or a local path.

Environment (git-ignored env file): `AXONPUSH_API_KEY` (a key with `events:publish`; see `axonpush-integrate` for the claim-link flow), optional `AXONPUSH_BASE_URL` (self-host), `AXONPUSH_ENVIRONMENT` (an existing environment slug), `AXONPUSH_CHANNEL_ID` (optional; the organisation's default channel is used otherwise) and `AXONPUSH_REDACT_KEYS`. No tenant or organisation id is needed.

Create one client at startup and share it. Options override the environment: `WithAPIKey`, `WithBaseURL`, `WithChannelID`, `WithEnvironment`, `WithFailOpen`, `WithRedactKeys`, `WithTimeout`, `WithMaxRetries`, `WithTraceSource`.

```go
import axonpush "github.com/axonpush/sdks/packages/go"

client, err := axonpush.New()
if err != nil {
	log.Fatal(err)
}
```

## Trace agent runs (default path)

```go
err := client.Agents.Run(ctx, "support", func(ctx context.Context, run *axonpush.AgentRun) error {
	started := time.Now()
	reply, usage, err := llm.Chat(ctx, messages)
	run.ModelCall(ctx, axonpush.ModelCall{
		Model:          "gpt-4o",
		Provider:       "openai",
		InputTokens:    usage.Input,
		OutputTokens:   usage.Output,
		InputMessages:  messages,
		OutputMessages: reply,
		StartedAt:      started,
		Duration:       time.Since(started),
		Err:            err,
	})
	if err != nil {
		return err
	}
	order, err := axonpush.RunTool(ctx, run, "lookup_order", map[string]any{"id": orderID},
		func(ctx context.Context) (Order, error) { return orders.Get(ctx, orderID) })
	if err != nil {
		return err
	}
	run.SetOutput(order.Status)
	return run.SubAgent(ctx, "refunds", refundAgent)
}, axonpush.WithInput(question))
```

`llm`, `orders` and `refundAgent` stand for the app's own code; map the model client's real response to the `ModelCall` fields (`Model`, `Provider`, `ResponseModel`, `Operation`, token counts including cache and reasoning, `CostUSD`, `InputMessages`, `OutputMessages`, `SystemInstructions`, `FinishReasons`, `StartedAt`, `Duration`, `Err`). A run publishes `agent.start` / `agent.end`, model calls become `chat` spans, tool calls `execute_tool` spans with arguments, result and duration, and sub-agents an `agent.handoff` plus a child run. An error is recorded once and returned unchanged. Events go out in the background and `Run` waits for them before returning, so no extra flush is needed. Pass the `ctx` the callback receives to everything inside the run so it nests.

Content is recorded in full; only credentials and `WithRedactKeys` keys are masked. Tell the user what is captured.

## One-off events

```go
_, err := client.Events.Publish(ctx, axonpush.PublishParams{
	Identifier: "refund.decided",
	AgentName:  "support",
	Payload:    map[string]any{"amount": 40},
})
```

The event joins the active span in `ctx` (an agent run, a tool call, or the OpenTelemetry span when the client uses `WithTraceSource(axonpushotel.TraceSource)`), else starts a new W3C trace.

## Logs with log/slog

```go
handler := axonpush.NewLogHandler(client, &axonpush.LogHandlerOptions{
	Next: slog.NewTextHandler(os.Stderr, nil),
})
defer handler.Close(context.Background())
slog.SetDefault(slog.New(handler))

slog.InfoContext(ctx, "refund issued", "order", orderID)
```

Records become `app.log` events (set `EventType: axonpush.EventAgentLog` for agent output) on the span active in the context they are logged with. Keep `Next` so console output stays. Options: `Level`, `ChannelID`, `AgentID`, `QueueSize`, `AddSource`. Use the `...Context` slog functions so records join the trace. Call `handler.Flush(ctx)` at the end of a serverless invocation.

## OpenTelemetry

When the service already uses OpenTelemetry, or model calls are better as spans:

```go
import axonpushotel "github.com/axonpush/sdks/packages/go/otel"

client, err := axonpush.New(axonpush.WithTraceSource(axonpushotel.TraceSource))
tel, err := axonpushotel.Install(ctx, axonpushotel.Config{Client: client, ServiceName: "support-agent"})
defer tel.Shutdown(context.Background())

ctx, span := axonpushotel.StartGenAISpan(ctx, tel.Tracer(""), axonpushotel.GenAISpan{
	Operation: "chat", RequestModel: "gpt-4o", Provider: "openai", AgentName: "support",
})
axonpushotel.RecordContent(span, axonpushotel.Content{InputMessages: messages, OutputMessages: reply}, client.RedactKeys()...)
axonpushotel.RecordResponse(span, axonpushotel.Response{InputTokens: 12, OutputTokens: 40, FinishReasons: []string{"stop"}})
span.End()
```

`Install` attaches an OTLP/HTTP exporter (`{base URL}/v1/traces`) to `Config.TracerProvider`, else to the global SDK provider, and only creates and registers a provider when none exists, so existing instrumentation keeps working. Call `tel.Flush(ctx)` at the end of serverless invocations. A service that only needs its existing spans exported can instead point the stock OTLP exporter at axonpush (see `otel-python` for the endpoint and headers; they are the same for Go).

Pick one plane per model call: a GenAI span or `client.Agents`, not both.

## Errors and fail-open

Telemetry calls (`Events.Publish`, the log handler, agent runs, `Observe`, `Identify`) fail open: when axonpush is unreachable they return nil, and the app keeps working. Authentication and validation errors still surface. Management calls return `*axonpush.Error`; match with `errors.Is(err, axonpush.ErrNotFound)` and the other sentinels (`ErrAuthentication`, `ErrForbidden`, `ErrValidation`, `ErrConflict`, `ErrRateLimited`, `ErrServer`, `ErrConnection`, `ErrMissingAPIKey`) or `axonpush.IsRetryable(err)`.

## Also in the SDK

Generated resources for every API area (`client.Traces`, `client.Errors`, `client.Datasets`, `client.Workflows` and more), `client.Observe` / `client.Identify` for workspace activity (see `axonpush-integrate`'s business activity reference), `EvidenceRecorder` (see `axonpush-compliance`) and `VerifyWebhookV2` for webhook signatures.

## Verify

Run one request, then `traces_list` with `agent=support` and `traces_get`; the model call, tool call and hand-off should nest under the run.
