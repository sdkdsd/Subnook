import { fileIo as fs } from '@kit.CoreFileKit';
import { deviceInfo } from '@kit.BasicServicesKit';
import { BUNDLE } from '../model/Links';
import { formBindingData, formInfo, formProvider } from '@kit.FormKit';
import { Ledger } from '../model/Types';
import { widgetData, widgetError } from '../model/Widget';
import { localDay } from '../model/Dates';
import { roll } from '../model/Billing';
import { Storage } from './Storage';

// Ask the system to open its own widget manager. The user decides whether
// and where to add a card. Older systems can add cards from the launcher.
export function openCardManager(large: boolean): boolean {
  try {
    if (deviceInfo.sdkApiVersion >= 18) {
      formProvider.openFormManager({
        bundleName: BUNDLE,
        abilityName: 'SubnookForm',
        parameters: {
          'ohos.extra.param.key.form_dimension': large ? formInfo.FormDimension.Dimension_4_4 :
            formInfo.FormDimension.Dimension_2_4,
          'ohos.extra.param.key.form_name': 'SubnookCard',
          'ohos.extra.param.key.module_name': 'entry'
        }
      });
      return true;
    }
  } catch {
    return false;
  }
  return false;
}

const PREFIX = 'subnook.form.';
function marker(dir: string, id: string): string {
  if (!/^-?[0-9]{1,24}$/.test(id)) {
    throw new Error('卡片编号无效');
  }
  return dir + '/' + PREFIX + id;
}

// Each FormKit instance owns one tiny marker, avoiding races between concurrent
// add/remove callbacks. No offline account identifiers or subscription data here.
export function registerCard(dir: string, id: string, large: boolean): void {
  try {
    const path = marker(dir, id);
    const file = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
    try {
      fs.writeSync(file.fd, large ? 'L' : 'S');
    } finally {
      fs.closeSync(file);
    }
  } catch (e) {
    throw new Error('无法保存卡片尺寸');
  }
}

export function unregisterCard(dir: string, id: string): void {
  try {
    const path = marker(dir, id);
    if (fs.accessSync(path)) {
      fs.unlinkSync(path);
    }
  } catch (e) {
    throw new Error('卡片记录已不可用');
  }
}

function isLarge(dir: string, id: string): boolean {
  try {
    const file = marker(dir, id);
    return fs.accessSync(file) && fs.readTextSync(file) === 'L';
  } catch (e) {
    return false;
  }
}

export function readCard(dir: string, id: string): formBindingData.FormBindingData {
  try {
    const state = new Storage(dir).read();
    const day = localDay();
    roll(state, day);
    return formBindingData.createFormBindingData(widgetData(state, day, isLarge(dir, id)));
  } catch {
    return formBindingData.createFormBindingData(widgetError());
  }
}

export async function updateCards(dir: string, state: Ledger, day: number = localDay()): Promise<void> {
  let names: string[] = [];
  try {
    names = fs.listFileSync(dir).filter((file: string) => file.startsWith(PREFIX));
  } catch {
    return;
  }
  if (names.length === 0) {
    return;
  }
  const small = formBindingData.createFormBindingData(widgetData(state, day, false));
  const large = formBindingData.createFormBindingData(widgetData(state, day, true));
  for (const filename of names) {
    const id = filename.substring(PREFIX.length);
    try {
      await formProvider.updateForm(id, isLarge(dir, id) ? large : small);
    } catch {
      // The launcher may be updating or removing the form concurrently.
    }
  }
}
