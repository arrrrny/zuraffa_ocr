<!-- ZURAFFA-LAUNCH-PROMO (valid until Dec 1, 2026) -->
## 🦒 [Zuraffa Browser](https://zuraffa.com) — now live

<div align="center">
  <a href="https://zuraffa.com"><img src="https://zuraffa.com/img/zuraffa-browser-home.jpg" alt="Zuraffa Browser — 10 Browsers. One window." width="800"></a>
</div>

**[Zuraffa Browser](https://zuraffa.com)** — the multi-tasking browser for AI agents & humans — is live on the [Mac App Store](https://apps.apple.com/app/id6811352058).

🎁 **Launch offer: 6 months free with code `ZURAFFA`** — no credit card, no subscription, no payment. Redeem in-app until **Dec 1, 2026**.

---

# zuraffa_ocr — monorepo

Typed OCR support for the Zuraffa ecosystem: a Zorphy v3 OCR domain
(`OcrRequest` / `OcrResult` / `OcrTextBlock`), a federated platform interface
over `ZfaPlatformPort`, and native Vision / ML Kit adapters behind an injected
platform channel.

Built on the [Zuraffa](https://pub.dev/packages/zuraffa) framework as part
of the zuraffa-native package family (EPIC #214).

## Install

```yaml
dependencies:
  zuraffa_ocr: ^8.0.0-dev.1
  zuraffa_ocr_macos: ^8.0.0-dev.1   # or _ios / _android
```

## Packages

| Package | Description |
| --- | --- |
| [`packages/zuraffa_ocr`](packages/zuraffa_ocr/) | App-facing package: the Zorphy v3 OCR domain, `OcrPort`, `OcrService.recognize` and `OcrModule` |
| [`packages/zuraffa_ocr_platform_interface`](packages/zuraffa_ocr_platform_interface/) | The endorsed federated platform interface: `OcrPlatform` over `ZfaPlatformPort`, the resettable registry and the `ZfaContext`-honoring channel envelope |
| [`packages/zuraffa_ocr_android`](packages/zuraffa_ocr_android/) | Android implementation (ML Kit Text Recognition v2 taxonomy over the injected channel) |
| [`packages/zuraffa_ocr_ios`](packages/zuraffa_ocr_ios/) | iOS implementation (Apple Vision taxonomy over the injected channel) |
| [`packages/zuraffa_ocr_macos`](packages/zuraffa_ocr_macos/) | macOS implementation (Apple Vision taxonomy over the injected channel) |

Publish from each package directory (`packages/<name>`); the federated
siblings depend on each other via hosted dependencies — see
[`PUBLISH.md`](PUBLISH.md) and `scripts/` for the publish pipeline.

See [`specs/`](specs/) for the spec-driven development records.

Repository: https://github.com/arrrrny/zuraffa_ocr
