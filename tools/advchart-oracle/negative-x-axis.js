// Upstream's answers on the negative x axis, where atan2's two zeros part. A
// point straight left of the centre has dy = +0, and the radar and the polar
// both take atan2(-dy, dx) of it: atan2(-0, -1), which is -pi in JavaScript
// (and in tyControls.AdvanceChart.JsMath's TyJsAtan2) and +pi in FPC's
// ArcTan2. Pinned by
//   TAdvChartRadarRuleTest.TestARimPointOnTheNegativeXAxisResolvesAsUpstream
//     (tests/test.advchart.radar.pas) and
//   TAdvChartPolarAxesTest.TestAPointOnTheNegativeXAxisResolvesAsUpstream
//     (tests/test.advchart.polaraxes.pas).
//
//   node tools/advchart-oracle/negative-x-axis.js
//
// prints, as text and as the 16 hex digits of the IEEE-754 double:
//   radar  four indicators of max 100 in a 400 x 200 chart (the setup of
//          radar-label.js), at the default radius and at 75%: the spokes'
//          angles, the rim point of spoke 1 (the one at pi),
//          coordToPoint(r, 1), and what pointToData gives it, [spoke, value];
//   polar  a 600 x 400 chart, polar.radius [0, 160], an angle axis 0..360 and
//          a radius axis 0..10, with the angle axis starting due west
//          (startAngle 180) and at the default 90: pointToCoord and
//          pointToData of (cx - 100, cy). Starting due west, the angle extent
//          is [180, -180], so -180 and +180 are both in it and the sign of the
//          zero decides the value: 360 for -pi, 0 for +pi. From 90 the extent
//          is [90, -270] and both come to -180.
// Runs the real ECharts 6.1 dist (ECHARTS_DIST overrides) in node's SSR mode.
'use strict';
const DIST = process.env.ECHARTS_DIST || 'D:/Projects/echarts/dist/echarts.js';
const echarts = require(DIST);

const bits = new DataView(new ArrayBuffer(8));
function hex(v) {
  bits.setFloat64(0, v);
  return bits.getBigUint64(0).toString(16).toUpperCase().padStart(16, '0');
}
const both = v => (Object.is(v, -0) ? '-0' : String(v)) + ' ' + hex(v);

try {
  console.log('echarts ' + echarts.version + ', node ' + process.version);

  const radarChart = echarts.init(null, null, { renderer: 'svg', ssr: true, width: 400, height: 200 });
  radarChart.setOption({ animation: false, radar: { indicator: [{ name: 'a', max: 100 }, { name: 'b', max: 100 },
    { name: 'c', max: 100 }, { name: 'd', max: 100 }] } });
  for (const radius of [undefined, '75%']) {
    if (radius) radarChart.setOption({ radar: { radius } });
    const radar = radarChart.getModel().getComponent('radar', 0).coordinateSystem;
    console.log('radar, radius ' + (radius || 'default') + ': cx ' + both(radar.cx) + ', cy ' + both(radar.cy)
      + ', r ' + both(radar.r));
    radar.getIndicatorAxes().forEach((a, i) => console.log('  spoke ' + i + ' angle ' + both(a.angle)));
    const p = radar.coordToPoint(radar.r, 1);
    const dy = p[1] - radar.cy;
    console.log('  coordToPoint(r, 1) = (' + both(p[0]) + ', ' + both(p[1]) + '), dy ' + both(dy));
    console.log('  pointToData = ' + JSON.stringify(radar.pointToData(p)));
  }
  radarChart.dispose();

  const polarChart = echarts.init(null, null, { renderer: 'svg', ssr: true, width: 600, height: 400 });
  for (const startAngle of [180, 90]) {
    polarChart.setOption({ animation: false, polar: { radius: [0, 160] },
      angleAxis: { startAngle, min: 0, max: 360 }, radiusAxis: { min: 0, max: 10 } }, true);
    const polar = polarChart.getModel().getComponent('polar', 0).coordinateSystem;
    const p = [polar.cx - 100, polar.cy];
    const c = polar.pointToCoord(p);
    const d = polar.pointToData(p);
    console.log('polar, startAngle ' + startAngle + ': cx ' + both(polar.cx) + ', cy ' + both(polar.cy)
      + ', angle extent ' + JSON.stringify(polar.getAngleAxis().getExtent()));
    console.log('  point (' + p.join(', ') + '): pointToCoord = [' + both(c[0]) + ', ' + both(c[1]) + ']');
    console.log('  pointToData = [' + both(d[0]) + ', ' + both(d[1]) + ']');
  }
  polarChart.dispose();
} catch (e) {
  console.log(e.stack);
  process.exit(1);
}
process.exit(0);
