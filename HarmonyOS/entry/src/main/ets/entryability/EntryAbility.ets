import { UIAbility, Want, Configuration, ConfigurationConstant } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';

export default class EntryAbility extends UIAbility {
  private handleRoute(want: Want): void {
    const value = want.parameters?.['subnookRoute'];
    if (typeof value === 'string' && value.length <= 80) {
      AppStorage.setOrCreate('launchRoute', value);
      AppStorage.setOrCreate('launchSerial', Date.now());
    }
  }

  onCreate(want: Want): void {
    this.handleRoute(want);
    this.onConfigurationUpdate(this.context.config);
  }

  onNewWant(want: Want): void {
    this.handleRoute(want);
  }

  onConfigurationUpdate(cfg: Configuration): void {
    AppStorage.setOrCreate('night', cfg.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
  }

  onWindowStageCreate(stage: window.WindowStage): void {
    this.loadRoot(stage);
  }

  private async loadRoot(stage: window.WindowStage): Promise<void> {
    try {
      await stage.loadContent('pages/Index');
    } catch {
      console.error('Subnook could not load its entry page.');
    }
  }

  onForeground(): void {
    AppStorage.setOrCreate('foreground', true);
  }

  onBackground(): void {
    AppStorage.setOrCreate('foreground', false);
  }
}
