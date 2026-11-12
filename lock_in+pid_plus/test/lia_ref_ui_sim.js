#!/usr/bin/env node
// lock_in+pid_plus v0.9.0: the [LIA REF] block of index.html (reference of the lock-in by frequency).
//  - parseLiaFreq(): Hz, kHz, MHz, mHz, k, M, exponents; not valid / out of 0..62.5 MHz -> NaN
//  - liaHzToFtw(): round(f*2^32/125e6) (the values of the test 12 of pruebas/DDS: hz2ftw), 0..2^31
//  - liaFreqApply(): f -> lock_lia_ftw_hi / lo (16 bits each, hi*65536+lo = ftw) in params.local, one sendParams(),
//    the field rewritten with the real frequency; a not valid text sends nothing and shows the parameters again
//  - parseLiaPhase(): counts or "90 deg"
//  - liaPllText(): status 13 -> LOCKED, 50 -> NO REF; measured frequency from lock_pll_ftw_hi / lo
//  - modPeriodCycles() ([RESET ZOOM]): 2^32/ftw of the internal DDS or of the ADPLL
// Usage: node test/lia_ref_ui_sim.js [index.html]   (exit code 1 if a check fails)
'use strict';
const fs = require('fs'), vm = require('vm'), path = require('path');
const file = process.argv[2] || path.join(__dirname, '..', 'index.html');
const html = fs.readFileSync(file, 'utf8');
const js = [...html.matchAll(/<script(?![^>]*src=)[^>]*>([\s\S]*?)<\/script>/g)].map(m => m[1]).join('\n');

function block(a, b) {
  const i = js.indexOf(a), j = js.indexOf(b, i);
  if(i < 0 || j < 0) throw new Error('block not found: ' + a);
  return js.slice(i, j);
}
function fnSrc(name) {
  const i = js.indexOf('function ' + name + '(');
  if(i < 0) throw new Error('function not found: ' + name);
  let d = 0;
  for(let k = js.indexOf('{', i); k < js.length; k++) {
    if(js[k] == '{') d++;
    else if(js[k] == '}') { d--; if(d == 0) return js.slice(i, k + 1); }
  }
}

