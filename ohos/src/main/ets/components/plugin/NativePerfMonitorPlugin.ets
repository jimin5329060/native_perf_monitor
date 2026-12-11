import {
  Any,
  BasicMessageChannel,
  EventChannel,
  EventSink,
  FlutterPlugin,
  FlutterPluginBinding,
  MethodCall,
  MethodCallHandler,
  MethodChannel,
  MethodResult,
  Reply,
  StreamHandler,
  StringCodec,
} from '@ohos/flutter_ohos';
import { displaySync } from '@kit.ArkGraphics2D';
import { display } from '@kit.ArkUI';

const TAG: string = 'PerfMonitor';

/** 拿不到刷新率时的兜底：按 60Hz 算，16.67ms */
const FALLBACK_BUDGET_NANOS: number = 16_666_667;
/** 判定阈值：实际间隔达到帧预算的 2 倍，等价于“至少掉了一帧” */
const JANK_RATIO: number = 2.0;
/** 间隔超过 500ms 视为中断（切后台、锁屏），不参与判定，与 Android 侧一致 */
const MAX_VALID_GAP_NANOS: number = 500_000_000;

/**
 * 鸿蒙侧帧率监控插件。
 *
 * 与 Android 的 Choreographer、iOS 的 CADisplayLink 对应，鸿蒙使用
 * displaySync（@ohos.graphics.displaySync）来获取每个 vsync 的到达时刻，
 * 用相邻两帧的时间差与帧预算比较，判断是否掉帧。
 *
 * 原生只负责“测量”，不做聚合判断，判定逻辑留给 Dart 侧。
 */
export default class NativePerfMonitorPlugin implements FlutterPlugin, MethodCallHandler, StreamHandler {
  private channel: MethodChannel | null = null;
  private eventChannel: EventChannel | null = null;
  private messageChannel: BasicMessageChannel<string> | null = null;
  /** 事件通道出口，Dart 订阅之后才有值 */
  private eventSink: EventSink | null = null;

  /** displaySync 实例复用一个，onListen/onCancel 只负责 start/stop */
  private sync: displaySync.DisplaySync | null = null;
  /** 上一帧的 vsync 时刻（纳秒） */
  private lastFrameNanos: number = 0;
  private monitoring: boolean = false;
  /** 当前帧预算（纳秒），120Hz → 8.33ms，60Hz → 16.67ms */
  private budgetNanos: number = FALLBACK_BUDGET_NANOS;

  /** 卡顿模拟用：待执行的定时器，切换新一轮时全部清掉 */
  private jankTimers: number[] = [];
  /** 每轮 simulateJank 的代号，旧任务发现代号变了就自行退出 */
  private jankGeneration: number = 0;

  getUniqueClassName(): string {
    return 'NativePerfMonitorPlugin';
  }

  onAttachedToEngine(binding: FlutterPluginBinding): void {
    const messenger = binding.getBinaryMessenger();

    // 通道名必须和 Dart 侧完全一致，否则收不到
    this.channel = new MethodChannel(messenger, 'native_perf_monitor');
    this.channel.setMethodCallHandler(this);

    this.eventChannel = new EventChannel(messenger, 'native_perf_monitor/events');
    this.eventChannel.setStreamHandler(this);

    this.messageChannel = new BasicMessageChannel<string>(
      messenger,
      'native_perf_monitor/messages',
      StringCodec.INSTANCE
    );
    this.messageChannel.setMessageHandler({
      onMessage: (message: string, reply: Reply<string>) => {
        console.info(`${TAG} native got: ${message}`);
        reply.reply(`ohos got:${message}`);
      }
    });
  }

  onDetachedFromEngine(binding: FlutterPluginBinding): void {
    this.stopMonitoring();
    this.stopJank();
    this.eventSink = null;
    this.channel?.setMethodCallHandler(null);
    this.eventChannel?.setStreamHandler(null);
    this.messageChannel?.setMessageHandler(null);
  }

  onMethodCall(call: MethodCall, result: MethodResult): void {
    switch (call.method) {
      case 'simulateJank': {
        const ms: number = (call.argument('ms') as number) ?? 80;
        const times: number = (call.argument('times') as number) ?? 1;
        const intervalMs: number = (call.argument('intervalMs') as number) ?? 300;
        this.startJank(ms, times, intervalMs);
        // 立刻回，不在通道回调里直接阻塞，真正的卡顿在下一轮事件循环里发生
        result.success(`blocked ${ms}ms x ${times}`);
        break;
      }
      case 'nativePush': {
        this.messageChannel?.send('hello from ohos', (reply: string) => {
          console.info(`${TAG} dart replied: ${reply}`);
        });
        result.success(null);
        break;
      }
      default:
        result.notImplemented();
        break;
    }
  }

  // ---------------------------------------------------------------- 事件通道

