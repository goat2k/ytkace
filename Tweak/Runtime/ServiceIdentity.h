#import <Foundation/Foundation.h>

// Keep the existing service identity when upgrading from a defaults-based build.
FOUNDATION_EXPORT NSString *YTKACEServiceIdentity(NSString *key, NSString *(^generate)(void));
