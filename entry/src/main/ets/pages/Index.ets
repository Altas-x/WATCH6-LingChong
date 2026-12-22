import { BaseGestureHandlingProposal, GestureHandlingResolution, NoneActionProposal, SmartGestureController, PageSwitchActionProposal, ClickActionProposal } from '@kit.ArkUI';
import { Friend, companions } from './Friends';
import { Voice } from './Voice';

class PageSource implements IDataSource {
  private length: number;
  constructor(count: number) {
    this.length = count;
  }
  totalCount(): number {
    return this.length;
  }
  getData(index: number): number {
    return index;
  }
  registerDataChangeListener(listener: DataChangeListener): void {}
  unregisterDataChangeListener(listener: DataChangeListener): void {}
}

@Entry
@Component
struct Index {
  private cards: Friend[] = companions();
  @State private pos: number = 0;
  @State private side: number = 233;
  private slots: number[] = [0, 1, 2, 3, 4, 5, 6, 7, 8];
  private next: number[] = [0, 0, 0, 0, 0, 0, 0, 0, 0];
  @State private action: number = 0;
  @State private visiblePage: boolean = false;
  @State private usePoster: boolean = false;
  @State private burst: number = 0;
  private finishTask: number = -1;
  @StorageLink('chosenPet') private savedPos: number = 0;
  @StorageLink('petAudioEnabled') private soundOn: boolean = true;
  @State private message: string = '';
  private messageTask: number = -1;
  private voice: Voice = new Voice();
  private registered: boolean = false;
  private fingerDown: boolean = false;
  private previousTap: number = 0;
  private anchorX: number = 0;
  private anchorY: number = 0;
  private anchorPage: number = 0;
  private held: boolean = false;
  private moved: boolean = false;
  private pressTimer: number = -1;
  private swipeTask: number = -1;
  private amount: number = 0;
  private lastCrown: number = 0;
  private lastTurn: number = 0;

  // 窗口从系统浮层、表盘等处重新取得焦点时，页面不一定重新创建。
  @StorageProp('petWindowSequence') @Watch('onStageFocus') private stageSequence: number = 0;
  private air?: SmartGestureController;
  private foreground: boolean = false;
  private mounted: boolean = false;
  private armTask: number = -1;
  private armRound: number = 0;
  private selectionTask: number = -1;
  private lastDirect: number = -1000;
  private lastDispatch: number = -1000;
  private lastDirection: number = -1;
  private lastProgramPage: number = -1000;
  private lastSurface: number = -1000;
  @State private inTest: boolean = false;
  @State private airStatus: string = '等待页面';
  @State private tapCount: number = 0;
  @State private slideCount: number = 0;
  @State private recent: string = '还没收到手势';

  private handled(): GestureHandlingResolution {
    const result = new GestureHandlingResolution(true);
    result.selectedProposal = new NoneActionProposal();
    return result;
  }

  // 意图优先。部分系统返回的只有默认动作，不能用真假值判断数值为 0 的 TAP。
  private monitor = (p: BaseGestureHandlingProposal): GestureHandlingResolution => {
    if (!this.foreground) {
      return new GestureHandlingResolution(false);
    }
    let intent: number = p.operateIntention;
    if (intent !== OperateIntention.TAP && intent !== OperateIntention.SLIDE_FORWARD &&
      intent !== OperateIntention.BACK_PRESS) {
      if (p.action === SmartGestureAction.CLICK) {
        intent = OperateIntention.TAP;
      } else if (p.action === SmartGestureAction.SELECT || p.action === SmartGestureAction.PAGE_FORWARD ||
        p.action === SmartGestureAction.SCROLL_FORWARD) {
        intent = OperateIntention.SLIDE_FORWARD;
      } else if (p.action === SmartGestureAction.BACK_PRESS) {
        intent = OperateIntention.BACK_PRESS;
      } else {
        this.recent = '收到其他动作';
        return new GestureHandlingResolution(false);
      }
    }
    if (intent === OperateIntention.BACK_PRESS) {
      return this.stepBack() ? this.handled() : new GestureHandlingResolution(false);
    }
    return this.resolveSmart(intent);
  }

  private pending: number = -1;
  private pendingAt: number = -1;
  private ackTimer: number = -1;
  private warmTimer: number = -1;
  private pageSource: PageSource = new PageSource(this.cards.length);

