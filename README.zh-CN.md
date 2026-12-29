# ios-bridge

[English](README.md) | 简体中文

基于 `std.gen` 的纯 Lin 零依赖 iOS C 伞形头文件（`<Module>.h`）、Clang `module.modulemap` 与地道 Swift 封装（`<Module>.swift`）代码生成器，附带 SwiftPM 与 XCFramework 入门工程模板。

## 功能特性

- **100% 纯 Lin（`[pure]`）**：库源码零外部依赖，零 FFI / 原生导入。
- **强类型 `BridgeModel` 提取**：
  - 支持从 `std.gen.Snapshot`、语义 JSON 快照或直接从 Lin 源码读取 `@Export` 函数、`@ReprC` 结构体/枚举、`@Serialize` 结构体以及可选的 `@IosExport` / `@IosSkip` 注解。
  - 支持映射 `I8..I64`、`U8..U64`、`ISize`/`USize`、`F32`/`F64`、`Bool`、`Unit`、裸指针、`@ReprC` 结构体/枚举（含嵌套 `@ReprC` 结构体与 `@IosExport(name:)` 重命名）、`@Serialize` 结构体以及 `T ! E` / `Result[T, E]` 抛出式函数。`@Serialize` / 非 `@ReprC` 结构体上的 Swift 模型字段同样支持 `String` 与 `List[U8]`（`Data`）。
  - 在模型校验阶段强制执行 Lin `SEM043` FFI 安全类型规则：`@Export` 函数签名或 `@ReprC` 结构体字段中的 `String`、`List[U8]` 及非 `@ReprC` 结构体/枚举会触发带源码位置的诊断并阻止代码输出。
- **C 伞形头文件（`<Module>.h`）与 Clang `module.modulemap`**：
  - 输出 `#include <stdint.h>`、`<stdbool.h>`、`<stddef.h>`、`extern "C"` 保护、可移植的 `_Nonnull` / `_Nullable` 空值注解、`@ReprC` C 结构体/枚举及 C ABI 原型。
  - 输出 Clang `module <Module>FFI { header "<Module>.h" export * }`。
- **地道 Swift 封装（`<Module>.swift`）**：
  - 导入 `Foundation` 与 `<Module>FFI`。
  - 生成 Swift `Sendable` + `Equatable` 结构体（`@Serialize` 附带 `Codable`，`@ReprC` 附带 `toC()` / `init(cValue:)`）、基于整数的 `CaseIterable` 枚举及反引号关键字转义（`` `default` ``、`` `class` ``、`` `in` `` 等）。
  - 生成强类型 `<Module>Error` 抛出式包装（`throws`）、`@ReprC` 的 `toC()` / `init(cValue:)` 桥接（含嵌套结构体），以及面向嵌套依赖的确定性 C typedef 排序。
- **异步回调与 Swift 并发（`@IosExport(async = true)` / `@IosCallback`）**：
  - C 头文件生成回调类型定义（`<sym>_cb`）、异步入口（`<sym>_async`）以及事件注册/注销对（`LinBridge_register_<event>_cb` / `LinBridge_unregister_<event>_cb`）。
  - Swift 封装生成基于 `withCheckedThrowingContinuation` 的 `async throws` 函数（配平 `Unmanaged` 引用计数 `takeRetainedValue()`）、`Subscription` 取消句柄与 `AsyncStream<T>` 事件流。
- **SwiftPM 与 XCFramework 入门模板（`templates/ios/`）**：
  - 提供 `Package.swift`（`.binaryTarget` `.xcframework` + Swift 封装目标）与 `build-xcframework.sh`（通过 `lin build --static` 交叉编译 `aarch64-ios` + `aarch64-iossim` 并使用 `xcodebuild -create-xcframework` 打包）。

> **FFI 安全签名**：Lin `@Export` 函数与 `@ReprC` 结构体字段必须使用 FFI 安全类型（基础类型、裸指针、`@ReprC` 结构体/枚举）。`String` 与 `List[U8]` 会触发 `SEM043` 诊断而非输出无法编译的 C/Swift 封装；请使用 `@ReprC` 字节指针或仅供 Swift 使用的 `@Serialize` 结构体来建模此类数据。

## 安装

需要 Lin `>= 0.22.0`。

```toml
[dependencies]
"lin-community/ios-bridge" = "0.1.8"
```

```bash
lin fetch
```

## 配合 `[[generators]]`（`std.gen`）使用

先通过 `lin add lin-community/ios-bridge` 添加依赖，再在项目 `lin.toml` 中注册 `phase = "sem"` 生成器：

```toml
[package]
name = "my_ios_core"
entry = "src"

[[generators]]
name = "ios_swift"
phase = "sem"
entry = "tools/ios_gen.lin"
output = "generated/ios"
```

创建 `tools/ios_gen.lin`：

```lin
import ios_bridge

pub fun Main() -> I64 {
	let opts = ios_bridge.Options{
		moduleName: "MyIosCore"
	}
	ios_bridge.RunCliWithOptions(opts)
}
```

也可以使用 `ios_bridge.RunCli()` 或 `ios_bridge.RunGenerator()`，支持通过环境变量（`LIN_IOS_MODULE`、`LIN_IOS_FFI_MODULE`、`LIN_IOS_HEADER`、`LIN_IOS_MODULEMAP`、`LIN_IOS_SWIFT`、`LIN_IOS_SENDABLE`）或 CLI 参数（`--module`、`--ffi-module`、`--header-out`、`--modulemap-out`、`--swift-out`、`--no-sendable`、`--no-banner`、`--snapshot`、`--out-dir`）配置。

## 交叉编译 iOS 静态库与 XCFramework

Lin 可原生交叉编译 iOS Mach-O 静态归档（带 BSD `__.SYMDEF` 的 `.a`）与动态库（带 `LC_BUILD_VERSION` 的 `.dylib`）：

```bash
lin build . --target aarch64-ios    --static -o .lin/ios-build/ios-arm64/liblin_bridge.a
lin build . --target aarch64-iossim --static -o .lin/ios-build/iossim-arm64/liblin_bridge.a
```

关于如何将静态库、生成的 `<Module>.h` 与 `module.modulemap` 打包为适配 SwiftPM 的 `.xcframework`，请参阅 `templates/ios/`（`Package.swift`、`build-xcframework.sh`）。

> **说明**：Lin 原生支持 `aarch64-ios` 与 `aarch64-iossim` 静态归档和动态库；E2E 测试套件（`TestEndToEndStdGenAndIosStaticArchiveCrossCompile`）会断言生成的 `std.gen` 桥接、`lin build --target aarch64-ios --static` 归档（`!<arch>`、BSD `__.SYMDEF`、导出符号）、模拟器静态归档以及 iOS Mach-O 动态库平台元数据，CI 也会在每个宿主上交叉编译 iOS 静态库。当前 arm64 原生后端暂不支持 `x86_64-iossim`（`BE009`），因此 `build-xcframework.sh` 默认设置 `INCLUDE_X86_64_SIM=auto`，待 `x86_64-iossim` 可用后自动调用 `lipo`。

## 编程式 API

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

## 许可证

Apache-2.0。详见 [LICENSE](LICENSE)。