// minimal jQuery: elements with val() / html() / is(':focus') / parent().addClass/removeClass
const els = {};
function E(id) {
  if(!els[id]) els[id] = { value: '', html: '', focus: false };
  return els[id];
}
function $(sel) {
  const id = String(sel).replace(/^#/, '');
  const e = E(id);
  return {
    val(v) { if(v === undefined) return e.value; e.value = String(v); return this; },
    html(h) { if(h === undefined) return e.html; e.html = String(h); return this; },
    is(q) { return q === ':focus' ? e.focus : false; },
    parent() { return { addClass() {}, removeClass() {} }; },
  };
}
let posts = [];
const ctx = { $, console, Math, Number, String, isFinite, isNaN, parseFloat, setTimeout() {},
              params: { local: { lock_lia_ftw_hi: 26, lock_lia_ftw_lo: 416, lock_ref_sw: 0 } },
              format_oom(v, u) { return v + ' ' + u; },
              sendParams() { posts.push(JSON.parse(JSON.stringify(ctx.params.local))); } };
vm.createContext(ctx);
vm.runInContext(block('  // [LIA REF]', '  // [LIA REF END]') + '\n' + fnSrc('modPeriodCycles') +
                '\nthis.__get = function(e) { return eval(e); };', ctx);
const get = e => ctx.__get(e);

let n = 0, fails = 0;
function check(name, ok, info) {
  n++; if(!ok) fails++;
  console.log((ok ? 'ok   ' : 'FAIL ') + name + (info !== undefined ? '  [' + info + ']' : ''));
}

// parse
const P = get('parseLiaFreq');
const cases = [['1000', 1000], ['49.6 kHz', 49600], ['1 MHz', 1e6], ['1MHz', 1e6], ['100 mHz', 0.1], ['2k', 2000],
               ['1.5M', 1.5e6], ['1e6', 1e6], ['12,5 Hz', 12.5], ['62.5 MHz', 62.5e6], ['0', 0]];
for(const [s, v] of cases) check(`parseLiaFreq("${s}") = ${v}`, Math.abs(P(s) - v) < 1e-9, P(s));
for(const s of ['', 'abc', '-5', '70 MHz', '1 GHz', '1 2'])
  check(`parseLiaFreq("${s}") not valid`, isNaN(P(s)), P(s));

// ftw: the pairs of hz2ftw (pruebas/DDS test 12), exact round(f*2^32/125e6)
const F = get('liaHzToFtw');
const ftws = [[1e6, 34359738], [1, 34], [0.001, 0], [12345.678, 424194], [62.5e6, 2147483648], [100000.5, 3435991],
              [10, 344], [10000, 343597], [100, 3436], [1048.575, 36029], [1000.001, 34360], [49603.17, 1704352]];
for(const [f, w] of ftws) check(`ftw(${f} Hz) = ${w}`, F(f) === w, F(f));
check('ftw clamped to 2^31 (62.5 MHz)', F(70e6) === 2147483648, F(70e6));
check('f(ftw 1704352) = 49603.1716 Hz', Math.abs(get('liaFtwToHz')(1704352) - 49603.1716) < 1e-3, get('liaFtwToHz')(1704352));

// apply
E('lock_lia_freq').value = '1 MHz'; posts = [];
get('liaFreqApply')('#lock_lia_freq');
const pl = ctx.params.local;
check('1 MHz -> hi/lo of 34359738, one POST', pl.lock_lia_ftw_hi * 65536 + pl.lock_lia_ftw_lo === 34359738 &&
      pl.lock_lia_ftw_hi === 524 && pl.lock_lia_ftw_lo === 18874 && posts.length === 1, JSON.stringify([pl.lock_lia_ftw_hi, pl.lock_lia_ftw_lo, posts.length]));
check('field rewritten with the real frequency', E('lock_lia_freq').value === '999999.9893', E('lock_lia_freq').value);
check('text with f real and ftw', /ftw&nbsp;=&nbsp;34359738/.test(E('lock_lia_freq_text').html), E('lock_lia_freq_text').html);
E('lock_lia_freq').value = '999999.9893'; posts = [];
get('liaFreqApply')('#lock_lia_freq');
check('the same frequency again: no POST', posts.length === 0, posts.length);
E('lock_lia_freq').value = 'xyz'; posts = [];
get('liaFreqApply')('#lock_lia_freq');
check('not valid: no POST, field back to the parameters', posts.length === 0 && E('lock_lia_freq').value === '999999.9893',
      E('lock_lia_freq').value);

// phase
const PH = get('parseLiaPhase');
check('phase 4096 counts', PH('4096') === 4096);
check('phase "90 deg" = 4096', PH('90 deg') === 4096, PH('90 deg'));
check('phase "-90 deg" = 12288', PH('-90 deg') === 12288, PH('-90 deg'));
check('phase "360 deg" = 0', PH('360 deg') === 0, PH('360 deg'));
check('phase "abc" not valid', isNaN(PH('abc')));

// ADPLL text
const T = get('liaPllText');
const t13 = T({ lock_pll_status: 13, lock_pll_ftw_hi: 52, lock_pll_ftw_lo: 28102, lock_pll_err: 182 });
check('status 13: LOCKED, TRACK, f 100 kHz', /LOCKED/.test(t13) && /TRACK/.test(t13) && /100\.0000&nbsp;kHz/.test(t13), t13);
const t50 = T({ lock_pll_status: 50, lock_pll_ftw_hi: 0, lock_pll_ftw_lo: 0, lock_pll_err: 0 });
check('status 50: NO REF, MEAS, re-acq 3', /NO REF/.test(t50) && /MEAS/.test(t50) && /re-acq&nbsp;3/.test(t50), t50);

// period for Reset zoom / Ext Trig ref. period
const M = get('modPeriodCycles');
check('internal: 2^32/1704352 cycles', Math.abs(M({ lock_ref_sw: 0, lock_lia_ftw_hi: 26, lock_lia_ftw_lo: 416 }) - 2520.0001) < 1e-3);
check('external after the first lock (loc_ext, output internal: 269): ADPLL ftw', M({ lock_ref_sw: 2, lock_pll_status: 269, lock_lia_ftw_hi: 26, lock_lia_ftw_lo: 416, lock_pll_ftw_hi: 16, lock_pll_ftw_lo: 0 }) === 4096);
check('external before the first lock: internal DDS', Math.abs(M({ lock_ref_sw: 1, lock_pll_status: 0, lock_lia_ftw_hi: 26, lock_lia_ftw_lo: 416, lock_pll_ftw_hi: 0, lock_pll_ftw_lo: 0 }) - 2520.0001) < 1e-3);
check('external locked with ftw 0 (not possible): 0', M({ lock_ref_sw: 1, lock_pll_status: 397, lock_pll_ftw_hi: 0, lock_pll_ftw_lo: 0 }) === 0);
// 2.1.0: oscillators text and warning (bit 8 loc_ext; the option lock_ref_out_ext was removed: no toggle)
const P5 = (st) => ({ lock_pll_status: st, lock_pll_ftw_hi: 52, lock_pll_ftw_lo: 28102, lock_pll_err: 0 });
const t397 = T(P5(397));
check('397: oscillators external ref, no warning', /oscillators: <b>external ref/.test(t397) && !/lia-warn/.test(t397), t397);
const t0f = T(P5(0));
check('0: oscillators internal DDS until lock, no warning', /oscillators: internal DDS until lock/.test(t0f) && !/lia-warn/.test(t0f), t0f);
const tw1 = T(P5(256 + 128 + 2));
check('loc_ext, NO REF (not locked): warning', /lia-warn/.test(tw1) && /depend on own output/.test(tw1), tw1);
const tw2 = T(P5(7 * 16));
check('n_reacq saturated (7): warning', /lia-warn/.test(tw2), tw2);
const t12m = T(P5(12));
check('TRACK not locked before the first lock (loc_ext 0, n_reacq 0): no warning', !/lia-warn/.test(t12m), t12m);
check('no text of the removed Output option', !/forced|set Output/.test(t397 + t0f + tw1 + tw2));

// 2.1.0: Harmonic field (N+1, 1 .. 32) -> lock_lia_harm = N
const PHm = get('parseLiaHarm');
for(const [v, e] of [['1', 1], ['2', 2], [' 3 ', 3], ['+4', 4], ['31', 31], ['32', 32]])
  check(`harmonic "${v}" = ${e}`, PHm(v) === e, PHm(v));
for(const v of ['0', '-1', '33', '1.5', '2.0', 'abc', '', '1e1', '2x'])
  check(`harmonic "${v}" not valid`, isNaN(PHm(v)), PHm(v));
{
  const L = ctx.params.local;
  L.lock_lia_harm = 0; posts = [];
  const ap = get('liaHarmApply');
  E('lock_lia_harm_mult').value = '3'; ap('#lock_lia_harm_mult');
  check('Harmonic 3 -> lock_lia_harm 2, one POST', L.lock_lia_harm === 2 && posts.length === 1 && posts[0].lock_lia_harm === 2, JSON.stringify(posts));
  E('lock_lia_harm_mult').value = '32'; ap('#lock_lia_harm_mult');
  check('Harmonic 32 -> lock_lia_harm 31 (x32)', L.lock_lia_harm === 31 && posts.length === 2);
  for(const bad of ['0', '-2', '2.5', '33', 'x']) {
    E('lock_lia_harm_mult').value = bad; ap('#lock_lia_harm_mult');
    check(`Harmonic "${bad}" rejected: no POST, field restored to 32`, posts.length === 2 && L.lock_lia_harm === 31 && E('lock_lia_harm_mult').value === '32', E('lock_lia_harm_mult').value);
  }
  E('lock_lia_harm_mult').value = '32'; ap('#lock_lia_harm_mult');
  check('same value: no POST', posts.length === 2);
  // wheel: +/- 1, limits 1 .. 32 without wrap
  const wh = get('liaHarmWheel');
  const ev = (d, sh) => ({ deltaY: d, deltaX: 0, deltaFactor: 1, shiftKey: !!sh, ctrlKey: false, preventDefault() {}, stopPropagation() {} });
  wh('#lock_lia_harm_mult', ev(1));
  check('wheel up at 32: stays 32 (no wrap), no POST', L.lock_lia_harm === 31 && posts.length === 2 && E('lock_lia_harm_mult').value === '32');
  wh('#lock_lia_harm_mult', ev(-1));
  check('wheel down: 31 -> lock_lia_harm 30', L.lock_lia_harm === 30 && E('lock_lia_harm_mult').value === '31' && posts.length === 3);
  L.lock_lia_harm = 0; E('lock_lia_harm_mult').value = '1';
  wh('#lock_lia_harm_mult', ev(-1));
  check('wheel down at 1: stays 1 (no wrap)', L.lock_lia_harm === 0 && E('lock_lia_harm_mult').value === '1' && posts.length === 3);
  wh('#lock_lia_harm_mult', ev(1));
  check('wheel up at 1: 2 -> lock_lia_harm 1', L.lock_lia_harm === 1 && E('lock_lia_harm_mult').value === '2' && posts.length === 4);
  // server value shown as N+1
  L.lock_lia_harm = 4; get('liaHarmShow')(true);
  check('server lock_lia_harm 4 shown as 5', E('lock_lia_harm_mult').value === '5');
  // text: demod. f = (N+1) * f
  L.lock_ref_sw = 0; L.lock_lia_ftw_hi = 26; L.lock_lia_ftw_lo = 416; E('lock_lia_freq').value = '';
  get('lia_ref_update')();
  const ht = E('lock_lia_harm_text').html;
  check('text: N = 4, demod. f = 5 x 49.603 kHz = 248.0159 kHz', /N&nbsp;=&nbsp;4/.test(ht) && /248\.0159&nbsp;kHz/.test(ht), ht);
  L.lock_lia_harm = 0; get('liaHarmShow')(true);
}

// v2.0.0: holdover values marked (NO REF, or not TRACK)
check('status 50 (NO REF): f_meas / err dimmed and marked (holdover)', /lia-old/.test(t50) && /\(holdover\)/.test(t50), t50);
check('status 13 (LOCKED): values not marked', !/lia-old/.test(t13), t13);
const t12 = T({ lock_pll_status: 12, lock_pll_ftw_hi: 52, lock_pll_ftw_lo: 28102, lock_pll_err: 1388 });
check('status 12 (TRACK, not locked): live values, not marked', !/lia-old/.test(t12), t12);
const t0 = T({ lock_pll_status: 0, lock_pll_ftw_hi: 52, lock_pll_ftw_lo: 28102, lock_pll_err: 0 });
check('status 0 (MEAS with the reference): marked (holdover)', /lia-old/.test(t0), t0);

// v2.0.0: format_oom() goes to the next prefix when the rounded value is 1000
{
  const c2 = { Math, Number, String };
  vm.createContext(c2);
  const ui = js.indexOf('  var units={');
  vm.runInContext(js.slice(ui, js.indexOf('\n', ui)) + '\n' + fnSrc('format_oom') + '\nthis.f = format_oom;', c2);
  const fo = c2.f;
  const cases = [[1 / (34359738 * 125e6 / 4294967296 / 1000), 's', '1.00&nbsp;ms'],   // T of ftw(1 kHz) = 0.99999... ms
                 [0.0009999, 's', '1.00&nbsp;ms'], [999.6, 'V', '1.00&nbsp;kV'], [0.9996, 'V', '1.00&nbsp;&nbsp;V'],
                 [999.4, 'V', '999&nbsp;&nbsp;V'], [1e-3, 's', '1.00&nbsp;ms'], [20.16e-6, 's', '20.2&nbsp;us'],
                 [-0.99999, 'V', '-1.00&nbsp;&nbsp;V'], [0, 'V', '0.00&nbsp;&nbsp;V']];
  for(const [v, u, e] of cases) check(`format_oom(${v}, ${u}) = ${e}`, fo(v, u) === e, fo(v, u));
}

console.log(`=== ${n} checks, ${fails} failed ===`);
process.exit(fails ? 1 : 0);
