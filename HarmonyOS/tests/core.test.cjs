const { test } = require('node:test');
const assert = require('node:assert/strict');
const { Subscription, Ledger, Exchange } = require('../.tests/js/Types');
const { PRESETS, CURRENCIES } = require('../.tests/js/Catalog');
const D = require('../.tests/js/Dates');
const M = require('../.tests/js/Money');
function sub(day, unit='MONTH', amount=30, count=1, currency='CNY') {
  return Object.assign(new Subscription(), {name:'合成订阅',nextBillingDay:day,cycleUnit:unit,
    anchorDay:D.utc(day).getUTCDate(),amount,cycleCount:count,currency});
}
test('month end and leap day remain anchored', () => {
  const a = sub(D.dayOf(2026,1,31));
  a.nextBillingDay=D.advance(a);
  assert.equal(D.iso(a.nextBillingDay),'2026-02-28');
  assert.equal(D.iso(D.advance(a)),'2026-03-31');
  const leap=sub(D.dayOf(2028,2,29),'YEAR');
  assert.equal(D.iso(D.advance(leap)),'2029-02-28');
  assert.equal(D.iso(D.advance(leap,4)),'2032-02-29');
});
test('weekly recurrence and advance payment do not leak into predictions', () => {
  const a=sub(D.dayOf(2026,11,20),'WEEK');
  const start=D.dayOf(2026,11,1), end=D.dayOf(2026,11,30);
  const dates = days => days.map(day=>D.utc(day).getUTCDate());
  assert.deepEqual(dates(D.occurrences(a,start,end,false)),[6,13,20,27]);
  assert.deepEqual(dates(D.occurrences(a,start+16,end)),[20,27]);
  const b=sub(D.dayOf(2026,12,18));
  assert.deepEqual(D.occurrences(b,start+16,end),[]);
  assert.deepEqual(D.occurrences(b,start+16,D.dayOf(2026,12,31)),[b.nextBillingDay]);
});
test('civil days use the local time zone, including daylight saving transitions', () => {
  for (const zone of ['Asia/Shanghai','America/New_York','Europe/Berlin','Pacific/Kiritimati','Pacific/Honolulu']) {
    process.env.TZ=zone;
    for(const day of [D.dayOf(2026,3,8),D.dayOf(2026,11,1),D.dayOf(2028,2,29)]) {
      const date=D.pickerDate(day);
      for(const h of [0,1,12,23]) {
        date.setHours(h,59);
        assert.equal(D.localDay(date),day);
      }
    }
  }
});
test('Android period and cross-currency examples', () => {
  const d=20000;
  assert.equal(M.periodCost(sub(d),'MONTH'),30);
  assert.equal(M.periodCost(sub(d),'YEAR'),360);
  assert.equal(M.periodCost(sub(d,'YEAR',120),'MONTH'),10);
  assert.equal(M.periodCost(sub(d,'MONTH',90,3),'MONTH'),30);
  const table=Object.assign(new Exchange(),{rates:{USD:1,CNY:7,EUR:.5}});
  assert.equal(M.convert(10,'USD','CNY',table),70);
  assert.equal(M.convert(1,'EUR','CNY',table),14);
  const l=new Ledger(); l.exchange=table;
  l.data.subscriptions.push(sub(d,'MONTH',10,1,'USD'),sub(d,'MONTH',7));
  assert.equal(M.total(l,'MONTH'),77);
  l.data.subscriptions[0].active=false;
  assert.equal(M.total(l,'MONTH'),7);
});
test('Android currency display, decimal ties and invalid input', () => {
  for (const [amount, code, result] of [[25,'CNY','CN¥25'],[20,'USD','US$20'],[960,'JPY','JP¥960'],
    [128,'HKD','HK$128'],[5,'EUR','€5'],[12,'CHF','CHF 12'],[3000,'CNY','CN¥3,000'],[15.49,'USD','US$15.49'],
    [133.591,'CNY','CN¥133.59'],[80.1,'CNY','CN¥80.10'],[99.999,'CNY','CN¥100'],[1.005,'CNY','CN¥1.01']]) {
    assert.equal(M.formatMoney(amount,code),result);
  }
  assert.equal(M.formatMoney(3267.42,'CNY',false),'¥3,267.42');
  assert.equal(M.formatMoney(0,'CNY',false),'¥0');
  assert.equal(M.parseAmount('1,025.15'),1025.15);
  for (const bad of ['','-1','1e8','NaN','1,,2','1.2.3','Infinity','1.1234567']) assert.throws(()=>M.parseAmount(bad));
});
test('catalog and offline rates are complete and cross conversions round-trip', () => {
  assert.equal(PRESETS.length,246);
  assert.equal(new Set(PRESETS.map(p=>p.key)).size,246);
  assert.equal(PRESETS.filter(p=>p.path).length,231);
  assert.equal(CURRENCIES.length,30);
  const x=new Exchange();
  for(const a of CURRENCIES) for(const b of CURRENCIES) {
    assert.ok(Math.abs(M.convert(M.convert(123,a.code,b.code,x),b.code,a.code,x)-123)<1e-9);
  }
  const rates=Object.fromEntries(CURRENCIES.map(c=>[c.code,c.rate]));
  const payload={result:'success',base_code:'USD',rates};
  assert.equal(M.parseRates(JSON.stringify(payload),42).updatedAt,42);
  delete rates.CNY;
  assert.throws(()=>M.parseRates(JSON.stringify(payload)));
});
