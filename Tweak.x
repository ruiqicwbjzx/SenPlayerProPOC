/**
 * SenPlayer Pro — 通杀版 v2 by xwzios
 *
 * 纯 Logos/Theos 越狱写法
 *
 * 方案:
 *   1. %hookf Hook CFPreferences C 函数 (最底层, @AppStorage 必经之路)
 *   2. %hook  Hook NSUserDefaults ObjC 方法 (双保险)
 *   3. 定时器强制写入
 *   4. 全部模式匹配, 不依赖偏移地址, 无视版本更新
 */

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <CoreFoundation/CoreFoundation.h>

// ============================================================
// MARK: - 智能 Key 匹配
// ============================================================

// 真正的 UserDefaults key (通过 IDA 逆向 AppStorage.init 调用确认)
static NSSet *kProBoolExactKeys = nil;

static inline BOOL isProBoolKey(NSString *key) {
    if (!key) return NO;
    return [kProBoolExactKeys containsObject:key];
}

static inline BOOL isProBoolKeyCF(CFStringRef key) {
    if (!key) return NO;
    return isProBoolKey((__bridge NSString *)key);
}

// ============================================================
// MARK: - 核心: %hookf Hook CFPreferences C 函数
// ============================================================

// --- CFPreferencesCopyAppValue ---
%hookf(CFPropertyListRef, CFPreferencesCopyAppValue, CFStringRef key, CFStringRef applicationID) {
    if (isProBoolKeyCF(key)) {
        return kCFBooleanTrue;
    }
    // Pro 日期 key = "formalProDate"
    if (key && CFStringCompare(key, CFSTR("formalProDate"), 0) == kCFCompareEqualTo) {
        CFPropertyListRef orig = %orig;
        if (!orig) {
            return (__bridge_retained CFPropertyListRef)[NSDate date];
        }
        return orig;
    }
    // Pro ID key = "ProId"
    if (key && CFStringCompare(key, CFSTR("ProId"), 0) == kCFCompareEqualTo) {
        CFPropertyListRef orig = %orig;
        if (!orig) {
            return (__bridge_retained CFPropertyListRef)@"com.wuziqi.SenPlayer.LifeTimePro";
        }
        return orig;
    }
    return %orig;
}

// --- CFPreferencesGetAppBooleanValue ---
%hookf(Boolean, CFPreferencesGetAppBooleanValue, CFStringRef key, CFStringRef applicationID, Boolean *keyExistsAndHasValidFormat) {
    if (isProBoolKeyCF(key)) {
        if (keyExistsAndHasValidFormat) *keyExistsAndHasValidFormat = true;
        return true;
    }
    return %orig;
}

// --- CFPreferencesGetAppIntegerValue ---
%hookf(CFIndex, CFPreferencesGetAppIntegerValue, CFStringRef key, CFStringRef applicationID, Boolean *keyExistsAndHasValidFormat) {
    if (isProBoolKeyCF(key)) {
        if (keyExistsAndHasValidFormat) *keyExistsAndHasValidFormat = true;
        return 1;
    }
    return %orig;
}

// --- CFPreferencesCopyValue ---
%hookf(CFPropertyListRef, CFPreferencesCopyValue, CFStringRef key, CFStringRef applicationID, CFStringRef userName, CFStringRef hostName) {
    if (isProBoolKeyCF(key)) {
        return kCFBooleanTrue;
    }
    return %orig;
}

// --- CFPreferencesSetAppValue (阻止写 false) ---
%hookf(void, CFPreferencesSetAppValue, CFStringRef key, CFPropertyListRef value, CFStringRef applicationID) {
    if (isProBoolKeyCF(key)) {
        // 如果试图写入 false/nil, 强制写 true
        if (!value || value == kCFBooleanFalse) {
            %orig(key, kCFBooleanTrue, applicationID);
            return;
        }
        if (CFGetTypeID(value) == CFNumberGetTypeID()) {
            int intVal = 0;
            CFNumberGetValue((CFNumberRef)value, kCFNumberIntType, &intVal);
            if (intVal == 0) {
                %orig(key, kCFBooleanTrue, applicationID);
                return;
            }
        }
    }
    %orig;
}

// ============================================================
// MARK: - 双保险: Hook NSUserDefaults ObjC 方法
// ============================================================

%hook NSUserDefaults

- (id)objectForKey:(NSString *)key {
    if (isProBoolKey(key)) return @YES;
    return %orig;
}

- (BOOL)boolForKey:(NSString *)key {
    if (isProBoolKey(key)) return YES;
    return %orig;
}

- (NSInteger)integerForKey:(NSString *)key {
    if (isProBoolKey(key)) return 1;
    return %orig;
}

- (void)setObject:(id)value forKey:(NSString *)key {
    if (isProBoolKey(key)) {
        if (!value || ([value isKindOfClass:[NSNumber class]] && ![value boolValue])) {
            %orig(@YES, key);
            return;
        }
    }
    %orig;
}

