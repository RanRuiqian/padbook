// vdisplay - 给没有任何显示器的 Mac 造一块看不见的“垫底屏幕”
//
// 为什么需要：实测（macOS 15.7）在没有任何显示器时发起随航，系统的 SidecarDisplayAgent 会在
// 1 秒后主动结束会话，日志原文是 "The Sidecar virtual display is the last online display"。
// 也就是苹果不允许随航成为唯一在线的显示器。本程序用系统自带的虚拟显示器接口（CGVirtualDisplay，
// 私有接口，DeskPad、Chromium 等也在用）创建一块虚拟屏幕，让随航不再是“最后一块”。
//
// 规则（2026-11-11 第 3 版）：
//   1. iPad（随航）只要连着，就是主屏：菜单栏、程序坞都在 iPad 上，不管还接了几块别的屏幕。
//   2. 接着真显示器时不需要垫底：虚拟屏立刻撤掉，所以不会有窗口被困在看不见的屏幕上。
//   3. 没有真显示器、随航没连：保留一块虚拟屏（这时它是唯一的屏幕，窗口只能暂时在它上面）。
//   4. 没有真显示器、随航连上：把随航设为主屏；新建一块空的小虚拟屏贴在随航右下角，再撤掉旧虚拟屏。
//      旧屏消失时系统会把它上面的窗口全部搬到主屏（iPad）。
//
// 实测踩过的坑：
//   - 让虚拟屏镜像随航不可行：系统几秒内撤销镜像，还会改掉随航分辨率。
//   - 本进程长时间运行后，自己读到的显示器列表会停在旧状态不再更新（换屏之后必现），
//     导致接回真显示器也不撤虚拟屏、窗口被困。所以显示器状态一律另起一个新进程来读
//     （vdisplay --raw），排列显示器也交给新进程做（--arrange / --arrange-main），
//     常驻进程自己只负责创建、销毁虚拟屏和拦鼠标。
//
// 用法：vdisplay                        常驻运行（由 LaunchAgent com.padbook.vdisplay 启动）
//       vdisplay --list                 列出当前在线的显示器（给人看）
//       vdisplay --raw                  同上，机器可读：id 厂商 型号 x y 宽 高 是否主屏 物理宽度mm
//       vdisplay --arrange S D [O]      随航 S 设为主屏，垫底屏 D 贴右下角，旧垫底屏 O 放更远
//       vdisplay --arrange-main S       随航 S 设为主屏，其余屏幕依次排在它右边
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>

@class CGVirtualDisplay;
@interface CGVirtualDisplayMode : NSObject
- (instancetype)initWithWidth:(NSUInteger)width height:(NSUInteger)height refreshRate:(double)refreshRate;
@end
@interface CGVirtualDisplaySettings : NSObject
@property(retain, nonatomic) NSArray *modes;
@property(nonatomic) unsigned int hiDPI;
@end
@interface CGVirtualDisplayDescriptor : NSObject
@property(retain, nonatomic) NSString *name;
@property(nonatomic) unsigned int maxPixelsHigh;
@property(nonatomic) unsigned int maxPixelsWide;
@property(nonatomic) CGSize sizeInMillimeters;
@property(nonatomic) unsigned int serialNum;
@property(nonatomic) unsigned int productID;
@property(nonatomic) unsigned int vendorID;
@property(copy, nonatomic) void (^terminationHandler)(id, CGVirtualDisplay *);
- (void)setDispatchQueue:(dispatch_queue_t)queue;
@end
@interface CGVirtualDisplay : NSObject
@property(readonly, nonatomic) unsigned int displayID;
- (instancetype)initWithDescriptor:(CGVirtualDisplayDescriptor *)descriptor;
- (BOOL)applySettings:(CGVirtualDisplaySettings *)settings;
@end