  private buttonId(): string {
    return (this.inTest) ? 'wrist_panel' : 'wrist_card_' + this.pos.toString();
  }

  private warm(): void {
    if (!this.foreground) {
      return;
    }
    // 首帧可能早于窗口进入 ACTIVE。独立于动画计时器，静默时补一次窗口内的启用与选中。
    clearTimeout(this.warmTimer);
    const last = this.lastDirect;
    this.warmTimer = setTimeout(() => {
      this.warmTimer = -1;
      if (this.foreground && this.mounted && last === this.lastDirect) {
        this.requestArm(0, true);
      }
    }, 780);
  }

  private cancelPending(): void {
    clearTimeout(this.ackTimer);
    this.ackTimer = -1;
    this.pending = -1;
    this.pendingAt = -1;
  }

  private completePending(): void {
    const op = this.pending;
    const at = this.pendingAt;
    this.cancelPending();
    if (op < 0 || !this.foreground || this.pos !== at || this.inTest) {
      return;
    }
    if (op === OperateIntention.SLIDE_FORWARD) {
      this.turn(1);
    } else {
      this.activate();
    }
  }

  private note(op: number, viaControl: boolean): void {
    this.lastDispatch = Date.now();
    this.lastDirection = op;
    this.previousTap = 0;
    if (op === OperateIntention.SLIDE_FORWARD) {
      this.slideCount++;
      this.recent = viaControl ? '控件翻页' : '收到划一划';
    } else {
      this.tapCount++;
      this.recent = viaControl ? '控件点击' : '收到敲一敲';
    }
  }

  private resolveSmart(intent: number): GestureHandlingResolution {
    const now = Date.now();
    this.lastDirect = now;
    if (intent === this.lastDirection && now - this.lastDispatch < 230) {
      return this.handled();
    }
    if (this.pending >= 0) {
      this.completePending();
    }
    this.note(intent, false);
    if (this.inTest) {
      return this.handled();
    }
    const paging = intent === OperateIntention.SLIDE_FORWARD;
    if (paging && this.pos === this.cards.length - 1) {
      this.turn(1);
      return this.handled();
    }
    this.pending = intent;
    this.pendingAt = this.pos;
    try {
      const node = this.getUIContext().getFrameNodeById(paging ? 'wrist_pages' : this.buttonId());
      if (node) {
        const reply = new GestureHandlingResolution(true);
        if (paging) {
          reply.selectedProposal = new PageSwitchActionProposal(node, 1);
        } else {
          reply.selectedProposal = new ClickActionProposal(node);
        }
        // 若这次系统只建立选中态，不会有点击回调。已确认收到的手势只补执行一次。
        this.ackTimer = setTimeout(() => this.completePending(), paging ? 310 : 145);
        return reply;
      }
    } catch {
      console.warn('Gesture target is being laid out');
    }
    this.completePending();
    return this.handled();
  }

  private clickControl(): void {
    if (this.pending === OperateIntention.TAP) {
      this.completePending();
      return;
    }
    const now = Date.now();
    if (!this.foreground || this.fingerDown || now - this.lastSurface < 320 ||
      now - this.lastDirect < 480 || now - this.lastDispatch < 260) {
      return;
    }
    this.note(OperateIntention.TAP, true);
    if (!this.inTest) {
      this.activate();
    }
  }

  private nativePage(k: number): void {
    if (!this.foreground || this.inTest || k < 0 ||
      k >= this.cards.length || k === this.pos) {
      return;
    }
    if (this.pending === OperateIntention.SLIDE_FORWARD && k === this.pos + 1) {
      this.completePending();
      return;
    }
    const now = Date.now();
    const touch = this.fingerDown || now - this.lastSurface < 350;
    if (!touch && (now - this.lastDirect < 380 || now - this.lastProgramPage < 240)) {
      return;
    }
    if (!touch) {
      this.note(OperateIntention.SLIDE_FORWARD, true);
    }
    this.cancelPending();
    this.reset();
    this.pos = k;
    this.savedPos = k;
    this.scheduleSelection();
  }

  private onStageFocus(): void {
    if (this.foreground) {
      this.armRound = 0;
      this.requestArm(75, true);
    }
  }

