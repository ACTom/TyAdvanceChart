# 更新日志

本文件记录 **TyAdvanceChart** 的重要变更。版本号是 `主版本.次版本.修订号`。

> English: [CHANGELOG.en.md](CHANGELOG.en.md).

## 4.0（未发布）

- 图表从 TyControls 拆出来，带着它的 git 历史，成为独立项目。
- 在 FPC 最宽的实数类型是 80 位 `Extended` 的目标上（32 位 Windows、x86_64 Linux、Intel macOS），图表里不带类型的浮点常量现在是 Double，和 Win64 上一样，这些目标上的结果因此向 Win64 上的靠拢：数据全为 0 的饼图和 `roseType: 'area'` 的饼图现在和 Win64 上画得一样，占满一整圈的饼图不再多走一遍布局。32 位 Windows 上 `percentPrecision` 设得很大（约 14 以上）时饼图也不再卡死。Win64 上不变。32 位 Windows 用 FPC 实测过；x86_64 Linux 和 Intel macOS 只看了 FPC 生成的汇编，没有运行。
