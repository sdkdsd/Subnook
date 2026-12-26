import { Subscription } from './Types';
import { parseAmount } from './Money';
import { MAX_DAY, MIN_DAY, utc } from './Dates';

export function editCopy(s: Subscription): Subscription {
  return JSON.parse(JSON.stringify(s)) as Subscription;
}

export function prepareForm(form: Subscription, amount: string, cycle: string, initial: Subscription): Subscription {
  const result = editCopy(form);
  result.name = result.name.trim();
  if (result.name.length === 0) {
    throw new Error('请填写订阅名称');
  }
  // Preserve valid high-precision amounts from Android when only other fields change.
  result.amount = initial.id > 0 && amount === initial.amount.toString() ? initial.amount : parseAmount(amount);
  if (!/^[0-9]{1,3}$/.test(cycle) || Number(cycle) < 1) {
    throw new Error('周期应为 1 至 999 的整数');
  }
  result.cycleCount = Number(cycle);
  if (!Number.isInteger(result.nextBillingDay) || result.nextBillingDay < MIN_DAY || result.nextBillingDay > MAX_DAY) {
    throw new Error('请选择有效的付款日期');
  }
  if (!initial.id || initial.nextBillingDay !== result.nextBillingDay || initial.cycleUnit !== result.cycleUnit) {
    result.anchorDay = utc(result.nextBillingDay).getUTCDate();
  }
  result.note = result.note.trim();
  return result;
}
