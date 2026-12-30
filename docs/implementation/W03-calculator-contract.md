# W03 - Single-evaluation calculator contract

Date: 2026-12-29

## Scope and protocol

- This contract covers one build evaluation at the engine process boundary.
- `protocolVersion` is `1` in both directions. Any other value is rejected.
- Transport encoding is a UTF-8 JSON object. The Dart API exposes `toJson`, `fromJson`, `toJsonString`, and `fromJsonString`.
- All contract code is in Dart without Flutter widget imports:
  - `app/lib/src/calculator/calculator_contract.dart`
  - `app/lib/src/calculator/calculator_engine.dart`
  - `app/lib/calculator.dart` (exports)
- The engine interface is:

```dart
abstract interface class CalculatorEngine {
  Future<CalculatorReply> evaluate(CalculatorRequest request);
}
```

- The test double is `FakeCalculatorEngine` in `app/test/support/fake_calculator_engine.dart`; it records each request and returns a configured reply.
- The initial metrics are the W02 follow-up pair: `totalDps` (unit `dps`) and `manaCost` (unit `mana`) for PoB2 `0.28.1` with game data/tree version `1_0`.

## Request fields

| Field | JSON shape | Meaning |
|---|---|---|
| `protocolVersion` | integer | Contract version; must be `1`. |
| `requestId` | non-empty string | Correlates a reply with a request. |
| `buildRevision` | non-empty string | Identity of the exact build revision being evaluated. |
| `input` | object | Exact build input representation. `format` is `pob2Xml`; `xml` is the complete PoB2 XML text without normalization. |
| `skillGroup` | `{ "index": integer }` | 1-based selected skill group index in the build's active skill set. |
| `scenario` | `{ "enemyPreset": string, "areaLevel": integer }` | Named enemy preset and area level. |
| `engine` | `{ "version": string }` | Pinned calculator engine version, e.g. `0.28.1`. |
| `gameData` | `{ "version": string }` | Pinned game-data/tree version, e.g. `1_0`; the owner-facing game version is 1.0. |

## Reply fields

The reply echoes the request context (`protocolVersion`, `requestId`, `buildRevision`, `engine`, `gameData`, `skillGroup`, `scenario`) and carries `metrics`.

Each metric result has:

| Field | Meaning |
|---|---|
| `status` | `measured`, `missingInput`, or `unsupported`. |
| `unit` | `dps`, `mana`, or `null` when not applicable. |
| `value` | Numeric value when `measured`; `null` for `missingInput` and `unsupported`. |

- `measured` requires a unit and a numeric value. `0` is a valid measured value and remains `measured`.
- `missingInput` means the engine could not calculate the metric because required input is absent; it is not the same as zero.
- `unsupported` means the engine does not support the metric; it is not the same as missing input.
- A reply must contain both `totalDps` and `manaCost`. Unknown metric keys and missing required metrics are rejected.
- Malformed JSON, wrong field types, unknown enum values, and inconsistent metric results throw `CalculatorContractException`.
- `CalculatorReply.validateFor(request)` rejects stale/mismatched context (request ID, revision, engine, game data, skill group, or scenario).

## Paired example

Request (`app/test/fixtures/calculator_request_example.json`):

```json
{
  "protocolVersion": 1,
  "requestId": "req-0001",
  "buildRevision": "rev-0001",
  "input": {
    "format": "pob2Xml",
    "xml": "<PathOfBuilding2><Build level=\"20\" className=\"Witch\" ascendClassName=\"Lich\" targetVersion=\"0_1\" mainSocketGroup=\"3\"/><Tree><Spec treeVersion=\"1_0\" classId=\"1\" ascendClassId=\"3\"/></Tree></PathOfBuilding2>"
  },
  "skillGroup": {
    "index": 3
  },
  "scenario": {
    "enemyPreset": "Pinnacle",
    "areaLevel": 82
  },
  "engine": {
    "version": "0.28.1"
  },
  "gameData": {
    "version": "1_0"
  }
}
```

Reply (`app/test/fixtures/calculator_reply_example.json`):

```json
{
  "protocolVersion": 1,
  "requestId": "req-0001",
  "buildRevision": "rev-0001",
  "engine": {
    "version": "0.28.1"
  },
  "gameData": {
    "version": "1_0"
  },
  "skillGroup": {
    "index": 3
  },
  "scenario": {
    "enemyPreset": "Pinnacle",
    "areaLevel": 82
  },
  "metrics": {
    "totalDps": {
      "status": "measured",
      "unit": "dps",
      "value": 56.84375
    },
    "manaCost": {
      "status": "measured",
      "unit": "mana",
      "value": 12.0
    }
  }
}
```

The XML in the example is abbreviated for readability; a real request carries the complete PoB2 XML string. The metric values are the W02 follow-up baseline for this build on PoB2 `0.28.1` and game-data/tree `1_0`.

## Verification coverage

`app/test/calculator/calculator_contract_test.dart` covers:

- request and reply round trips against the paired example JSON;
- rejection of unsupported protocol versions, malformed JSON, missing fields, unknown input formats, missing metrics, and invalid measured values;
- distinct decoding of measured zero, missing input, and unsupported metric results;
- rejection of a reply that does not match its request;
- the `CalculatorEngine` interface through the `FakeCalculatorEngine` test double.