  private requestArm(delay: number, renew: boolean = false): void {
    if (!this.foreground) {
      return;
    }
    clearTimeout(this.armTask);
    this.armTask = setTimeout(() => {
      this.armTask = -1;
      if (!this.foreground) {
        return;
      }
      if (renew && this.registered && this.air) {
        try {
          this.air.unregisterMonitor(this.monitor);
          this.registered = false;
        } catch {
          // 注册相同回调是幂等的，已失效的窗口实例也可以重取。
          this.registered = false;
        }
      }
      this.arm();
    }, delay);
  }

  private selectPrimary(): void {
    if (!this.air || !this.foreground || !this.mounted) {
      return;
    }
    try {
      const node = this.getUIContext().getFrameNodeById(this.buttonId());
      if (!node) {
        this.airStatus = '等待焦点';
        this.retryAir();
        return;
      }
      this.air.requestSelected(this.buttonId());
      this.airStatus = this.registered ? '监听已注册' : '仅控件接收';
      if (this.registered) {
        this.armRound = 0;
      }
    } catch {
      this.airStatus = '选中请求失败';
      this.retryAir();
    }
  }

  private scheduleSelection(): void {
    if (!this.foreground || !this.mounted) {
      return;
    }
    clearTimeout(this.selectionTask);
    this.selectionTask = setTimeout(() => {
      this.selectionTask = -1;
      this.selectPrimary();
    }, 65);
  }

  private retryAir(): void {
    if (this.foreground && this.armRound < 3) {
      this.armRound++;
      this.requestArm(this.armRound * 300);
    }
  }

  private arm(): void {
    if (!this.foreground) {
      return;
    }
    try {
      if (!this.air) {
        this.air = this.getUIContext().getSmartGestureController();
      }
      this.air.enableSmartTapAndSlideGestures(true);
      if (!this.registered) {
        this.air.registerMonitor(this.monitor);
        this.registered = true;
      }
      this.airStatus = '监听已注册';
    } catch {
      this.airStatus = this.air ? '注册未完成' : '接口不可用';
      console.warn('WristPet: smart gesture setup failed');
      this.retryAir();
    }
    this.scheduleSelection();
  }

  private stopAir(): void {
    this.foreground = false;
    this.cancelPending();
    clearTimeout(this.warmTimer);
    this.warmTimer = -1;
    clearTimeout(this.armTask);
    clearTimeout(this.selectionTask);
    this.armTask = -1;
    this.selectionTask = -1;
    this.armRound = 0;
    this.lastDirection = -1;
    this.lastDirect = -1000;
    this.lastSurface = -1000;
    const control = this.air;
    this.air = undefined;
    if (control) {
      if (this.registered) {
        try {
          control.unregisterMonitor(this.monitor);
        } catch {
          console.warn('WristPet: monitor unavailable when hiding');
        }
      }
      try {
        control.clearSelected();
      } catch {
        console.warn('WristPet: selection already cleared');
      }
      try {
        control.enableSmartTapAndSlideGestures(false);
      } catch {
        console.warn('WristPet: controller already detached');
      }
    }
    this.registered = false;
  }

  private screenReady(): void {
    this.mounted = true;
    if (this.foreground) {
      this.requestArm(35);
      this.warm();
    }
  }

  private restartTest(): void {
    this.tapCount = 0;
    this.slideCount = 0;
    this.recent = '等待划动或敲击';
    this.stopAir();
    this.foreground = true;
    this.requestArm(60);
    this.warm();
  }

  private openTest(): void {
    this.cancelPending();
    this.reset();
    this.inTest = true;
    this.requestArm(30);
  }


  aboutToAppear(): void {
    this.pos = this.savedPos >= 0 && this.savedPos < this.cards.length ? this.savedPos : 0;
    this.foreground = true;
    this.arm();
  }

  onPageShow(): void {
    this.visiblePage = true;
    this.foreground = true;
    if (!this.registered) {
      this.arm();
    } else {
      this.scheduleSelection();
    }
    this.warm();
    const host = this.getUIContext().getHostContext();
    if (host) {
      this.voice.open(host.resourceManager);
    }
  }

  private suspend(): void {
    this.visiblePage = false;
    this.stopTouch();
    this.stopAir();
    this.reset();
    this.voice.close();
  }

  onPageHide(): void {
    this.suspend();
  }

  aboutToDisappear(): void {
    this.mounted = false;
    this.suspend();
  }

