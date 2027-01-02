# Workaround: pin zuraffa_codegen to 8.0.0-dev.75 (dev.76–79 duplicate-`Field` breakage)

- **Slug:** zuraffa-codegen-dev76-79-field
- **Opened:** 2027-01-02
- **Tracking issue:** https://github.com/arrrrny/zuraffa/issues/2773 (related: #2738, #2743)

## Why (misfire + root cause)

CI resolves the root `zuraffa_codegen` dev_dependency `^8.0.0-dev.72` to
8.0.0-dev.79 (published 2027-01-01). dev.76–dev.79 fail to **compile** with a
duplicate `Field` import:

```
'Field' is imported from both
  'package:code_builder/src/specs/field.dart' and
  'package:zorphy_annotation/src/query/field.dart'
```

in the generated self-host code (`lib/src/self_host/testing_factory_refresh_cycle.dart`,
`code_builder_factory.dart`, `emitter_imports.dart`). This breaks the root
proof job and the member proof/tdd jobs. dev.75 is clean. This is a
zuraffa_codegen regression, reported as #2773 (related: #2738, #2743).

## What (files/symbols changed)

- `pubspec.yaml` (root): `zuraffa_codegen: ^8.0.0-dev.72` → `zuraffa_codegen: 8.0.0-dev.75`
  (pin to last clean). Inline marker on the pin site.
- `.workarounds/zuraffa-codegen-dev76-79-field/workaround.md` (this file).

## Inline marker

See the `WORKAROUND(zuraffa-codegen-dev76-79-field): …` comment on the pin in
root `pubspec.yaml`.

## Proper implementation plan

When zuraffa_codegen publishes a clean release (fixing the duplicate-`Field`
import), remove the pin, restore `^8.0.0-dev.72` (or a caret to the clean
version), run `dart pub get`, and re-run proof/tdd to confirm green without
the pin. Then delete this record and the inline marker.

## Exit criteria

- A zuraffa_codegen release resolves clean (no duplicate-`Field` compile error)
  and is reachable by `^8.0.0-dev.72`.
- `zfa proof check` (root + all members) and `zfa tdd verify` pass WITHOUT the
  pin.
- Remove the pin, this record, and the inline `WORKAROUND(...)` marker.