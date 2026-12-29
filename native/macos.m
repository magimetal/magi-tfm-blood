#import <AppKit/AppKit.h>
#import <ApplicationServices/ApplicationServices.h>
#import <CoreGraphics/CoreGraphics.h>
#import <ServiceManagement/ServiceManagement.h>
#import <dispatch/dispatch.h>

#include <dlfcn.h>
#include <stdatomic.h>
#include <stddef.h>
#include <stdint.h>

// The detector is owned by Blood; only the input packet layout crosses the ABI.
typedef struct Detector Detector;
typedef struct { int32_t id; float x, y; } Contact;
_Static_assert(sizeof(Contact) == 12, "Unexpected Blood contact layout");
extern uint8_t tfm_frame(Detector *, double, const Contact *, size_t);
extern void tfm_reset(Detector *);

// Private trackpad ABI, matching the original Swift app. Load it at runtime so
// the app can still report a useful status if those entry points disappear.
typedef void *MTDeviceRef;
typedef struct {
    int32_t frame;
    double timestamp;
    int32_t id, state, fingerID, handID;
    float x, y, vx, vy;
    float size;
    int32_t reserved;
    float angle, majorAxis, minorAxis;
    float absoluteX, absoluteY, absoluteVX, absoluteVY;
    int32_t reserved2, reserved3;
    float unused;
} MTContact;

_Static_assert(sizeof(MTContact) == 96 && offsetof(MTContact, x) == 32,
               "Unexpected MultitouchSupport contact layout");

enum { MTMakeTouch = 3, MTTouching = 4 };
typedef int (*MTCallback)(MTDeviceRef, MTContact *, int, double, int);
static struct {
    void *library;
    MTDeviceRef (*create)(void);
    void (*release)(MTDeviceRef);
    void (*start)(MTDeviceRef, int);
    void (*stop)(MTDeviceRef);
    void (*registerFrame)(MTDeviceRef, MTCallback);
    void (*unregisterFrame)(MTDeviceRef, MTCallback);
} mt;

static BOOL loadMultitouch(void) {
    if (mt.library) return YES;
    mt.library = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport",
                        RTLD_NOW | RTLD_LOCAL);
    if (!mt.library) return NO;
    mt.create = dlsym(mt.library, "MTDeviceCreateDefault");
    mt.release = dlsym(mt.library, "MTDeviceRelease");
    mt.start = dlsym(mt.library, "MTDeviceStart");
    mt.stop = dlsym(mt.library, "MTDeviceStop");
    mt.registerFrame = dlsym(mt.library, "MTRegisterContactFrameCallback");
    mt.unregisterFrame = dlsym(mt.library, "MTUnregisterContactFrameCallback");
    if (mt.create && mt.release && mt.start && mt.stop && mt.registerFrame && mt.unregisterFrame) {
        return YES;
    }
    dlclose(mt.library);
    mt.library = NULL;
    return NO;
}

static void postMiddleClick(void) {
    // CGEvent uses the global display coordinates needed by CGEventCreateMouseEvent.
    CGEventRef cursor = CGEventCreate(NULL);
    if (!cursor) return;
    CGPoint at = CGEventGetLocation(cursor);
    CFRelease(cursor);

    CGEventRef down = CGEventCreateMouseEvent(NULL, kCGEventOtherMouseDown, at, kCGMouseButtonCenter);
    CGEventRef up = CGEventCreateMouseEvent(NULL, kCGEventOtherMouseUp, at, kCGMouseButtonCenter);
    if (down && up) {
        CGEventSetIntegerValueField(down, kCGMouseEventButtonNumber, kCGMouseButtonCenter);
        CGEventSetIntegerValueField(up, kCGMouseEventButtonNumber, kCGMouseButtonCenter);
        CGEventSetIntegerValueField(down, kCGMouseEventClickState, 1);
        CGEventSetIntegerValueField(up, kCGMouseEventClickState, 1);
        CGEventPost(kCGHIDEventTap, down);
        CGEventPost(kCGHIDEventTap, up);
    }
    if (down) CFRelease(down);
    if (up) CFRelease(up);
}

@interface StatusApp : NSObject <NSApplicationDelegate, NSMenuDelegate> {
    Detector *_detector;
    MTDeviceRef _device;
    NSStatusItem *_item;
    NSMenuItem *_status;
    NSMenuItem *_toggle;
    NSMenuItem *_permission;
    NSMenuItem *_openAtLogin;
    BOOL _wantEnabled;
}
- (instancetype)initWithDetector:(Detector *)detector;
- (void)consumeFrame:(const Contact *)contacts count:(size_t)count time:(double)time;
- (void)stopTracking;
@end

static StatusApp *app;  // Only accessed on the main thread.
static _Atomic(uint64_t) inputEpoch;  // 0 means stopped.
static uint64_t nextEpoch;           // Only advanced on the main thread.
static NSString *const enabledKey = @"ThreeFingerTapEnabled";

typedef struct {
    Contact contacts[4];  // Four is enough to invalidate a three-finger tap.
    size_t count;
} Frame;

static int contactFrame(MTDeviceRef device __unused, MTContact *touches, int count,
                        double time, int index __unused) {
    uint64_t epoch = atomic_load(&inputEpoch);
    if (!epoch || count < 0 || (count > 0 && !touches)) return 0;

    Frame frame = {0};
    for (int i = 0; i < count && frame.count < 4; i++) {
        MTContact *touch = &touches[i];
        if (touch->state == MTMakeTouch || touch->state == MTTouching) {
            frame.contacts[frame.count++] = (Contact){touch->id, touch->x, touch->y};
        }
    }

    // MultitouchSupport calls off-main. Copy the frame before it recycles the
    // buffer; only the main thread touches the Blood state or posts a click.
    dispatch_async(dispatch_get_main_queue(), ^{
        if (epoch == atomic_load(&inputEpoch)) {
            [app consumeFrame:frame.contacts count:frame.count time:time];
        }
    });
    return 0;
}

