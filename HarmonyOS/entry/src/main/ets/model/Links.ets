import { Ledger, Subscription } from './Types';
import { payable } from './Billing';

export const BUNDLE = 'com.sdkdsd.subnook';

export class LaunchTarget {
  id: number = 0;
  day: number = 0;
  action: string = 'home';
}

export function routeOf(s: Subscription, action: string): string {
  return action + '/' + s.id + '/' + s.nextBillingDay;
}

// The launcher is exported. A Want can only open a view or a confirmation dialog.
// Never mutate billing data solely because another app supplied a parameter.
export function resolveTarget(key: string, state: Ledger, today: number): LaunchTarget {
  const result = new LaunchTarget();
  if (key === 'stats' || key === 'calendar' || key === 'add') {
    result.action = key;
    return result;
  }
  if (!/^(view|pay)\/[1-9][0-9]{0,15}\/-?[0-9]{1,7}$/.test(key)) {
    return result;
  }
  const parts = key.split('/');
  const id = Number(parts[1]);
  const day = Number(parts[2]);
  const sub = state.data.subscriptions.find((s: Subscription) => s.id === id);
  if (!sub) {
    return result;
  }
  result.id = id;
  result.day = day;
  result.action = parts[0] === 'pay' && sub.nextBillingDay === day && payable(sub, today) ? 'pay' : 'view';
  return result;
}