#include <mach-o/dyld.h>
#define MY_VENDOR  0x7062u   // 'pb'
#define MY_PRODUCT 0x6473u   // 'ds'
typedef struct { CGDirectDisplayID id; uint32_t v, m; int x, y, w, h, main, mm; } Disp;
static Disp gD[16]; static int gN = 0;       // 最近一次从新进程读到的显示器列表
static CGVirtualDisplay *gDisp = nil;        // 当前的垫底虚拟屏
static CGDirectDisplayID gID = 0;
static unsigned int gSerial = 0;
static BOOL gPending = NO, gBusy = NO, gFenceOn = NO;
static int gSwapTries = 0, gArrTries = 0, gMainTries = 0;
static NSString *gLastState = nil;
static volatile time_t gBeat = 0;            // 主线程心跳：看门狗据此判断主线程是否卡死
// 用“开机后运行时长”计时，睡眠期间不走。实测整机暂停 33 秒后，用墙上时钟的看门狗误判成卡死。
static time_t upSec(void) { return (time_t)(clock_gettime_nsec_np(CLOCK_UPTIME_RAW) / 1000000000ull); }
static dispatch_source_t gTimer, gFence;     // 定时器放全局，避免被 ARC 提前释放
static CGRect gSidecarRect, gDummyRect;      // 给“鼠标拦截”用
static char gSelf[2048];