- (void)setBool:(BOOL)value forKey:(NSString *)key {
    if (isProBoolKey(key) && !value) {
        %orig(YES, key);
        return;
    }
    %orig;
}

- (void)removeObjectForKey:(NSString *)key {
    if (isProBoolKey(key)) return;
    %orig;
}

%end

// ============================================================
// MARK: - 定时器兜底
// ============================================================

static void forceWriteProDefaults(void) {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    for (NSString *k in @[@"sup", @"upp", @"iop", @"tvp", @"map", @"hasPro"]) {
        [defaults setBool:YES forKey:k];
    }
    if (![defaults objectForKey:@"formalProDate"]) {
        [defaults setObject:[NSDate date] forKey:@"formalProDate"];
    }
    if (![defaults stringForKey:@"ProId"]) {
        [defaults setObject:@"com.wuziqi.SenPlayer.LifeTimePro" forKey:@"ProId"];
    }
    [defaults synchronize];
}

static void startProTimer(void) {
    dispatch_source_t timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    dispatch_source_set_timer(timer, dispatch_time(DISPATCH_TIME_NOW, 1 * NSEC_PER_SEC), 5 * NSEC_PER_SEC, 1 * NSEC_PER_SEC);
    dispatch_source_set_event_handler(timer, ^{
        forceWriteProDefaults();
    });
    dispatch_resume(timer);
}

// ============================================================
// MARK: - 本地化文字
// ============================================================

%hook NSBundle
- (NSString *)localizedStringForKey:(NSString *)key value:(NSString *)value table:(NSString *)tableName {
    if ([key isEqualToString:@"proVersion"])          return @"SENPLAYER PRO\n— by xwzios";
    if ([key isEqualToString:@"purchasedProVersion"]) return @"xwzios 已解锁";
    return %orig;
}
%end

// ============================================================
// MARK: - 弹窗
// ============================================================

static BOOL hasShownAlert = NO;

static void showCreditAlert(void) {
    if (hasShownAlert) return;
    hasShownAlert = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIWindow *keyWindow = nil;
        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if (scene.activationState == UISceneActivationStateForegroundActive &&
                [scene isKindOfClass:[UIWindowScene class]]) {
                for (UIWindow *w in ((UIWindowScene *)scene).windows) {
                    if (w.isKeyWindow) { keyWindow = w; break; }
                }
                if (keyWindow) break;
            }
        }
        if (!keyWindow) { hasShownAlert = NO; return; }
        UIViewController *vc = keyWindow.rootViewController;
        while (vc.presentedViewController) vc = vc.presentedViewController;
        if (!vc) { hasShownAlert = NO; return; }

        UIAlertController *alert = [UIAlertController
            alertControllerWithTitle:@"SenPlayer Pro 已激活"
            message:@"由 xwzios 提供破解\n\n通杀版 v2 · 无视版本更新"
            preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:nil]];
        [vc presentViewController:alert animated:YES completion:nil];
    });
}

static void sceneActivatedCallback(CFNotificationCenterRef center, void *observer,
                                    CFNotificationName name, const void *object,
                                    CFDictionaryRef userInfo) {
    showCreditAlert();
}

// ============================================================
// MARK: - 入口
// ============================================================

%ctor {
    @autoreleasepool {
        NSLog(@"[xwzios] ======================================");
        NSLog(@"[xwzios]  SenPlayer Pro 通杀 v2 — by xwzios");
        NSLog(@"[xwzios] ======================================");

        // 弹窗
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetLocalCenter(), NULL,
            &sceneActivatedCallback,
            CFSTR("UISceneDidActivateNotification"), NULL,
            CFNotificationSuspensionBehaviorDeliverImmediately);

        // 初始化真正的 key 集合 (IDA 逆向确认)
        kProBoolExactKeys = [NSSet setWithArray:@[
            @"sup",      // _proLifeId_Suit_isPro (多平台套装)
            @"upp",      // _proLifeId_Up_isPro   (升级版)
            @"iop",      // _proLifeId_Ios_isPro  (iOS版)
            @"tvp",      // _proLifeId_Tv_isPro   (TV版)
            @"map",      // _proLifeId_Mac_isPro  (Mac版)
            @"hasPro",   // ViewPublish._hasPro   (总Pro标志)
            @"isVIP",    // VIP标志
            @"isVIPEP",  // VIP EP标志
        ]];

        // ★ CFPreferences + NSUserDefaults Hook 由 Logos 自动部署
        NSLog(@"[xwzios] ✅ 全部 %@hookf / %@hook 已由 Logos 自动部署", @"%", @"%");

        // 强制写入 + 定时器
        forceWriteProDefaults();
        startProTimer();

        NSLog(@"[xwzios] ✅ 全部 Hook 部署完成 🎉");
    }
}
