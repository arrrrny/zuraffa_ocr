This page is a precise field guide to four of the typed failures the Zuraffa OCR stack can surface: `port_not_wired`, `channel_not_wired`, `timeout`, and `malformed_response`. Rather than re-explaining the full taxonomy, it isolates these four codes — where each one is constructed, which layer owns it, what exception type carries it, and whether the `recoverable` flag marks it as retry-able. The central insight is that these four codes are not peers: they sit at **four different layers of a defense-in-depth wiring and transport model**, and two of them (`port_not_wired`, `channel_not_wired`) are configuration-time guards that exist specifically to prevent a null dereference from ever reaching the caller.

## The Four Codes at a Glance
Before examining each code individually, it helps to see that they originate at distinct architectural layers. A call flows downward from the service facade, through the adapter's registration seam, into the shared transport envelope, and finally into the port's payload decoder — and each layer contributes its own guard. The diagram below traces that path; read it top-to-bottom as the lifecycle of a single `invoke` call, with the failure code each layer can raise annotated on the right.

```mermaid
flowchart TD
    A["OcrService.call / supported"] -->|"no OcrPort registered"| P["port_not_wired<br/>(OcrException, core)"]
    A --> B["Adapter registration seam<br/>registerAndroidOcrDependencies"]
    B -->|"no channel injected"| C["channel_not_wired<br/>(adapter exception)"]
    B --> D["PlatformOcrEnvelope.call"]
    D -->|"exceeds timeout window"| T["timeout<br/>(recoverable: true)"]
    D -->|"non-map payload"| M1["malformed_response<br/>(envelope)"]
    D --> E["Port.invoke decode"]
    E -->|"values is not a List"| M2["malformed_response<br/>(port decode)"]
```

The two wiring guards (`port_not_wired`, `channel_not_wired`) fire **before** any platform work begins and are always non-recoverable, because they signal a missing dependency that the developer must supply. The two runtime guards (`timeout`, `malformed_response`) fire **during** a call and split on recoverability: `timeout` is the only recoverable code of the four, while `malformed_response` is structural and non-recoverable. All four are carried by a shared exception shape — a `code`, a `message`, and a `recoverable` boolean — defined once in the core and mirrored by each adapter's own exception class.

