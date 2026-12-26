import { Ledger } from './Types';
import { normalize, restore } from './Backup';
import { parseRates } from './Money';

export function decodeLocal(text: string): Ledger {
  const raw = JSON.parse(text) as Ledger;
  if (!raw || !Number.isSafeInteger(raw.revision) || raw.revision < 0 ||
    !Number.isSafeInteger(raw.nextSubscription) || raw.nextSubscription < 1 ||
    !Number.isSafeInteger(raw.nextPayment) || raw.nextPayment < 1) {
    throw new Error('本机数据格式错误');
  }
  const state = new Ledger();
  state.revision = raw.revision;
  state.nextSubscription = raw.nextSubscription;
  state.nextPayment = raw.nextPayment;
  state.notifications = raw.notifications === true;
  state.online = raw.online === true;
  restore(state, normalize(raw.data));
  if (raw.exchange && Number.isSafeInteger(raw.exchange.updatedAt) && raw.exchange.updatedAt > 0) {
    try {
      state.exchange = parseRates(JSON.stringify({
        result: 'success', base_code: 'USD', rates: raw.exchange.rates
      }), raw.exchange.updatedAt);
    } catch {
      // A damaged rate cache must not hide otherwise valid billing data.
    }
  }
  return state;
}
