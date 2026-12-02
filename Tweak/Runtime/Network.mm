#import "Network.h"

BOOL YTKACEHTTPSDomain(NSURL *url, NSString *domain) {
    if (!domain.length) return NO;
    NSString *host = url.host.lowercaseString;
    return [url.scheme.lowercaseString isEqualToString:@"https"] &&
        url.user == nil && url.password == nil &&
        (url.port == nil || [url.port isEqual:@443]) &&
        ([host isEqualToString:domain] || [host hasSuffix:[@"." stringByAppendingString:domain]]);
}

NSURLSessionConfiguration *YTKACEPrivateConfiguration(void) {
    NSURLSessionConfiguration *config = NSURLSessionConfiguration.ephemeralSessionConfiguration;
    config.HTTPCookieStorage = nil;
    config.HTTPShouldSetCookies = NO;
    config.URLCredentialStorage = nil;
    config.URLCache = nil;
    return config;
}

@interface YTKACERedirectPolicy : NSObject <NSURLSessionTaskDelegate>
@end

@implementation YTKACERedirectPolicy
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task
    willPerformHTTPRedirection:(NSHTTPURLResponse *)response newRequest:(NSURLRequest *)request
    completionHandler:(void (^)(NSURLRequest *))completionHandler {
    if ([task.originalRequest valueForHTTPHeaderField:@"Authorization"].length) {
        completionHandler(nil);
        return;
    }
    NSURL *origin = task.originalRequest.URL;
    NSURL *target = request.URL;
    BOOL allowed = YTKACEHTTPSDomain(target, origin.host.lowercaseString) &&
        [target.host.lowercaseString isEqualToString:origin.host.lowercaseString];
    if (YTKACEHTTPSDomain(origin, @"googlevideo.com"))
        allowed = YTKACEHTTPSDomain(target, @"googlevideo.com");
    if (YTKACEHTTPSDomain(origin, @"dearrow-thumb.ajay.app") &&
        [task.originalRequest.HTTPMethod isEqualToString:@"GET"] && YTKACEHTTPSDomain(target, @"ytimg.com"))
        allowed = YES;
    completionHandler(allowed ? request : nil);
}
@end

NSURLSession *YTKACEPrivateSession(void) {
    static NSURLSession *session;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        session = [NSURLSession sessionWithConfiguration:YTKACEPrivateConfiguration()
            delegate:[YTKACERedirectPolicy new] delegateQueue:nil];
    });
    return session;
}
