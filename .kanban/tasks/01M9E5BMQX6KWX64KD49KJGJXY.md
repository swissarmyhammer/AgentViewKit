---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9f0pxzpeemwfpxjsjqr60f8
  text: |-
    Research (lane elog). Root cause from the code:
    - The test wrote a MARKER with os.Logger, then at once read `OSLogStore(scope: .currentProcessIdentifier)` from a start date. Nothing makes the write visible to the read: os_log hands the entry to logd through the firehose buffer, asynchronously, and logd can also drop entries under load. So under a loaded full run the snapshot can lack the marker -> the check at the `messages.contains { marker }` line fails. Repeat runs would not fix it; there is no event that tells "the entry is in the store".
    - Worse: the absence check read a stream the accepted answer never reaches. `model` is FoundationModelsACPClient's `SessionModel`; `acceptElicitation` is in the client package, which logs ONLY through swift-log (`Logger(label: ACPClientTelemetry.logLabel)`), and its ACPClientTelemetryVocabularyTests forbid `os` in its sources. AgentViewKitTests bootstraps no swift-log backend, so client records went to swift-log's default stdout handler, never to os_log. ScriptedWireAgent writes no log, and ScriptedSession gives the connection `ACPLogger.disabled`. No kit os.Logger is on the accept path.
    - The family seam for this exists: `TelemetryCapture` (FoundationModelsExtras product `TelemetryTestSupport`). It bootstraps swift-log one time per process with a handler that routes each record to the capture of its task (task-local + ServiceContext), synchronously, and after the body records an issue for each span/log/metric place that holds a forbidden string. FoundationModelsACPClient's own SensitiveElicitationTests uses it, and its comment says it does not read the OSLog store (about six seconds a read).
    Plan: run the test in `TelemetryCapture.run(forbidding: [secret])`, open the ScriptedSession inside it, write the marker with swift-log `Logger(label:)` (proves the global routing reaches the capture of this task), check the marker in `context.logRecords`, and prove the secret really went to the agent so the absence check examines a real answer. Drop the OSLogStore read. Needs test-only package deps: FoundationModelsExtras (TelemetryTestSupport) and swift-log (Logging); both are already in the graph through FoundationModelsACPClient.
  timestamp: 2026-12-10T03:42:19.638405+00:00
- actor: claude-code
  id: 01m9f153kw5bhbrf0cm5ggpjt1
  text: 'Build note (not caused by this change): a fresh resolve of AgentViewKit fails today in a dependency. FoundationModelsExtras main (2ba803a, the safety-defaults audit of 2026-12-09) adds the requirement `nameHints` to `GraphQLEndpoint`; FoundationModelsACPClient main (aa4d544) `SAHGraphQLEndpoint` does not have it -> "type ''SAHGraphQLEndpoint'' does not conform to protocol ''GraphQLEndpoint''". Package.resolved is gitignored, so each new worktree folder on the remote resolves the tip. Workaround for this lane: copied the main checkout''s Package.resolved (Extras 3c82ed2, ACPClient aa4d544) into the worktree; it is not committed. The family must fix ACPClient for the new Extras requirement.'
  timestamp: 2026-12-10T03:50:04.156008+00:00
position_column: done
position_ordinal: ffffffffffa880
title: 'SensitiveElicitationTests: the system-log check failed once (acceptedSensitiveAnswerIsNotInTheModelOrTheLog)'
---
Seen in the full unit run of qtwwnmt (2026-12-09, remote, branch watcher-gaps 043855c9; the change does not touch elicitation): `SensitiveElicitationTests.acceptedSensitiveAnswerIsNotInTheModelOrTheLog` failed at SensitiveElicitationTests.swift:275, the check that the MARKER line is in the system log (read back from os_log). Likely the log read races the log write under load (the unified log is asynchronous). Reason from the code (no repeat runs): how the test reads the log (OSLogStore? a time window?), what makes the marker visible; make the read wait for the marker by an event or a bounded read with a second end, or log through a test sink (a LogHandler the test owns) instead of the system log, so the test is deterministic. Keep the security property: the secret never reaches the model or the log. #test #bug