#import "EVAInternal.h"

#include <string.h>

#import <CommonCrypto/CommonHMAC.h>

NSErrorDomain const EVAWebhookErrorDomain = @"org.email-validation.EVAWebhookError";

static NSError *EVAWebhookError(EVAWebhookErrorCode code) {
    NSString *message = @"";
    switch (code) {
    case EVAWebhookErrorMissingHeaders: message = @"Missing webhook headers."; break;
    case EVAWebhookErrorInvalidTimestamp: message = @"Invalid webhook timestamp."; break;
    case EVAWebhookErrorTimestampOutOfTolerance: message = @"Webhook timestamp is outside the allowed tolerance."; break;
    case EVAWebhookErrorMissingSecret: message = @"Missing webhook secret."; break;
    case EVAWebhookErrorInvalidSecret:
        message = @"The webhook secret is not valid (expected whsec_ followed by base64).";
        break;
    case EVAWebhookErrorNoMatchingSignature: message = @"No webhook signature matched."; break;
    case EVAWebhookErrorInvalidBody: message = @"The webhook body is not JSON."; break;
    }
    return [NSError errorWithDomain:EVAWebhookErrorDomain code:code userInfo:@{NSLocalizedDescriptionKey : message}];
}

/// Standard base64 with padding, nothing else (no whitespace); nil when not.
static NSData *EVAStrictBase64(NSString *text) {
    NSUInteger n = text.length;
    if (n == 0 || n % 4 != 0) return nil;
    for (NSUInteger i = 0; i < n; i++) {
        unichar c = [text characterAtIndex:i];
        BOOL alpha = (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '+' || c == '/';
        if (c == '=') {
            // only in the last two places, and nothing but '=' after it
            if (i < n - 2) return nil;
            if (i == n - 2 && [text characterAtIndex:n - 1] != '=') return nil;
        } else if (!alpha) {
            return nil;
        }
    }
    return [[NSData alloc] initWithBase64EncodedString:text options:0];
}

// libc's constant-time compare (macOS 10.12.1+, iOS 10.1+).
static BOOL EVAConstantTimeEqual(NSData *a, NSData *b) {
    return a.length == b.length && timingsafe_bcmp(a.bytes, b.bytes, a.length) == 0;
}

static NSData *EVASecretKey(NSString *secret, NSError **error) {
    if (![secret isKindOfClass:[NSString class]] || secret.length == 0) {
        if (error) *error = EVAWebhookError(EVAWebhookErrorMissingSecret);
        return nil;
    }
    NSString *rest = [secret hasPrefix:@"whsec_"] ? [secret substringFromIndex:6] : secret;
    NSData *key = EVAStrictBase64(rest);
    if (key.length == 0) {
        if (error) *error = EVAWebhookError(EVAWebhookErrorInvalidSecret);
        return nil;
    }
    return key;
}

static NSData *EVAHMAC(NSData *key, NSString *msgId, NSString *timestamp, NSData *payload) {
    NSMutableData *message = [[[NSString stringWithFormat:@"%@.%@.", msgId, timestamp]
        dataUsingEncoding:NSUTF8StringEncoding] mutableCopy];
    [message appendData:payload];
    unsigned char mac[CC_SHA256_DIGEST_LENGTH];
    CCHmac(kCCHmacAlgSHA256, key.bytes, key.length, message.bytes, message.length, mac);
    return [NSData dataWithBytes:mac length:sizeof mac];
}

/// The headers as lower-case name -> all values joined with one space; nil for a value of the wrong type.
static NSDictionary<NSString *, NSString *> *EVAHeaderMap(id headers) {
    if ([headers isKindOfClass:[NSHTTPURLResponse class]]) headers = [(NSHTTPURLResponse *)headers allHeaderFields];
    else if ([headers isKindOfClass:[NSURLRequest class]]) headers = [(NSURLRequest *)headers allHTTPHeaderFields] ?: @{};
    if (![headers isKindOfClass:[NSDictionary class]]) return nil;
    NSMutableDictionary<NSString *, NSMutableArray<NSString *> *> *values = [NSMutableDictionary dictionary];
    __block BOOL bad = NO;
    [(NSDictionary *)headers enumerateKeysAndObjectsUsingBlock:^(id name, id value, BOOL *stop) {
        if (![name isKindOfClass:[NSString class]]) return;
        NSString *lower = [name lowercaseString];
        if (![lower hasPrefix:@"webhook-"]) return;
        NSMutableArray *list = values[lower] ?: (values[lower] = [NSMutableArray array]);
        if ([value isKindOfClass:[NSString class]]) {
            [list addObject:value];
        } else if ([value isKindOfClass:[NSArray class]]) {
            for (id item in value) {
                if (![item isKindOfClass:[NSString class]]) {
                    bad = YES;
                    *stop = YES;
                    return;
                }
                [list addObject:item];
            }
        } else {
            bad = YES;
            *stop = YES;
        }
    }];
    if (bad) return nil;
    NSMutableDictionary *out = [NSMutableDictionary dictionary];
    [values enumerateKeysAndObjectsUsingBlock:^(NSString *name, NSMutableArray *list, BOOL *stop) {
        (void)stop;
        out[name] = [list componentsJoinedByString:@" "];
    }];
    return out;
}

@implementation EVAWebhooks

+ (EVAWebhookEvent *)verifyPayload:(NSData *)payload headers:(id)headers secret:(NSString *)secret error:(NSError **)error {
    return [self verifyPayload:payload headers:headers secret:secret tolerance:EVADefaultWebhookTolerance now:nil error:error];
}

+ (EVAWebhookEvent *)verifyPayloadString:(NSString *)payload
                                 headers:(id)headers
                                  secret:(NSString *)secret
                                   error:(NSError **)error {
    NSData *data = [payload isKindOfClass:[NSString class]] ? [payload dataUsingEncoding:NSUTF8StringEncoding] : nil;
    return [self verifyPayload:data ?: [NSData data] headers:headers secret:secret error:error];
}

+ (EVAWebhookEvent *)verifyPayload:(NSData *)payload
                           headers:(id)headers
                            secret:(NSString *)secret
                         tolerance:(NSTimeInterval)tolerance
                               now:(NSDate *)now
                             error:(NSError **)error {
    NSDictionary<NSString *, NSString *> *map = EVAHeaderMap(headers);
    NSString *msgId = map[@"webhook-id"], *timestamp = map[@"webhook-timestamp"], *signature = map[@"webhook-signature"];
    if (msgId.length == 0 || timestamp.length == 0 || signature.length == 0) {
        if (error) *error = EVAWebhookError(EVAWebhookErrorMissingHeaders);
        return nil;
    }
    BOOL digits = timestamp.length <= 12;
    for (NSUInteger i = 0; digits && i < timestamp.length; i++) {
        unichar c = [timestamp characterAtIndex:i];
        if (c < '0' || c > '9') digits = NO;
    }
    if (!digits) {
        if (error) *error = EVAWebhookError(EVAWebhookErrorInvalidTimestamp);
        return nil;
    }
    double nowSeconds = (now ?: [NSDate date]).timeIntervalSince1970;
    // written so a NaN tolerance (or now) fails the check instead of passing it
    if (!(fabs(nowSeconds - (double)timestamp.longLongValue) <= tolerance)) {
        if (error) *error = EVAWebhookError(EVAWebhookErrorTimestampOutOfTolerance);
        return nil;
    }
    NSData *key = EVASecretKey(secret, error);
    if (!key) return nil;
    // a nil or non-NSData payload is an empty body throughout (HMAC and JSON), so it ends as InvalidBody, never a throw
    NSData *body = [payload isKindOfClass:[NSData class]] ? payload : [NSData data];
    NSData *expected = EVAHMAC(key, msgId, timestamp, body);
    BOOL matched = NO;
    for (NSString *raw in [signature componentsSeparatedByString:@" "]) {
        NSString *entry = [raw hasSuffix:@","] ? [raw substringToIndex:raw.length - 1] : raw;
        NSRange comma = [entry rangeOfString:@","];
        if (comma.location == NSNotFound) continue;
        if (![[entry substringToIndex:comma.location] isEqualToString:@"v1"]) continue;
        NSData *candidate = EVAStrictBase64([entry substringFromIndex:comma.location + 1]);
        if (candidate && EVAConstantTimeEqual(candidate, expected)) matched = YES;
    }
    if (!matched) {
        if (error) *error = EVAWebhookError(EVAWebhookErrorNoMatchingSignature);
        return nil;
    }
    id json = body.length ? [NSJSONSerialization JSONObjectWithData:body options:0 error:NULL] : nil;
    EVAWebhookEvent *event = [json isKindOfClass:[NSDictionary class]] ? [EVAWebhookEvent eva_fromJSON:json] : nil;
    if (!event) {
        if (error) *error = EVAWebhookError(EVAWebhookErrorInvalidBody);
        return nil;
    }
    return event;
}

+ (NSString *)signMessageId:(NSString *)messageId
                  timestamp:(int64_t)timestamp
                    payload:(NSData *)payload
                     secret:(NSString *)secret
                      error:(NSError **)error {
    NSData *key = EVASecretKey(secret, error);
    if (!key) return nil;
    NSData *mac = EVAHMAC(key, messageId, [NSString stringWithFormat:@"%lld", (long long)timestamp], payload);
    return [@"v1," stringByAppendingString:[mac base64EncodedStringWithOptions:0]];
}

@end
