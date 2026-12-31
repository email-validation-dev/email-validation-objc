#import "EVAInternal.h"

#include <math.h>
#include <time.h>

NSErrorDomain const EVAErrorDomain = @"org.email-validation.EVAError";
NSErrorDomain const EVAArgumentErrorDomain = @"org.email-validation.EVAArgumentError";
NSString *const EVAErrorStatusKey = @"EVAErrorStatus";
NSString *const EVAErrorCodeKey = @"EVAErrorCode";
NSString *const EVAErrorRequestIdKey = @"EVAErrorRequestId";
NSString *const EVAErrorRetryAfterKey = @"EVAErrorRetryAfter";

NSTimeInterval EVAMonotonicNow(void) { return (NSTimeInterval)clock_gettime_nsec_np(CLOCK_UPTIME_RAW) / 1e9; }

@implementation EVAError

+ (BOOL)supportsSecureCoding {
    return YES;
}

- (EVAErrorKind)kind {
    return (EVAErrorKind)self.code;
}

- (NSInteger)status {
    return [self.userInfo[EVAErrorStatusKey] integerValue];
}

- (NSString *)errorCode {
    NSString *code = self.userInfo[EVAErrorCodeKey];
    return code ?: @"unexpected_response";
}

- (NSString *)message {
    return self.localizedDescription;
}

- (NSString *)requestId {
    return self.userInfo[EVAErrorRequestIdKey];
}

- (NSNumber *)retryAfter {
    return self.userInfo[EVAErrorRetryAfterKey];
}

+ (NSString *)nameOfKind:(EVAErrorKind)kind {
    switch (kind) {
    case EVAErrorKindUnexpected: return @"EmailValidation";
    case EVAErrorKindInvalidRequest: return @"InvalidRequest";
    case EVAErrorKindAuthentication: return @"Authentication";
    case EVAErrorKindInsufficientCredits: return @"InsufficientCredits";
    case EVAErrorKindPermissionDenied: return @"PermissionDenied";
    case EVAErrorKindNotFound: return @"NotFound";
    case EVAErrorKindConflict: return @"Conflict";
    case EVAErrorKindRateLimit: return @"RateLimit";
    case EVAErrorKindServiceUnavailable: return @"ServiceUnavailable";
    case EVAErrorKindServer: return @"Server";
    case EVAErrorKindConnection: return @"Connection";
    }
    return @"EmailValidation";
}

- (NSString *)description {
    return [NSString stringWithFormat:@"EVAError(kind=%@, status=%ld, code=%@, request_id=%@)",
                                      [EVAError nameOfKind:self.kind], (long)self.status, self.errorCode,
                                      self.requestId ?: @"none"];
}

- (NSString *)debugDescription {
    return self.description;
}

@end

EVAError *EVAMakeError(EVAErrorKind kind, NSInteger status, NSString *code, NSString *message, NSString *requestId,
                       NSNumber *retryAfter, NSError *cause) {
    NSMutableDictionary *info = [NSMutableDictionary dictionary];
    info[NSLocalizedDescriptionKey] = message;
    info[EVAErrorStatusKey] = @(status);
    info[EVAErrorCodeKey] = code;
    if (requestId) info[EVAErrorRequestIdKey] = requestId;
    if (retryAfter) info[EVAErrorRetryAfterKey] = retryAfter;
    // A stand-in for the cause: its domain and code only, so no text of a caller's transport (which could quote the
    // request's headers) travels with the error.
    if (cause) info[NSUnderlyingErrorKey] = [NSError errorWithDomain:cause.domain code:cause.code userInfo:nil];
    return [EVAError errorWithDomain:EVAErrorDomain code:kind userInfo:info];
}

EVAError *EVAConnectionError(NSString *code) {
    NSString *message = [code isEqualToString:@"timeout"]   ? EVA_MSG_TIMEOUT
                        : [code isEqualToString:@"aborted"] ? EVA_MSG_ABORTED
                                                            : EVA_MSG_CONNECTION;
    return EVAMakeError(EVAErrorKindConnection, 0, code, message, nil, nil, nil);
}

