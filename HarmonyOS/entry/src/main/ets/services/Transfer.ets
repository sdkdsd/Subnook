import { errorText } from '../model/Errors';
import { common } from '@kit.AbilityKit';
import { fileIo as fs, picker } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { image } from '@kit.ImageKit';
import { calendarManager } from '@kit.CalendarKit';
import { Backup, Settings, Subscription } from '../model/Types';
import { decodeBackup, exportBackup, MAX_IMPORT_BYTES, validPng } from '../model/Backup';
import { iso, localDay, pickerDate } from '../model/Dates';
import { formatMoney } from '../model/Money';
import { bytesOf, writeBytes } from './Storage';

export async function saveDocument(ctx: common.UIAbilityContext, data: Backup): Promise<boolean> {
  try {
    const bytes = bytesOf(exportBackup(data));
    if (bytes.byteLength > MAX_IMPORT_BYTES) {
      throw new Error('备份过大，无法在此版本恢复');
    }
    const options = new picker.DocumentSaveOptions();
    options.newFileNames = ['Subnook-' + iso(localDay()) + '.json'];
    const selected = await new picker.DocumentViewPicker(ctx).save(options);
    if (selected.length === 0) {
      return false;
    }
    const file = fs.openSync(selected[0], fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
    try {
      writeBytes(file, bytes);
    } finally {
      fs.closeSync(file);
    }
    return true;
  } catch (e) {
    throw new Error(errorText(e as Error, '无法保存所选文件'));
  }
}

function selectedText(uri: string): string {
  try {
    const file = fs.openSync(uri, fs.OpenMode.READ_ONLY);
    try {
      const size = fs.statSync(file.fd).size;
      if (size > MAX_IMPORT_BYTES || size <= 0) {
        throw new Error('请选择非空、16 MiB 以内的备份');
      }
      const data = new Uint8Array(size);
      let bytes = 0;
      while (bytes < size) {
        const chunk = new ArrayBuffer(Math.min(65536, size - bytes));
        // The descriptor advances after each sequential read. Passing the
        // accumulated length as another relative offset can skip a block.
        const n = fs.readSync(file.fd, chunk);
        if (n <= 0) {
          throw new Error('文件读取不完整');
        }
        data.set(new Uint8Array(chunk, 0, n), bytes);
        bytes += n;
      }
      return util.TextDecoder.create('utf-8', { fatal: true }).decodeToString(data);
    } finally {
      fs.closeSync(file);
    }
  } catch (e) {
    throw new Error(errorText(e as Error, '备份读取失败，请确认文件完整'));
  }
}

async function verifyImages(backup: Backup): Promise<void> {
  const codec = new util.Base64Helper();
  for (const key of Object.keys(backup.icons)) {
    const png = codec.decodeSync(backup.icons[key]);
    const source = image.createImageSource(png.buffer);
    try {
      const pixelMap = await source.createPixelMap({ desiredSize: { width: 32, height: 32 } });
      await pixelMap.release();
    } finally {
      await source.release();
    }
  }
}

export async function loadDocument(ctx: common.UIAbilityContext): Promise<Backup | undefined> {
  try {
    const options = new picker.DocumentSelectOptions();
    options.maxSelectNumber = 1;
    options.fileSuffixFilters = ['.json'];
    const paths = await new picker.DocumentViewPicker(ctx).select(options);
    if (paths.length === 0) {
      return undefined;
    }
    const data = decodeBackup(selectedText(paths[0]));
    await verifyImages(data);
    return data;
  } catch (e) {
    throw new Error(errorText(e as Error, '无法打开备份或图片格式不受支持'));
  }
}

export async function selectPhoto(): Promise<string> {
  try {
    const options = new photoAccessHelper.PhotoSelectOptions();
    options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
    options.maxSelectNumber = 1;
    const selected = await new photoAccessHelper.PhotoViewPicker().select(options);
    if (selected.photoUris.length === 0) {
      return '';
    }
    const file = fs.openSync(selected.photoUris[0], fs.OpenMode.READ_ONLY);
    try {
      const source = image.createImageSource(file.fd);
      try {
        const size = (await source.getImageInfo()).size;
        const side = Math.min(size.width, size.height);
        if (side < 1 || Math.max(size.width, size.height) / side > 30) {
          throw new Error('请使用宽高比适中的图片');
        }
        // Keep aspect ratio when decoding, then centre crop the reduced pixel map.
        const w = Math.round(size.width * 256 / side);
        const h = Math.round(size.height * 256 / side);
        const pixels = await source.createPixelMap({ desiredSize: { width: w, height: h }, editable: true });
        try {
          await pixels.crop({ x: Math.floor((w - 256) / 2), y: Math.floor((h - 256) / 2),
            size: { width: 256, height: 256 } });
          const packer = image.createImagePacker();
          try {
            const buffer = await packer.packToData(pixels, { format: 'image/png', quality: 100 });
            const text = new util.Base64Helper().encodeToStringSync(new Uint8Array(buffer));
            if (!validPng(text)) {
              throw new Error('图标转换失败');
            }
            return text;
          } finally {
            await packer.release();
          }
        } finally {
          await pixels.release();
        }
      } finally {
        await source.release();
      }
    } finally {
      fs.closeSync(file);
    }
  } catch (e) {
    throw new Error(errorText(e as Error, '无法读取所选图片'));
  }
}

// Open the OS editor only on an explicit tap. No broad calendar read/write access.
export async function addCalendarEvent(ctx: common.UIAbilityContext, sub: Subscription, settings: Settings): Promise<number> {
  try {
    const start = pickerDate(sub.nextBillingDay);
    start.setHours(settings.notifyHour, settings.notifyMinute, 0, 0);
    const times: number[] = [0];
    if (sub.remindEnabled && sub.remindDaysBefore > 0) {
      times.push(sub.remindDaysBefore * 1440);
    }
    const event: calendarManager.Event = {
      title: sub.name + ' · ' + formatMoney(sub.amount, sub.currency) + (sub.autoRenew ? ' 自动续费' : ' 待付款'),
      startTime: start.getTime(), endTime: start.getTime() + 15 * 60000,
      type: calendarManager.EventType.NORMAL, reminderTime: sub.remindEnabled ? times : []
    };
    return await calendarManager.getCalendarManager(ctx).editEvent(event);
  } catch (e) {
    throw new Error(errorText(e as Error, '无法打开系统日历'));
  }
}