  private reset(): void {
    this.cancelPending();
    clearTimeout(this.swipeTask);
    this.voice.stop();
    clearTimeout(this.finishTask);
    clearTimeout(this.messageTask);
    this.action = 0;
    this.message = '';
    this.previousTap = 0;
    this.usePoster = false;
    this.burst = 0;
  }

  private activate(): void {
    if (!this.foreground || this.inTest) {
      return;
    }
    const i = this.pos;
    const choices = this.cards[i].clips;
    const n = 1 + (this.next[i] % (choices.length - 1));
    this.next[i] = n;
    const clip = choices[n];
    this.action = n;
    this.usePoster = false;
    this.voice.pulse(16);
    if (this.soundOn) {
      this.voice.play(clip.sound);
    }
    clearTimeout(this.finishTask);
    this.finishTask = setTimeout(() => {
      this.action = 0;
      this.usePoster = false;
      this.voice.stop();
    }, clip.ms + 50);
    this.burst = 1;
    this.getUIContext().animateTo({ duration: 850, curve: Curve.EaseOut }, () => {
      this.burst = 0;
    });
  }

  private changeSound(): void {
    this.soundOn = !this.soundOn;
    if (this.soundOn && this.action > 0) {
      this.voice.play(this.cards[this.pos].clips[this.action].sound);
    } else {
      this.voice.stop();
    }
    this.voice.pulse(22);
    this.message = this.soundOn ? '声音已开启' : '已静音';
    clearTimeout(this.messageTask);
    this.messageTask = setTimeout(() => { this.message = ''; }, 1150);
  }

  private turn(d: number): void {
    if (this.inTest || !this.foreground) {
      return;
    }
    this.reset();
    this.lastProgramPage = Date.now();
    this.pos = (this.cards.length + this.pos + d) % this.cards.length;
    this.savedPos = this.pos;
    this.scheduleSelection();
  }

  private stepBack(): boolean {
    if (this.inTest) {
      this.inTest = false;
      this.scheduleSelection();
      return true;
    }
    if (this.action > 0) {
      this.reset();
      return true;
    }
    return false;
  }

  onBackPress(): boolean {
    return this.stepBack();
  }

  private crown(e: CrownEvent): void {
    e.stopPropagation();
    if (this.inTest) {
      return;
    }
    const now = Date.now();
    this.lastSurface = now;
    if (now - this.lastCrown > 350 || this.amount * e.degree < 0) {
      this.amount = 0;
    }
    this.lastCrown = now;
    this.amount += e.degree;
    if (Math.abs(this.amount) >= 14 && now - this.lastTurn > 125) {
      this.turn(this.amount > 0 ? 1 : -1);
      this.lastTurn = now;
      this.amount = 0;
    }
  }

  private stopTouch(): void {
    clearTimeout(this.pressTimer);
    this.fingerDown = false;
    this.previousTap = 0;
  }

  private touch(e: TouchEvent): void {
    this.lastSurface = Date.now();
    if (e.type === TouchType.Cancel || e.touches.length > 1 || e.changedTouches.length === 0) {
      this.stopTouch();
      return;
    }
    const point = e.changedTouches[0];
    if (e.type === TouchType.Down) {
      clearTimeout(this.swipeTask);
      this.fingerDown = true;
      this.anchorX = point.x;
      this.anchorY = point.y;
      this.anchorPage = this.pos;
      this.held = false;
      this.moved = false;
      clearTimeout(this.pressTimer);
      this.pressTimer = setTimeout(() => {
        if (this.fingerDown && !this.moved && this.foreground) {
          this.held = true;
          if (this.inTest) {
            this.restartTest();
          } else if (this.anchorY < this.side * 0.225) {
            this.openTest();
          } else {
            this.changeSound();
          }
        }
      }, 540);
      return;
    }
    if (!this.fingerDown) {
      return;
    }
    const dx = (point.x - this.anchorX) / this.side;
    const dy = (point.y - this.anchorY) / this.side;
    if (Math.max(Math.abs(dx), Math.abs(dy)) > 0.045) {
      clearTimeout(this.pressTimer);
      this.moved = true;
    }
    if (e.type !== TouchType.Up) {
      return;
    }
    clearTimeout(this.pressTimer);
    this.fingerDown = false;
    if (this.held || this.anchorPage !== this.pos) {
      return;
    }
    if (this.inTest) {
      if (!this.moved) {
        this.stepBack();
      }
      return;
    }
    if (this.moved) {
      this.previousTap = 0;
      if (Math.abs(dx) >= Math.abs(dy)) {
        if (Math.abs(dx) >= 0.16) {
          const step: number = dx < 0 ? 1 : -1;
          const from: number = this.pos;
          if (from + step < 0 || from + step >= this.cards.length) {
            this.turn(step);
          } else {
            // Swiper 会回弹未过半屏的慢划。先等原生翻页回调，已换页时 reset 会取消这里的补偿。
            this.swipeTask = setTimeout(() => {
              if (this.foreground && !this.inTest && this.pos === from && !this.fingerDown) {
                this.turn(step);
              }
            }, 225);
          }
        }
      } else if (Math.abs(dy) >= 0.12) {
        this.turn(dy < 0 ? 1 : -1);
      }
      return;
    }
    const now = Date.now();
    if (this.previousTap === 0 || now - this.previousTap > 260) {
      this.previousTap = now;
      this.activate();
    }
  }

