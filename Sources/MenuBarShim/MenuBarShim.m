// Bridge to the private MenuBarClientCore framework (macOS 27).
// Approach adapted from Hidden Bar (HBNativeVisibilityShim.m) and MenuBarHider
// (MenuBarAgentBridge.swift), both MIT licensed. See CREDITS.md.

#import "MenuBarShim.h"
#import <dlfcn.h>
#import <objc/message.h>

static const char *const kFrameworkPath =
    "/System/Library/PrivateFrameworks/MenuBarClientCore.framework/MenuBarClientCore";

static Class ConfigurationClass(void) { return NSClassFromString(@"MBAssessmentModeConfiguration"); }
static Class AssertionClass(void) { return NSClassFromString(@"MBAssessmentModeAssertion"); }
static SEL InitSelector(void) { return NSSelectorFromString(@"initWithAllowedSystemItems:allowedBundleIdentifiers:"); }
static SEL ActivateSelector(void) { return NSSelectorFromString(@"activateWithConfiguration:completionHandler:"); }
static SEL InvalidateSelector(void) { return NSSelectorFromString(@"invalidate"); }

static NSError *ShimError(NSString *reason) {
    return [NSError errorWithDomain:@"Barhush.MenuBarShim" code:1
                           userInfo:@{NSLocalizedDescriptionKey: reason}];
}

BOOL BHRestrictionIsAvailable(void) {
    if (!dlopen(kFrameworkPath, RTLD_NOW | RTLD_LOCAL)) return NO;
    Class configuration = ConfigurationClass(), assertion = AssertionClass();
    return configuration && assertion
        && [configuration instancesRespondToSelector:InitSelector()]
        && [assertion instancesRespondToSelector:ActivateSelector()]
        && [assertion instancesRespondToSelector:InvalidateSelector()];
}

void BHRestrictionActivate(NSArray<NSNumber *> *systemItems,
                           NSArray<NSString *> *bundleIdentifiers,
                           void (^completion)(id, NSError *)) {
    void (^finish)(id, NSError *) = ^(id handle, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{ completion(handle, error); });
    };
    if (!BHRestrictionIsAvailable()) {
        finish(nil, ShimError(@"This version of macOS doesn't offer menu bar hiding."));
        return;
    }
    @try {
        id configuration = ((id (*)(id, SEL, NSArray *, NSArray *))objc_msgSend)(
            [ConfigurationClass() alloc], InitSelector(), [systemItems copy], [bundleIdentifiers copy]);
        id assertion = [[AssertionClass() alloc] init];
        if (!configuration || !assertion) {
            finish(nil, ShimError(@"macOS didn't accept the list of icons to keep."));
            return;
        }
        ((void (*)(id, SEL, id, void (^)(NSError *)))objc_msgSend)(
            assertion, ActivateSelector(), configuration, ^(NSError *error) {
                finish(error ? nil : assertion, error);
            });
    } @catch (NSException *exception) {
        finish(nil, ShimError(exception.reason ?: exception.name));
    }
}

void BHRestrictionInvalidate(id handle) {
    @try {
        if ([handle respondsToSelector:InvalidateSelector()]) {
            ((void (*)(id, SEL))objc_msgSend)(handle, InvalidateSelector());
        }
    } @catch (NSException *exception) {
        NSLog(@"Barhush: invalidate raised %@", exception.reason);
    }
}