NSError *EVAArgumentError(NSString *message) {
    return [NSError errorWithDomain:EVAArgumentErrorDomain
                               code:EVAArgumentErrorInvalidArgument
                           userInfo:@{NSLocalizedDescriptionKey : message}];
}

EVAErrorKind EVAKindForStatus(NSInteger status) {
    switch (status) {
    case 401: return EVAErrorKindAuthentication;
    case 402: return EVAErrorKindInsufficientCredits;
    case 403: return EVAErrorKindPermissionDenied;
    case 404: return EVAErrorKindNotFound;
    case 409: return EVAErrorKindConflict;
    case 429: return EVAErrorKindRateLimit;
    case 503: return EVAErrorKindServiceUnavailable;
    default: break;
    }
    if (status >= 400 && status < 500) return EVAErrorKindInvalidRequest;
    return EVAErrorKindServer;
}

BOOL EVAQuotesRequest(NSString *text, NSString *key) {
    // an address: a proxy in front of the API can repeat the request, and an error's text ends in logs
    if ([text rangeOfString:@"@" options:NSLiteralSearch].location != NSNotFound) return YES;
    if ([text rangeOfString:@"%40" options:NSLiteralSearch].location != NSNotFound) return YES;
    NSUInteger run = MIN((NSUInteger)12, key.length);
    for (NSUInteger i = 0; i + run <= key.length; i++) {
        NSString *part = [key substringWithRange:NSMakeRange(i, run)];
        if ([text rangeOfString:part options:NSLiteralSearch].location != NSNotFound) return YES;
    }
    return NO;
}

// A message or request id that quotes the key or an address is left out.
EVAError *EVAErrorFromResponse(NSInteger status, NSDictionary<NSString *, NSString *> *headers, NSData *body,
                               NSDate *now, NSString *key) {
    NSString *code = nil;
    NSString *message = nil;
    NSString *requestId = nil;
    id json = body.length ? [NSJSONSerialization JSONObjectWithData:body options:0 error:NULL] : nil;
    if ([json isKindOfClass:[NSDictionary class]]) {
        id envelope = json[@"error"];
        if ([envelope isKindOfClass:[NSDictionary class]]) {
            id c = envelope[@"code"];
            if ([c isKindOfClass:[NSString class]] && [EVAErrorCodes() containsObject:c]) {
                code = c;
                id m = envelope[@"message"];
                message = [m isKindOfClass:[NSString class]] && !EVAQuotesRequest(m, key) ? m : c;
            }
            id r = envelope[@"request_id"];
            if ([r isKindOfClass:[NSString class]] && !EVAQuotesRequest(r, key)) requestId = r;
        }
    }
    if (!code) {
        code = @"unexpected_response";
        message = [NSString stringWithFormat:@"Unexpected HTTP %ld from the API.", (long)status];
    }
    if (!requestId) requestId = headers[@"x-request-id"];
    return EVAMakeError(EVAKindForStatus(status), status, code, message, requestId,
                        EVAParseRetryAfter(headers[@"retry-after"], now), nil);
}

