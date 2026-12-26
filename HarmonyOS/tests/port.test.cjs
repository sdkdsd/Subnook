const {test} = require('node:test');
const assert = require('node:assert/strict');
const {Ledger,Subscription} = require('../.tests/js/Types');
const B = require('../.tests/js/Billing');
const A = require('../.tests/js/Backup');
const D = require('../.tests/js/Dates');
const R = require('../.tests/js/Reports');
const M = require('../.tests/js/Money');
const W = require('../.tests/js/Widget');
const E = require('../.tests/js/Editor');
const L = require('../.tests/js/Links');
const {decodeLocal} = require('../.tests/js/LocalCodec');
const {CURRENCIES} = require('../.tests/js/Catalog');
const sample = require('./fixtures/android-v1.synthetic.json');
const day=D.dayOf(2028,2,28);
const imported=()=>{
  const state=new Ledger();
  A.restore(state,A.decodeBackup(JSON.stringify(sample)));
  return state;
};
test('Android v1 synthetic fixture survives both directions and retains month-end anchor',()=>{
  const l=imported();
  assert.equal(l.nextSubscription,43);
  assert.equal(l.nextPayment,95);
  assert.deepEqual(JSON.parse(A.exportBackup(l.data,sample.exportedAt)),sample);
  const data=JSON.parse(A.exportBackup(l.data));
  assert.deepEqual(Object.keys(data).sort(),['app','version','exportedAt','settings','subscriptions','payments','icons'].sort());
  assert.equal(data.settings.notifyMinute,25);
  B.settle(l,23,day+1,true);
  const s=B.findSub(l,23);
  assert.equal(D.iso(s.nextBillingDay),'2028-03-31');
  assert.equal(B.history(l)[0].id,95);
  assert.equal(R.forecast(l,day,day+29).count,0);
  assert.equal(R.calendar(l,day,day).paid,15.49*7.12);
  assert.equal(R.report(l,day).paidYear,(11.99+15.49)*7.12);
});
test('stale, foreign and malformed card or notification routes cannot mark a bill paid',()=>{
  const l=imported();
  const s=B.findSub(l,23);
  const pay=L.routeOf(s,'pay');
  assert.equal(L.resolveTarget(pay,l,day).action,'pay');
  assert.equal(L.resolveTarget(pay,l,day-10).action,'view');
  assert.equal(L.resolveTarget(L.routeOf(s,'view'),l,day).action,'view');
  for(const key of ['stats','add','calendar']) assert.equal(L.resolveTarget(key,l,day).action,key);
  for(const key of ['','../pay','http://evil','pay/23','pay/1/2','delete/23/1','pay/-23/222','pay/23/123abc']) {
    assert.equal(L.resolveTarget(key,l,day).action,'home');
  }
  assert.equal(l.data.payments.length,1);
  B.settle(l,s.id,s.nextBillingDay,true);
  assert.equal(L.resolveTarget(pay,l,day).action,'view');
  assert.equal(l.data.payments.length,2);
});
test('form preparation is isolated and validates counts, totals, notes and anchor changes',()=>{
  const l=imported();
  const src=B.findSub(l,23);
  const form=E.editCopy(src);
  form.name='   合成订阅  '; form.note='   记录   ';
  const saved=E.prepareForm(form,'1,024.80','999',src);
  assert.equal(saved.cycleCount,999);
  assert.equal(saved.amount,1024.8);
  assert.equal(saved.name,'合成订阅');
  assert.equal(saved.note,'记录');
  assert.equal(saved.anchorDay,31);
  assert.equal(src.name,sample.subscriptions[0].name);
  form.nextBillingDay=day;
  assert.equal(E.prepareForm(form,'0','1',src).anchorDay,28);
  for (const count of ['','0','1.2','1000','a','-1']) assert.throws(()=>E.prepareForm(form,'1',count,src));
  for (const amount of ['','-2','x','Infinity','12,00','1e99']) assert.throws(()=>E.prepareForm(form,amount,'1',src));
  form.name='  ';assert.throws(()=>E.prepareForm(form,'3','2',src));
});
test('local ledger survives a cold reload, preserves local flags and drops only a damaged rate cache',()=>{
  const l=imported();
  l.nextSubscription=600;l.nextPayment=850;l.revision=17;l.online=true;l.notifications=true;
  l.exchange.rates=Object.fromEntries(CURRENCIES.map(c=>[c.code,c.rate]));
  l.exchange.updatedAt=sample.exportedAt;
  const rt=decodeLocal(JSON.stringify(l));
  assert.deepEqual(JSON.parse(JSON.stringify(rt)),JSON.parse(JSON.stringify(l)));
  const bad=JSON.parse(JSON.stringify(rt));bad.exchange.rates.EUR=0;
  const recovered=decodeLocal(JSON.stringify(bad));
  assert.equal(recovered.exchange.updatedAt,0);
  assert.deepEqual(recovered.data,rt.data);
  bad.data.subscriptions[1].amount=-1;
  assert.throws(()=>decodeLocal(JSON.stringify(bad)));
  assert.throws(()=>decodeLocal('{'));
  assert.throws(()=>decodeLocal('null'));
  assert.doesNotMatch(A.exportBackup(l.data),/nextSubscription|notifications|revision|exchange|online/);
});
test('two card dimensions bind only bounded public values, reload after a payment, no notes or icons',()=>{
  const l=imported();
  for(let i=0;i<8;i++){
    const s=Object.assign(new Subscription(),{name:'模拟'+i,amount:i+1,nextBillingDay:day+3+i,anchorDay:10});
    B.saveSub(l,s);
  }
  const small=W.widgetData(l,day,false);
  const large=W.widgetData(l,day,true);
  assert.equal(small.names.length,1);
  assert.equal(large.names.length,5);
  assert.equal(large.names[0],sample.subscriptions[0].name);
  assert.equal(large.names.indexOf(sample.subscriptions[1].name),-1);
  assert.equal(large.monthly,small.monthly);
  assert.equal(L.resolveTarget(small.paymentRoutes[0],l,day).action,'pay');
  assert.equal(large.paymentRoutes[4],'');
  assert.equal(large.images[0],'');
  assert.equal(large.letters[0],'示');
  assert.match(large.dates[0],/2月29日/);
  assert.equal(large.next30,small.next30);
  assert.equal(large.monthly,M.formatMoney(M.total(l,'MONTH'),'CNY'));
  assert.ok(large.routes.every(route=>L.resolveTarget(route,l,day).action==='view'));
  assert.doesNotMatch(JSON.stringify(large),/合成样本|iVBOR|custom_90210|notifyHour/);
  B.settle(l,23,day+1,true);
  assert.notEqual(W.widgetData(l,day,false).names[0],small.names[0]);
  assert.equal(W.widgetData(new Ledger(),day,true).emptyRoute,'add');
  assert.equal(W.widgetError().emptyRoute,'home');
});
test('known-date calendar and forecast never count an already recorded current-cycle payment twice',()=>{
  const l=imported();
  const s=l.data.subscriptions[0];
  s.nextBillingDay=day+1;
  l.data.payments[0].billingDay=s.nextBillingDay;
  const totals=R.calendar(l,day,day);
  assert.equal(totals.events.length,1);
  assert.equal(totals.events[0].kind,'PAID');
  assert.equal(totals.events[0].amount,11.99);
  assert.equal(totals.upcoming,0);
  assert.equal(R.forecast(l,day,day+29).count,0);
  s.autoRenew=true;
  assert.equal(B.roll(l,day+2),1);
  assert.equal(l.data.payments.length,1);
});
test('deterministic recurrence comparison across 1,200 varied spans and leap years',()=>{
  let seed=4321;
  function rand(n){seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed%n;}
  function independent(start,anchor,step,unit){
    const d=new Date(start*86400000);
    if (unit==='DAY'||unit==='WEEK') return start+step*(unit==='WEEK'?7:1);
    const yy=d.getUTCFullYear();
    const mm=d.getUTCMonth()+step*(unit==='YEAR'?12:1);
    const last=new Date(Date.UTC(yy,mm+1,0)).getUTCDate();
    return Date.UTC(yy,mm,Math.min(last,anchor))/86400000;
  }
  for(let i=0;i<1200;i++){
    const unit=['DAY','WEEK','MONTH','YEAR'][i%4];
    const year=1980+rand(200), month=rand(12), anchor=1+rand(31), count=1+rand(10);
    const date=Math.min(anchor,new Date(Date.UTC(year,month+1,0)).getUTCDate());
    const start=Date.UTC(year,month,date)/86400000;
    const from=start+rand(2400)-300, to=from+rand(550);
    const s=Object.assign(new Subscription(),{cycleUnit:unit,cycleCount:count,anchorDay:anchor,nextBillingDay:start});
    const expected=[];
    for(let j=0;j<4000;j++){
      const n=independent(start,anchor,j*count,unit);
      if(n>to) break;
      if(n>=from) expected.push(n);
    }
    assert.deepEqual(D.occurrences(s,from,to),expected);
  }
  assert.equal(D.iso(D.MIN_DAY),'1900-01-01');
  assert.equal(D.iso(D.MAX_DAY),'9999-12-31');
});

test('editing notes preserves the Android amount even when its precision exceeds the input limit',()=>{
  const l=imported();
  const source=B.findSub(l,23);
  source.amount=0.00000009213;
  const form=E.editCopy(source);
  form.note='只修改备注';
  const result=E.prepareForm(form,source.amount.toString(),'1',source);
  B.saveSub(l,result,source.nextBillingDay);
  assert.equal(B.findSub(l,23).amount,0.00000009213);
  assert.equal(B.findSub(l,23).note,'只修改备注');
  assert.throws(()=>E.prepareForm(form,'0.00000021','1',source));
});
