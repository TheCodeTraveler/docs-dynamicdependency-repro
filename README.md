# docs-dynamicdependency-repro

The API docs for `DynamicDependencyAttribute` call `typeName` "the full name of the type", but ILLink and ILC parse it as a documentation-comment ID. A `Type.FullName`-style nested name (`Outer+Inner`) gives `IL2036` and the dependency is dropped. The nested name must be `Outer.Inner`.

## Repro

```
./run.sh
```

Needs .NET SDK 11.0.100 (pinned in `global.json`). Prints `MARKER: REPRO_OK` only when all four legs match. The NativeAOT legs need `clang` and `zlib1g-dev` on Linux.

## Observed vs expected

| Leg | `typeName` | Observed | Status |
|---|---|---|---|
| bug-plus | `ReproLib.Outer+Inner` | `warning IL2036 ... Unresolved type 'ReproLib.Outer+Inner'`; app prints `Inner was trimmed` | the bug |
| control-dot | `ReproLib.Outer.Inner` | no warning; app prints `Inner kept, 1 public ctor(s)` | clean (also the user-side fix) |
| bug-plus-aot | `ReproLib.Outer+Inner` | same as bug-plus, with `PublishAot=true` (ILC) | the bug |
| control-dot-aot | `ReproLib.Outer.Inner` | same as control-dot, with `PublishAot=true` (ILC) | clean |

The legs differ only in the `typeName` string. The app publishes with `TrimMode=full` and reads the nested type by reflection, so the result shows whether the dependency was kept. The two `-aot` legs publish with `PublishAot=true` and expect the same `IL2036` (from ILC) and the same app lines.

CI fails a leg if its publish fails, its warning expectation differs, or the app did not run. The run is green only when both bug legs show the bug and both control legs are clean.

## Versions

.NET SDK 11.0.100, `net11.0`, `TrimMode=full`, linux-x64 on `ubuntu-latest` (the proving run used `ubuntu-26.04` 20261129.15.1); ILLink legs and NativeAOT (`PublishAot=true`) legs.

CI: [proving run](https://github.com/TheCodeTraveler/docs-dynamicdependency-repro/actions/runs/47292371547)

Upstream issue: dotnet/dotnet-api-docs#13413

## Root cause

- ILLink `MarkStep` and ILC `DynamicDependencyAttributesOnEntityNode` resolve `typeName` with `DocumentationSignatureParser`, where nested types use `.` and `+` is not a delimiter.
- The API reference (`dotnet-api-docs`, `DynamicDependencyAttribute.xml`) says only "the full name of the type", which points to the `Type.FullName` form with `+`.
- The trim analyzer does not check `DynamicDependency` ([dotnet/runtime#83080](https://github.com/dotnet/runtime/issues/83080)), so the mistake shows only at publish time.
- The [trimming guide](https://learn.microsoft.com/dotnet/core/deploying/trimming/prepare-libraries-for-trimming#dynamicdependency) documents the ID format; the API reference does not mention or link it.

## Recommended fix

Docs only. In `DynamicDependencyAttribute.xml`, say `typeName` and `memberSignature` use the documentation-comment ID format without the `T:` prefix, that nested types use `.` (for example `Namespace.Outer.Inner`), and link the guide. No tool change is needed: doc IDs never use `+`, and ILLink and ILC already flag it with `IL2036`.
