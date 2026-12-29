# ios-bridge

English | [简体中文](README.zh-CN.md)

Pure-Lin, zero-dependency `std.gen` iOS C umbrella header (`<Module>.h`), Clang `module.modulemap`, and idiomatic Swift wrapper (`<Module>.swift`) generator with a SwiftPM & XCFramework starter template.

## Features

- **100% Pure Lin (`[pure]`)**: Zero external dependencies and zero FFI/native imports in library source code.
- **Typed `BridgeModel` Extraction**:
  - Reads Lin `@Export` functions, `@ReprC` structs/enums, `@Serialize` structs, and optional `@IosExport` / `@IosSkip` annotations from `std.gen.Snapshot`, semantic JSON snapshots, or direct Lin source.
  - Maps `I8..I64`, `U8..U64`, `ISize`/`USize`, `F32`/`F64`, `Bool`, `Unit`, raw pointers, `@ReprC` structs/enums (including nested `@ReprC` structs and `@IosExport(name:)` renames), `@Serialize` structs, and `T ! E` / `Result[T, E]` throwing functions. Swift model fields on `@Serialize` / non-`@ReprC` structs also support `String` and `List[U8]` (`Data`).
  - Enforces Lin `SEM043` FFI-safe type rules during model validation: `String`, `List[U8]`, and non-`@ReprC` structs/enums in `@Export` function signatures or `@ReprC` struct fields produce source-mapped diagnostics and block output emission.
- **C Umbrella Header (`<Module>.h`) & Clang `module.modulemap`**:
  - Emits `#include <stdint.h>`, `<stdbool.h>`, `<stddef.h>`, `extern "C"` guards, portable `_Nonnull` / `_Nullable` nullability annotations, `@ReprC` C structs/enums, and C ABI prototypes.
  - Emits Clang `module <Module>FFI { header "<Module>.h" export * }`.
- **Idiomatic Swift Wrapper (`<Module>.swift`)**:
  - `import Foundation` and `import <Module>FFI`.
  - Swift `Sendable` + `Equatable` structs (`Codable` for `@Serialize`, `toC()` / `init(cValue:)` for `@ReprC`), `CaseIterable` integer-backed enums, backtick keyword escaping (`` `default` ``, `` `class` ``, `` `in` ``, etc.).
  - Typed `<Module>Error` throwing wrappers (`throws`), `@ReprC` `toC()` / `init(cValue:)` bridging (including nested structs), and deterministic C typedef ordering for nested dependencies.
- **Async callbacks & Swift Concurrency (`@IosExport(async = true)` / `@IosCallback`)**:
  - C header emits callback typedefs (`<sym>_cb`), async entry points (`<sym>_async`), and event register/unregister pairs (`LinBridge_register_<event>_cb` / `LinBridge_unregister_<event>_cb`).
  - Swift wrapper emits `async throws` functions backed by `withCheckedThrowingContinuation` with balanced `Unmanaged` ownership (`takeRetainedValue()`), a `Subscription` cancellation handle, and `AsyncStream<T>` event streams.
- **SwiftPM & XCFramework Starter Template (`templates/ios/`)**:
  - `Package.swift` (`.binaryTarget` `.xcframework` + Swift wrapper target) and `build-xcframework.sh` (cross-compiling `aarch64-ios` + `aarch64-iossim` via `lin build --static` and packaging with `xcodebuild -create-xcframework`).

> **FFI-safe signatures**: Lin `@Export` functions and `@ReprC` struct fields must use FFI-safe types (primitives, raw pointers, `@ReprC` structs/enums). `String` and `List[U8]` are rejected with `SEM043` diagnostics instead of emitting uncompilable C/Swift wrappers; model their data with `@ReprC` byte pointers or a `@Serialize` Swift-only struct.

## Installation

Requires Lin `>= 0.22.0`.

```toml
[dependencies]
"lin-community/ios-bridge" = "0.1.8"
```

```bash
lin fetch
```

## Usage with `[[generators]]` (`std.gen`)

Register a `phase = "sem"` generator in your project's `lin.toml`:

```toml
[package]
name = "my_ios_core"
version = "0.1.0"
entry = "src"

[dependencies]
"lin-community/ios-bridge" = "0.1.8"

[[generators]]
name = "ios_swift"
phase = "sem"
entry = "tools/ios_gen.lin"
output = "generated/ios"
```

Create `tools/ios_gen.lin`:

```lin
import ios_bridge

pub fun Main() -> I64 {
	let opts = ios_bridge.Options{
		moduleName: "MyIosCore"
	}
	ios_bridge.RunCliWithOptions(opts)
}
```

Or use `ios_bridge.RunCli()` / `ios_bridge.RunGenerator()`, configurable via environment variables (`LIN_IOS_MODULE`, `LIN_IOS_FFI_MODULE`, `LIN_IOS_HEADER`, `LIN_IOS_MODULEMAP`, `LIN_IOS_SWIFT`, `LIN_IOS_SENDABLE`) or CLI flags (`--module`, `--ffi-module`, `--header-out`, `--modulemap-out`, `--swift-out`, `--no-sendable`, `--no-banner`, `--snapshot`, `--out-dir`).

## Cross-Compiling iOS Static Archives & XCFrameworks

Lin natively cross-compiles iOS Mach-O static archives (`.a` with BSD `__.SYMDEF`) and dynamic libraries (`.dylib` with `LC_BUILD_VERSION`):

```bash
lin build . --target aarch64-ios    --static -o .lin/ios-build/ios-arm64/liblin_bridge.a
lin build . --target aarch64-iossim --static -o .lin/ios-build/iossim-arm64/liblin_bridge.a
```

See `templates/ios/` (`Package.swift`, `build-xcframework.sh`) for packaging the static libraries + generated `<Module>.h` + `module.modulemap` into a SwiftPM-ready `.xcframework`.

> **Note**: Lin `>= 0.22.0` natively supports `aarch64-ios` and `aarch64-iossim` static archives and dylibs; the E2E suite (`TestEndToEndStdGenAndIosStaticArchiveCrossCompile`) asserts the generated `std.gen` bridge, `lin build --target aarch64-ios --static` archive (`!<arch>`, BSD `__.SYMDEF`, exported symbols), simulator static archive, and iOS Mach-O dylib platform metadata, and CI cross-compiles the iOS static archive on every host. `x86_64-iossim` is not supported by the arm64-only native backend (`BE009`), so `build-xcframework.sh` defaults to `INCLUDE_X86_64_SIM=auto` and automatically invokes `lipo` once `x86_64-iossim` becomes available.

## Programmatic API

```lin
import ios_bridge

pub fun Main() -> I64 {
	let src = """
		@Export("lin_ios_add")
		@NoGC
		pub fun IosAdd(a: I64, b: I64) -> I64 { a + b }
		"""
	let out = ios_bridge.GenerateFromSource("src/math.lin", src, ios_bridge.Options{ moduleName: "MathKit" })
	Println(out.header)
	Println(out.moduleMap)
	Println(out.swift)
	0
}
```

## License

Apache-2.0. See [LICENSE](LICENSE).
