import { common, WantAgent, wantAgent } from '@kit.AbilityKit';
import { notificationManager } from '@kit.NotificationKit';
import { workScheduler } from '@kit.BackgroundTasksKit';
import { Ledger, Subscription } from '../model/Types';
import { BUNDLE, routeOf } from '../model/Links';
import { localDay, shortDay, dueText } from '../model/Dates';
import { formatMoney } from '../model/Money';
import { payable, reminderSent, shouldRemind, roll } from '../model/Billing';
import { Storage } from './Storage';

const JOB: workScheduler.WorkInfo = {
  workId: 101,
  bundleName: BUNDLE,
  abilityName: 'BillingWorker',
  isPersisted: true,
  isRepeat: true,
  repeatCycleTime: 30 * 60 * 1000
};

export async function ensureJob(enabled: boolean): Promise<boolean> {
  try {
    const jobs = await workScheduler.obtainAllWorks();
    const existing = jobs.find((job: workScheduler.WorkInfo) => job.workId === JOB.workId);
    if (enabled && !existing) {
      workScheduler.startWork(JOB);
    }
    if (!enabled && existing) {
      workScheduler.stopWork(existing, true);
    }
    return enabled;
  } catch {
    return false;
  }
}

export async function granted(): Promise<boolean> {
  try {
    return await notificationManager.isNotificationEnabled();
  } catch {
    return false;
  }
}

export async function enableNotifications(ctx: common.UIAbilityContext): Promise<boolean> {
  if (!(await granted())) {
    try {
      await notificationManager.requestEnableNotification(ctx);
    } catch {
      return false;
    }
  }
  return await granted();
}

function notificationId(id: number): number {
  return 10000 + id % 900000000;
}

async function target(sub: Subscription, action: string): Promise<WantAgent> {
  try {
    return await wantAgent.getWantAgent({
      wants: [{
        bundleName: BUNDLE,
        abilityName: 'EntryAbility',
        parameters: { subnookRoute: routeOf(sub, action) }
      }],
      actionType: wantAgent.OperationType.START_ABILITY,
      requestCode: notificationId(sub.id) * 2 + (action === 'pay' ? 1 : 0),
      actionFlags: [wantAgent.WantAgentFlags.UPDATE_PRESENT_FLAG]
    });
  } catch (e) {
    throw new Error('无法创建账单通知入口');
  }
}

async function post(sub: Subscription, today: number): Promise<void> {
  const days = sub.nextBillingDay - today;
  const name = sub.name.substring(0, 48);
  const title = name + ' · ' + dueText(days) + (days < 0 ? '未确认' : sub.autoRenew ? '自动扣款' : '需手动付款');
  const text = shortDay(sub.nextBillingDay) + ' · ' + formatMoney(sub.amount, sub.currency);
  const req: notificationManager.NotificationRequest = {
    id: notificationId(sub.id),
    notificationSlotType: notificationManager.SlotType.SERVICE_INFORMATION,
    tapDismissed: true,
    wantAgent: await target(sub, 'view'),
    content: {
      notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_BASIC_TEXT,
      normal: { title: title, text: text }
    }
  };
  if (payable(sub, today)) {
    req.actionButtons = [{ title: '我已付款', wantAgent: await target(sub, 'pay') }];
  }
  try {
    await notificationManager.publish(req);
  } catch {
    throw new Error('系统拒绝了本次通知');
  }
}

export async function cancelNotification(id: number): Promise<void> {
  try {
    if (id === 0) {
      await notificationManager.cancelAll();
    } else {
      await notificationManager.cancel(notificationId(id));
    }
  } catch {
    // The system may already have removed a notification.
  }
}

export async function checkBills(store: Storage, now: Date = new Date()): Promise<Ledger> {
  const today = localDay(now);
  const allowed = await granted();
  return await store.transaction(async (state: Ledger): Promise<boolean> => {
    const expired = state.notifications ? state.data.subscriptions.filter((s: Subscription) =>
      s.active && s.autoRenew && s.nextBillingDay < today && s.remindEnabled) : [];
    let changed = roll(state, today, now.getTime()) > 0;
    for (const sub of expired) {
      await cancelNotification(sub.id);
    }
    const cfg = state.data.settings;
    const reached = now.getHours() * 60 + now.getMinutes() >= cfg.notifyHour * 60 + cfg.notifyMinute;
    if (!state.notifications || !allowed || !reached) {
      return changed;
    }
    let count = 0;
    for (const sub of state.data.subscriptions) {
      if (!shouldRemind(sub, today, reached)) {
        continue;
      }
      try {
        await post(sub, today);
        reminderSent(sub, today);
        changed = true;
        count++;
      } catch {
        // A rejected notification remains eligible for the next scheduled check.
      }
      if (count >= 20) {
        break;
      }
    }
    return changed;
  });
}