  @Builder
  face(k: number) {
    Stack() {
      Image($rawfile('sky_' + k + '.svg')).objectFit(ImageFit.Cover)
        .width('100%').height('100%').draggable(false)
      if (this.visiblePage && this.pos === k && !this.usePoster) {
        Image($rawfile('pets/' + this.cards[k].clips[this.action].file + '.webp'))
          .objectFit(ImageFit.Contain).width(this.side * 0.70).height(this.side * 0.645)
          .translate({ y: this.side * -0.019 }).draggable(false)
          .onError(() => {
            if (this.pos === k && this.visiblePage) {
              this.usePoster = true;
            }
          })
      } else {
        Image($rawfile('pets/still_' + k + '.webp'))
          .objectFit(ImageFit.Contain).width(this.side * 0.70).height(this.side * 0.645)
          .translate({ y: this.side * -0.019 }).draggable(false)
      }
      Row({ space: this.side * 0.022 }) {
        Text('✦').fontSize(this.side * 0.045).fontColor(this.cards[k].accent)
        Text(this.cards[k].name).fontSize(this.side * 0.065).fontWeight(FontWeight.Bold)
          .fontColor('#FFF9F0').maxFontScale(1)
        Text('✦').fontSize(this.side * 0.045).fontColor(this.cards[k].accent)
      }
      .translate({ y: -this.side * 0.368 })
      if (this.pos === k && this.action > 0) {
        Text('♥').fontSize(this.side * 0.098).fontColor('#FF87AE')
          .translate({ x: this.side * 0.265, y: this.side * (0.21 * this.burst - 0.30) })
          .opacity(this.burst)
        Text('✦').fontSize(this.side * 0.082).fontColor('#FFE590')
          .translate({ x: -this.side * 0.30, y: this.side * (0.19 * this.burst - 0.16) })
          .opacity(this.burst)
      }
      Row({ space: this.side * 0.012 }) {
        if (!this.soundOn) {
          Image($rawfile('quiet.svg')).width(this.side * 0.061).height(this.side * 0.061).draggable(false)
        }
        Text(this.pos === k && this.action > 0 ? this.cards[k].clips[this.action].label : '敲一敲')
          .maxFontScale(1).fontSize(this.side * 0.054).fontWeight(FontWeight.Medium)
          .fontColor(this.cards[k].accent).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          .constraintSize({ maxWidth: this.side * 0.55 })
      }
      .translate({ y: this.side * 0.346 })
      Row({ space: this.side * 0.014 }) {
        ForEach(this.slots, (n: number) => {
          Row()
            .width(this.side * (n === k ? 0.048 : 0.014)).height(this.side * 0.014)
            .borderRadius(this.side * 0.009).backgroundColor(n === k ? this.cards[k].accent : '#687186')
        }, (n: number) => n.toString())
      }.translate({ y: this.side * 0.412 })
    }
    .width('100%').height('100%').hitTestBehavior(HitTestMode.None)
  }

