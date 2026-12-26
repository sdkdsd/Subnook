import { http } from '@kit.NetworkKit';
import { Exchange } from '../model/Types';
import { parseRates } from '../model/Money';

export async function fetchRates(): Promise<Exchange> {
  const request = http.createHttp();
  try {
    const response = await request.request('https://open.er-api.com/v6/latest/USD', {
      method: http.RequestMethod.GET,
      usingCache: false,
      expectDataType: http.HttpDataType.STRING,
      connectTimeout: 10000,
      readTimeout: 10000
    });
    if (response.responseCode !== 200 || typeof response.result !== 'string' || response.result.length > 1000000) {
      throw new Error('汇率服务暂不可用');
    }
    return parseRates(response.result as string);
  } catch {
    throw new Error('汇率更新失败，保留原汇率');
  } finally {
    request.destroy();
  }
}
