import { Want } from '@kit.AbilityKit';
import { FormExtensionAbility, formInfo, formBindingData, formProvider } from '@kit.FormKit';
import { readCard, registerCard, unregisterCard } from '../services/Widgets';

export default class SubnookForm extends FormExtensionAbility {
  onAddForm(want: Want): formBindingData.FormBindingData {
    const id = String(want.parameters?.[formInfo.FormParam.IDENTITY_KEY] || '');
    const dimension = Number(want.parameters?.[formInfo.FormParam.DIMENSION_KEY]);
    try {
      registerCard(this.context.filesDir, id, dimension === formInfo.FormDimension.Dimension_4_4);
    } catch {
      // No writable marker yet. Return a displayable card or a recovery link.
    }
    return readCard(this.context.filesDir, id);
  }

  onUpdateForm(formId: string, wantParams?: Record<string, Object>): void {
    const dir = this.context.filesDir;
    const dimension = Number(wantParams?.[formInfo.FormParam.DIMENSION_KEY]);
    if (dimension === formInfo.FormDimension.Dimension_2_4 || dimension === formInfo.FormDimension.Dimension_4_4) {
      try {
        registerCard(dir, formId, dimension === formInfo.FormDimension.Dimension_4_4);
      } catch {
        // Keep the existing size if a resize could not be persisted.
      }
    }
    formProvider.updateForm(formId, readCard(dir, formId)).catch(() => {});
  }

  onRemoveForm(formId: string): void {
    try {
      unregisterCard(this.context.filesDir, formId);
    } catch {
      // The OS may have already cleared application files.
    }
  }
}
