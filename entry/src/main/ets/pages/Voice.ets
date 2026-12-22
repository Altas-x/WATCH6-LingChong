import { media } from '@kit.MediaKit';
import { audio } from '@kit.AudioKit';
import { resourceManager } from '@kit.LocalizationKit';
import { vibrator } from '@kit.SensorServiceKit';

// 串行切换单个音色。翻页、静音或退后台使尚未加载完成的播放请求失效。
export class Voice {
  private tasks: Promise<void> = Promise.resolve();
  private ticket: number = 0;
  private owner?: resourceManager.ResourceManager;
  private pool?: media.SoundPool;
  private sound: number = -1;
  private stream: number = -1;
  private opened: string = '';
  private ready: Set<number> = new Set<number>();
  private request: number = -1;
  private playing: number = -1;

  open(owner: resourceManager.ResourceManager): void {
    this.owner = owner;
  }

  pulse(ms: number): void {
    if (canIUse('SystemCapability.Sensors.MiscDevice')) {
      try {
        vibrator.startVibration({ type: 'time', duration: ms }, { usage: 'touch' }).catch(() => {});
      } catch {
        console.info('WristPet: vibration not available');
      }
    }
  }

  play(key: string): void {
    const mark = ++this.ticket;
    const owner = this.owner;
    if (!key || !owner || !canIUse('SystemCapability.Multimedia.Media.SoundPool') ||
      !canIUse('SystemCapability.Multimedia.Media.Core') || !canIUse('SystemCapability.Multimedia.Audio.Core')) {
      return;
    }
    this.tasks = this.tasks.then(async () => {
      if (mark !== this.ticket) {
        return;
      }
      await this.discard(owner);
      if (mark !== this.ticket) {
        return;
      }
      if (!this.pool) {
        const info: audio.AudioRendererInfo = { usage: audio.StreamUsage.STREAM_USAGE_MUSIC, rendererFlags: 0 };
        const player = await media.createSoundPool(1, info);
        this.pool = player;
        player.on('loadComplete', (id: number) => {
          if (this.pool === player) {
            this.ready.add(id);
            this.tryStart();
          }
        });
      }
      if (mark !== this.ticket) {
        return;
      }
      const name = 'voices/' + key + '.wav';
      const file = owner.getRawFdSync(name);
      this.opened = name;
      this.request = mark;
      this.sound = await this.pool.load(file.fd, file.offset, file.length);
      this.tryStart();
    }).catch(() => {
      console.warn('WristPet: audio load unavailable');
    });
  }

  private async tryStart(): Promise<void> {
    const player = this.pool;
    const mark = this.request;
    if (!player || mark !== this.ticket || this.playing === mark || this.sound < 0 || !this.ready.has(this.sound)) {
      return;
    }
    this.playing = mark;
    try {
      const handle = await player.play(this.sound, { loop: 0, leftVolume: 0.62, rightVolume: 0.62, priority: 0 });
      if (this.ticket === mark && this.pool === player) {
        this.stream = handle;
      } else {
        await player.stop(handle);
      }
    } catch {
      console.info('WristPet: sound skipped');
    }
  }

  private async discard(owner?: resourceManager.ResourceManager): Promise<void> {
    const stream = this.stream;
    const sound = this.sound;
    const path = this.opened;
    this.request = -1;
    this.stream = -1;
    this.sound = -1;
    this.opened = '';
    if (this.pool && stream >= 0) {
      try {
        await this.pool.stop(stream);
      } catch {
        // One-shot playback may have ended.
      }
    }
    if (this.pool && sound >= 0) {
      try {
        await this.pool.unload(sound);
      } catch {
        console.info('WristPet: sound already unloaded');
      }
    }
    this.ready.clear();
    if (owner && path.length > 0) {
      try {
        owner.closeRawFdSync(path);
      } catch {
        console.info('WristPet: resource was already closed');
      }
    }
  }

  stop(): void {
    ++this.ticket;
    const owner = this.owner;
    this.tasks = this.tasks.then(() => this.discard(owner));
  }

  close(): void {
    this.stop();
    this.owner = undefined;
    this.tasks = this.tasks.then(async () => {
      const pool = this.pool;
      this.pool = undefined;
      if (pool) {
        try {
          await pool.release();
        } catch {
          console.info('WristPet: pool already released');
        }
      }
    });
  }
}

