#import "ServiceIdentity.h"
#import <Security/Security.h>

NSString *YTKACEServiceIdentity(NSString *key, NSString *(^generate)(void)) {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    @synchronized (defaults) {
        NSString *install = [defaults stringForKey:@"YTKACE.KeychainNamespace"];
        if (!install.length) {
            install = NSUUID.UUID.UUIDString;
            [defaults setObject:install forKey:@"YTKACE.KeychainNamespace"];
        }
        NSDictionary *query = @{
            (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
            (__bridge id)kSecAttrService: [@"YTKACE." stringByAppendingString:install],
            (__bridge id)kSecAttrAccount: key,
        };
        NSMutableDictionary *lookup = [query mutableCopy];
        lookup[(__bridge id)kSecReturnData] = @YES;
        CFTypeRef result = NULL;
        OSStatus status = SecItemCopyMatching((__bridge CFDictionaryRef)lookup, &result);
        if (status == errSecSuccess) {
            NSString *identity = [[NSString alloc] initWithData:CFBridgingRelease(result)
                encoding:NSUTF8StringEncoding];
            if (identity.length) [defaults removeObjectForKey:key];
            return identity;
        }
        if (status != errSecItemNotFound) return nil;
        NSString *identity = [defaults stringForKey:key];
        if (!identity.length) identity = generate();
        NSMutableDictionary *item = [query mutableCopy];
        item[(__bridge id)kSecValueData] = [identity dataUsingEncoding:NSUTF8StringEncoding];
        item[(__bridge id)kSecAttrAccessible] = (__bridge id)kSecAttrAccessibleWhenUnlockedThisDeviceOnly;
        if (SecItemAdd((__bridge CFDictionaryRef)item, NULL) != errSecSuccess) return nil;
        [defaults removeObjectForKey:key];
        return identity;
    }
}
