// swift-tools-version: 5.9
import PackageDescription

/// tinyasr（https://github.com/dkaraush/tinyasr）的 iOS 互操作包。
/// 静态库由 `scripts/build_tinyasr.sh` 按钉版 commit 构建并提交进仓库，
/// 消费方只需要 `import TinyASR`，不依赖 Rust 工具链。
let package = Package(
    name: "TinyASR",
    platforms: [.iOS(.v16)],
    products: [
        .library(name: "TinyASR", targets: ["TinyASR"])
    ],
    targets: [
        .binaryTarget(name: "tinyasr_binary", path: "Frameworks/TinyASR.xcframework"),
        .target(
            name: "CTinyASR",
            dependencies: ["tinyasr_binary"],
            path: "Sources/CTinyASR"
        ),
        .target(
            name: "TinyASR",
            dependencies: ["CTinyASR"],
            path: "Sources/TinyASR"
        ),
    ]
)
