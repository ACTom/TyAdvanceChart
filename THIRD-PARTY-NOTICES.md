# Third-party notices

TyAdvanceChart itself is Modified LGPL. This file covers third-party material **bundled in the
source tree**, and what an application that ships it has to carry.

The TyControls units under `delphi/core/` are not third-party material: they have the same author and
licence as this library, and were copied from TyControls at the commit named in `delphi/core/BASELINE`.
Nor is what `delphi/painter/` ports from TyControls' painter; what it ports from BGRABitmap, the LCL
and Free Pascal is listed below.

Nothing here asks anything of your **end users**: no on-screen attribution, no link back, no
notice displayed at run time. The obligation is only that the copyright and permission text
below travels with the binary — a copy of this file in your release package satisfies it.

---

## Apache ECharts and ZRender — `source/tyControls.AdvanceChart*`

Upstream: <https://github.com/apache/echarts> · ECharts 6.1.0, and
<https://github.com/ecomfe/zrender> · zrender 6.1.0, the version ECharts 6.1.0 depends on.

`TTyAdvanceChart` is a port of Apache ECharts 6.1 to Pascal. The units under `source/` whose
names start with `tyControls.AdvanceChart`, with their include files, carry code translated
from the TypeScript of ECharts and of zrender, the rendering library ECharts draws with: the
option model and its defaults, the coordinate systems, scales and layouts, the series and
components, the interactions and the animation, and zrender's paths, text, hit testing and
animators. Most of them name the upstream files they follow in their headers. A few are this
project's own code around the port; the heading covers the whole family all the same.

