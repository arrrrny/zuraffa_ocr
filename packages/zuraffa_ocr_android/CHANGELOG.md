## 8.0.0-dev.36 - 2026-12-13

8.0.0-dev.36: the v8 migration of the zuraffa_ocr family onto the zuraffa_core 8.x kernel (ZfaModule/OcrModule, Result-based OcrPort taking ZfaContext, typed AppFailure taxonomy, get_it/provider removed); in-family constraints aligned to ^8.0.0-dev.36.


## 7.6.1 - 2026-11-20

- Fleet alignment to 7.6.1 and pub.dev 160/160 pana compliance.

## 7.3.2 - 2026-10-31

Mono-version fleet alignment to 7.3.2: outbound send port lands in zuraffa_intents (shareText/shareFiles behind ShareIntentService); the whole family ships at one version.

## 0.1.1 - 2026-09-23

- Widened the `zuraffa` constraint from `^6.2.2` to `^7.0.0` across all five
  packages so the family resolves alongside zuraffa 7.x. No API changes — the
  suite passes unchanged against 7.0.1.

# Changelog

## 0.1.0

- Initial scaffold as part of the `zuraffa_ocr` federated monorepo (EPIC #214).