  onListen(params: Any, events: EventSink): void {
    this.eventSink = events;
    this.startMonitoring();
  }

  onCancel(params: Any): void {
    this.stopMonitoring();
    this.eventSink = null;
  }

  // ---------------------------------------------------------------- 帧监控

  private startMonitoring(): void {
    if (this.monitoring) {
      return;
    }
    this.monitoring = true;
    this.lastFrameNanos = 0;
    this.budgetNanos = this.currentFrameBudgetNanos();

    if (this.sync === null) {
      const instance = displaySync.create();
      const rate: number = this.currentRefreshRate();
      // 跟随屏幕刷新率；expected 传 0 时系统按应用当前帧率走，这里显式对齐屏幕
      const range: ExpectedFrameRateRange = { min: 0, max: rate, expected: rate };
      instance.setExpectedFrameRateRange(range);
      instance.on('frame', (info: displaySync.IntervalInfo) => {
        this.handleFrame(info);
      });
      this.sync = instance;
    }
    this.sync.start();
    console.info(`${TAG} monitoring start, budget=${(this.budgetNanos / 1_000_000).toFixed(2)}ms`);
  }

  private stopMonitoring(): void {
    this.monitoring = false;
    this.lastFrameNanos = 0;
    if (this.sync !== null) {
      this.sync.stop();
    }
  }

  /**
   * 每个 vsync 回调一次。
   * info.timestamp 是这一帧的到达时刻（纳秒），不是回调执行时刻 ——
   * 用当前时间去算会把“回调被推迟”也算进间隔，导致全是误报。
   */
  private handleFrame(info: displaySync.IntervalInfo): void {
    const now: number = info.timestamp;
    if (this.lastFrameNanos !== 0) {
      const gap: number = now - this.lastFrameNanos;
      // 只对连续的、合理范围内的帧做判定
      if (gap > 0 && gap <= MAX_VALID_GAP_NANOS) {
        if (gap >= this.budgetNanos * JANK_RATIO) {
          const gapMs: number = gap / 1_000_000;
          const budgetMs: number = this.budgetNanos / 1_000_000;
          console.info(`${TAG} jank gap=${gapMs.toFixed(1)}ms budget=${budgetMs.toFixed(1)}ms`);
          // 原生只负责测量，不负责聚合判断
          const payload = new Map<string, Object>();
          payload.set('gapMs', gapMs);
          payload.set('budgetMs', budgetMs);
          payload.set('ratio', gap / this.budgetNanos);
          payload.set('ts', Date.now());
          this.eventSink?.success(payload);
        }
      }
    }
    this.lastFrameNanos = now;
  }

  /** 用当前屏幕刷新率换算帧预算：120Hz → 8.33ms，60Hz → 16.67ms */
  private currentFrameBudgetNanos(): number {
    const rate: number = this.currentRefreshRate();
    return rate > 0 ? Math.round(1_000_000_000 / rate) : FALLBACK_BUDGET_NANOS;
  }

  private currentRefreshRate(): number {
    try {
      const info = display.getDefaultDisplaySync();
      const rate: number = info?.refreshRate ?? 0;
      return rate > 0 ? Math.round(rate) : 60;
    } catch (error) {
      console.warn(`${TAG} read refreshRate failed: ${JSON.stringify(error)}`);
      return 60;
    }
  }

  // ---------------------------------------------------------------- 卡顿模拟

  /**
   * 在 UI 线程制造卡顿：每次阻塞 blockMs 毫秒，重复 times 次，两次之间隔 intervalMs。
   *
   * 注意：这里是刻意阻塞 UI 线程（等价于 Android 的 Thread.sleep），
   * 用 setTimeout 延后执行是为了让 onMethodCall 立刻返回，
   * 这样 Dart 侧的 Future 不会一直挂着，卡顿按自然节奏发生。
   */
  private startJank(blockMs: number, times: number, intervalMs: number): void {
    this.stopJank();
    const generation: number = this.jankGeneration;

    const step = (remaining: number): void => {
      // 新一轮点击来了就丢掉旧的
      if (remaining <= 0 || generation !== this.jankGeneration) {
        return;
      }
      this.blockUiThread(blockMs);
      if (remaining > 1) {
        const timer = setTimeout(() => step(remaining - 1), intervalMs);
        this.jankTimers.push(timer);
      }
    };

    const timer = setTimeout(() => step(times), 0);
    this.jankTimers.push(timer);
  }

  /** 空转阻塞 UI 线程，制造真实可观测的卡顿 */
  private blockUiThread(ms: number): void {
    const end: number = Date.now() + ms;
    while (Date.now() < end) {
      // busy wait：鸿蒙没有主线程 sleep 的等价 API，只能空转
    }
  }

  private stopJank(): void {
    this.jankGeneration += 1;
    this.jankTimers.forEach((timer: number) => clearTimeout(timer));
    this.jankTimers = [];
  }
}