BOOL EVAIsJobId(NSString *value) {
    if (![value isKindOfClass:[NSString class]] || value.length != 26 || ![value hasPrefix:@"job_"]) return NO;
    for (NSUInteger i = 4; i < 26; i++) {
        unichar c = [value characterAtIndex:i];
        if (!((c >= '0' && c <= '9') || (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z'))) return NO;
    }
    return YES;
}

// Retry-After: digits, or an HTTP date (IMF-fixdate, RFC 850, asctime) against `now`.

static int EVAMonthIndex(const char *name) {
    static const char *months[] = {"Jan", "Feb", "Mar", "Apr", "May", "Jun",
                                   "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"};
    for (int i = 0; i < 12; i++)
        if (strncmp(name, months[i], 3) == 0 && name[3] == '\0') return i;
    return -1;
}

static BOOL EVADigits(const char *s, size_t n, int *out) {
    int v = 0;
    for (size_t i = 0; i < n; i++) {
        if (s[i] < '0' || s[i] > '9') return NO;
        v = v * 10 + (s[i] - '0');
    }
    *out = v;
    return YES;
}

// "HH:MM:SS" at s.
static BOOL EVAClock(const char *s, int *h, int *m, int *sec) {
    return strlen(s) >= 8 && s[2] == ':' && s[5] == ':' && EVADigits(s, 2, h) && EVADigits(s + 3, 2, m) &&
           EVADigits(s + 6, 2, sec) && *h < 24 && *m < 60 && *sec < 61;
}

static BOOL EVAParseHTTPDate(const char *s, time_t *out) {
    struct tm tm;
    memset(&tm, 0, sizeof tm);
    int day = 0, year = 0, h = 0, m = 0, sec = 0, month = -1;
    char mon[4] = {0};
    size_t len = strlen(s);
    const char *comma = strchr(s, ',');
    if (comma && (size_t)(comma - s) == 3 && len == 29) {
        // IMF-fixdate: "Sun, 06 Nov 1994 08:49:37 GMT"
        if (s[4] != ' ' || s[7] != ' ' || s[11] != ' ' || s[16] != ' ' || s[25] != ' ' || strcmp(s + 26, "GMT") != 0)
            return NO;
        memcpy(mon, s + 8, 3);
        if (!EVADigits(s + 5, 2, &day) || !EVADigits(s + 12, 4, &year) || !EVAClock(s + 17, &h, &m, &sec)) return NO;
        if (s[25] != ' ') return NO;
    } else if (comma) {
        // RFC 850: "Sunday, 06-Nov-94 08:49:37 GMT"
        const char *p = comma + 1;
        if (strlen(p) != 23 || p[0] != ' ' || p[3] != '-' || p[7] != '-' || p[10] != ' ' || p[19] != ' ' ||
            strcmp(p + 20, "GMT") != 0)
            return NO;
        memcpy(mon, p + 4, 3);
        if (!EVADigits(p + 1, 2, &day) || !EVADigits(p + 8, 2, &year) || !EVAClock(p + 11, &h, &m, &sec)) return NO;
        year += year < 70 ? 2000 : 1900;
    } else if (len == 24) {
        // asctime: "Sun Nov  6 08:49:37 1994" (no zone: UTC)
        if (s[3] != ' ' || s[7] != ' ' || s[10] != ' ' || s[19] != ' ') return NO;
        memcpy(mon, s + 4, 3);
        char d[2] = {s[8] == ' ' ? '0' : s[8], s[9]};
        if (!EVADigits(d, 2, &day) || !EVAClock(s + 11, &h, &m, &sec) || !EVADigits(s + 20, 4, &year)) return NO;
    } else {
        return NO;
    }
    month = EVAMonthIndex(mon);
    if (month < 0 || day < 1 || day > 31) return NO;
    tm.tm_year = year - 1900;
    tm.tm_mon = month;
    tm.tm_mday = day;
    tm.tm_hour = h;
    tm.tm_min = m;
    tm.tm_sec = sec;
    time_t t = timegm(&tm);
    if (t == (time_t)-1) return NO;
    *out = t;
    return YES;
}

NSNumber *EVAParseRetryAfter(NSString *value, NSDate *now) {
    if (![value isKindOfClass:[NSString class]]) return nil;
    NSString *trimmed = [value stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@" "]];
    if (trimmed.length == 0) return nil;
    BOOL digits = YES;
    for (NSUInteger i = 0; i < trimmed.length; i++) {
        unichar c = [trimmed characterAtIndex:i];
        if (c < '0' || c > '9') {
            digits = NO;
            break;
        }
    }
    if (digits) {
        long long total = 0;
        for (NSUInteger i = 0; i < trimmed.length; i++) {
            int d = [trimmed characterAtIndex:i] - '0';
            if (total > (LLONG_MAX - d) / 10) return @(LLONG_MAX);
            total = total * 10 + d;
        }
        return @(total);
    }
    const char *c = trimmed.UTF8String;
    time_t date = 0;
    if (!c || !EVAParseHTTPDate(c, &date)) return nil;
    double diff = ceil((double)date - now.timeIntervalSince1970);
    return @((long long)(diff > 0 ? diff : 0));
}
