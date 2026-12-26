const { test }=require('node:test');
const assert=require('node:assert/strict');
const { Ledger,Subscription }=require('../.tests/js/Types');
const B=require('../.tests/js/Billing');
const A=require('../.tests/js/Backup');
const D=require('../.tests/js/Dates');
const R=require('../.tests/js/Reports');
const C=require('../.tests/js/Catalog');
const today=D.dayOf(2026,11,20);
const stamp=Date.UTC(2026,10,20,6);
const icon='iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';
function add(l,changes={}) {
  const s=Object.assign(new Subscription(),{name:'合成服务',amount:30,nextBillingDay:today,anchorDay:20,createdAt:stamp},changes);
  const id=B.saveSub(l,s);
  return B.findSub(l,id);
}
test('every preset creates a valid subscription, original key persists',()=>{
  const ledger=new Ledger();
  for (const p of C.PRESETS) {
    const form=B.draft(today,'EUR',p);
    const id=B.saveSub(ledger,form);
    assert.equal(B.findSub(ledger,id).presetKey,p.key);
    assert.equal(form.autoRenew,!['MANUAL','OTHER'].includes(p.payMethod));
  }
  assert.equal(A.decodeBackup(A.exportBackup(ledger.data)).subscriptions.length,246);
  assert.ok(B.presetSearch('NETFLIX','VIDEO').some(p=>p.key==='netflix'));
  assert.equal(B.presetSearch('NETFLIX','GAME').length,0);
  assert.ok(B.presetSearch('云存储','').length>1);
});
test('roll auto only past due dates, preserve amount, inactive and manual',()=>{
  const ledger=new Ledger();
  const a=add(ledger,{nextBillingDay:D.dayOf(2026,8,20)});
  const b=add(ledger,{autoRenew:false,nextBillingDay:today-5});
  const c=add(ledger,{active:false,nextBillingDay:today-4});
  assert.equal(B.roll(ledger,today,stamp),3);
  assert.equal(ledger.data.payments.length,3);
  assert.ok(ledger.data.payments.every(p=>p.auto&&p.amount===30&&p.recordedAt===stamp));
  assert.equal(a.nextBillingDay,today);
  assert.equal(b.nextBillingDay,today-5);
  assert.equal(c.nextBillingDay,today-4);
  assert.equal(B.roll(ledger,today,stamp),0);
  assert.equal(B.roll(ledger,today+1,stamp),1);
  assert.equal(a.nextBillingDay,D.dayOf(2026,12,20));
});
test('more than 1000 daily cycles can catch up without silent truncation',()=>{
  const l=new Ledger();const s=add(l,{nextBillingDay:today-5100,cycleUnit:'DAY'});
  assert.equal(B.roll(l,today,stamp),5100);
  assert.equal(s.nextBillingDay,today);
  assert.equal(B.roll(l,today),0);
  assert.equal(l.data.payments.length,5100);
});
test('three-day window for early payment, replay and skip',()=>{
  const l=new Ledger();const s=add(l);
  assert.equal(B.payable(s,today-4),false);
  assert.equal(B.payable(s,today-3),true);
  B.settle(l,s.id,today,true,stamp);
  assert.throws(()=>B.settle(l,s.id,today,true,stamp));
  assert.equal(l.data.payments.length,1);
  assert.equal(l.data.payments[0].auto,false);
  assert.equal(l.data.payments[0].billingDay,today);
  const month=R.calendar(l,today,today-2);
  assert.equal(month.paid,30);
  assert.equal(month.upcoming,0);
  assert.equal(month.events.length,1);
  assert.equal(R.report(l,today-2).future,11*30);
  B.settle(l,s.id,s.nextBillingDay,false);
  assert.equal(l.data.payments.length,1);
  assert.equal(R.report(l,today-2).future,10*30);
  s.active=false;
  assert.equal(B.payable(s,today+100),false);
  assert.throws(()=>B.settle(l,s.id,s.nextBillingDay,true));
});
test('daily reminder window and overdue rules, with no duplicate after payment',()=>{
  const l=new Ledger();const s=add(l);
  const days=Array.from({length:8},(_,i)=>today-6+i);
  assert.equal(s.remindDaysBefore,3);
  assert.deepEqual(days.filter(day=>B.shouldRemind(s,day,true)),[today-3,today-2,today-1,today]);
  assert.equal(B.shouldRemind(s,today,false),false);
  B.reminderSent(s,today-1);
  assert.equal(B.shouldRemind(s,today-1,true),false);
  assert.equal(B.shouldRemind(s,today,true),true);
  s.remindDaysBefore=0;
  assert.deepEqual(days.filter(day=>B.shouldRemind(s,day,true)),[today]);
  s.autoRenew=false;
  assert.equal(B.shouldRemind(s,today+4,true),true);
  B.reminderSent(s,today+4);
  assert.equal(B.shouldRemind(s,today+4,true),false);
  assert.equal(B.shouldRemind(s,today+5,true),true);
  s.remindEnabled=false;
  assert.equal(B.shouldRemind(s,today+5,true),false);
});
test('edit keeps anchor when due date unchanged and blocks stale forms',()=>{
  const l=new Ledger();
  const s=add(l,{nextBillingDay:D.dayOf(2026,2,28),anchorDay:31});
  B.saveSub(l,{...s,name:' 新名称 ',amount:19},s.nextBillingDay);
  const again=B.findSub(l,s.id);
  assert.equal(again.name,'新名称');
  assert.equal(again.anchorDay,31);
  B.settle(l,again.id,again.nextBillingDay,true);
  assert.equal(D.iso(again.nextBillingDay),'2026-03-31');
  assert.throws(()=>B.saveSub(l,s,s.nextBillingDay));
  B.saveSub(l,{...again,nextBillingDay:today},again.nextBillingDay);
  assert.equal(B.findSub(l,again.id).anchorDay,20);
});
test('historical currency and amount are fixed; individual and cascade delete',()=>{
  const l=new Ledger();
  const s=add(l,{currency:'USD',amount:10});
  l.exchange.rates={CNY:7,USD:1};
  B.settle(l,s.id,today,true);
  s.amount=20;s.currency='CNY';
  const stats=R.report(l,today);
  assert.equal(stats.paidAll,70);
  assert.equal(stats.paidYear,70);
  assert.equal(stats.monthly,20);
  assert.equal(stats.annual,240);
  const due=s.nextBillingDay;
  B.removePayment(l,l.data.payments[0].id);
  assert.equal(s.nextBillingDay,due);
  B.settle(l,s.id,due,true);
  B.removeSub(l,s.id);
  assert.equal(l.data.payments.length,0);
  assert.equal(l.data.subscriptions.length,0);
});
test('past contains only recorded payments and overdue manual, calendar starts Monday',()=>{
  const l=new Ledger();
  const a=add(l,{autoRenew:false,cycleUnit:'WEEK',nextBillingDay:today-9});
  add(l,{active:false});
  const month=R.calendar(l,today,today);
  assert.equal(D.weekday(month.cells[0].day),0);
  assert.equal(month.cells.length%7,0);
  assert.deepEqual(month.events.map(e=>[e.day,e.kind]),[[today-9,'OVERDUE'],[today+5,'UPCOMING']]);
  const stats=R.report(l,today);
  assert.equal(stats.months.length,12);
  assert.equal(stats.categories[0].count,1);
  assert.equal(stats.methods.length,1);
  assert.equal(stats.renewals[0].key,'MANUAL');
  assert.equal(stats.currencies[0].key,'CNY');
  const summary=R.cardSummary(l,today);
  assert.equal(summary.activeCount,1); assert.equal(summary.pending,1);
  assert.equal(summary.next30,'CN¥120');
  a.active=false;
  assert.equal(R.report(l,today).future,0);
});
test('portable v1 backup includes icons and settings and accepts the old name',()=>{
  const l=new Ledger();
  const s=add(l,{iconType:'CUSTOM',iconValue:'custom_123.png',color:-16742021});
  l.data.icons[s.iconValue]=icon;
  l.data.settings.theme='DARK';
  B.settle(l,s.id,today,true,stamp);
  const data=A.exportBackup(l.data,stamp);
  const destination=new Ledger();
  for (const name of ['SubKeeper','Subnook']) {
    const raw=JSON.parse(data);raw.app=name;raw.unknown='ignored';
    const imported=A.decodeBackup(JSON.stringify(raw));
    A.restore(destination,imported);
    assert.deepEqual(JSON.parse(A.exportBackup(destination.data,stamp)),JSON.parse(data));
  }
  assert.equal(destination.nextSubscription,2);
  assert.equal(destination.nextPayment,2);
  B.removeSub(destination,1);
  assert.deepEqual(destination.data.icons,{});
});
test('malformed backup is rejected before restore, including traversal and orphan references',()=>{
  const l=new Ledger(); const s=add(l);
  B.settle(l,s.id,today,true,stamp);
  const original=A.exportBackup(l.data,stamp);
  const mutations=[v=>v.app='wrong',v=>v.version=2,v=>v.payments[0].subscriptionId=2,
    v=>v.subscriptions[0].amount=-3,v=>v.subscriptions[0].cycleCount=0,v=>v.subscriptions[0].anchorDay=0,
    v=>v.subscriptions[0].currency='XYZ',v=>v.subscriptions[0].remindDaysBefore=31,v=>v.settings.notifyHour=24,
    v=>v.icons['../foo.png']=icon,v=>v.icons['x.png']='broken',v=>v.payments.push(v.payments[0]),
    v=>v.subscriptions.push(v.subscriptions[0]),v=>v.subscriptions[0].active='true'];
  for(const mutate of mutations) {
    const bad=JSON.parse(original);mutate(bad);
    assert.throws(()=>A.restore(l,A.decodeBackup(JSON.stringify(bad))));
    assert.equal(A.exportBackup(l.data,stamp),original);
  }
  assert.throws(()=>A.decodeBackup('{'));
});

