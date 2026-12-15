---
assignees:
- claude-code
comments:
- actor: claude-code
  id: 01m9hkny2fr4h2cq2zw84zydvn
  text: 'EditorKit took the request as its card ^67yvwr4 (editorkit-29, 2026-12-10): `from start: Value` on the optional-value StepperField initializers, default `range.lowerBound`; a step up or down from no value writes `start` clamped into the range. Wait for its commit id on EditorKit main. Then: pin EditorKit to that id (or newer main), pass `from: 0`, merge branch wip/t1ftgpv-optional-number (cecb4168, ^t1ftgpv), add the unit test, one full unit and hosted run.'
  timestamp: 2026-12-11T03:52:18.767295+00:00
- actor: claude-code
  id: 01m9hvv159by7gmr9ny8b0v4wd
  text: 'EditorKit ^67yvwr4 is on EditorKit main at d76dfec7 (editorkit-29, 2026-12-11). The optional-value StepperField inits take `from start: Value? = nil` after `step:`: generic `StepperField(model:id:value:in:step:from:format:typedValues:)`; integer and floating-point `StepperField(model:id:value:in:step:from:typedValues:)`. A step up or down from no value writes `start` clamped into the range (the start itself, not start + step); nil is the lower bound. This card and ^t1ftgpv can go now: pin EditorKit d76dfec7 or newer, pass `from: 0`, bring in wip/t1ftgpv-optional-number (cecb4168), unit test (a step up or down in an empty field with no minimum writes 0; with a minimum above 0 it writes the minimum), full runs. The ToggleField description (EditorKit ^aj76wwm, for ^wpvq9v2) is NOT on main yet.'
  timestamp: 2026-12-11T06:14:54.377042+00:00
- actor: claude-code
  id: 01m9vr723ndef9ksprdshwzdfe
  text: 'Done. Pin c78b87c8 (already on main) contains EditorKit d76dfec7 (`from start:`). ElicitationNumberField.stepStart = 0 is passed as `from:` for the integer and floating-point steppers. RED: aStepUpOf/aStepDownOfAFieldWithNoMinimumAndNoAnswerGoesToZero got -9007199254740991. GREEN: ElicitationFieldControlTests 18 passed; hosted ElicitationNumberFieldEditingHostedTests and ElicitationFieldViewsHostedTests 33 passed. A bounded field (minimum 1) still steps to the minimum (existing test).'
  timestamp: 2026-12-15T02:23:58.581735+00:00
position_column: done
position_ordinal: ffffffffffbf80
title: A step from no answer in a number field with no minimum goes to -9007199254740991
---
Found in ^t1ftgpv. The number field of an elicitation card now binds EditorKit's optional-value `StepperField`. EditorKit's contract: a step from no value, up or down, goes to the lower bound of the range (`StepperFieldAction`: `guard let value else { return range.lowerBound }`). A field with no `minimum` has an open lower end: `ElicitationNumberField.integerStepperRange(minimum: nil, …)` starts at -9007199254740991 (2^53 - 1), and `stepperRange(minimum: nil, …)` starts at -Double.greatestFiniteMagnitude. So one press of Up or Down (or ↑/↓ in the input) in an empty field with no minimum writes that huge negative number. Before ^t1ftgpv, the field showed 0 and a step up went to 1. This is read from the source, not seen in a run.

Expected: a step from no answer goes to a near number: 0 clamped into the range (or the minimum when there is one).

Needs EditorKit: a start value of a step from no value (for example `StepperField(…, value: Binding<Value?>, in:, step:, from start: Value)`, clamped into the range). Ask EditorKit; do not change EditorKit from AgentViewKit. Then pass 0 as the start and add a unit test in `ElicitationFieldControlTests` (a step up in `stepperField()` with no answer writes 0 or 1 per the chosen contract). #bug #elicitation #editorkit