The option catalog comes from the same project. `source/tyControls.AdvanceChart.Catalog.pas`
and the option descriptions the design-time editor shows (`designtime/advchart-descs.json`,
packed into `designtime/tycontrols_advchart_desc.lrs`) are generated, through
`tools/advchart/extract-catalog.js` and `tools/advchart/catalog.json`, from the option schema
of Apache echarts-doc (<https://github.com/apache/echarts-doc>), and the descriptions are its
text. echarts-doc is under the same Apache License 2.0 and has no NOTICE file.

ECharts' LICENSE (below) names four of its files that embed code of d3.js, under d3's
BSD 3-Clause licence. The units ported from them carry that code too:
`tyControls.AdvanceChart.Treemap.pas` (`src/chart/treemap/treemapLayout.ts`),
`tyControls.AdvanceChart.Tree.pas` (`src/chart/tree/layoutHelper.ts`),
`tyControls.AdvanceChart.Graph.pas` (`src/chart/graph/forceHelper.ts`) and
`tyControls.AdvanceChart.Dataset.pas` (the `quantile` of `src/util/number.ts`). ECharts ships
that licence as `licenses/LICENSE-d3`; its text is word for word the one in the d3-geo section
below.

**You ship this if your program uses `TTyAdvanceChart`**, or any `tyControls.AdvanceChart*`
unit: the whole chart is the port.

The texts as upstream ships them: ECharts' `LICENSE` (the Apache License 2.0, then the list of
ECharts' subcomponents) and `NOTICE`, then zrender's `LICENSE` (BSD 3-Clause).

### Apache ECharts — `LICENSE`

```

                                 Apache License
                           Version 2.0, January 2004
                        http://www.apache.org/licenses/

   TERMS AND CONDITIONS FOR USE, REPRODUCTION, AND DISTRIBUTION

   1. Definitions.

      "License" shall mean the terms and conditions for use, reproduction,
      and distribution as defined by Sections 1 through 9 of this document.

      "Licensor" shall mean the copyright owner or entity authorized by
      the copyright owner that is granting the License.

      "Legal Entity" shall mean the union of the acting entity and all
      other entities that control, are controlled by, or are under common
      control with that entity. For the purposes of this definition,
      "control" means (i) the power, direct or indirect, to cause the
      direction or management of such entity, whether by contract or
      otherwise, or (ii) ownership of fifty percent (50%) or more of the
      outstanding shares, or (iii) beneficial ownership of such entity.

      "You" (or "Your") shall mean an individual or Legal Entity
      exercising permissions granted by this License.

      "Source" form shall mean the preferred form for making modifications,
      including but not limited to software source code, documentation
      source, and configuration files.

      "Object" form shall mean any form resulting from mechanical
      transformation or translation of a Source form, including but
      not limited to compiled object code, generated documentation,
      and conversions to other media types.

      "Work" shall mean the work of authorship, whether in Source or
      Object form, made available under the License, as indicated by a
      copyright notice that is included in or attached to the work
      (an example is provided in the Appendix below).

      "Derivative Works" shall mean any work, whether in Source or Object
      form, that is based on (or derived from) the Work and for which the
      editorial revisions, annotations, elaborations, or other modifications
      represent, as a whole, an original work of authorship. For the purposes
      of this License, Derivative Works shall not include works that remain
      separable from, or merely link (or bind by name) to the interfaces of,
      the Work and Derivative Works thereof.

      "Contribution" shall mean any work of authorship, including
      the original version of the Work and any modifications or additions
      to that Work or Derivative Works thereof, that is intentionally
      submitted to Licensor for inclusion in the Work by the copyright owner
      or by an individual or Legal Entity authorized to submit on behalf of
      the copyright owner. For the purposes of this definition, "submitted"
      means any form of electronic, verbal, or written communication sent
      to the Licensor or its representatives, including but not limited to
      communication on electronic mailing lists, source code control systems,
      and issue tracking systems that are managed by, or on behalf of, the
      Licensor for the purpose of discussing and improving the Work, but
      excluding communication that is conspicuously marked or otherwise
      designated in writing by the copyright owner as "Not a Contribution."

      "Contributor" shall mean Licensor and any individual or Legal Entity
      on behalf of whom a Contribution has been received by Licensor and
      subsequently incorporated within the Work.

   2. Grant of Copyright License. Subject to the terms and conditions of
      this License, each Contributor hereby grants to You a perpetual,
      worldwide, non-exclusive, no-charge, royalty-free, irrevocable
      copyright license to reproduce, prepare Derivative Works of,
      publicly display, publicly perform, sublicense, and distribute the
      Work and such Derivative Works in Source or Object form.

   3. Grant of Patent License. Subject to the terms and conditions of
      this License, each Contributor hereby grants to You a perpetual,
      worldwide, non-exclusive, no-charge, royalty-free, irrevocable
      (except as stated in this section) patent license to make, have made,
      use, offer to sell, sell, import, and otherwise transfer the Work,
      where such license applies only to those patent claims licensable
      by such Contributor that are necessarily infringed by their
      Contribution(s) alone or by combination of their Contribution(s)
      with the Work to which such Contribution(s) was submitted. If You
      institute patent litigation against any entity (including a
      cross-claim or counterclaim in a lawsuit) alleging that the Work
      or a Contribution incorporated within the Work constitutes direct
      or contributory patent infringement, then any patent licenses
      granted to You under this License for that Work shall terminate
      as of the date such litigation is filed.

   4. Redistribution. You may reproduce and distribute copies of the
      Work or Derivative Works thereof in any medium, with or without
      modifications, and in Source or Object form, provided that You
      meet the following conditions:

      (a) You must give any other recipients of the Work or
          Derivative Works a copy of this License; and

      (b) You must cause any modified files to carry prominent notices
          stating that You changed the files; and

      (c) You must retain, in the Source form of any Derivative Works
          that You distribute, all copyright, patent, trademark, and
          attribution notices from the Source form of the Work,
          excluding those notices that do not pertain to any part of
          the Derivative Works; and

      (d) If the Work includes a "NOTICE" text file as part of its
          distribution, then any Derivative Works that You distribute must
          include a readable copy of the attribution notices contained
          within such NOTICE file, excluding those notices that do not
          pertain to any part of the Derivative Works, in at least one
          of the following places: within a NOTICE text file distributed
          as part of the Derivative Works; within the Source form or
          documentation, if provided along with the Derivative Works; or,
          within a display generated by the Derivative Works, if and
          wherever such third-party notices normally appear. The contents
          of the NOTICE file are for informational purposes only and
          do not modify the License. You may add Your own attribution
          notices within Derivative Works that You distribute, alongside
          or as an addendum to the NOTICE text from the Work, provided
          that such additional attribution notices cannot be construed
          as modifying the License.

      You may add Your own copyright statement to Your modifications and
      may provide additional or different license terms and conditions
      for use, reproduction, or distribution of Your modifications, or
      for any such Derivative Works as a whole, provided Your use,
      reproduction, and distribution of the Work otherwise complies with
      the conditions stated in this License.

   5. Submission of Contributions. Unless You explicitly state otherwise,
      any Contribution intentionally submitted for inclusion in the Work
      by You to the Licensor shall be under the terms and conditions of
      this License, without any additional terms or conditions.
      Notwithstanding the above, nothing herein shall supersede or modify
      the terms of any separate license agreement you may have executed
      with Licensor regarding such Contributions.

   6. Trademarks. This License does not grant permission to use the trade
      names, trademarks, service marks, or product names of the Licensor,
      except as required for reasonable and customary use in describing the
      origin of the Work and reproducing the content of the NOTICE file.

   7. Disclaimer of Warranty. Unless required by applicable law or
      agreed to in writing, Licensor provides the Work (and each
      Contributor provides its Contributions) on an "AS IS" BASIS,
      WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or
      implied, including, without limitation, any warranties or conditions
      of TITLE, NON-INFRINGEMENT, MERCHANTABILITY, or FITNESS FOR A
      PARTICULAR PURPOSE. You are solely responsible for determining the
      appropriateness of using or redistributing the Work and assume any
      risks associated with Your exercise of permissions under this License.

   8. Limitation of Liability. In no event and under no legal theory,
      whether in tort (including negligence), contract, or otherwise,
      unless required by applicable law (such as deliberate and grossly
      negligent acts) or agreed to in writing, shall any Contributor be
      liable to You for damages, including any direct, indirect, special,
      incidental, or consequential damages of any character arising as a
      result of this License or out of the use or inability to use the
      Work (including but not limited to damages for loss of goodwill,
      work stoppage, computer failure or malfunction, or any and all
      other commercial damages or losses), even if such Contributor
      has been advised of the possibility of such damages.

   9. Accepting Warranty or Additional Liability. While redistributing
      the Work or Derivative Works thereof, You may choose to offer,
      and charge a fee for, acceptance of support, warranty, indemnity,
      or other liability obligations and/or rights consistent with this
      License. However, in accepting such obligations, You may act only
      on Your own behalf and on Your sole responsibility, not on behalf
      of any other Contributor, and only if You agree to indemnify,
      defend, and hold each Contributor harmless for any liability
      incurred by, or claims asserted against, such Contributor by reason
      of your accepting any such warranty or additional liability.

   END OF TERMS AND CONDITIONS

   APPENDIX: How to apply the Apache License to your work.

      To apply the Apache License to your work, attach the following
      boilerplate notice, with the fields enclosed by brackets "[]"
      replaced with your own identifying information. (Don't include
      the brackets!)  The text should be enclosed in the appropriate
      comment syntax for the file format. We also recommend that a
      file or class name and description of purpose be included on the
      same "printed page" as the copyright notice for easier
      identification within third-party archives.

   Copyright [yyyy] [name of copyright owner]

   Licensed under the Apache License, Version 2.0 (the "License");
   you may not use this file except in compliance with the License.
   You may obtain a copy of the License at

       http://www.apache.org/licenses/LICENSE-2.0

   Unless required by applicable law or agreed to in writing, software
   distributed under the License is distributed on an "AS IS" BASIS,
   WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
   See the License for the specific language governing permissions and
   limitations under the License.





========================================================================
Apache ECharts Subcomponents:

The Apache ECharts project contains subcomponents with separate copyright
notices and license terms. Your use of the source code for these
subcomponents is also subject to the terms and conditions of the following
licenses.

BSD 3-Clause (d3.js):
The following files embed [d3.js](https://github.com/d3/d3) BSD 3-Clause:
    `/src/chart/treemap/treemapLayout.ts`,
    `/src/chart/tree/layoutHelper.ts`,
    `/src/chart/graph/forceHelper.ts`,
    `/src/util/number.ts`
See `/licenses/LICENSE-d3` for details of the license.
```

### Apache ECharts — `NOTICE`

```
Apache ECharts
Copyright 2017-2026 The Apache Software Foundation

This product includes software developed at
The Apache Software Foundation (https://www.apache.org/).
```

### ZRender — `LICENSE`

```
BSD 3-Clause License

Copyright (c) 2017, Baidu Inc.
All rights reserved.

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are met:

* Redistributions of source code must retain the above copyright notice, this
  list of conditions and the following disclaimer.

* Redistributions in binary form must reproduce the above copyright notice,
  this list of conditions and the following disclaimer in the documentation
  and/or other materials provided with the distribution.

* Neither the name of the copyright holder nor the names of its
  contributors may be used to endorse or promote products derived from
  this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE
FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```

---

## echarts-stat — `source/tyControls.AdvanceChart.StatTransform.pas`

Upstream: <https://github.com/ecomfe/echarts-stat> · echarts-stat 1.2.0, by Deqing Li.

`tyControls.AdvanceChart.StatTransform.pas` ports the three dataset transforms echarts-stat
ships (`ecStat:regression`, `ecStat:histogram` and `ecStat:clustering`), from the build of it
ECharts keeps in its test folder (`test/lib/ecStat.min.js`).

echarts-stat declares its licence as "BSD" in its `package.json`. Its repository ships no
licence file and names no variant of the BSD licence, so there is no licence text to
reproduce here. This section records the attribution and the declared licence; it will
carry the full text once upstream publishes one.

## fdlibm — `source/tyControls.AdvanceChart.JsMath.pas`

Upstream: <https://www.netlib.org/fdlibm/> · fdlibm, Sun Microsystems' C library of the IEEE-754
elementary functions, as V8 carries it in `src/base/ieee754.cc`.

`tyControls.AdvanceChart.JsMath.pas` transcribes, operation for operation, the fdlibm routines V8
answers JavaScript's `Math.sin`, `cos`, `tan`, `atan`, `atan2`, `acos`, `asin`, `log`, `log10` and
`pow` with: `s_sin.c`, `s_cos.c` and `s_tan.c` with their kernels (`k_sin.c`, `k_cos.c`, `k_tan.c`)
and argument reduction (`e_rem_pio2.c`, its small and medium ranges), `s_atan.c`, `e_atan2.c`,
`e_acos.c`, `e_asin.c`, `e_log.c`, `e_log10.c`, `e_pow.c` (with V8's one change) and `s_scalbn.c`.
The chart calls them for every trigonometric, logarithmic and power function, so that it computes
upstream's bits under FPC and dcc64 (under dcc32 the x87 may leave a result a unit off in the last
place). The unit's header carries fdlibm's notice, as Free Pascal's
`rtl/inc/genmath.inc` reproduces it:

```
====================================================
Copyright (C) 1993 by Sun Microsystems, Inc. All rights reserved.

Developed at SunPro, a Sun Microsystems, Inc. business.
Permission to use, copy, modify, and distribute this
software is freely granted, provided that this notice
is preserved.
====================================================
```

## Free Pascal's conversions between numbers and text — `source/tyControls.NumberText.pas`

Upstream: <https://www.freepascal.org> · Free Pascal 3.2.2's run-time library: `rtl/inc/flt_conv.inc`
and `flt_core.inc` (Copyright (C) 2013 by Max Nazhalov), `rtl/inc/flt_pack.inc` (no copyright line of
its own: its header says its routines "were gathered from various places of FPC RTL"),
`rtl/inc/sstrings.inc` (Copyright (c) 1999-2000 by the Free Pascal development team),
`rtl/inc/astrings.inc` (Copyright (c) 1999-2000 by Michael Van Canneyt, member of the Free Pascal
development team), `rtl/objpas/sysutils/sysstr.inc` and `syspch.inc` (Copyright (C) 1997, 1998
Gertjan Schouten), and `rtl/objpas/sysconst.pp` (Copyright (c) 2003 by Florian Klaempfl, member of the
Free Pascal development team).

`tyControls.NumberText.pas` is a port of the code with which Free Pascal converts a Double to text and
back: Grisu1 and its reverse in `flt_core.inc` (`str_real`, `val_real` and their helpers, the Double's
path only), the wrappers that `Str` and `Val` compile to, and from `sysstr.inc` `TextToFloat` (as
`TryStrToFloat` calls it) and the general format of `FloatToStrFIntl` (as `FloatToStr`, `FloatToStrF`
and `Format`'s `%g` use it). It also ports Free Pascal's readers of integers and Booleans: `Val` for
integers (`InitVal`, `fpc_Val_SInt_ShortStr` and `fpc_Val_UInt_Shortstr` in `sstrings.inc`, with their
`astrings.inc` wrappers), `StrToInt` and its family and `TryStrToBool` from `sysstr.inc`, and the
message text of `SInvalidInteger` from `sysconst.pp`. It gives Free Pascal's digits, values and errors
under every compiler, so that a Delphi build reads and writes numbers as Lazarus does. Unlike the ports
under `delphi/fcl/`, it is not for Delphi only: it is a unit of the Lazarus package too, and Lazarus
compiles it as Delphi does.
The unit's header keeps `flt_core.inc`'s header and the other files' copyright lines, and says what it
took from which file and how it was changed.

`flt_conv.inc` and `flt_core.inc` state their licence in their header: the GNU Library General Public
License, version 2 or (at your option) any later version, with a special exception for linking.
`sstrings.inc`, `astrings.inc`, `sysstr.inc`, `syspch.inc` and `sysconst.pp` refer to `COPYING.FPC` (a
copy of which is `delphi/fcl/COPYING.FPC`), which also covers `flt_pack.inc`, a file of the same
run-time library that states no licence itself: Free Pascal's run-time library is distributed under the
GNU Library General Public License with the same exception. The text of that exception is the same as
the one in this project's `COPYING.modifiedLGPL.txt`, and the licence is the one whose text this project
ships as `COPYING.LGPL.txt`; see the fcl-json section below for how the two printings of it differ.

**You would ship this with any program that uses `TTyAdvanceChart`**, built with Lazarus or with Delphi.
The exception lets such a program link it under terms of your choice; changes to the unit stay under the
same licence.

## Free Pascal's base64 decoder — `source/tyControls.AdvanceChart.ImageCache.pas`

Upstream: <https://www.freepascal.org> · Free Pascal 3.2.2's `packages/fcl-base/src/base64.pp`
(Copyright (c) 1999-2000 by Michael Van Canneyt and Florian Klaempfl; its base64 encoder and decoder
(c) 1999 Sebastian Guenther; its decoding modes (C) 2007 Hexis BV, by Bram Kuijvenhoven), and
`TStream.CopyFrom` of `rtl/objpas/classes/streams.inc` (Copyright (c) 1999-2000 by the Free Pascal
development team), through which it is read.

`DecodeBase64` in `tyControls.AdvanceChart.ImageCache.pas` gives the bytes Free Pascal's
`DecodeStringBase64` gives for the text of a `data:` URL (`TBase64DecodingStream` in its MIME mode, read
through `CopyFrom`), written out so that FPC and Delphi decode alike; the routine's comment names the
lines it follows. Like `tyControls.NumberText.pas`, the unit is part of the Lazarus package too.

The licence is Free Pascal's `COPYING.FPC`, as for the conversions above (the fcl-json section below
says where its text is). **You would ship this with any program that uses `TTyAdvanceChart`**, built
with Lazarus or with Delphi.

## Apache ECharts example gallery

`examples/advchart/gallery/*.json` are the option trees of the official Apache ECharts
example gallery, converted from TypeScript to JSON by `tools/advchart-gallery/harvest.js`.
They are DATA, not code: each file is one chart configuration, and the conversion changes
only the notation. A function cannot survive the trip to JSON: each is written as a name
(`'@<example>.<key>'`), and the index lists them; three large ones are stored gzipped
(`*.json.gz`), and six whose data the page computes are stored without that data.

Three demo units carry code of the same examples, translated to Pascal under the same licence:
`examples/advchart/urenderitems.pas` (the custom series' `renderItem` functions),
`examples/advchart/ucallbacks.pas` (the pages' other functions: formatters, symbol sizes,
colours, label layouts, tooltip positions, animation delays, and the colour table
scatter-nutrients-matrix computes from its axes) and
`examples/advchart/ugenerated.pas` (the data generators of the six, including the
Perlin-noise helper heatmap-large carries, credited there to
https://github.com/josephg/noisejs).

Data and pictures of the same repository, used unmodified (the same licence; the repository
records no other source for them):

- `examples/advchart/data/winds.json.gz` -- `public/data-gl/asset/data/winds.json`, gzipped:
  the wind field custom-wind draws (ugenerated.pas makes the example's vectors from it).
- `examples/advchart/data/lines-airline-tables.json.gz` -- the airport names and each
  route's two airports out of `public/data/asset/data/flights.json`, gzipped: the tables
  lines-airline's tooltip reads (the harvest carries them).
- `examples/advchart/data/scatter-painter-choice-marker.json` -- the `marker.size`,
  `marker.color` and `marker.sizeref` of `public/data/asset/data/masterPainterColorChoice.json`,
  the part of that file scatter-painter-choice's two functions read (the page credits the
  data to Plot.ly).
- `examples/advchart/images/weather/sunny_128.png`, `cloudy_128.png`, `showers_128.png` --
  `public/data/asset/img/weather/`, the weather icons wind-barb, bar-rich-text and
  pie-rich-text show; the same three files are in apache/echarts itself (`test/data/weather/`),
  whose LICENSE lists no other terms for them.

Not included: `hill-Kilimanjaro.png` and `hill-Qomolangma.png` (pictorialBar-hill), photographs
for which the repository records no source; saved in `examples/advchart/images/` under their
names they are drawn.

They are used as a conformance corpus -- the point of the demo is to show what
`TTyAdvanceChart` does with an option written for ECharts, unmodified.

Source: https://github.com/apache/echarts-examples
Copyright The Apache Software Foundation, licensed under the Apache License 2.0.

```
Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
```

---

## Free Pascal's fcl-json and paszlib's zipper — `delphi/fcl/`

Upstream: <https://www.freepascal.org> · Free Pascal 3.2.2, `packages/fcl-json/src/`
(fpjson, jsonscanner, jsonreader, jsonparser). Copyright (c) 2007 by Michael Van Canneyt and the
Free Pascal development team.

`delphi/fcl/fpjson.pas`, `jsonscanner.pas`, `jsonreader.pas` and `jsonparser.pas` are these four
units of Free Pascal's fcl-json, ported for Delphi: the chart reads, builds and writes its options
with them. Each file keeps the original's header and lists, below it, the kinds of change the port
made. They are used on the Delphi side only: a Lazarus build uses Free Pascal's own units, and
`delphi/` is on none of the Lazarus packages' paths.

`delphi/fcl/zipper.pas` comes from the same project, from Free Pascal 3.2.2's `packages/paszlib/src/zipper.pp`
(Copyright (c) 1999-2014 by the Free Pascal development team). It was written reading that file and follows the order in
which FPC reads an archive, under FPC's names, and it keeps FPC's header. It is adapted for Delphi, not a port of the
whole unit: it only reads archives (the theme bundles of TyControls use it), `System.ZLib` does the inflating, and it
writes nothing. It is used on the Delphi side only, like the fcl-json units: a Lazarus build uses Free Pascal's own
`zipper`. The licence below applies to it as well.

Free Pascal states its licence in `COPYING.FPC`, a copy of which is `delphi/fcl/COPYING.FPC`: its
run-time library and packages are distributed under the GNU Library General Public License (the
file it names, `COPYING`, is the GNU Lesser General Public License version 2.1 in Free Pascal
3.2.2's sources), with a special exception for linking. The text of that exception is the same as
the one in this project's `COPYING.modifiedLGPL.txt`, and the licence is the one whose text this
project ships as `COPYING.LGPL.txt` (a later printing of the same version 2.1: they differ only in
the Free Software Foundation's address and web links and in the sample names of its appendix).

**You would ship this with a program built with Delphi that uses these units.** A Delphi build of
`TTyAdvanceChart` itself is not possible yet (see `delphi/README.md`). The exception lets such a
program link them under terms of your choice; changes to these units stay under the same licence.

---

## Image32 — `delphi/image32/`

Upstream: <https://github.com/AngusJohnson/Image32> at commit `a9afd3f75ec8d1aaa87fc64e80933b0e758aca0c` ·
Image32 4.9. Copyright Angus Johnson 2019-2025. Boost Software License 1.0.

`delphi/image32/` holds six of Image32's units (`Img32`, `Img32.Draw`, `Img32.Vector`,
`Img32.Transform`, `Img32.Resamplers` and `Img32.Fmt.BMP`) and its include file `Img32.inc`. The
Delphi painter takes from them `TImage32`, which stores the pixels of its bitmap, and the BMP reader of
`Img32.Fmt.BMP` (both in `delphi/painter/tyControls.Bitmap.pas`), and the global `MinStrokeWidth` of
`Img32.Vector`, which `tyControls.Raster.Image32` sets to 0; those need `Img32`, `Img32.Vector`,
`Img32.Transform`, `Img32.Resamplers` and `Img32.Fmt.BMP`. `Img32.Draw`, whose rasteriser the painter
filled shapes with at first, is still in the folder, but nothing uses it: the painter now fills and
strokes with code translated from BGRABitmap (the next section). They are the upstream files, changed
only in two ways: every unit and include file is renamed with a `ty` prefix (`tyImg32`,
`tyImg32.Draw` and so on, in the file names, the `unit` headers, the `uses` clauses and the
qualified names in code) so they cannot clash with an Image32 your own program already uses; and
the block of `Img32.inc` that defines `USING_LCL`, `USING_VCL_LCL`, `USING_FMX` and `USING_VCL` is
replaced by one comment line, so the units pull in no Vcl, FMX or LCL unit. `delphi/image32/SOURCE`
lists the upstream commit and units; `scripts/image32-vendor.py` regenerates the folder from an
Image32 checkout and `--check` compares it byte for byte. The upstream licence text is
`delphi/image32/LICENSE.txt`.

It is used by the Delphi build only; Lazarus never sees `delphi/`.

**You would ship this with a program built with Delphi that uses these units.** The licence asks
for its text only with source distributions: the copyright notice and the permission text below
may be left out of a binary.

The upstream licence, in full:

    Boost Software License - Version 1.0 - August 17th, 2003

    Permission is hereby granted, free of charge, to any person or organization
    obtaining a copy of the software and accompanying documentation covered by
    this license (the "Software") to use, reproduce, display, distribute,
    execute, and transmit the Software, and to prepare derivative works of the
    Software, and to permit third-parties to whom the Software is furnished to
    do so, all subject to the following:

    The copyright notices in the Software and this entire statement, including
    the above license grant, this restriction and the following disclaimer,
    must be included in all copies of the Software, in whole or in part, and
    all derivative works of the Software, unless such copies or derivative
    works are solely in the form of machine-executable object code generated by
    a source language processor.

    THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
    IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
    FITNESS FOR A PARTICULAR PURPOSE, TITLE AND NON-INFRINGEMENT. IN NO EVENT
    SHALL THE COPYRIGHT HOLDERS OR ANYONE DISTRIBUTING THE SOFTWARE BE LIABLE
    FOR ANY DAMAGES OR OTHER LIABILITY, WHETHER IN CONTRACT, TORT OR OTHERWISE,
    ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER
    DEALINGS IN THE SOFTWARE.

---

## BGRABitmap — `delphi/painter/`, `delphi/chart/`

Upstream: <https://github.com/bgrabitmap/bgrabitmap> · BGRABitmap 11.6.6, the version TyControls
591575de builds with, by Johann Elsass ("circular") and contributors.

The Delphi painter under `delphi/painter/` draws what TyControls' painter draws with BGRABitmap, and the
chart's large-batch fast path under `delphi/chart/` what the chart's Lazarus side draws with it; to give
the same pixels they carry code translated from BGRABitmap into Delphi. Each unit's header says so, and
each routine names the BGRABitmap file and lines it follows:

- `tyControls.Bitmap`: the pixel arithmetic of `bgrablend.pas` (`DrawPixelInlineWithAlphaCheck`,
  `DrawPixelInlineNoAlphaCheck`, `DrawExpandedPixelInlineNoAlphaCheck`, `FastBlendPixelInline`,
  `ApplyOpacity`, the solid and erasing brushes, `PutPixels`) and of `bgrapixel.inc`
  (`MergeBGRAWithGammaCorrection`, `FastRoundDiv257`); the gamma tables of `basiccolorspace.inc` at
  BGRABitmap's gamma of 1.7 (`GammaExpansionTab` as the numbers FPC computes, the compression table by
  `BGRASetGamma`'s loop); and what `TBGRABitmap`'s `FillRect`, `PutImage`, `PutImagePart`,
  `ApplyGlobalOpacity` and `StretchPutImage` (with the resampler of `bgraresample.pas`) do.
- `tyControls.Raster.Image32`: the antialiased polygon filler (`bgrapolygon.pas`'s `FillShapeAntialias`
  with `density256.inc`, over `bgrafillinfo.pas`'s `TOnePassFillPolyInfo` and its sorting and winding
  of intersections); the pen (`bgrapen.pas`'s `ComputeWidePolylinePoints`,
  `ComputeWidePolyPolylinePoints` and `ApplyPenStyle`, and how `TBGRAPenStroker` takes the stroke
  matrix); the canvas' paths, arcs and transforms (`bgracanvas2d.pas`, `bgrapath.pas`, the curves of
  `bezier.inc`, `IntersectLine` of `geometrytypes.inc`) and the sine table `Sin65536`
  (`bgrabitmaptypes.pas`); `MaskByte`, the byte BGRABitmap's grayscale mask holds
  (`bgragrayscalemask.pas`); the brushes and scanners that lay a shape's pixels (`bgrablend.pas`,
  `bgragradientscanner.pas`); the linear gradient's position formula, its two-stop ramp and the
  multi-stop ramp (`bgragradientscanner.pas`); the bilinear sampling of a pattern (`GetPixelCycle`,
  `bgradefaultbitmap.pas`, `bgrablend.pas`, `bgratransform.pas`).
- `tyControls.Raster`: the conventions of `TBGRACanvas2D` it states, and its matrix helpers in
  `TAffineMatrix`'s order (`bgratransform.pas`).
- `tyControls.Painter`: the SVG path grammar of `TBGRAPath` with `SvgArcTo` (`bgrapath.pas`), the round
  rectangles (`ComputeRoundRect` of `bgrapath.pas`, `bgrafillinfo.pas`), the fast radial blur
  (`bgrafilterblur.pas`, `rbFast`), the half-cosine fine resample (`bgraresample.pas`), the bounds of a
  path (`TCubicBezierCurve.GetBounds`), and the fit of `createPattern` (`bgracanvas2d.pas`).
- `tyControls.TextSource` and `tyControls.TextSource.Gdi`: `CleanTextOutString` and `HalfUp`
  (`bgrabitmaptypes.pas`); `RemovePrefix`, the placement of `BGRATextOutAngle`, `InternalTextRect` for
  one line, and the font pixel metric with its cache (`GetLCLFontPixelMetric`), from `bgratext.pas`;
  `TextSize`, `TextOutAngle` and `TextRect` (`bgradefaultbitmap.pas`); `DrawAsAlpha`
  (`bgragrayscalemask.pas`, with the solid-colour mask scanner of `bgragradientscanner.pas`); and the
  gamma tables again.
- `tyControls.PainterBidi`: `TBidiTextLayout` for a caption (`bgratextbidi.pas`: the layout tree, the
  layout with no available width, the parts and their carets), the bidirectional analysis
  (`bgraunicode.pas`: `TUnicodeBidiInfo`, `AnalyzeBidiUnicode`; `bgraunicodetext.pas`:
  `TUnicodeAnalysis`), and BGRABitmap's Unicode tables (`generatedunicode.inc`: a code point's bidi
  class, its bracket pair, its joining type). BGRABitmap generates those tables with its
  `dev/parseunicode` program from files of the Unicode Character Database, of version 13.0.0 in
  BGRABitmap 11.6.6 (© Unicode, Inc.; for their terms the files name
  <http://www.unicode.org/terms_of_use.html>). BGRABitmap ships no notice of its own for the tables;
  Unicode's licence for its data files follows below (Unicode — `license.txt`).
- `tyControls.AdvanceChart.FastBatch` (`delphi/chart/`, the chart's large-batch fast path): the rect fill
  of `bgrapolygon.pas`'s `FillShapeAntialias` over `bgrafillinfo.pas`'s `TFillRectangleInfo`, row by row,
  laid with the solid brush of `bgrablend.pas` (`BGRASolidBrushDrawPixels`); the ellipse and its border
  (`TFillEllipseInfo`, `TFillBorderEllipseInfo` of `bgrafillinfo.pas`) through `FillShapeAntialias`'
  curved branch and `density256.inc`; and the choice `EllipseAntialias` makes between them
  (`bgradefaultbitmap.pas`).

BGRABitmap states its licence in `COPYING.modifiedLGPL.txt`, which applies to all its units: the GNU
Lesser General Public License (its `COPYING.LGPL.txt` is version 3) with a special exception for
linking, and every file named above but the generated `generatedunicode.inc` starts with
`// SPDX-License-Identifier: LGPL-3.0-linking-exception`. The text of the exception is the same as the
one in this project's `COPYING.modifiedLGPL.txt`. The licence is not the one whose text this project
ships (version 2.1; this project is under version 2.1 or any later version), so BGRABitmap's two files
follow as it ships them. Version 3 of the LGPL adds its permissions to version 3 of the GNU General
Public License (<https://www.gnu.org/licenses/gpl-3.0.html>), whose text BGRABitmap does not ship
either.

**You would ship this with a program built with Delphi that uses the painter** (`tyControls.Painter`,
or one of the units named above, `tyControls.AdvanceChart.FastBatch` among them). The exception lets such a program link them under terms of your
choice; changes to these units stay under the same licence. A Delphi build of `TTyAdvanceChart` itself
is not possible yet (see `delphi/README.md`). Lazarus never sees `delphi/`: a Lazarus build links
BGRABitmap itself, through TyControls.

### BGRABitmap — `COPYING.modifiedLGPL.txt`

```
This is the file COPYING.modifiedLGPL, it applies to all units of the
BGRABitmap library.

These files are distributed under the GNU Lesser General Public License
(see the file COPYING.LGPL) with the following modification:

As a special exception, the copyright holders of this library give you
permission to link this library with independent modules to produce an
executable, regardless of the license terms of these independent modules,
and to copy and distribute the resulting executable under terms of your choice,
provided that you also meet, for each linked independent module, the terms
and conditions of the license of that module. An independent module is a
module which is not derived from or based on this library. If you modify this
library, you may extend this exception to your version of the library, but
you are not obligated to do so. If you do not wish to do so, delete this
exception statement from your version.


If you didn't receive a copy of the file COPYING.LGPL, contact:
      Free Software Foundation, Inc.,
      675 Mass Ave
      Cambridge, MA  02139
      USA
```

### BGRABitmap — `COPYING.LGPL.txt`

```
                   GNU LESSER GENERAL PUBLIC LICENSE
                       Version 3, 29 June 2007

 Copyright (C) 2007 Free Software Foundation, Inc. <http://fsf.org/>
 Everyone is permitted to copy and distribute verbatim copies
 of this license document, but changing it is not allowed.


  This version of the GNU Lesser General Public License incorporates
the terms and conditions of version 3 of the GNU General Public
License, supplemented by the additional permissions listed below.

  0. Additional Definitions.

  As used herein, "this License" refers to version 3 of the GNU Lesser
General Public License, and the "GNU GPL" refers to version 3 of the GNU
General Public License.

  "The Library" refers to a covered work governed by this License,
other than an Application or a Combined Work as defined below.

  An "Application" is any work that makes use of an interface provided
by the Library, but which is not otherwise based on the Library.
Defining a subclass of a class defined by the Library is deemed a mode
of using an interface provided by the Library.

  A "Combined Work" is a work produced by combining or linking an
Application with the Library.  The particular version of the Library
with which the Combined Work was made is also called the "Linked
Version".

  The "Minimal Corresponding Source" for a Combined Work means the
Corresponding Source for the Combined Work, excluding any source code
for portions of the Combined Work that, considered in isolation, are
based on the Application, and not on the Linked Version.

  The "Corresponding Application Code" for a Combined Work means the
object code and/or source code for the Application, including any data
and utility programs needed for reproducing the Combined Work from the
Application, but excluding the System Libraries of the Combined Work.

  1. Exception to Section 3 of the GNU GPL.

  You may convey a covered work under sections 3 and 4 of this License
without being bound by section 3 of the GNU GPL.

  2. Conveying Modified Versions.

  If you modify a copy of the Library, and, in your modifications, a
facility refers to a function or data to be supplied by an Application
that uses the facility (other than as an argument passed when the
facility is invoked), then you may convey a copy of the modified
version:

   a) under this License, provided that you make a good faith effort to
   ensure that, in the event an Application does not supply the
   function or data, the facility still operates, and performs
   whatever part of its purpose remains meaningful, or

   b) under the GNU GPL, with none of the additional permissions of
   this License applicable to that copy.

  3. Object Code Incorporating Material from Library Header Files.

  The object code form of an Application may incorporate material from
a header file that is part of the Library.  You may convey such object
code under terms of your choice, provided that, if the incorporated
material is not limited to numerical parameters, data structure
layouts and accessors, or small macros, inline functions and templates
(ten or fewer lines in length), you do both of the following:

   a) Give prominent notice with each copy of the object code that the
   Library is used in it and that the Library and its use are
   covered by this License.

   b) Accompany the object code with a copy of the GNU GPL and this license
   document.

  4. Combined Works.

  You may convey a Combined Work under terms of your choice that,
taken together, effectively do not restrict modification of the
portions of the Library contained in the Combined Work and reverse
engineering for debugging such modifications, if you also do each of
the following:

   a) Give prominent notice with each copy of the Combined Work that
   the Library is used in it and that the Library and its use are
   covered by this License.

   b) Accompany the Combined Work with a copy of the GNU GPL and this license
   document.

   c) For a Combined Work that displays copyright notices during
   execution, include the copyright notice for the Library among
   these notices, as well as a reference directing the user to the
   copies of the GNU GPL and this license document.

   d) Do one of the following:

       0) Convey the Minimal Corresponding Source under the terms of this
       License, and the Corresponding Application Code in a form
       suitable for, and under terms that permit, the user to
       recombine or relink the Application with a modified version of
       the Linked Version to produce a modified Combined Work, in the
       manner specified by section 6 of the GNU GPL for conveying
       Corresponding Source.

       1) Use a suitable shared library mechanism for linking with the
       Library.  A suitable mechanism is one that (a) uses at run time
       a copy of the Library already present on the user's computer
       system, and (b) will operate properly with a modified version
       of the Library that is interface-compatible with the Linked
       Version.

   e) Provide Installation Information, but only if you would otherwise
   be required to provide such information under section 6 of the
   GNU GPL, and only to the extent that such information is
   necessary to install and execute a modified version of the
   Combined Work produced by recombining or relinking the
   Application with a modified version of the Linked Version. (If
   you use option 4d0, the Installation Information must accompany
   the Minimal Corresponding Source and Corresponding Application
   Code. If you use option 4d1, you must provide the Installation
   Information in the manner specified by section 6 of the GNU GPL
   for conveying Corresponding Source.)

  5. Combined Libraries.

  You may place library facilities that are a work based on the
Library side by side in a single library together with other library
facilities that are not Applications and are not covered by this
License, and convey such a combined library under terms of your
choice, if you do both of the following:

   a) Accompany the combined library with a copy of the same work based
   on the Library, uncombined with any other library facilities,
   conveyed under the terms of this License.

   b) Give prominent notice with the combined library that part of it
   is a work based on the Library, and explaining where to find the
   accompanying uncombined form of the same work.

  6. Revised Versions of the GNU Lesser General Public License.

  The Free Software Foundation may publish revised and/or new versions
of the GNU Lesser General Public License from time to time. Such new
versions will be similar in spirit to the present version, but may
differ in detail to address new problems or concerns.

  Each version is given a distinguishing version number. If the
Library as you received it specifies that a certain numbered version
of the GNU Lesser General Public License "or any later version"
applies to it, you have the option of following the terms and
conditions either of that published version or of any later version
published by the Free Software Foundation. If the Library as you
received it does not specify a version number of the GNU Lesser
General Public License, you may choose any version of the GNU Lesser
General Public License ever published by the Free Software Foundation.

  If the Library as you received it specifies that a proxy can decide
whether future versions of the GNU Lesser General Public License shall
apply, that proxy's public statement of acceptance of any version is
permanent authorization for you to choose that version for the
Library.
```

### Unicode — `license.txt`

The tables in `tyControls.PainterBidi` come from the Unicode Character Database (above). Unicode
publishes the licence of its data files at <https://www.unicode.org/license.txt>; this is its text as
fetched on 2026-12-08. **You would ship this with a program built with Delphi that uses the painter**,
as with BGRABitmap's code above.

```
UNICODE LICENSE V3

COPYRIGHT AND PERMISSION NOTICE

Copyright © 1991-2026 Unicode, Inc.

NOTICE TO USER: Carefully read the following legal agreement. BY
DOWNLOADING, INSTALLING, COPYING OR OTHERWISE USING DATA FILES, AND/OR
SOFTWARE, YOU UNEQUIVOCALLY ACCEPT, AND AGREE TO BE BOUND BY, ALL OF THE
TERMS AND CONDITIONS OF THIS AGREEMENT. IF YOU DO NOT AGREE, DO NOT
DOWNLOAD, INSTALL, COPY, DISTRIBUTE OR USE THE DATA FILES OR SOFTWARE.

Permission is hereby granted, free of charge, to any person obtaining a
copy of data files and any associated documentation (the "Data Files") or
software and any associated documentation (the "Software") to deal in the
Data Files or Software without restriction, including without limitation
the rights to use, copy, modify, merge, publish, distribute, and/or sell
copies of the Data Files or Software, and to permit persons to whom the
Data Files or Software are furnished to do so, provided that either (a)
this copyright and permission notice appear with all copies of the Data
Files or Software, or (b) this copyright and permission notice appear in
associated Documentation.

THE DATA FILES AND SOFTWARE ARE PROVIDED "AS IS", WITHOUT WARRANTY OF ANY
KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT OF
THIRD PARTY RIGHTS.

IN NO EVENT SHALL THE COPYRIGHT HOLDER OR HOLDERS INCLUDED IN THIS NOTICE
BE LIABLE FOR ANY CLAIM, OR ANY SPECIAL INDIRECT OR CONSEQUENTIAL DAMAGES,
OR ANY DAMAGES WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS,
WHETHER IN AN ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION,
ARISING OUT OF OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THE DATA
FILES OR SOFTWARE.

Except as contained in this notice, the name of a copyright holder shall
not be used in advertising or otherwise to promote the sale, use or other
dealings in these Data Files or Software without prior written
authorization of the copyright holder.
```

## Free Pascal's Random — `delphi/painter/tyControls.Raster.Image32.pas`

Upstream: <https://www.freepascal.org> · Free Pascal 3.2.2's run-time library, `rtl/inc/system.inc`
(Copyright (c) 1999-2008 by the Free Pascal development team): `mtwist_init`, `mtwist_update_state`,
`mtwist_u32rand` and `random(l: longint)`, Free Pascal's Pascal translation of libmtwist
(<https://github.com/dajobe/libmtwist>, a Mersenne twister its authors dedicated to the public domain).

BGRABitmap's polygon filler sorts a polygon's edges with pivots from Free Pascal's `Random`, and
TyControls seeds that generator with a fixed value around each fill, stroke and clip; which pivots come
out decides which of two edges that tie come first. So that its filler gives the same coverage,
`tyControls.Raster.Image32` carries a port of that generator (`TFpcRandom`, `FpcRandomPin`,
`FpcRandomU32`, `FpcRandom`), started from TyControls' seed for each polygon it sorts.

The licence is Free Pascal's `COPYING.FPC`, as for the fcl-json ports above (that section says where
its text is). **You would ship this with a program built with Delphi that uses the painter**, as with
BGRABitmap's code above.

## The LCL — `delphi/painter/`

Upstream: <https://www.lazarus-ide.org> · the LCL of Lazarus 4.4: `lcl/include/font.inc`
(`TFont.ReferenceNeeded`), `lcl/include/canvas.inc` (`TCanvas.TextExtent`),
`lcl/interfaces/win32/win32winapi.inc` (`CreateFontIndirect`, `DrawText`, `GetTextExtentPoint`),
`lcl/interfaces/win32/win32object.inc` (the message font), `lcl/lcltype.pp` (`MulDiv`) and
`lcl/controls.pp` (`BidiFlipAlignment`).

TyControls' painter measures text through the LCL, which the Delphi painter does not have, so it does
what the LCL does in those places: `tyControls.TextSource.Gdi` builds a font as the LCL builds one from a
`TFont` on Win32, and measures a line as the LCL's `DrawText` and `TCanvas.TextExtent` do there;
`tyControls.PainterText` and `tyControls.Painter` round as the LCL's `MulDiv`; `tyControls.Painter`
swaps an alignment as `BidiFlipAlignment` does. Each routine names the LCL file and lines it follows.

Those LCL files refer to Lazarus' `COPYING.modifiedLGPL.txt`: the GNU Library General Public License
(Lazarus ships version 2 as its `COPYING.LGPL.txt`) with the same exception for linking as this
project's `COPYING.modifiedLGPL.txt`. **You would ship this with a program built with Delphi that uses
the painter**, as with BGRABitmap's code above.

---

## d3-geo — `examples/advchart/ualbersusa.pas`

The demo's Albers USA projection (map-usa-projection) is a Pascal transcription of
`geoAlbersUsa` and the code it runs (`albers`, `conicEqualArea`, the projection's point stream
and rotation) of d3-geo 2.0.1 -- the version the gallery page loads. Upstream:
<https://github.com/d3/d3-geo>. The oracle that checks it installs the same version under
`tools/advchart-oracle` (`npm install`); nothing of d3 is shipped beyond the transcription.

```
Copyright 2010-2016 Mike Bostock
All rights reserved.

Redistribution and use in source and binary forms, with or without modification,
are permitted provided that the following conditions are met:

* Redistributions of source code must retain the above copyright notice, this
  list of conditions and the following disclaimer.

* Redistributions in binary form must reproduce the above copyright notice,
  this list of conditions and the following disclaimer in the documentation
  and/or other materials provided with the distribution.

* Neither the name of the author nor the names of contributors may be used to
  endorse or promote products derived from this software without specific prior
  written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT OWNER OR CONTRIBUTORS BE LIABLE FOR
ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
(INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON
ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```

---

## Maps for the AdvChart demo — `examples/advchart/maps/`

GeoJSON the gallery examples register with `echarts.registerMap` before they draw; the demo
registers them the same way (`examples/advchart/umaps.pas`). They are data, used unmodified
(`maps.json`, the name-to-file list, is ours).

- `USA.json`, `ch.geo.json`, `iceland.geo.json` — `public/data/asset/geo/` of
  <https://github.com/apache/echarts-examples>, copied as they are. `USA.json` is the US states
  file built from US Census Bureau boundaries (the example credits www.census.gov); the
  property names of the other two (`name` / `name_en`) are those of Natural Earth's admin-1
  layer, which is in the public domain. The repository records no other source for them.

Copyright The Apache Software Foundation, licensed under the Apache License 2.0 (the text is in
the gallery section above).

The SVG maps three gallery examples register (`echarts.registerMap(name, {svg})`), copied as
they are in `public/data/asset/geo/` of echarts-examples. They come from Wikimedia Commons, and
each keeps its own licence -- not the Apache License above:

- `Beef_cuts_France.svg` (geo-beef-cuts) -- "File:Beef cuts France.svg" by Pethrus, a
  derivative of "Brazilian_Cut.svg" by Mpontual,
  <https://commons.wikimedia.org/wiki/File:Beef_cuts_France.svg>, licensed under
  [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/) (or the GFDL 1.2 or later).
  Changed by the ECharts project: the cuts carry `name` attributes. Shared alike: this file
  stays under CC BY-SA 3.0.
- `Map_of_Iceland.svg` (geo-svg-scatter-simple, geo-svg-custom-effect) -- "File:Map of
  Iceland.svg" by Max Naylor, <https://commons.wikimedia.org/wiki/File:Map_of_Iceland.svg>,
  released into the public domain. Unchanged (the same 1834 x 1489 drawing).
- `Sicily_prehellenic_topographic_map.svg` (geo-svg-map) -- "File:Sicily prehellenic
  topographic map.svg" by Halibutt,
  <https://commons.wikimedia.org/wiki/File:Sicily_prehellenic_topographic_map.svg>, licensed
  under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/); it builds on "Sicily
  topographic map-blank.svg" by Sémhur (Ivan d'Hostingue, FAL / CC BY-SA) and "Maps
  template-en.svg" (CC BY-SA 3.0). Changed by the ECharts project: the routes and sites carry
  `name` attributes. Shared alike: this file stays under CC BY-SA 4.0. A relief of the island,
  no political lines.

Not included: maps that draw national borders -- `china`, `world` and `HK`, which a few examples
ask for. Borders are disputed, and some places require published maps to be reviewed (mainland
China, for one), so the demo ships none; it says so when an example needs one, and picks up a
file the user saves in `maps/` under the map's name. (`HK.json` would also be out on its own: its
fields are GADM's, whose terms forbid redistribution without permission.) Nor the other three
SVG maps of the gallery -- `flight-seats.svg` (geo-seatmap-flight),
`MacOdrum-LV5-floorplan-web.svg` (geo-svg-lines, a university library's floor plan) and
`ksia-ext-plan-min.svg` (geo-svg-traffic, an airport plan): echarts-examples records no source or
licence for them, so they are not redistributed here; saved in `maps/` under the map's name
(`<name>.svg`) they are picked up like the others.
