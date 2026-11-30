'use strict';
// What V8's Math.log10 answers, to the bit: the table of
// TAdvChartJsMathTest.TestLog10MatchesV8 (tests/test.advchart.jsmath.pas), which
// tyControls.AdvanceChart.JsMath's TyJsLog10 must give. Upstream does not call
// Math.log10 (util/number.ts takes log(x) / LN10); the chart does for a decimal
// exponent: TyJsNumberToString's first guess, the time scale's nice step.
//
//   node tools/advchart-oracle/js-log10.js
//
// prints the table's rows, one per line, as the test writes them:
//   ('<input bits>', '<Math.log10 bits>'),  { <String(input)> }
// Doubles are the 16 hex digits of their IEEE-754 bits (big-endian,
// upper case). A NaN result is written 7FF8000000000000 whatever its payload;
// the test compares a NaN as any NaN. The last row has no comma.
//
// Rows, in this order:
//   10^k for k = -20..22 (Number('1e' + k)), each with the doubles just below
//     and just above it;
//   the special values: +-0, 1, NaN, +-Infinity, negative numbers;
//   subnormals (the smallest, the largest, a few patterns, seeded ones);
//   the ends of the normal range and powers of two;
//   seeded positive bit patterns, and seeded values in (0, 1000).
// An input that is already in the table is not added again. The generator is
// a xorshift32 from a fixed seed: the same rows every run.
// Self-check (the run exits 1 on a failure): at least 200 rows;
// log10(10^k) = k for k = 0..22 (fdlibm's note on e_log10.c); and e_log10.c's
// decimal constants are the bits TyJsLog10 writes.
const buf = Buffer.alloc(8);
const fromBits = b => { buf.writeBigUInt64BE(b); return buf.readDoubleBE(); };
const bits = x => { buf.writeDoubleBE(x); return buf.readBigUInt64BE(); };
const hex = b => b.toString(16).toUpperCase().padStart(16, '0');
const text = v => (Object.is(v, -0) ? '-0' : String(v));

let s = 0x9E3779B9;
function u32() { s ^= s << 13; s >>>= 0; s ^= s >>> 17; s ^= s << 5; s >>>= 0; return s; }
const rnd = () => (u32() * 2097152 + (u32() >>> 11)) / 9007199254740992;
const words = (hi, lo) => (BigInt(hi >>> 0) << 32n) | BigInt(lo >>> 0);

const inputs = [];
const add = b => { if (!inputs.includes(b)) inputs.push(b); };
for (let k = -20; k <= 22; k++) {
  const b = bits(Number('1e' + k));
  add(b - 1n); add(b); add(b + 1n);
}
for (const x of [0, -0, 1, NaN, Infinity, -Infinity, -1, -10, -1e-300, -Number.MAX_VALUE]) add(bits(x));
add(0x8000000000000001n);                      // the smallest negative subnormal
for (const b of [0x1n, 0x2n, 0x3n, 0xFFFFFFFFn, 0x100000000n, 0x0004000000000001n,
  0x0008000000000000n, 0x000FFFFFFFFFFFFFn]) add(b);
for (let i = 0; i < 8; i++) add(words(u32() & 0x000FFFFF, u32()));
for (const b of [0x0010000000000000n, 0x0010000000000001n, 0x7FEFFFFFFFFFFFFFn]) add(b);
for (const k of [-1022, -1000, -100, -54, -1, 1, 2, 52, 53, 100, 1000, 1023]) add(bits(Math.pow(2, k)));
for (const x of [0.5, 3, 1e-308, 1e-323, 1e308, 1 + Number.EPSILON, 1 - Number.EPSILON / 2]) add(bits(x));
for (let i = 0; i < 40;) {
  const b = words(u32() & 0x7FFFFFFF, u32());
  if (b < 0x7FF0000000000000n && b !== 0n) { add(b); i++; }
}
for (let i = 0; i < 30; i++) add(bits(rnd() * 1000));

const fails = [];
if (inputs.length < 200) fails.push('only ' + inputs.length + ' rows');
for (let k = 0; k <= 22; k++) if (Math.log10(Number('1e' + k)) !== k) fails.push('log10(1e' + k + ') is not ' + k);
for (const [name, lit, b] of [['ivln10', 4.34294481903251816668e-01, 0x3FDBCB7B1526E50En],
  ['log10_2hi', 3.01029995663611771306e-01, 0x3FD34413509F6000n],
  ['log10_2lo', 3.69423907715893078616e-13, 0x3D59FEF311F12B36n]]) {
  if (bits(lit) !== b) fails.push(name + ' is ' + hex(bits(lit)) + ', not ' + hex(b));
}
if (fails.length) { console.error(fails.join('\n')); process.exit(1); }

const rows = inputs.map((b, i) => {
  const x = fromBits(b);
  const r = Math.log10(x);
  const rb = Number.isNaN(r) ? 0x7FF8000000000000n : bits(r);
  return "    ('" + hex(b) + "', '" + hex(rb) + "')" + (i < inputs.length - 1 ? ',' : ' ') + '  { ' + text(x) + ' }';
});
console.log(rows.join('\n'));
console.error(inputs.length + ' rows, node ' + process.version + ', V8 ' + process.versions.v8);
