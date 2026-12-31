//
//  TinyAsrSession.swift
//  TinyASR
//
//  一段实时音频的识别会话封装。吃 16kHz 单声道 float（[-1, 1]），吐 JSON 事件串
//  （原样透传给宿主解析，事件格式见 include/tinyasr.h）。
//  单个会话对象不是线程安全的：宿主在单一串行队列上 push / finish。
//

import CTinyASR
import Foundation

public final class TinyAsrSession {

    /// 模型里没有这个语言时库侧报错（一次识别只吃一个语言码，不做猜测）
    public static let defaultLanguage = "zh"

    /// C 侧句柄（同 `TinyAsrModels`：opaque 类型在 Swift 侧是 `OpaquePointer`）
    private let pointer: OpaquePointer
    /// 强持有模型：会话存活期间 C 侧句柄有效；先释放会话再释放模型，删除模型文件后
    /// 已在识别的会话也不会踩到已释放内存（POSIX unlink 对已映射区域同样安全）
    private let models: TinyAsrModels

    /// - Parameters:
    ///   - beam: 全上下文精修遍的束宽（0 = 默认 4；流式文本恒为贪心）
    ///   - lowCpu: 低功耗模式（束搜索少做，低端机用）
    public init(models: TinyAsrModels, language: String = TinyAsrSession.defaultLanguage, beam: UInt32 = 0, lowCpu: Bool = false) throws {
        var error = [CChar](repeating: 0, count: 512)
        guard let pointer = tinyasr_session_new(
            models.rawPointer,
            language,
            nil,    // clock：库内部用单调时钟，无需外部注入
            beam,
            lowCpu ? 1 : 0,
            &error,
            error.count
        ) else {
            throw TinyAsrError.loadFailed(String(cString: error))
        }
        self.pointer = pointer
        self.models = models
    }

    deinit {
        tinyasr_session_free(pointer)
    }

    /// 喂一段 PCM。返回本次产生的事件 JSON 串（无事件时返回 nil）；
    /// 事件串归会话所有、下次调用前有效，宿主立刻解析。
    @discardableResult
    public func push(pcm: [Float]) -> String? {
        guard !pcm.isEmpty else { return nil }
        return pcm.withUnsafeBufferPointer { buffer -> String? in
            guard let base = buffer.baseAddress else { return nil }
            return stringFromResult(tinyasr_session_push(pointer, base, buffer.count))
        }
    }

    /// 结束本轮，冲刷剩余音频。返回收尾事件 JSON 串（同 push）。
    @discardableResult
    public func finish() -> String? {
        stringFromResult(tinyasr_session_finish(pointer))
    }

    private func stringFromResult(_ cString: UnsafePointer<CChar>?) -> String? {
        guard let cString else { return nil }
        return String(cString: cString)
    }
}
