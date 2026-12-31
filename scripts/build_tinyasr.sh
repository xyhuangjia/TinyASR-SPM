#!/bin/bash
# 构建 tinyasr iOS 静态库 → Frameworks/TinyASR.xcframework
#
# tinyasr（https://github.com/dkaraush/tinyasr）是纯 Rust、零依赖的端侧 ASR 库，
# 通过 C API（include/tinyasr.h）消费。钉版升级：改 TINYASR_REV 后重跑本脚本，
# 提交产物并打新 tag（消费方以 exact 钉版引用，不需要 Rust 工具链）。
#
# 依赖：rustup（targets：aarch64-apple-ios / aarch64-apple-ios-sim / x86_64-apple-ios）、
#       xcodebuild（-create-xcframework）、lipo。中间产物全部在临时目录，不污染仓库。
set -euo pipefail

# 钉版：上游 master c2e03f26442a（2026-12-29，API/模型版本 10）→ 包 tag 0.10.0
TINYASR_REV="c2e03f26442a"
TINYASR_REPO="https://github.com/dkaraush/tinyasr"

repo_root="$(cd "$(dirname "$0")/.." && pwd)"

# ---- 0. 工具链前置 ----
for target in aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios; do
    rustup target add "$target" >/dev/null
done

# ---- 1. 钉版克隆到临时目录 ----
work_dir="$(mktemp -d "${TMPDIR:-/tmp}/tinyasr-build.XXXXXX")"
trap 'rm -rf "$work_dir"' EXIT
echo "==> clone tinyasr@$TINYASR_REV"
git clone --quiet "$TINYASR_REPO" "$work_dir/src"
git -C "$work_dir/src" checkout --quiet "$TINYASR_REV"

# ---- 2. 三份 release 静态库（c-api）----
build() {
    local target="$1"
    echo "==> cargo build --target $target"
    cargo build --release --features c-api --target "$target" --manifest-path "$work_dir/src/Cargo.toml"
}
build aarch64-apple-ios
build aarch64-apple-ios-sim
build x86_64-apple-ios

# ---- 2.5 去 debug 节（release 产物仍带大量调试信息，strip 后约 20MB → 3MB；
#      全局符号表保留，链接不受影响）----
strip -S "$work_dir/src/target/aarch64-apple-ios/release/libtinyasr.a"
strip -S "$work_dir/src/target/aarch64-apple-ios-sim/release/libtinyasr.a"
strip -S "$work_dir/src/target/x86_64-apple-ios/release/libtinyasr.a"

# ---- 3. 模拟器双架构 lipo ----
echo "==> lipo simulator slice"
lipo -create \
    "$work_dir/src/target/aarch64-apple-ios-sim/release/libtinyasr.a" \
    "$work_dir/src/target/x86_64-apple-ios/release/libtinyasr.a" \
    -output "$work_dir/libtinyasr-sim.a"

# ---- 4. 组装 XCFramework（头文件随片）----
echo "==> xcodebuild -create-xcframework"
rm -rf "$repo_root/Frameworks/TinyASR.xcframework"
mkdir -p "$repo_root/Frameworks"
xcodebuild -create-xcframework \
    -library "$work_dir/src/target/aarch64-apple-ios/release/libtinyasr.a" \
    -headers "$work_dir/src/include" \
    -library "$work_dir/libtinyasr-sim.a" \
    -headers "$work_dir/src/include" \
    -output "$repo_root/Frameworks/TinyASR.xcframework"

# ---- 5. 头文件 / LICENSE 同步进包源码目录 ----
mkdir -p "$repo_root/Sources/CTinyASR/include"
cp "$work_dir/src/include/tinyasr.h" "$repo_root/Sources/CTinyASR/include/tinyasr.h"
cp "$work_dir/src/LICENSE" "$repo_root/LICENSE"

echo "==> done: $repo_root/Frameworks/TinyASR.xcframework"
du -sh "$repo_root/Frameworks/TinyASR.xcframework"
