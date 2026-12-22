import { UIAbility } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';

export default class EntryAbility extends UIAbility {
  private stage?: window.WindowStage;
  private stageChanged = (state: window.WindowStageEventType): void => {
    if (state === window.WindowStageEventType.ACTIVE) {
      const last: number = AppStorage.get<number>('petWindowSequence') ?? 0;
      AppStorage.setOrCreate<number>('petWindowSequence', last + 1);
    }
  };

  onWindowStageCreate(stage: window.WindowStage): void {
    this.stage = stage;
    PersistentStorage.persistProp<boolean>('petAudioEnabled', true);
    PersistentStorage.persistProp<number>('chosenPet', 0);
    try {
      stage.on('windowStageEvent', this.stageChanged);
    } catch {
      console.warn('WristPet window events unavailable');
    }
    stage.loadContent('pages/Index', (error) => {
      if (error.code) {
        console.error('Unable to load pages/Index, code ' + error.code);
      }
    });
  }

  onWindowStageDestroy(): void {
    try {
      this.stage?.off('windowStageEvent', this.stageChanged);
    } catch {
      console.warn('WristPet window stage unavailable');
    }
    this.stage = undefined;
  }
}
