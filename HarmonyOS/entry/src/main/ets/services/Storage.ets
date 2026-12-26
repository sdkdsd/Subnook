import { fileIo as fs } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { Ledger } from '../model/Types';
import { decodeLocal } from '../model/LocalCodec';
import { MAX_IMPORT_BYTES } from '../model/Backup';
import { roll } from '../model/Billing';
import { localDay } from '../model/Dates';
import { errorText } from '../model/Errors';

export function bytesOf(text: string): Uint8Array {
  return new util.TextEncoder().encodeInto(text);
}

export function writeBytes(file: fs.File, bytes: Uint8Array): void {
  let offset = 0;
  try {
    while (offset < bytes.byteLength) {
      const result = fs.writeSync(file.fd, bytes.buffer.slice(bytes.byteOffset + offset, bytes.byteOffset + bytes.byteLength));
      if (result <= 0) {
        throw new Error('未能完整写入文件');
      }
      offset += result;
    }
    fs.fsyncSync(file.fd);
  } catch (e) {
    throw new Error(errorText(e as Error, '文件写入失败，请检查可用空间'));
  }
}

function saveAtomic(path: string, text: string): void {
  const temp = path + '.next';
  const bytes = bytesOf(text);
  if (bytes.byteLength > MAX_IMPORT_BYTES) {
    throw new Error('本机数据超过 16 MiB，请先导出并精简图标或历史记录');
  }
  try {
    const file = fs.openSync(temp, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
    try {
      writeBytes(file, bytes);
    } finally {
      fs.closeSync(file);
    }
    fs.renameSync(temp, path);
  } catch (e) {
    throw new Error(errorText(e as Error, '保存失败，原始账本未替换'));
  }
}

// One file holds the cursor, settings, records and icons. A separate stable lock
// inode lets a WorkScheduler process and the foreground use the same transaction.
export class Storage {
  private path: string;
  constructor(filesDir: string) {
    this.path = filesDir + '/subnook.v1.json';
  }

  read(): Ledger {
    try {
      if (!fs.accessSync(this.path)) {
        if (fs.accessSync(this.path + '.previous')) {
          throw new Error('本机主文件缺失，可恢复上一次保存的副本');
        }
        return new Ledger();
      }
      return decodeLocal(fs.readTextSync(this.path));
    } catch (e) {
      throw new Error(errorText(e as Error, '账本文件损坏或无法读取，原始文件已保留'));
    }
  }

  hasPrevious(): boolean {
    try {
      return fs.accessSync(this.path + '.previous');
    } catch {
      return false;
    }
  }

  private persist(state: Ledger, preserveOld: boolean): void {
    const text = JSON.stringify(state);
    try {
      if (preserveOld && fs.accessSync(this.path)) {
        const previous = this.path + '.previous';
        fs.copyFileSync(this.path, previous + '.next');
        fs.renameSync(previous + '.next', previous);
      }
    } catch {
      throw new Error('无法保留上一份账本，未覆盖原始文件');
    }
    saveAtomic(this.path, text);
  }

  private async locked(operation: () => Promise<Ledger>): Promise<Ledger> {
    try {
      const lock = fs.openSync(this.path + '.lock', fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE);
      try {
        await lock.lock(true);
        return await operation();
      } finally {
        fs.closeSync(lock);
      }
    } catch (e) {
      throw new Error(errorText(e as Error, '暂时无法访问本机账本，请重试'));
    }
  }

  async recover(): Promise<Ledger> {
    return this.locked(async (): Promise<Ledger> => {
      let state: Ledger;
      try {
        state = decodeLocal(fs.readTextSync(this.path + '.previous'));
      } catch {
        throw new Error('上一次副本不可用，未覆盖原始文件');
      }
      state.revision++;
      this.persist(state, false);
      return state;
    });
  }

  async update(change?: (state: Ledger) => void, today: number = localDay()): Promise<Ledger> {
    return this.transaction(async (state: Ledger): Promise<boolean> => {
      if (change) {
        change(state);
      }
      return roll(state, today) > 0 || change !== undefined;
    });
  }

  async transaction(change: (state: Ledger) => Promise<boolean>): Promise<Ledger> {
    return this.locked(async (): Promise<Ledger> => {
      const state = this.read();
      if (await change(state)) {
        state.revision++;
        this.persist(state, true);
      }
      return state;
    });
  }
}