@implementation StatusApp
- (instancetype)initWithDetector:(Detector *)detector {
    self = [super init];
    if (self) _detector = detector;
    return self;
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification __unused {
    _wantEnabled = [NSUserDefaults.standardUserDefaults boolForKey:enabledKey];
    _item = [NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];

    NSMenu *menu = [[NSMenu alloc] initWithTitle:@"Three-Finger Middle"];
    menu.delegate = self;
    menu.autoenablesItems = NO;

    _status = [menu addItemWithTitle:@"" action:nil keyEquivalent:@""];
    _status.enabled = NO;
    _toggle = [menu addItemWithTitle:@"Three-Finger Tap → Middle Click"
                             action:@selector(toggleTracking:) keyEquivalent:@""];
    _toggle.target = self;
    _permission = [menu addItemWithTitle:@"Grant Accessibility Permission…"
                                 action:@selector(requestPermission:) keyEquivalent:@""];
    _permission.target = self;
    _openAtLogin = [menu addItemWithTitle:@"" action:@selector(toggleOpenAtLogin:) keyEquivalent:@""];
    _openAtLogin.target = self;
    [menu addItem:NSMenuItem.separatorItem];
    NSMenuItem *quit = [menu addItemWithTitle:@"Quit Three-Finger Middle"
                                       action:@selector(terminate:) keyEquivalent:@"q"];
    quit.target = NSApp;
    _item.menu = menu;
    [self refresh];
}

- (void)menuWillOpen:(NSMenu *)menu __unused {
    [self refresh];
}

- (void)toggleTracking:(id)sender __unused {
    _wantEnabled = !_wantEnabled;
    [NSUserDefaults.standardUserDefaults setBool:_wantEnabled forKey:enabledKey];
    [self refresh];
}

- (void)updateOpenAtLogin:(SMAppServiceStatus)status {
    _openAtLogin.state = status == SMAppServiceStatusEnabled ? NSControlStateValueOn : NSControlStateValueOff;
    _openAtLogin.title = status == SMAppServiceStatusRequiresApproval
        ? @"Approve Open at Login in System Settings…" : @"Open at Login";
}

- (void)toggleOpenAtLogin:(id)sender __unused {
    SMAppService *service = SMAppService.mainAppService;
    SMAppServiceStatus status = service.status;
    if (status == SMAppServiceStatusRequiresApproval) {
        [SMAppService openSystemSettingsLoginItems];
        return;
    }

    NSError *error = nil;
    BOOL enable = status != SMAppServiceStatusEnabled;
    BOOL success = enable ? [service registerAndReturnError:&error]
                          : [service unregisterAndReturnError:&error];
    status = service.status;
    [self updateOpenAtLogin:status];
    if (enable && status == SMAppServiceStatusRequiresApproval) {
        [SMAppService openSystemSettingsLoginItems];
    } else if (!success) {
        NSAlert *alert = [[NSAlert alloc] init];
        alert.messageText = @"Couldn’t change Open at Login";
        alert.informativeText = error.localizedDescription;
        [alert runModal];
    }
}

- (void)requestPermission:(id)sender __unused {
    NSDictionary *options = @{(__bridge NSString *)kAXTrustedCheckOptionPrompt: @YES};
    AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)options);
    [self refresh];
}

- (void)refresh {
    BOOL trusted = AXIsProcessTrusted();
    if (_wantEnabled && trusted) {
        [self startTracking];
    } else {
        [self stopTracking];
    }

    _toggle.enabled = trusted || _wantEnabled;
    _toggle.state = _wantEnabled ? NSControlStateValueOn : NSControlStateValueOff;
    _permission.hidden = trusted;
    [self updateOpenAtLogin:SMAppService.mainAppService.status];
    if (!trusted) {
        _status.title = @"Accessibility permission required";
    } else if (_device) {
        _status.title = @"Enabled";
    } else {
        _status.title = _wantEnabled ? @"Trackpad unavailable" : @"Disabled";
    }

    NSString *symbol = _device ? @"hand.tap.fill" : @"hand.tap";
    NSImage *icon = [NSImage imageWithSystemSymbolName:symbol
                            accessibilityDescription:@"Three-Finger Middle"];
    _item.button.image = icon;
    _item.button.title = icon ? @"" : @"3F";
    _item.button.toolTip = [@"Three-Finger Middle — " stringByAppendingString:_status.title];
}

- (void)startTracking {
    if (_device || !loadMultitouch()) return;
    _device = mt.create();
    if (!_device) return;
    tfm_reset(_detector);
    mt.registerFrame(_device, contactFrame);
    atomic_store(&inputEpoch, ++nextEpoch);
    mt.start(_device, 0);
}

- (void)stopTracking {
    if (!_device) return;
    atomic_store(&inputEpoch, 0);
    mt.unregisterFrame(_device, contactFrame);
    mt.stop(_device);
    mt.release(_device);
    _device = NULL;
}

- (void)consumeFrame:(const Contact *)contacts count:(size_t)count time:(double)time {
    if (tfm_frame(_detector, time, contacts, count)) postMiddleClick();
}

- (void)applicationWillTerminate:(NSNotification *)notification __unused {
    [self stopTracking];
}
@end

uint8_t tfm_run(Detector *detector) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
        app = [[StatusApp alloc] initWithDetector:detector];
        NSApp.delegate = app;
        [NSApp run];
        [app stopTracking];
        NSApp.delegate = nil;
        app = nil;
    }
    return 0;
}