static void say(NSString *fmt, ...) {
    va_list ap; va_start(ap, fmt);
    NSString *s = [[NSString alloc] initWithFormat:fmt arguments:ap]; va_end(ap);
    NSDateFormatter *f = [NSDateFormatter new]; f.dateFormat = @"yyyy-MM-dd HH:mm:ss";
    printf("%s %s\n", [[f stringFromDate:[NSDate date]] UTF8String], [s UTF8String]); fflush(stdout);
}
// 随航屏幕的厂商/型号是 'aapl'/'iPad'（来自系统日志里的 CGXVirtualDisplayCreate(0x6161706c,0x69506164,…)）
static BOOL dSidecar(const Disp *d) { return d->v == 0x6161706c && d->m == 0x69506164; }
static BOOL dMine(const Disp *d) { return d->v == MY_VENDOR && d->m == MY_PRODUCT; }
// 真显示器：不是随航、不是本程序的虚拟屏、不是系统占位屏（实测占位屏厂商 'unkn'=0x756e6b6e、型号 'virt'=0x76697274）。
// 不要求报告物理尺寸：投影仪和部分电视不报尺寸，若因此被当成“不是真显示器”，虚拟屏会留着，窗口可能被困在上面。
static BOOL dPhysical(const Disp *d) { return !dSidecar(d) && !dMine(d) && !(d->v == 0x756e6b6e && d->m == 0x76697274); }
static NSString *descr(const Disp *d, int n) {
    NSMutableString *s = [NSMutableString string];
    if (n == 0) [s appendString:@"在线显示器: 无"];
    for (int i = 0; i < n; i++)
        [s appendFormat:@"%@[0x%x %@ %dx%d@(%d,%d)%@]", i ? @" " : @"", d[i].id,
            dSidecar(&d[i]) ? @"随航" : (dMine(&d[i]) ? @"垫底" : (dPhysical(&d[i]) ? @"真显示器" : @"占位/其他")),
            d[i].w, d[i].h, d[i].x, d[i].y, d[i].main ? @" 主屏" : @""];
    return s;
}
// ---------- 以下几个函数只在“新进程”里调用（直接读 CoreGraphics，保证是最新状态） ----------
static int readLive(Disp *out) {
    CGDirectDisplayID ids[16]; uint32_t n = 0; CGGetOnlineDisplayList(16, ids, &n);
    for (uint32_t i = 0; i < n; i++) {
        CGRect b = CGDisplayBounds(ids[i]);
        out[i] = (Disp){ ids[i], CGDisplayVendorNumber(ids[i]), CGDisplayModelNumber(ids[i]),
                         (int)b.origin.x, (int)b.origin.y, (int)b.size.width, (int)b.size.height,
                         CGDisplayIsMain(ids[i]) ? 1 : 0, (int)CGDisplayScreenSize(ids[i]).width };
    }
    return (int)n;
}
static int cmdArrange(CGDirectDisplayID s, CGDirectDisplayID d, CGDirectDisplayID o) {
    CGDisplayConfigRef cfg; if (CGBeginDisplayConfiguration(&cfg) != kCGErrorSuccess) return 1;
    CGRect sb = CGDisplayBounds(s);
    CGConfigureDisplayMirrorOfDisplay(cfg, d, kCGNullDirectDisplay);
    CGConfigureDisplayOrigin(cfg, s, 0, 0);
    CGConfigureDisplayOrigin(cfg, d, (int32_t)sb.size.width, (int32_t)sb.size.height - 1);
    if (o) CGConfigureDisplayOrigin(cfg, o, (int32_t)sb.size.width + 640, (int32_t)sb.size.height - 1);
    return (int)CGCompleteDisplayConfiguration(cfg, kCGConfigureForSession);
}
static int cmdArrangeMain(CGDirectDisplayID s) {
    Disp d[16]; int n = readLive(d);
    CGDisplayConfigRef cfg; if (CGBeginDisplayConfiguration(&cfg) != kCGErrorSuccess) return 1;
    int x = (int)CGDisplayBounds(s).size.width;
    CGConfigureDisplayOrigin(cfg, s, 0, 0);
    for (int i = 0; i < n; i++) { if (d[i].id == s) continue; CGConfigureDisplayOrigin(cfg, d[i].id, x, 0); x += d[i].w; }
    return (int)CGCompleteDisplayConfiguration(cfg, kCGConfigureForSession);
}
// ---------- 以下是常驻进程 ----------
static BOOL pollDisplays(void) {          // 另起新进程读显示器列表
    char cmd[2200]; snprintf(cmd, sizeof cmd, "'%s' --raw 2>/dev/null", gSelf);
    FILE *p = popen(cmd, "r"); if (!p) return NO;
    Disp t[16]; int n = 0; char line[256];
    while (n < 16 && fgets(line, sizeof line, p)) {
        Disp d; if (sscanf(line, "%u %u %u %d %d %d %d %d %d", &d.id, &d.v, &d.m, &d.x, &d.y, &d.w, &d.h, &d.main, &d.mm) == 9) t[n++] = d;
    }
    int rc = pclose(p); if (rc != 0) return NO;
    memcpy(gD, t, sizeof t); gN = n; return YES;
}
static void helper(NSString *args) {
    char cmd[2300]; snprintf(cmd, sizeof cmd, "'%s' %s >/dev/null 2>&1", gSelf, [args UTF8String]);
    int rc = system(cmd); say(@"排列显示器（%@）→ 结果 %d", args, rc);
}
static CGVirtualDisplay *createDisplay(void) {
    CGVirtualDisplayDescriptor *desc = [[NSClassFromString(@"CGVirtualDisplayDescriptor") alloc] init];
    if (!desc) { say(@"❌ 系统没有 CGVirtualDisplayDescriptor，无法创建虚拟屏"); return nil; }
    [desc setDispatchQueue:dispatch_get_main_queue()];
    desc.name = @"padbook";
    desc.maxPixelsWide = 1280; desc.maxPixelsHigh = 960;
    desc.sizeInMillimeters = CGSizeMake(160, 120);
    desc.vendorID = MY_VENDOR; desc.productID = MY_PRODUCT; desc.serialNum = ++gSerial;   // 每次换序列号，系统就不会套用旧排列
    desc.terminationHandler = ^(id ctx, CGVirtualDisplay *d) { say(@"一块虚拟屏已结束"); };
    CGVirtualDisplay *disp = [[NSClassFromString(@"CGVirtualDisplay") alloc] initWithDescriptor:desc];
    if (!disp) { say(@"❌ 创建虚拟屏失败"); return nil; }
    CGVirtualDisplaySettings *st = [[NSClassFromString(@"CGVirtualDisplaySettings") alloc] init];
    st.hiDPI = 0;
    st.modes = @[ [[NSClassFromString(@"CGVirtualDisplayMode") alloc] initWithWidth:640 height:480 refreshRate:60] ];
    if (![disp applySettings:st]) { say(@"❌ 应用虚拟屏设置失败"); return nil; }
    say(@"已创建垫底虚拟屏 id=0x%x", disp.displayID);
    return disp;
}
static void evaluate(void);
static void after(double sec, dispatch_block_t b) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(sec * NSEC_PER_SEC)), dispatch_get_main_queue(), b); }
static void evaluate(void) {
    gPending = NO; gBeat = upSec();
    if (gBusy) return;
    if (!pollDisplays()) return;
    NSString *st = descr(gD, gN);
    if (![st isEqualToString:gLastState]) { gLastState = st; say(@"%@", st); }
    const Disp *sidecar = NULL, *mine = NULL; int physical = 0;
    for (int i = 0; i < gN; i++) {
        if (dSidecar(&gD[i])) sidecar = &gD[i];
        else if (dPhysical(&gD[i])) physical++;
        if (gDisp && gD[i].id == gID) mine = &gD[i];
    }
    gFenceOn = (sidecar && mine);
    if (gFenceOn) { gSidecarRect = CGRectMake(sidecar->x, sidecar->y, sidecar->w, sidecar->h); gDummyRect = CGRectMake(mine->x, mine->y, mine->w, mine->h); }

    if (physical > 0) {                 // 有真显示器：不需要垫底，立刻撤掉
        gSwapTries = 0; gArrTries = 0;
        if (gDisp) { say(@"检测到真显示器，撤掉垫底虚拟屏"); gDisp = nil; gID = 0; gFenceOn = NO; after(1.5, ^{ evaluate(); }); return; }
        if (!sidecar || sidecar->main) { gMainTries = 0; return; }
        if (gMainTries >= 3) return;    // iPad 连着但不是主屏：设为主屏
        gMainTries++; helper([NSString stringWithFormat:@"--arrange-main %u", sidecar->id]);
        after(2.0, ^{ evaluate(); }); return;
    }
    gMainTries = 0;
    if (!gDisp) {                       // 没有真显示器：保证有一块垫底屏
        gDisp = createDisplay(); gID = gDisp ? gDisp.displayID : 0; gSwapTries = 0; gArrTries = 0;
        after(1.5, ^{ evaluate(); }); return;
    }
    if (!sidecar) { gSwapTries = 0; gArrTries = 0; return; }
    if (sidecar->main && mine) {        // 随航已是主屏：只需确认垫底屏缩在右下角
        BOOL atCorner = mine->x == sidecar->x + sidecar->w && mine->y >= sidecar->y + sidecar->h - 1;
        if (atCorner) { gArrTries = 0; gSwapTries = 0; return; }
        if (gArrTries >= 3) return;
        gArrTries++; helper([NSString stringWithFormat:@"--arrange %u %u", sidecar->id, gID]);
        after(1.5, ^{ evaluate(); }); return;
    }
    if (gSwapTries >= 3) return;        // 试过 3 次还不行就不折腾了（日志里能看到）
    gSwapTries++; gBusy = YES; gFenceOn = NO;
    say(@"随航已连接但不是主屏：换一块新的垫底屏，把窗口搬到 iPad（第 %d 次）", gSwapTries);
    __block CGVirtualDisplay *old = gDisp; CGDirectDisplayID oldID = gID, sid = sidecar->id;
    CGVirtualDisplay *fresh = createDisplay();
    if (!fresh) { gBusy = NO; return; }
    gDisp = fresh; gID = fresh.displayID;
    after(1.2, ^{
        gBeat = upSec(); helper([NSString stringWithFormat:@"--arrange %u %u %u", sid, gID, oldID]);
        after(0.8, ^{
            old = nil;                  // 旧屏消失 → 系统把它上面的窗口搬到主屏（iPad）
            say(@"已撤掉旧垫底屏 0x%x", oldID);
            after(1.5, ^{               // 旧屏撤掉后系统会重新排一次位置，所以再摆一次
                gBeat = upSec(); helper([NSString stringWithFormat:@"--arrange %u %u", sid, gID]);
                after(1.5, ^{ gBusy = NO; evaluate(); });
            });
        });
    });
}
// 鼠标拦截：垫底屏和随航只在右下角有一个点相连，鼠标仍可能从那里滑进看不见的垫底屏。
// 每 0.2 秒看一眼，进去了就拉回 iPad 画面右下角。读取和移动鼠标位置都不需要额外权限。
static void fenceCursor(void) {
    if (!gFenceOn || gBusy) return;
    CGEventRef e = CGEventCreate(NULL); if (!e) return;
    CGPoint p = CGEventGetLocation(e); CFRelease(e);
    if (!CGRectContainsPoint(gDummyRect, p)) return;
    CGWarpMouseCursorPosition(CGPointMake(gSidecarRect.origin.x + gSidecarRect.size.width - 3, gSidecarRect.origin.y + gSidecarRect.size.height - 3));
}
static void schedule(void) {
    if (gPending) return; gPending = YES;
    after(0.5, ^{ evaluate(); });
}
static void reconfig(CGDirectDisplayID d, CGDisplayChangeSummaryFlags flags, void *ctx) {
    if (flags & kCGDisplayBeginConfigurationFlag) return;
    schedule();
}
int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc > 1 && (strcmp(argv[1], "--list") == 0 || strcmp(argv[1], "--raw") == 0)) {
            Disp d[16]; int n = readLive(d);
            if (strcmp(argv[1], "--list") == 0) { say(@"%@", descr(d, n)); return 0; }
            for (int i = 0; i < n; i++) printf("%u %u %u %d %d %d %d %d %d\n", d[i].id, d[i].v, d[i].m, d[i].x, d[i].y, d[i].w, d[i].h, d[i].main, d[i].mm);
            return 0;
        }
        if (argc > 3 && strcmp(argv[1], "--arrange") == 0)
            return cmdArrange((CGDirectDisplayID)strtoul(argv[2], NULL, 10), (CGDirectDisplayID)strtoul(argv[3], NULL, 10), argc > 4 ? (CGDirectDisplayID)strtoul(argv[4], NULL, 10) : 0) ? 1 : 0;
        if (argc > 2 && strcmp(argv[1], "--arrange-main") == 0)
            return cmdArrangeMain((CGDirectDisplayID)strtoul(argv[2], NULL, 10)) ? 1 : 0;

        uint32_t sz = sizeof gSelf; if (_NSGetExecutablePath(gSelf, &sz) != 0) strlcpy(gSelf, argv[0], sizeof gSelf);
        say(@"vdisplay 启动");
        gBeat = upSec();
        // 看门狗：主线程卡住超过 30 秒就退出，由 launchd 重新拉起；退出时虚拟屏消失，系统会把窗口搬回看得见的屏幕。
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
            for (;;) { sleep(5);
                if (upSec() - gBeat > 30) { printf("主线程超过 30 秒无响应，退出并由系统重启\n"); fflush(stdout); _exit(3); } }
        });
        CGDisplayRegisterReconfigurationCallback(reconfig, NULL);
        evaluate();
        // 每 2 秒复查一次显示器状态
        gTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
        dispatch_source_set_timer(gTimer, dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), 2 * NSEC_PER_SEC, NSEC_PER_SEC / 2);
        dispatch_source_set_event_handler(gTimer, ^{ evaluate(); });
        dispatch_resume(gTimer);
        gFence = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
        dispatch_source_set_timer(gFence, dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), NSEC_PER_SEC / 5, NSEC_PER_SEC / 20);
        dispatch_source_set_event_handler(gFence, ^{ gBeat = upSec(); fenceCursor(); });
        dispatch_resume(gFence);
        CFRunLoopRun();
    }
    return 0;
}
