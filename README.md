# TinyASR-SPM

[tinyasr](https://github.com/dkaraush/tinyasr)（dkaraush，Apache 2.0）的 iOS Swift Package 封装：
INT4 量化 Zipformer 端侧语音识别（流式 + 端点检测），C 静态库以 XCFramework 随仓库分发，
消费方不需要 Rust 工具链。

- **产品**：`TinyASR`（Swift 薄封装：`TinyAsrModels` / `TinyAsrSession`）
- **语言**：仅启用 `zh`（简体中文，zh.tzf 约 37MB + Silero VAD 约 2MB，模型由消费方按需分发，
  不随包携带）
- **要求**：iOS 16.0+，arm64 真机 / arm64·x86_64 模拟器

## 接入

```swift
import TinyASR

// 模型从磁盘加载（zh.tzf + silero_vad.onnx，未压缩）
let models = try TinyAsrModels(modelPath: modelPath, vadPath: vadPath)
models.setThreads(performanceCoreCount) // Apple 口径：最快核簇的核数

// 一次会话 = 一段实时音频（16kHz 单声道 float [-1, 1]）
let session = try TinyAsrSession(models: models)
let eventsJSON = session.push(pcm: samples) // 返回事件 JSON 串，归会话所有、下次调用前有效
let finalJSON = session.finish()
```

事件 JSON 契约见 `Sources/CTinyASR/include/tinyasr.h`（`commit` / `partial` / `replace` / `eou`）。

## 版本与上游钉版

| 包 tag | 上游 tinyasr | 说明 |
|---|---|---|
| 0.10.0 | `c2e03f26442a`（master，2026-12-29） | API/模型版本 10；首个封装版本 |

上游无 release，包 tag 首两位对齐上游模型/API 版本号（上游版本 10 → 0.10.x）。

## 升级 / 重建静态库

需要 Rust（rustup + `aarch64-apple-ios` / `aarch64-apple-ios-sim` / `x86_64-apple-ios` target）：

```bash
# 改 scripts/build_tinyasr.sh 顶部的 TINYASR_REV 后：
scripts/build_tinyasr.sh
git commit -am "chore: rebuild tinyasr @ <rev>"
git tag 0.<上游版本>.0 && git push --tags
```

脚本流程：钉版克隆 → 三 target release 编译 → `strip -S`（release 产物带调试节，
20MB → 3MB，全局符号保留）→ 模拟器双架构 lipo → `xcodebuild -create-xcframework`。

## 许可

- 本仓库封装代码与 tinyasr 上游：Apache 2.0（见 [LICENSE](LICENSE)）
- Silero VAD：MIT