Sources: [ocr_exception.dart](packages/zuraffa_ocr/lib/src/ocr_exception.dart#L1-L16), [android_ocr_exception.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_exception.dart#L1-L16)

| Code | Layer | Exception Type | `recoverable` | Trigger |
|------|-------|----------------|---------------|---------|
| `port_not_wired` | Core service | `OcrException` | `false` | No `OcrPort` registered at resolve time |
| `channel_not_wired` | Adapter registration | `AndroidOcrException` / `IosOcrException` / `MacosOcrException` | `false` | No channel injected into the adapter |
| `timeout` | Transport envelope | Adapter exception (via `onTyped`) | `true` | Call exceeds the timeout window |
| `malformed_response` | Envelope **and** port decode | Adapter exception | `false` | Non-map payload, or missing value list |

## port_not_wired: The Missing-Adapter Guard
`port_not_wired` is the outermost safety net, owned entirely by the core `zuraffa_ocr` package and expressed as a plain `OcrException`. It exists because the service is registered lazily and may be resolved before any platform adapter has registered an `OcrPort`. Rather than resolving a null port and crashing on first use, `registerOcrDependencies` falls back to a private `_UnwiredOcrPort` placeholder whose every method — `isSupported`, `compile`, `invoke`, and `unload` — routes through a single `_unwired()` helper that throws the typed failure. This is a deliberate design choice: the failure is **uniform across all operations**, so a developer who forgets to wire an adapter gets the same actionable message regardless of which method they happened to call first. The message itself is prescriptive, instructing the developer to wire the platform adapter for the running platform before resolving `OcrService`, and the code is hard-coded `recoverable: false` because no amount of retrying will conjure a missing dependency.

Sources: [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L66-L99), [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L101-L120)

The test suite pins this behavior explicitly: resetting GetIt, registering with no port, and calling `supported()` must throw an `OcrException` whose `code` is `port_not_wired`. This confirms the guard is a first-class contract, not an incidental null check.

Sources: [ocr_service_test.dart](packages/zuraffa_ocr/test/ocr_service_test.dart#L109-L123)

## channel_not_wired: The Missing-Channel Guard
One layer down, `channel_not_wired` is the adapter-level twin of `port_not_wired`. Each platform adapter package (`zuraffa_ocr_android`, `zuraffa_ocr_ios`, `zuraffa_ocr_macos`) exposes a registration function that accepts an optional channel. When no channel is injected, the registration function does not leave the port unbacked — it constructs a **placeholder channel** whose `invoke` callback throws the typed `channel_not_wired` failure. The effect is that the port is always fully wired to *something*, and the failure surfaces only when a call actually reaches the transport, carrying the adapter's own exception type rather than the core `OcrException`. The message names the specific registration function (`registerAndroidOcrDependencies`, `registerIosOcrDependencies`, and so on) so the fix is unambiguous, and the code is again `recoverable: false` because it is a configuration omission.

Sources: [register.dart](packages/zuraffa_ocr_android/lib/src/register.dart#L8-L35), [register.dart](packages/zuraffa_ocr_ios/lib/src/register.dart#L8-L35)

The Android adapter test verifies this by registering with no channel and asserting that `isSupported()` throws an `AndroidOcrException` with `code` equal to `channel_not_wired`. The iOS and macOS adapters are structurally identical, differing only in the injected channel type and the exception class name, which is why the same test shape appears across all three adapter suites.

Sources: [android_ocr_adapter_test.dart](packages/zuraffa_ocr_android/test/android_ocr_adapter_test.dart#L70-L84), [ios_ocr_adapter_test.dart](packages/zuraffa_ocr_ios/test/ios_ocr_adapter_test.dart#L70-L84)

## timeout: The Recoverable Transport Deadline
`timeout` is the only recoverable code among the four, and it is produced exclusively inside the shared `PlatformOcrEnvelope`. The envelope wraps every platform call in `Future.sync(...).timeout(timeout, onTimeout: ...)`, where the `onTimeout` callback throws a private `_EnvelopeTimeout` sentinel. That sentinel is caught immediately and converted — through the calling adapter's own `onTyped` factory — into a typed `timeout` failure with `recoverable: true`. The sentinel is deliberately private and never escapes `call`, which guarantees that the timeout is always observed as a clean typed failure rather than as an internal control-flow artifact. The default window is 30 seconds, and each adapter may override it by passing an explicit `timeout` into its channel.

Sources: [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L27-L32), [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L54-L69)

The recoverable flag is not only set at the envelope's timeout site — it is reinforced by each adapter's `recoverableCodes` set, which lists `timeout` alongside native codes like `user_cancelled` and `api_unavailable`. This means that even when a *native* error payload carries a `timeout` code (rather than the envelope's own deadline firing), the taxonomy mapper still classifies it as recoverable. The dual path — envelope deadline and native code — both converge on `recoverable: true`, which is what makes `timeout` the canonical "retry this later" signal in the taxonomy.

Sources: [android_ocr_channel.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_channel.dart#L8-L16), [ios_ocr_channel.dart](packages/zuraffa_ocr_ios/lib/src/ios_ocr_channel.dart#L11-L15)

Both the envelope contract test and the Android adapter test assert the same shape: a call against a never-completing future with a short timeout throws a typed exception whose `code` is `timeout`, and the envelope test additionally pins `recoverable` to `true`.

Sources: [platform_ocr_envelope_test.dart](packages/zuraffa_ocr_platform/test/platform_ocr_envelope_test.dart#L76-L92), [android_ocr_adapter_test.dart](packages/zuraffa_ocr_android/test/android_ocr_adapter_test.dart#L55-L68)

## malformed_response: The Structural Payload Guard
`malformed_response` is unique among the four because it has **two distinct construction sites**, both non-recoverable, guarding two different structural expectations. The first site is the envelope: after a successful call, if the raw payload is non-null but is not a `Map`, the envelope throws `malformed_response` describing the offending payload. This catches a transport that returned a list, a scalar, or any shape the envelope cannot decode into a result map. The second site is the port's `invoke` decoder: even when the envelope returns a valid map, the port requires that the `values` entry be a `List`; if it is absent or of the wrong type, the port throws its own `malformed_response` stating that the invoke result carried no value list. The two sites are complementary — the envelope validates the outer envelope shape, and the port validates the inner contract of a successful `invoke`.

Sources: [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L78-L85), [android_ocr_port.dart](packages/zuraffa_ocr_android/lib/src/android_ocr_port.dart#L48-L56)

The recoverability is `false` at both sites because a malformed response is a **producer-side structural defect**, not a transient condition — retrying the identical call will reproduce the identical malformed payload. The envelope test confirms the outer guard by returning a list `[1, 2, 3]` and asserting a `malformed_response` failure, and the port-level guard is mirrored identically across the iOS and macOS ports, each throwing its own adapter exception type with the same code and message.

Sources: [platform_ocr_envelope_test.dart](packages/zuraffa_ocr_platform/test/platform_ocr_envelope_test.dart#L94-L107), [ios_ocr_port.dart](packages/zuraffa_ocr_ios/lib/src/ios_ocr_port.dart#L48-L56), [macos_ocr_port.dart](packages/zuraffa_ocr_macos/lib/src/macos_ocr_port.dart#L48-L56)

## Recoverability and the Recovery Playbook
The single most actionable distinction across these four codes is the `recoverable` flag, because it tells a caller whether to retry, to reconfigure, or to fix the producer. The table below consolidates the decision each code implies, and it is the practical takeaway of this reference.

| Code | `recoverable` | Correct Caller Response |
|------|---------------|-------------------------|
| `port_not_wired` | `false` | Register a platform adapter (call the platform's `register*OcrDependencies`) before resolving `OcrService` |
| `channel_not_wired` | `false` | Inject a channel into the adapter's registration function |
| `timeout` | `true` | Retry the call, possibly with a longer `timeout` window; treat as transient |
| `malformed_response` | `false` | Fix the native/transport producer — do not retry unchanged |

A useful mental model is that the two `*_not_wired` codes are **fail-safe placeholders** that convert a would-be null dereference into an actionable, typed error at the earliest possible layer, while `timeout` and `malformed_response` are **runtime integrity checks** that guard the transport boundary. Because the placeholder pattern is repeated at both the core and adapter layers, a partially wired application (adapter registered but no channel, or channel present but no port) still fails loudly and precisely rather than silently. For the full set of codes beyond these four, and for how the `recoverable` flag is defined and consumed, see the broader taxonomy discussion.

Sources: [ocr_service.dart](packages/zuraffa_ocr/lib/src/ocr_service.dart#L66-L77), [register.dart](packages/zuraffa_ocr_android/lib/src/register.dart#L17-L25), [platform_ocr_envelope.dart](packages/zuraffa_ocr_platform/lib/src/platform_ocr_envelope.dart#L64-L69)

## Next Steps
To understand how these four codes fit within the complete failure taxonomy and how the `recoverable` flag is applied across every code, read [Typed Failure Taxonomy and the Recoverable Flag](9-typed-failure-taxonomy-and-the-recoverable-flag). To see the envelope that produces `timeout` and the outer `malformed_response` in full detail, continue to [The Shared Channel Envelope: Timeouts, Payload Validation, and Error Mapping](10-the-shared-channel-envelope-timeouts-payload-validation-and-error-mapping). For how the registration seams that raise `port_not_wired` and `channel_not_wired` are structured across platforms, see [Adapter Anatomy: Channel, Port, Exception, and Registration Seams](11-adapter-anatomy-channel-port-exception-and-registration-seams). Finally, to reproduce these failures yourself with recording ports and fake channels, consult [Test Harnesses: Recording Ports, Fake Channels, and Envelope Contracts](23-test-harnesses-recording-ports-fake-channels-and-envelope-contracts).