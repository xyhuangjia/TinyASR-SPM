//
//  TinyAsrModels.swift
//  TinyASR
//
//  tinyasr 模型集合（识别器 .tzf + Silero VAD .onnx）的 Swift 封装。
//  线程口径：模型对象可被多个会话共用，但单个对象的调用不是线程安全的 ——
//  宿主自行收口（DQiApp 侧在串行推理队列上访问）。
//

import CTinyASR
import Foundation

/// 已加载的端侧模型。加载失败抛 `TinyAsrError.loadFailed`（原因原样带出，
/// 库侧保证坏文件只返回 NULL + 文案，不会崩进程）。
public final class TinyAsrModels {

    /// 模型文件格式 / API 版本（与 .tzf 文件版本对应，坏版本库侧拒载）
    public static var libraryVersion: UInt32 { tinyasr_version() }

    /// C 侧句柄；`tinyasr_*` 全函数对 NULL 安全，但本封装保证非空才存在。
    /// 库头文件用 `typedef struct tinyasr_models tinyasr_models`（无 struct 前向声明），
    /// Swift importer 不导入这种隐式记录类型，指针一律退化为 `OpaquePointer`。
    private let pointer: OpaquePointer

    /// 从磁盘路径加载（库侧逐 tensor 流式读取，37MB 模型不整块驻留内存）。
    /// - Parameters:
    ///   - modelPath: 识别器模型文件（zh.tzf，int4，未压缩）
    ///   - vadPath: Silero VAD 模型文件（silero_vad.onnx，v5/v6）
    public init(modelPath: String, vadPath: String) throws {
        var error = [CChar](repeating: 0, count: 512)
        guard let pointer = tinyasr_load_file(modelPath, vadPath, &error, error.count) else {
            throw TinyAsrError.loadFailed(String(cString: error))
        }
        self.pointer = pointer
    }

    deinit {
        tinyasr_free(pointer)
    }

    /// 单块音频的理论时长（毫秒）；推流按这个节拍喂最稳。
    public var chunkMilliseconds: UInt32 { tinyasr_chunk_ms(pointer) }

    /// 推理并行度：Apple 平台给性能核数（说明书口径：最快核簇的核数，多了不快）。
    /// 必须在没有运行中的会话/文件时调用（加载后立刻调）。
    public func setThreads(_ count: UInt32) {
        tinyasr_set_threads(pointer, count)
    }

    /// 模型声明的语言码（"zh"、"en"、"uz-Cyrl"...），顺序即模型文件顺序
    public func languages() -> [String] {
        let count = tinyasr_lang_count(pointer)
        return (0..<count).compactMap { tinyasr_lang(pointer, $0).map { String(cString: $0) } }
    }

    var rawPointer: OpaquePointer { pointer }
}

public enum TinyAsrError: LocalizedError {
    /// 库侧拒绝加载（文件损坏 / 版本不符 / 路径不可读），文案来自库
    case loadFailed(String)

    public var errorDescription: String? {
        switch self {
        case .loadFailed(let reason): return reason
        }
    }
}
