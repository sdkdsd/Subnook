// Expose validation feedback without echoing file paths, remote bodies or other SDK details.
export function errorText(error: Error, fallback: string): string {
  if (error && typeof error.message === 'string' && /[\u4e00-\u9fff]/.test(error.message)) {
    return error.message.substring(0, 100);
  }
  return fallback;
}
