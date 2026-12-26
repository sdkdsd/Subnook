import { updateCards } from '../services/Widgets';
import { WorkSchedulerExtensionAbility, workScheduler } from '@kit.BackgroundTasksKit';
import { Storage } from '../services/Storage';
import { checkBills } from '../services/Notifications';
import { fetchRates } from '../services/Rates';
import { RATE_TTL } from '../model/Money';
import { Ledger } from '../model/Types';

export default class BillingWorker extends WorkSchedulerExtensionAbility {
  private stopped: boolean = false;

  onWorkStart(work: workScheduler.WorkInfo): void {
    this.stopped = false;
    this.run().catch(() => {
      // The next launch will retry from the last committed snapshot.
    });
  }

  onWorkStop(work: workScheduler.WorkInfo): void {
    this.stopped = true;
  }

  private async run(): Promise<void> {
    const store = new Storage(this.context.filesDir);
    const book = await checkBills(store);
    if (!this.stopped) {
      await updateCards(this.context.filesDir, book);
    }
    if (!this.stopped && book.online && Date.now() - book.exchange.updatedAt >= RATE_TTL) {
      const latest = await fetchRates();
      if (!this.stopped) {
        const current = await store.update((state: Ledger) => {
          if (state.online && state.exchange.updatedAt < latest.updatedAt) {
            state.exchange = latest;
          }
        });
        if (!this.stopped) {
          await updateCards(this.context.filesDir, current);
        }
      }
    }
  }
}
