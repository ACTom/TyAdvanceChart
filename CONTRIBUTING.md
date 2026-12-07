# 参与贡献

> English: [CONTRIBUTING.en.md](CONTRIBUTING.en.md)

欢迎报告问题、提建议、提交代码。issue 统一提在 [GitHub](https://github.com/ACTom/TyAdvanceChart/issues)，中英文都可以。

## 报告 bug

先看一眼 [docs/advancechart.md](docs/advancechart.md) 第 12 节「与 ECharts 的差异」，那里可能已经写了。

提 issue 时请写上：

- TyAdvanceChart 的版本，TyControls、Lazarus、FPC 的版本（用 `main` 分支的话写提交号）
- 操作系统和 widgetset（win32 / gtk2 / gtk3 / qt5 / qt6 / cocoa）；Linux 请注明是 X11 还是 Wayland
- 显示缩放比例（100%、150%……）和所用主题
- 怎么复现：最好附上那份 option；做不到的话，附一个能编译的最小工程
- 看到的和期望的；画得不对的附截图，最好再附一张同一份 option 在 ECharts 里画出来的图

## 功能建议

先看[路线图](https://github.com/ACTom/TyAdvanceChart/milestones)，也许已经在计划里。

说清楚你要用它做什么，比直接给出方案更有用：同一个需求往往有更合适的做法。

## 路线图与发版

每个版本对应一个 Milestone，描述里写这一版主要解决什么；每个大功能有一个跟踪 issue，可以订阅、在下面讨论。

版本只排先后，不定日期。Milestone 做完也不一定马上发版：修复版通常会再等一段时间，确认没有新的问题反馈再发。

## 版本与维护

本项目跟着 TyControls 的版本走：

- TyControls 发布 4.0 之前，本项目依赖 TyControls 的 `main` 分支，不发正式版，版本号一直是 3.99.0。
- 这段时间没有长期支持线，也没有维护分支。
- TyControls 发布 4.0 后，本项目改为依赖 TyControls 4.0，同时发布自己的 4.0，这是第一个正式版。
- 从那以后，本项目的次版本自己安排，但一直兼容 TyControls 最新的稳定版。

4.0 发布以后：

版本号是 `主版本.次版本.修订号`。修订版只修 bug；次版本加新功能，但保持兼容，见下文。

**维护周期**：最新发布的次版本持续修复和发版。上一个次版本也继续收到修复和发版，直到再下一个次版本发布时，发最后一版后停止维护：比如 4.2 发布时发最后一个 4.0.x。严重问题不受此限。

**兼容承诺**：同一主版本内，次版本保证：

- 公开 API 不删、不改签名；要淘汰的先标 `deprecated`，到下一个主版本才删。
- 窗体文件（`.lfm`）里的属性不删、不改名，默认值也不变。
- 老的 `.tycss` 照样能用：图表的 token 名只增不删。
- 不提高最低要求：Lazarus 3.0、FPC 3.2.2。
- 控件的默认尺寸不变，升级不会让界面错位；内置样式的颜色可能微调。

修 bug 不算破坏兼容，哪怕有代码依赖了原来的错误行为。

## 提交代码

改动较大的话，先开 issue 或在已有的 issue 下说一声，免得做完发现方向不合。

**分支**：改动都基于 `main`；较大的功能在特性分支上做完再 merge 回 `main`。

**编译和测试**：

```
lazbuild tests/tyadvchart_tests.lpi
tests/tyadvchart_tests --all --format=plain
```

- lazbuild 要能找到 TyControls 和本项目的包：在 IDE 里装过，或者用 `--add-package-link` 登记过。测试程序和示例一样，还要用 SynEdit（Lazarus 自带）。
- 有几个测试要和 TyControls 的源码对照。把环境变量 `TY_CORE_DIR` 设成 TyControls 的检出目录；不设时这几个测试跳过。

修 bug 请附一个修复前会失败的测试。

**几条硬规矩**：

- 期望值来自真的 ECharts：`tests/fixtures/advchart-*.json` 由 `tools/advchart-oracle/` 下的 node 脚本对 ECharts 6.1 的 dist 跑出来，不要手改；要改就改脚本，再重跑它。
- 颜色、尺寸等视觉值走主题 token，不写死在代码里。图表的 token 和规则写在 `themes/advchart.tycss`，改完跑 `powershell -File scripts/gen-advchart-theme.ps1` 重新生成 `tyControls.AdvanceChart.Theme.pas`。下面两份 fixture 记着 TyControls 读它得出的结果；只有本来就要改变结果时才重新记录，记完看一遍 diff：
  - `tests/fixtures/advchart-theme-baseline.json` 记着每个内置主题在亮、暗两种模式下，对图表每个 token 和主题键解析出的值。`advchart.tycss` 改了，或者 TyControls 的主题改了，它都可能跟着变。在 `tests/` 下跑 `TY_WRITE_BASELINE=1 ./tyadvchart_tests --suite=TAdvChartThemeTest.TestTheThemesResolveAsBefore`（PowerShell 里先 `$env:TY_WRITE_BASELINE='1'`）。
  - `tests/fixtures/advchart-theme-lint.txt` 记着 TyControls 的主题检查器对 `advchart.tycss` 的输出。在 `tests/` 下跑 `TY_WRITE_GOLDEN=1 ./tyadvchart_tests --suite=TAdvChartThemeLintGoldenTest`（PowerShell 里先 `$env:TY_WRITE_GOLDEN='1'`）。
- 自绘界面里不用原生 LCL 控件（`TEdit`、`TButton` 等）。
- 新单元要加进 `tyadvancechart.lpk`（设计期的加进 `tyadvancechart_dt.lpk`）；新测试单元加进 `tests/tyadvchart_tests.lpr`。
- `TTyCustomAdvanceChart` 放全部实现，`TTyAdvanceChart` 只有一段 `published`（做法见 TyControls 的 [subclassing.md](https://github.com/ACTom/TyControls/blob/main/docs/subclassing.md)）。改了 `TTyAdvanceChart` 的 `published` 段，再做两步，各看一遍 diff：
  - 跑 `python scripts/gen-mimic.py`，重新生成 `tests/test.advchart.customclasses.mimic.pas`。diff 里只该有你改的那几行。脚本照抄 `TTyAdvanceChart` **当前**的发布段，别的行变了，说明发布顺序被意外改了——重新生成只会把错的顺序抄过去，不会让它变对。
  - 在 `tests/` 下跑 `TY_WRITE_FRESH_STREAMS=1 ./tyadvchart_tests --suite=TAdvChartCustomClassesGuardTest.TestFreshFormFileTextUnchanged`（PowerShell 里先 `$env:TY_WRITE_FRESH_STREAMS='1'`），更新 `tests/fixtures/customclasses/fresh-streams.txt`。diff 里的每一行，都是新实例写进窗体文件的东西变了。
- 用户可见的文字用 `resourcestring`，放在 `tyControls.AdvanceChart.StrConsts`，并同步更新 `languages/` 下的 zh_CN `.po`。
- 示例用 `.lfm` 窗体，带标题栏，能在运行时换主题。
- 不用比 Lazarus 3.0 更新的 LCL API；必须用时，按 `LCL_FULLVERSION` 给旧版本留一条路。
- `source/` 下的单元要能同时用 FPC 和 Delphi 编译（Delphi 支持还在做）。下面这些规矩大部分由 `TAdvChartDelphiSyntaxTest` 检查，违反了会报出文件和行号：
  - 单元开头写 `{$I tyControls.AdvanceChart.Compiler.inc}`，不写 `{$mode}` 行；这些单元用的是 `{$mode delphi}`。测试单元里，不依赖 LCL、控件和 BGRA 的那一批引用 `tests/tyadvchart.tests.inc`（`tests/support/` 下的写 `{$I ../tyadvchart.tests.inc}`），守 `source/` 的写法规矩（例外：可以按 `FPC` 分），在 Delphi 上也跑；其余的测试、设计期单元、示例和工具仍然是 `{$mode objfpc}`。
  - 那一批测试单元还有几条，都是 Delphi 上踩过的坑：读文件走 `tests/support/test.support.rtl.pas`，按行读用 `TyTestLoadLines`，读成文本用 `TyTestReadText`，要字节用 `TyTestReadBytes`；不自己调 `LoadFromFile`、`LoadFromStream`——Delphi 的 `TStrings` 默认按 ANSI 代码页读，UTF-8 的 fixture 会读坏。也不把文件的字节读进 `string`（Delphi 的 `string` 是 UTF-16），字节放进 `RawByteString`。测试里的替身（比如假的文字测量器）按 UTF-16 单元数数时，用 `tyControls.AdvanceChart.NativeStr` 的辅助函数（比如 `TyCodePointAt`）取字符，数 UTF-8 字节时用 `TyTestUtf8Len`，不自己去判断 UTF-8 字节。带 `/` 的路径不交给 `ExtractFilePath` 去拆：Delphi 在 Windows 上不把 `/` 当分隔符。只有 FPC 的 `string` 装得下的畸形 UTF-8（单独的 `#$80` 以上的转义），放在 `{$IFDEF FPC}` 的第一个分支里。`TAdvChartDelphiSyntaxTest` 查 `LoadFromFile` 和 `LoadFromStream`。
  - 方法当事件或回调用时不加 `@`：写 `OnTimer := TimerFired`，不写 `@TimerFired`。取数据的地址、取单元级普通例程的地址，照旧用 `@`。
  - 花括号注释里不能再出现 `{`；这样的注释改用 `(* … *)`。
  - 整数转成 Double：字面量写 `Double(1.0)`，表达式写 `TyIntToDouble(n)`，不要写 `Double(n)`——FPC 在 Delphi 模式下会把整数的二进制位直接当成浮点数，不转换，也不报错。只写 `1.0` 也是 Double：在 Win64 上，`source/` 里的浮点常量在两个编译器下都是 Double，因为 `tyControls.AdvanceChart.Compiler.inc` 给 FPC 设了 `{$MINFPCONSTPREC 64}`（没有它的地方，比如那一批以外的测试和工具里，FPC 会把单精度能精确表示的常量，比如 `1.0`、`0.5`，当成单精度）；dcc32 下，以及 FPC 在 80 位 `Extended` 的目标上，Double 不能精确表示的字面量（比如 `0.1`）和含 `Pi` 的表达式仍是 `Extended`，见下一条。
  - `const` 段里不带类型的常量，值里有浮点字面量、`/` 或 `Pi` 的（`0.1`、`1e-4`、`6 * 3600000.0`、`Pi / 180`、`2 * Pi`），整个值写成 `Double(…)`：`cTouch = Double(0.1)`、`cRadian = Double(Pi / 180)`，不写 `cTouch = 0.1`、`cRadian = Pi / 180`。这种常量 dcc64 在 `{$EXCESSPRECISION OFF}` 下有的只给单精度（`0.1` 会，`0.123456` 不会，没有规律可循），dcc32 和 FPC 在 80 位 `Extended` 的目标上（比如 i386）则当 `Extended`、用 x87 的 64 位尾数去算去比（`{$MINFPCONSTPREC 64}` 只把常量提到 Double 为止，只有在 FPC 最宽的实数类型就是 Double 的目标上（比如 Win64）才全是 Double）；写成 `Double(…)` 或者带类型的常量，在每个编译器、每个目标上都是 Double，和 Lazarus 在 Win64 上的结果一样。`TAdvChartDelphiSyntaxTest` 查 `source/` 和那一批测试单元。
  - `Min`、`Max` 的两个参数要么都是整数，要么都是 Double：写 `Max(x, 0.0)`，不写 `Max(x, 0)`。一边整数一边 Double 时，FPC 选单精度的重载，结果先舍入成单精度，Delphi 算的是双精度。两个都是 Double 时，两边在 NaN 和带符号的零上仍然不同：第一个参数是 NaN，FPC 返回第二个参数，Delphi 返回 NaN；一个 +0 一个 -0，FPC 返回第二个参数，Delphi 的 `Min` 返回 -0、`Max` 返回 +0。参数可能是 NaN 或 -0 的地方，别指望两边结果一样（`MinValue`、`MaxValue`、`Hypot`、`Sign`、`Frac`、`Ldexp` 在这类边界上也不同，`delphi/README.md` 里列着）。改了浮点代码就跑 `python scripts/fpc-single-census.py`，它从 FPC 的汇编里找单精度代码，清单见 `scripts/fpc-single-census.txt`（`--selftest` 只检查脚本本身）。
  - 不直接调 RTL 的三角、对数、乘方函数（`Sin`、`Cos`、`Tan`、`ArcTan`、`ArcTan2`、`ArcCos`、`ArcSin`、`Ln`、`Log10`、`Power`、`IntPower` 等），改调 `tyControls.AdvanceChart.JsMath` 里的 `TyJs*`：`TyJsSin`、`TyJsCos`、`TyJsTan`、`TyJsAtan`、`TyJsAtan2`、`TyJsAcos`、`TyJsAsin`、`TyJsLog`、`TyJsLog10`、`TyJsPow`。它们照 fdlibm 写，和 V8 的 `Math` 一样，在 FPC 和 dcc64 下逐位相同（dcc32 用 x87 算，结果可能差最后一位）；RTL 的这些函数末位在几个编译器之间不一样，和上游也不一样。JsMath 里没有的（`Exp`、双曲函数等），先把它的 fdlibm 写法加进 JsMath。
  - 数字和文本互转一律用 `tyControls.NumberText`：`TyValFloat`、`TyTextToFloat`、`TyFloatToStr`、`TyFloatToStrG`，整数用 `TyValInt`、`TyStrToInt`、`TyStrToIntDef`、`TyTextToInt` 等；要 JavaScript 的语义时用 `TyJs*`（`TyJsNumberToString`、`TyJsToNumber` 等）。不直接调 RTL 的转换例程（`Val`、`StrToFloat`、`TryStrToFloat`、`FloatToStr`、`FloatToStrF`、`FormatFloat`、`StrToInt` 和 `StrToBool` 两族等），字符串里也不写浮点的格式说明符（`%g`、`%f`、`%e`、`%n`、`%m`）：RTL 的这些在 FPC 和 Delphi 上读写出来的不一样，有的还跟着区域设置走。NumberText 照搬 FPC 3.2.2 自己的转换代码，两个编译器得到同样的位数、值和错（Lazarus 的 Win64 上，也就是它照搬的那个目标上，和 RTL 逐位相同；Lazarus 的其他目标上得到的是 Win64 的结果，只有 `TyFloatToStrG` 的位数和 FPC 一样随目标走，这些结果和那个目标的 RTL 有出入，`delphi/README.md` 里列着），小数点一律是 `.`。
  - 不依赖浮点异常被抛出。FPC 启动程序时不屏蔽无效运算、除零和溢出，Delphi 13 六种全屏蔽，Lazarus 的应用也可以自己屏蔽：同一处运算，一边抛异常，另一边得到 Inf 或 NaN，图表在两边都得算对。JavaScript 里会得到 Inf、NaN 的运算，照现有的写法包在 `SetExceptionMask` 里（比如 `TyMaskJs` / `TyUnmaskJs`）：先六种全屏蔽，算完清掉粘滞标志（x86_64 上除了 `ClearExceptions` 还要清 MXCSR 的），再把原来的屏蔽字还回去；Delphi 默认就是全屏蔽，这样包着在那边什么也不改变。测试也一样：要查图表把宿主的浮点陷阱原样还了回去，用 `tests/test.advchart.hosttraps.pas` 的 `HostTrapsBefore` 和 `HostTrapsChange` 比屏蔽字和标志，测试自己做的 `1/0` 只在除零没被屏蔽时做。改了这类代码，测试两种跑法都跑一遍：照常跑一遍，再设 `TY_FP_MASK_ALL=1` 跑一遍（PowerShell 里先 `$env:TY_FP_MASK_ALL='1'`），这时测试程序像 Delphi 那样屏蔽全部六种异常。
  - 整数类型用两边编译器都认的名字：`UInt64`、`IntPtr`、`UIntPtr`、`Cardinal`、`Integer`，不用 `QWord`、`PtrInt`、`PtrUInt`、`LongWord`、`LongInt`。`PtrInt` 也别换成 `NativeInt`，在 FPC 里那是另一个类型。
  - 条件符号用 `MSWINDOWS` 和 `CPUX64`，不用 `WINDOWS` 和 `CPUX86_64`。
  - 不用 `{$push}` / `{$pop}`。要让一段代码关掉范围和溢出检查，在它前面 include `tyControls.AdvanceChart.ChecksOff.inc`，后面 include `tyControls.AdvanceChart.ChecksBack.inc`；这一对不能嵌套。只有 FPC 认的编译指令，放进同一行的 `{$IFDEF FPC}` 里。
  - 重载的例程，每个声明都要带 `overload;`。
  - 不用字符串 `case`、嵌套过程变量（`is nested`）、`specialize`、`+=`。
  - 跟原生字符串编码有关的操作都走 `tyControls.AdvanceChart.NativeStr`：按 JavaScript 的算法数长度、算下标，从码点拼出字符串，取某个位置上的码点，取第一个或最后一个字符。不用 `UTF8Decode`、`UTF8Encode`，也不要自己去判断 UTF-8 字节——FPC 的 `string` 是 UTF-8 字节，Delphi 的是 UTF-16。
  - 动态数组要互相赋值或者按 `var` 传的，两边得是同一个有名字的类型：用现成的 `TTy…Array = array of T`，没有就声明一个，只声明一次；字符串数组用 `TTyStringArray`。Delphi 把分开写的两个 `array of T` 当成不同的类型。也不要用 `TArray<T>`：FPC 3.2.2 遇到它，会随单元的编译顺序不同而崩溃。
  - 普通的指针列表用 `TTyList`；`Floor64`、`Ceil64` 和三个参数的 `BoolToStr` 换成 `TyFloor64`、`TyCeil64`、`TyBoolText`；`GetTickCount64` 写成 `TThread.GetTickCount64`。
  - 字符串常量里的非 ASCII 字符，直接写字符本身，或者写成一串连在一起的字节转义（`#$E5#$9B#$BD`）；不要把单个字节用 `+` 连起来，也不要单独写一个 `#$80` 以上的转义——Delphi 会把它们读成无效字符，FPC 察觉不到。
  - 名字到指针的表用 `TTyHashList`（在 `tyControls.AdvanceChart.HashList` 里），名字的类型写 `TTyHashKey`；不用 `TFPHashList`，`uses` 里也不写 `contnrs`。FPC 下它就是 `TFPHashList`，名字是 `ShortString`；Delphi 下名字是 `string`——Delphi 的 `ShortString` 只装得下 ANSI。
  - 从字符串造字节流交给解析器时，两边的字节都得是 UTF-8：Delphi 下写 `TStringStream.Create(s, TEncoding.UTF8)`，FPC 下 `TStringStream.Create(s)` 就行。Delphi 的 `TStringStream.Create(s)` 默认按 ANSI 编码，FPC 的 `string` 本来就是 UTF-8 字节。
  - 改了 `TTyCustomAdvanceChart` / `TTyAdvanceChart` 的 public 或 published 部分，或者改了包的依赖，跑一遍 `python scripts/api-manifest.py --check`；和 `scripts/api-manifest.txt` 对不上时它会失败。改动是有意的，就用 `--write` 重写这份清单，和改动一起提交。
  - 装了 Delphi 的话，`python scripts/delphi-probe.py` 会用 dcc32 和 dcc64 编译只依赖 RTL 的那些单元；加上 `--values`，还会编译并运行一个小的 Delphi 程序，核对那些给 Delphi 单写了分支的辅助例程算出的值（可选，需要 RAD Studio）。
- `delphi/core/` 是 TyControls 核心单元的副本，只给 Delphi 用，Lazarus 不编它。对它只许做让 FPC 和 Delphi 都能编的中立改写：不改行为，不修 bug，提交信息里写明这一点；要改行为，先改 TyControls。改完要跑 `python -B scripts/core-copy-check.py run --write`（pristine 树的结果有缓存时二十分钟左右，没有时四五十分钟），把它更新的 `CHECKSUMS`、`CONDITIONALS` 和 `delphi/tests/expected/core.txt` 一起提交，否则图表的测试 `TAdvChartCoreCopyTest` 会失败。它只在 `CORE CHECK OK` 之后才写，而这要求 TyControls 加不加这份副本，测试的计数和核心单元的 transcript 都一样。`run` 要在 Windows 上跑，需要装在 `C:\lazarus` 的 Lazarus（别处的用 `--lazbuild` 指定）、从 Lazarus 在线包管理器装的 BGRABitmap（别处的用 `--bgrabitmap` 指定），以及放在本仓库旁边、名叫 `ty-controls` 或 `TyControls`、含有 `delphi/core/BASELINE` 里那个提交的 TyControls 克隆（别处的用 `--ty-repo` 指定）。改了这个检查脚本或者工具链（Lazarus、FPC、BGRABitmap）之后，加上 `--no-cache`：缓存的键不包括它们。细节见 `delphi/core/README.md`。
- 不能写成中立的单元，用同一个名字在两个目录里各放一份，不在一个单元里按编译器分支：Lazarus 那份（用只有 FPC、LCL 或 BGRABitmap 才有的东西）放 `source/lazarus/`；Delphi 那份放 `delphi/chart/`（`tyControls.AdvanceChart.Images`、`FastBatch`、`DeepSame`），属于画家的放 `delphi/painter/`（`tyControls.Bitmap`）。`source/` 本身保持中立；dcc 看不到 `source/lazarus/`，Lazarus 的包也没有指向 `delphi/` 下的路径。两份声明同样的名字、同样的参数。要改就一起改，并把检查两边的都跑一遍：Lazarus 那边跑测试程序（动了浮点代码就两种跑法都跑），其中的 `TAdvChartDelphiSyntaxTest` 也读 `delphi/painter/` 和 `delphi/chart/`；Delphi 那边跑 `python -B scripts/delphi-probe.py --all` 和 `--tests`，画出来的或量出来的可能变时再跑 `--paint`（要给 `--pcp`，见 `delphi/README.md`）。
- 其余照周围代码的写法来。

**提交信息**用英文，格式 `类型(范围): 说明`，例如 `fix(tooltip): the box leaves the chart at the right edge`。修复某个 issue 的，正文里写 `Fixes #N`。

## 更新日志

每个版本的变化记在 [CHANGELOG.md](CHANGELOG.md)。只记用户能感受到的变化，每条都链接对应的 issue；文档、重构、测试这类改动不记。PR 里不用改 CHANGELOG，发版时统一整理。
