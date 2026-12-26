const assert=require('node:assert/strict');
const fs=require('node:fs');
const A=require('../../.tests/js/Backup');
const B=require('../../.tests/js/Billing');
const D=require('../../.tests/js/Dates');
const M=require('../../.tests/js/Money');
const {Ledger}=require('../../.tests/js/Types');
const {PRESETS}=require('../../.tests/js/Catalog');
const fixture=require('../fixtures/android-v1.synthetic.json');
const dir=process.argv[3];
const stamp=fixture.exportedAt;
if(process.argv[2]==='export') {
  const book=new Ledger();
  A.restore(book,A.decodeBackup(JSON.stringify(fixture)));
  for(const preset of PRESETS) {
    const s=B.draft(D.dayOf(2028,1,4),'CNY',preset);
    s.createdAt=stamp;
    B.saveSub(book,s);
  }
  fs.writeFileSync(dir+'/from-harmony.json',A.exportBackup(book.data,stamp));
} else {
  const source=JSON.parse(fs.readFileSync(dir+'/from-harmony.json','utf8'));
  const imported=A.decodeBackup(fs.readFileSync(dir+'/from-kotlin.json','utf8'));
  assert.deepEqual(JSON.parse(A.exportBackup(imported,stamp)),source);
  const rows=fs.readFileSync(dir+'/reference.tsv','utf8').trimEnd().split(/\r?\n/);
  assert.equal(rows.length,1200);
  const book=new Ledger();
  let i=0;
  for(const row of rows){
    const [day,anchor,unit,count,amt,code,start,end,due,monthly,converted,display,days]=row.split('\t');
    const sub=Object.assign(B.draft(+day,code),{nextBillingDay:+day,anchorDay:+anchor,cycleUnit:unit,cycleCount:+count,amount:+amt});
    assert.equal(D.advance(sub),+due);
    assert.deepEqual(D.occurrences(sub,+start,+end),days ? days.split(',').map(Number) : []);
    const check=(a,b)=>assert.ok(Math.abs(a-b)<=1e-10*Math.max(1,Math.abs(b)));
    check(M.periodCost(sub,'MONTH'),+monthly);
    check(M.monthly(sub,book),+converted);
    assert.equal(M.formatMoney(sub.amount,code),display);
    i++;
  }
  console.log('PASS Android Kotlin ↔ ArkTS v1 round trip. '+ i+' Kotlin billing, price and FX comparisons passed.');
}