test('sorting handles mixed currency and periods, status, filters and stable ties',()=>{
  const state=new Ledger();
  add(state,{name:'C',amount:4,currency:'USD',nextBillingDay:today+2,autoRenew:true});
  add(state,{name:'A',amount:240,cycleUnit:'YEAR',currency:'CNY',nextBillingDay:today+1,autoRenew:false});
  add(state,{name:'B',amount:20,currency:'CNY',nextBillingDay:today,autoRenew:true});
  add(state,{name:'D',amount:300,currency:'USD',nextBillingDay:today-2,active:false});
  const names=(f='ALL')=>B.sorted(state,f).map(s=>s.name).join('');
  assert.equal(names(),'BAC');
  assert.equal(names('AUTO'),'BC');
  assert.equal(names('MANUAL'),'A');
  state.data.settings.sort='AMOUNT';
  assert.equal(names(),'CAB');
  state.data.settings.sort='NAME';
  assert.equal(names(),'ABC');
  assert.deepEqual(state.data.subscriptions.map(s=>s.id),[1,2,3,4]);
});
test('replacing one of two shared custom icons drops no image until the final reference is removed',()=>{
  const state=new Ledger();
  const x=add(state,{iconType:'CUSTOM',iconValue:'one.png'});
  const y=add(state,{iconType:'CUSTOM',iconValue:'one.png'});
  state.data.icons['one.png']=icon;
  const changed={...x,iconType:'MATERIAL',iconValue:'Headphones'};
  B.saveSub(state,changed,x.nextBillingDay);
  assert.equal(state.data.icons['one.png'],icon);
  B.removeSub(state,y.id);
  assert.deepEqual(state.data.icons,{});
  assert.equal(B.findSub(state,x.id).iconValue,'Headphones');
});