  @Builder
  testPanel() {
    Column({ space: this.side * 0.031 }) {
      Text('手势检测  1.0.0')
        .fontColor('#FFE3AB').fontWeight(FontWeight.Bold).fontSize(this.side * 0.064).maxFontScale(1)
      Text(this.airStatus)
        .fontColor('#AACADA').fontSize(this.side * 0.055).maxFontScale(1)
      Row({ space: this.side * 0.073 }) {
        Column() {
          Text('划一划').fontSize(this.side * 0.065).maxFontScale(1).fontColor('#DFE7EE')
          Text(this.slideCount.toString())
            .fontSize(this.side * 0.114).fontWeight(FontWeight.Bold).maxFontScale(1).fontColor('#77DFFF')
        }
        Column() {
          Text('敲一敲').fontSize(this.side * 0.065).maxFontScale(1).fontColor('#DFE7EE')
          Text(this.tapCount.toString())
            .fontSize(this.side * 0.114).fontWeight(FontWeight.Bold).maxFontScale(1).fontColor('#77DFFF')
        }
      }
      Text(this.recent)
        .fontWeight(FontWeight.Medium).fontSize(this.side * 0.059).fontColor('#E8F2FC').maxFontScale(1)
      Text('轻点返回 · 长按重试')
        .fontColor('#ADBDCD').fontSize(this.side * 0.051).maxFontScale(1)
    }
    .justifyContent(FlexAlign.Center).width('100%').height('100%').backgroundColor('#080D15')
  }

  @Builder
  cardButton(k: number) {
    Button({ type: ButtonType.Normal, stateEffect: false }) {
      this.face(k)
    }
    .width('100%').height('100%').padding(0).borderRadius(this.side / 2)
    .clip(true).backgroundColor('#090C18')
    .id('wrist_card_' + k.toString())
    .focusable(k === this.pos)
    .smartGestureShortcut({ action: GestureShortcut.PRIMARY, enabled: k === this.pos, selectable: true })
    .onClick(() => {
      if (k === this.pos) {
        this.clickControl();
      }
    })
    .accessibilityText(this.cards[k].name + '，划一划换灵宠，敲一敲互动，长按切换声音。')
  }

  @Builder
  paged() {
    Swiper() {
      LazyForEach(this.pageSource, (k: number) => {
        this.cardButton(k)
      }, (k: number) => k.toString())
    }
    .id('wrist_pages')
    .width('100%').height('100%')
    .index(this.pos).loop(false).indicator(false).autoPlay(false)
    .cachedCount(1).duration(175).vertical(false)
    .smartGestureShortcut({ enabled: true, selectable: false, action: GestureShortcut.PRIMARY })
    .onChange((k: number) => {
      this.nativePage(k);
    })
  }

  build() {
    Stack() {
      if (this.inTest) {
        Button({ type: ButtonType.Normal, stateEffect: false }) {
          Stack() {
            if (this.inTest) {
              this.testPanel()
            }
          }.width('100%').height('100%')
        }
        .id('wrist_panel')
        .width('100%').height('100%').padding(0).borderRadius(this.side / 2)
        .backgroundColor('#090C18').clip(true)
        .smartGestureShortcut({ action: GestureShortcut.PRIMARY, enabled: true, selectable: true })
        .onClick(() => this.clickControl())
      } else {
        this.paged()
      }
      if (this.message.length > 0) {
        Text(this.message).fontColor('#FFFFFF').fontSize(this.side * 0.063).maxFontScale(1)
          .fontWeight(FontWeight.Medium).textAlign(TextAlign.Center).height(this.side * 0.124)
          .width(this.side * 0.48).borderRadius(this.side * 0.07).backgroundColor('#E609111D')
          .translate({ y: this.side * 0.302 }).hitTestBehavior(HitTestMode.None)
      }
    }
    .width('100%').height('100%')
    .backgroundColor('#090C18').clip(true).borderRadius(this.side / 2)
    .id('wrist_root')
    .focusable(true).focusOnTouch(true).defaultFocus(true)
    .onAppear(() => this.screenReady())
    .onVisibleAreaChange([0.5], (visible: boolean, ratio: number) => {
      if (visible && ratio >= 0.5) {
        this.screenReady();
      }
    })
    .onAreaChange((_old: Area, area: Area) => {
      const d = Math.min(Number(area.width), Number(area.height));
      if (d > 0 && this.side !== d) {
        this.side = d;
      }
    })
    .onDigitalCrown((event: CrownEvent) => {
      this.crown(event);
    })
    .onTouch((event: TouchEvent) => {
      this.touch(event);
    })
  }
}


