//
//  shim.c
//  TinyASR
//
//  C target 的实体源：SPM 对「只有头、没有源文件」的 target 不生成 clang modulemap，
//  Swift 侧 import 到的是空模块。带一个引用头文件的编译单元，模块即可正常导出。
//

#include "include/tinyasr.h"

uint32_t tinyasr_shim_version(void) {
    return tinyasr_version();
}
