#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// YES when this macOS has the menu bar allowlist classes with the selectors we call.
BOOL BHRestrictionIsAvailable(void);

/// Asks macOS to show only these Apple items and these apps in the menu bar.
/// The completion runs on the main queue with a handle to keep, or an error.
/// macOS lifts the restriction when the handle is invalidated or this process exits.
void BHRestrictionActivate(NSArray<NSNumber *> *systemItems,
                           NSArray<NSString *> *bundleIdentifiers,
                           void (^completion)(id _Nullable handle, NSError *_Nullable error));

void BHRestrictionInvalidate(id handle);

NS_ASSUME_NONNULL_END
