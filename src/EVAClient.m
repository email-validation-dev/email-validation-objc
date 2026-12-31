#import "EVAInternal.h"

#include <math.h>
#include <stdlib.h>

#define EVA_TRANSPORT_CANCELLED 3

NSTimeInterval EVADrainAllowance(NSUInteger size, double rate) {
    NSUInteger capped = MIN(size, (NSUInteger)4 * 1024 * 1024);
    return rate > 0 ? (double)capped / rate : 0;
}

#pragma mark - Cancellation

@implementation EVACancellationToken {
    NSCondition *_condition;
    BOOL _cancelled;
    NSMutableDictionary<NSNumber *, dispatch_block_t> *_handlers;
    NSUInteger _next;
}

- (instancetype)init {
    if ((self = [super init])) {
        _condition = [[NSCondition alloc] init];
        _handlers = [NSMutableDictionary dictionary];
    }
    return self;
}

- (BOOL)isCancelled {
    [_condition lock];
    BOOL cancelled = _cancelled;
    [_condition unlock];
    return cancelled;
}

- (void)cancel {
    [_condition lock];
    if (_cancelled) {
        [_condition unlock];
        return;
    }
    _cancelled = YES;
    NSArray<dispatch_block_t> *handlers = _handlers.allValues;
    [_handlers removeAllObjects];
    [_condition broadcast];
    [_condition unlock];
    for (dispatch_block_t handler in handlers) handler();
}

- (id)addCancellationHandler:(dispatch_block_t)handler {
    [_condition lock];
    if (_cancelled) {
        [_condition unlock];
        handler();
        return @0;
    }
    NSNumber *key = @(++_next);
    _handlers[key] = [handler copy];
    [_condition unlock];
    return key;
}

- (void)removeCancellationHandler:(id)registration {
    if (!registration) return;
    [_condition lock];
    [_handlers removeObjectForKey:registration];
    [_condition unlock];
}

- (BOOL)eva_waitCancelled:(NSTimeInterval)seconds {
    NSDate *until = [NSDate dateWithTimeIntervalSinceNow:seconds];
    [_condition lock];
    while (!_cancelled && [_condition waitUntilDate:until]) {
    }
    BOOL cancelled = _cancelled;
    [_condition unlock];
    return cancelled;
}

@end

#pragma mark - Options

@implementation EVAClientOptions {
    EVASleepBlock _sleeper;
    NSDate * (^_clock)(void);
    NSTimeInterval (^_monotonic)(void);
}

- (instancetype)init {
    if ((self = [super init])) {
        _baseURL = EVADefaultBaseURL;
        _timeout = 30;
        _maxRetries = 2;
        _maxRetryWait = 10;
    }
    return self;
}

- (id)copyWithZone:(NSZone *)zone {
    EVAClientOptions *copy = [[EVAClientOptions allocWithZone:zone] init];
    copy.baseURL = self.baseURL;
    copy.timeout = self.timeout;
    copy.maxRetries = self.maxRetries;
    copy.maxRetryWait = self.maxRetryWait;
    copy.transport = self.transport;
    copy.sleeper = self.sleeper;
    copy.clock = self.clock;
    copy.monotonic = self.monotonic;
    return copy;
}

- (EVASleepBlock)sleeper {
    return _sleeper;
}
- (void)setSleeper:(EVASleepBlock)sleeper {
    _sleeper = [sleeper copy];
}
- (NSDate * (^)(void))clock {
    return _clock;
}
- (void)setClock:(NSDate * (^)(void))clock {
    _clock = [clock copy];
}
- (NSTimeInterval (^)(void))monotonic {
    return _monotonic;
}
- (void)setMonotonic:(NSTimeInterval (^)(void))monotonic {
    _monotonic = [monotonic copy];
}

- (NSString *)description {
    return [NSString stringWithFormat:@"EVAClientOptions(baseURL=%@, timeout=%g, maxRetries=%ld, maxRetryWait=%g)",
                                      _baseURL, _timeout, (long)_maxRetries, _maxRetryWait];
}

@end

@implementation EVARequestOptions
@end
@implementation EVAValidateOptions
@end
@implementation EVAUsageOptions
@end
@implementation EVACall
- (instancetype)init {
    if ((self = [super init])) {
        _query = @[];
        _accept = @"application/json";
    }
    return self;
}
- (NSString *)description {
    return [NSString stringWithFormat:@"EVACall(%@ %@)", _method, _path];
}
@end

#pragma mark - Argument checks

static NSString *EVAPercentDecodeHost(NSString *host, BOOL *ok) {
    NSData *utf8 = [host dataUsingEncoding:NSUTF8StringEncoding];
    const unsigned char *b = utf8.bytes;
    NSMutableData *out = [NSMutableData data];
    for (NSUInteger i = 0; i < utf8.length; i++) {
        unsigned char c = b[i];
        if (c == '%') {
            if (i + 2 >= utf8.length || !isxdigit(b[i + 1]) || !isxdigit(b[i + 2])) {
                *ok = NO;
                return nil;
            }
            char hex[3] = {(char)b[i + 1], (char)b[i + 2], 0};
            unsigned char v = (unsigned char)strtoul(hex, NULL, 16);
            [out appendBytes:&v length:1];
            i += 2;
        } else {
            [out appendBytes:&c length:1];
        }
    }
    *ok = YES;
    return [[NSString alloc] initWithData:out encoding:NSISOLatin1StringEncoding];
}

static BOOL EVANamesHost(NSString *rest) {
    NSRange end = [rest rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"/\\?#"]];
    NSString *authority = end.location == NSNotFound ? rest : [rest substringToIndex:end.location];
    NSRange at = [authority rangeOfString:@"@" options:NSBackwardsSearch];
    if (at.location != NSNotFound) authority = [authority substringFromIndex:at.location + 1];
    NSString *host;
    if ([authority hasPrefix:@"["]) {
        NSRange close = [authority rangeOfString:@"]"];
        if (close.location == NSNotFound) return NO;
        host = [authority substringWithRange:NSMakeRange(1, close.location - 1)];
    } else {
        NSRange colon = [authority rangeOfString:@":"];
        host = colon.location == NSNotFound ? authority : [authority substringToIndex:colon.location];
    }
    BOOL ok = NO;
    NSString *decoded = EVAPercentDecodeHost(host, &ok);
    if (!ok) return NO;
    BOOL meaningful = NO;
    for (NSUInteger i = 0; i < decoded.length; i++) {
        unichar c = [decoded characterAtIndex:i];
        if (c <= 0x20 || c == 0x7F) return NO;
        if (c != '.' && c != ':') meaningful = YES;
    }
    return meaningful;
}

static BOOL EVALoopbackHTTP(NSString *rest) {
    for (NSString *host in @[ @"localhost", @"127.0.0.1", @"[::1]" ]) {
        if (![rest hasPrefix:host]) continue;
        NSString *tail = [rest substringFromIndex:host.length];
        NSUInteger i = 0;
        if (tail.length && [tail characterAtIndex:0] == ':') {
            i = 1;
            while (i < tail.length && [tail characterAtIndex:i] >= '0' && [tail characterAtIndex:i] <= '9') i++;
        }
        if (i == tail.length || [tail characterAtIndex:i] == '/') return YES;
    }
    return NO;
}

static NSString *EVACheckBaseURL(id value, NSError **error) {
    if (![value isKindOfClass:[NSString class]]) {
        if (error) *error = EVAArgumentError(@"baseURL must be a string.");
        return nil;
    }
    NSString *url = value;
    NSString *rest = nil;
    if ([url hasPrefix:@"https://"]) {
        rest = [url substringFromIndex:8];
    } else if ([url hasPrefix:@"http://"]) {
        rest = [url substringFromIndex:7];
        if (!EVALoopbackHTTP(rest)) rest = nil;
    }
    if (!rest || !EVANamesHost(rest)) {
        if (error)
            *error = EVAArgumentError(@"baseURL must be an https:// URL that names a host (http:// only to localhost, "
                                      @"127.0.0.1 or [::1]).");
        return nil;
    }
    while ([url hasSuffix:@"/"]) url = [url substringToIndex:url.length - 1];
    return url;
}

static BOOL EVAGoodSeconds(NSTimeInterval value) { return isfinite(value) && value > 0; }

static NSString *EVAPercentEncode(NSString *value) {
    NSMutableString *out = [NSMutableString string];
    NSData *utf8 = [value dataUsingEncoding:NSUTF8StringEncoding];
    const unsigned char *b = utf8.bytes;
    for (NSUInteger i = 0; i < utf8.length; i++) {
        unsigned char c = b[i];
        if (isalnum(c) || c == '-' || c == '.' || c == '_' || c == '~') [out appendFormat:@"%c", c];
        else [out appendFormat:@"%%%02X", c];
    }
    return out;
}

static NSString *EVARuntime(void) {
    NSOperatingSystemVersion v = [NSProcessInfo processInfo].operatingSystemVersion;
#if TARGET_OS_OSX
    NSString *os = @"macOS";
#elif TARGET_OS_TV
    NSString *os = @"tvOS";
#elif TARGET_OS_WATCH
    NSString *os = @"watchOS";
#elif TARGET_OS_VISION
    NSString *os = @"visionOS";
#else
    NSString *os = @"iOS";
#endif
    return [NSString stringWithFormat:@"%@ %ld.%ld.%ld", os, (long)v.majorVersion, (long)v.minorVersion,
                                      (long)v.patchVersion];
}

#pragma mark - Bounds around a caller's transport

/// Runs `work` on another thread and waits at most `limit` seconds (none when <= 0) or until `token` is cancelled.
/// When it gives up, a late result is handed to `abandon`.
static id EVARunBounded(NSTimeInterval limit, EVACancellationToken *token, id (^work)(NSError **),
                        void (^abandon)(id late), NSError **error) {
    __block id result = nil;
    __block NSError *failure = nil;
    __block BOOL done = NO, abandoned = NO;
    NSObject *lock = [[NSObject alloc] init];
    dispatch_semaphore_t semaphore = dispatch_semaphore_create(0);
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        NSError *e = nil;
        id r = work(&e);
        BOOL late = NO;
        @synchronized(lock) {
            if (abandoned) {
                late = YES;
            } else {
                result = r;
                failure = e;
                done = YES;
            }
        }
        if (late && r && abandon) abandon(r);
        dispatch_semaphore_signal(semaphore);
    });
    id registration = [token addCancellationHandler:^{
        dispatch_semaphore_signal(semaphore);
    }];
    dispatch_time_t until = limit > 0 ? dispatch_time(DISPATCH_TIME_NOW, (int64_t)(limit * NSEC_PER_SEC))
                                      : DISPATCH_TIME_FOREVER;
    dispatch_semaphore_wait(semaphore, until);
    [token removeCancellationHandler:registration];
    @synchronized(lock) {
        if (done) {
            if (!result && error) *error = failure;
            return result;
        }
        abandoned = YES;
    }
    if (error) {
        NSInteger code = token.isCancelled ? EVA_TRANSPORT_CANCELLED : EVATransportErrorTimeout;
        *error = [NSError errorWithDomain:EVATransportErrorDomain code:code userInfo:nil];
    }
    return nil;
}

/// A caller transport's answer, read within the call's bounds and its cancellation.
@interface EVABoundedResponse : NSObject <EVATransportResponse>
- (instancetype)initWithResponse:(id<EVATransportResponse>)response
                            idle:(NSTimeInterval)idle
                     endsAtUptime:(NSTimeInterval)end
                           token:(EVACancellationToken *)token;
@end

@implementation EVABoundedResponse {
    id<EVATransportResponse> _inner;
    NSTimeInterval _idle, _end;
    EVACancellationToken *_token;
}

- (instancetype)initWithResponse:(id<EVATransportResponse>)response
                            idle:(NSTimeInterval)idle
                     endsAtUptime:(NSTimeInterval)end
                           token:(EVACancellationToken *)token {
    if ((self = [super init])) {
        _inner = response;
        _idle = idle;
        _end = end;
        _token = token;
    }
    return self;
}

- (NSInteger)statusCode {
    return _inner.statusCode;
}

- (NSDictionary<NSString *, NSString *> *)headers {
    NSMutableDictionary *lower = [NSMutableDictionary dictionary];
    [_inner.headers enumerateKeysAndObjectsUsingBlock:^(NSString *key, NSString *value, BOOL *stop) {
        (void)stop;
        if ([key isKindOfClass:[NSString class]] && [value isKindOfClass:[NSString class]])
            lower[key.lowercaseString] = value;
    }];
    return lower;
}

- (NSData *)readChunk:(NSError **)error {
    NSTimeInterval limit = _idle;
    if (_end > 0) {
        limit = _end - EVAMonotonicNow();
        if (limit <= 0) {
            [_inner close];
            if (error) *error = [NSError errorWithDomain:EVATransportErrorDomain code:EVATransportErrorTimeout userInfo:nil];
            return nil;
        }
    }
    id<EVATransportResponse> inner = _inner;
    NSError *failure = nil;
    NSData *data = EVARunBounded(limit, _token, ^id(NSError **e) { return [inner readChunk:e]; }, nil, &failure);
    if (!data) {
        if ([failure.domain isEqualToString:EVATransportErrorDomain] &&
            (failure.code == EVATransportErrorTimeout || failure.code == EVA_TRANSPORT_CANCELLED))
            [inner close];
        if (error) *error = failure ?: [NSError errorWithDomain:EVATransportErrorDomain code:EVATransportErrorConnection userInfo:nil];
        return nil;
    }
    if (![data isKindOfClass:[NSData class]]) {
        if (error) *error = [NSError errorWithDomain:EVATransportErrorDomain code:EVATransportErrorConnection userInfo:nil];
        return nil;
    }
    return data;
}

- (void)close {
    [_inner close];
}

@end

#pragma mark - Client

@implementation EVAClient {
    NSString *_apiKey;
    EVAClientOptions *_options;
    id<EVATransport> _transport;
    BOOL _builtIn;
    NSString *_userAgent;
    // client.bulk holds the client strongly (so it may be kept alone, as in every other SDK); the client holds it
    // weakly (no cycle) and makes a new one when none is alive.
    __weak EVABulk *_bulk;
}

- (instancetype)initWithAPIKey:(NSString *)apiKey options:(EVAClientOptions *)options error:(NSError **)error {
    // visible ASCII, as every key is
    NSCharacterSet *others = [NSCharacterSet characterSetWithRange:NSMakeRange('!', '~' - '!' + 1)].invertedSet;
    if (![apiKey isKindOfClass:[NSString class]] || apiKey.length == 0 ||
        [apiKey rangeOfCharacterFromSet:others].location != NSNotFound) {
        if (error) *error = EVAArgumentError(@"The API key is required (visible ASCII characters, without whitespace).");
        return nil;
    }
    EVAClientOptions *opts = options ? [options copy] : [[EVAClientOptions alloc] init];
    NSString *base = EVACheckBaseURL(opts.baseURL, error);
    if (!base) return nil;
    if (!EVAGoodSeconds(opts.timeout)) {
        if (error) *error = EVAArgumentError(@"timeout must be a finite number of seconds above 0.");
        return nil;
    }
    if ((self = [super init])) {
        opts.baseURL = base;
        if (opts.maxRetries < 0) opts.maxRetries = 0;
        if (!(opts.maxRetryWait >= 0)) opts.maxRetryWait = 0;
        _apiKey = [apiKey copy];
        _options = opts;
        _transport = opts.transport ?: [[EVAURLSessionTransport alloc] init];
        _builtIn = [_transport isKindOfClass:[EVAURLSessionTransport class]];
        _userAgent = [NSString stringWithFormat:@"email-validation-objc/%@ (%@)", EVASDKVersion, EVARuntime()];
    }
    return self;
}

- (EVABulk *)bulk {
    @synchronized(self) {
        EVABulk *bulk = _bulk;
        if (!bulk) {
            bulk = [[EVABulk alloc] initWithEVAClient:self];
            _bulk = bulk;
        }
        return bulk;
    }
}

- (NSString *)baseURL {
    return _options.baseURL;
}

- (EVAClientOptions *)eva_options {
    return _options;
}

- (NSString *)description {
    return [NSString stringWithFormat:@"EVAClient(baseURL=%@)", _options.baseURL];
}

- (NSString *)debugDescription {
    return self.description;
}

- (BOOL)eva_checkOptions:(EVARequestOptions *)options error:(NSError **)error {
    if (options && ![options isKindOfClass:[EVARequestOptions class]]) {
        if (error) *error = EVAArgumentError(@"options must be an EVARequestOptions object.");
        return NO;
    }
    if (options.requestTimeout && (![options.requestTimeout isKindOfClass:[NSNumber class]] ||
                                   !EVAGoodSeconds(options.requestTimeout.doubleValue))) {
        if (error) *error = EVAArgumentError(@"requestTimeout must be a finite number of seconds above 0.");
        return NO;
    }
    return YES;
}

- (NSTimeInterval)eva_timeoutFor:(EVARequestOptions *)options {
    return options.requestTimeout ? options.requestTimeout.doubleValue : _options.timeout;
}

- (NSTimeInterval)eva_monotonicNow {
    return _options.monotonic ? _options.monotonic() : EVAMonotonicNow();
}

- (NSDate *)eva_now {
    return _options.clock ? _options.clock() : [NSDate date];
}

- (BOOL)eva_sleep:(NSTimeInterval)seconds token:(EVACancellationToken *)token {
    if (token.isCancelled) return NO;
    if (_options.sleeper) return _options.sleeper(seconds, token) && !token.isCancelled;
    if (token) return ![token eva_waitCancelled:seconds];
    [NSThread sleepForTimeInterval:seconds];
    return YES;
}

- (EVAError *)eva_readFailure:(NSError *)error token:(EVACancellationToken *)token {
    if (token.isCancelled) return EVAConnectionError(@"aborted");
    BOOL timedOut = ([error.domain isEqualToString:EVATransportErrorDomain] && error.code == EVATransportErrorTimeout) ||
                    ([error.domain isEqualToString:NSURLErrorDomain] && error.code == NSURLErrorTimedOut);
    EVAError *base = EVAConnectionError(timedOut ? @"timeout" : @"connection_error");
    return error ? EVAMakeError(EVAErrorKindConnection, 0, base.errorCode, base.message, nil, nil, error) : base;
}

/// nil when a Content-Type says CSV (parameters and case do not count), else what it is, for the error's message.
static NSString *EVANotCSV(NSString *value) {
    NSString *type = [value componentsSeparatedByString:@";"].firstObject ?: @"";
    type = [type stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]].lowercaseString;
    if ([type isEqualToString:EVAContentTypeCSV]) return nil;
    if (type.length == 0) return @"no content type";
    // any other text is a stranger's and is not quoted
    return [@[ @"text/html", @"text/plain", @"application/json" ] containsObject:type] ? type : @"another type";
}

static NSTimeInterval EVABackoff(NSInteger attempt) {
    double base = MIN(8.0, 0.5 * pow(2.0, (double)attempt));
    return base / 2 + ((double)arc4random_uniform(1u << 30) / (double)(1u << 30)) * base / 2;
}

- (EVATransportRequest *)eva_request:(EVACall *)call timeout:(NSTimeInterval)timeout {
    NSMutableString *url = [NSMutableString stringWithFormat:@"%@%@", _options.baseURL, call.path];
    for (NSUInteger i = 0; i + 1 < call.query.count; i += 2)
        [url appendFormat:@"%@%@=%@", i == 0 ? @"?" : @"&", EVAPercentEncode(call.query[i]),
                          EVAPercentEncode(call.query[i + 1])];
    NSMutableDictionary *headers = [NSMutableDictionary dictionary];
    headers[@"authorization"] = [@"Bearer " stringByAppendingString:_apiKey];
    headers[@"user-agent"] = _userAgent;
    headers[@"accept"] = call.accept;
    if (call.body) headers[@"content-type"] = call.contentType ?: @"application/json";
    if (call.range) {
        headers[@"range"] = call.range;
        headers[@"accept-encoding"] = @"identity";
    }
    if (call.idempotencyKey) headers[@"idempotency-key"] = call.idempotencyKey;
    NSTimeInterval deadline = call.transfer ? 0 : timeout + EVADrainAllowance(call.body.length, EVA_UPLOAD_RATE);
    return [[EVATransportRequest alloc] initWithMethod:call.method
                                                   URL:[NSURL URLWithString:url]
                                               headers:headers
                                                  body:call.body
                                               timeout:timeout
                                              deadline:deadline
                                     cancellationToken:call.options.cancellationToken];
}

/// One attempt: the answer's head, or nil with the transport's error.
- (id<EVATransportResponse>)eva_attempt:(EVACall *)call timeout:(NSTimeInterval)timeout error:(NSError **)error {
    EVATransportRequest *request = [self eva_request:call timeout:timeout];
    if (_builtIn) return [_transport sendRequest:request error:error];
    NSTimeInterval started = EVAMonotonicNow();
    NSTimeInterval size = (NSTimeInterval)call.body.length;
    NSTimeInterval openLimit = !call.transfer ? request.deadline
                               : call.body    ? 2 * timeout + size / EVA_UPLOAD_RATE +
                                                 EVADrainAllowance(call.body.length, EVA_UPLOAD_RATE)
                                              : timeout;
    id<EVATransport> transport = _transport;
    id<EVATransportResponse> response = EVARunBounded(
        openLimit, request.cancellationToken, ^id(NSError **e) { return [transport sendRequest:request error:e]; },
        ^(id late) { [(id<EVATransportResponse>)late close]; }, error);
    if (!response) return nil;
    if (![response conformsToProtocol:@protocol(EVATransportResponse)]) {
        if (error) *error = [NSError errorWithDomain:EVATransportErrorDomain code:EVATransportErrorConnection userInfo:nil];
        return nil;
    }
    return [[EVABoundedResponse alloc] initWithResponse:response
                                                   idle:timeout
                                            endsAtUptime:call.transfer ? 0 : started + request.deadline
                                                  token:request.cancellationToken];
}

- (NSData *)eva_drain:(id<EVATransportResponse>)response error:(NSError **)error {
    NSMutableData *body = [NSMutableData data];
    while (YES) {
        NSError *e = nil;
        NSData *chunk = [response readChunk:&e];
        if (!chunk) {
            if (error) *error = e ?: [NSError errorWithDomain:EVATransportErrorDomain code:EVATransportErrorConnection userInfo:nil];
            return nil;
        }
        if (chunk.length == 0) return body;
        [body appendData:chunk];
    }
}

- (NSData *)eva_readAll:(id<EVATransportResponse>)response call:(EVACall *)call error:(NSError **)error {
    NSError *e = nil;
    NSData *body = [self eva_drain:response error:&e];
    [response close];
    if (!body && error) *error = [self eva_readFailure:e token:call.options.cancellationToken];
    return body;
}

/// The retry loop. A JSON call and an upload return their answer's body in `outBody`; a download returns its 2xx
/// answer unread.
- (BOOL)eva_send:(EVACall *)call
        response:(id<EVATransportResponse> __autoreleasing *)outResponse
            body:(NSData *__autoreleasing *)outBody
           error:(NSError **)error {
    EVACancellationToken *token = call.options.cancellationToken;
    NSTimeInterval timeout = [self eva_timeoutFor:call.options];
    BOOL keyed = call.idempotencyKey != nil;
    BOOL resend = keyed || [call.method isEqualToString:@"GET"];
    BOOL unread = call.transfer && !call.body;
    for (NSInteger attempt = 0;; attempt++) {
        if (token.isCancelled) {
            if (error) *error = EVAConnectionError(@"aborted");
            return NO;
        }
        NSError *failure = nil;
        NSData *body = nil;
        id<EVATransportResponse> response = [self eva_attempt:call timeout:timeout error:&failure];
        NSInteger status = response.statusCode;
        BOOL success = status >= 200 && status < 300;
        if (response) {
            call.answeredStatus = status;
            // a header that quotes the key or an address is dropped: a request id goes into errors
            NSDictionary<NSString *, NSString *> *given = response.headers;
            NSMutableDictionary<NSString *, NSString *> *kept = [NSMutableDictionary dictionary];
            for (NSString *name in given) {
                if (!EVAQuotesRequest(given[name], _apiKey)) kept[name] = given[name];
            }
            call.answeredHeaders = kept;
        }
        if (success && unread && [call.accept isEqualToString:EVAContentTypeCSV]) {
            // a proxy's web page must never be taken for the results file
            NSString *other = EVANotCSV(call.answeredHeaders[@"content-type"]);
            if (other) {
                [response close];
                if (error) *error = EVAMakeError(EVAErrorKindUnexpected, status, @"unexpected_response",
                                                 [NSString stringWithFormat:@"The API answered with something other than CSV (HTTP %ld, %@).",
                                                                            (long)status, other],
                                                 call.answeredHeaders[@"x-request-id"], nil, nil);
                return NO;
            }
        }
        if (response && !(success && unread)) {
            body = [self eva_drain:response error:&failure];
            [response close];
            if (!body) response = nil;
        }
        if (!response) {
            if (token.isCancelled) {
                if (error) *error = EVAConnectionError(@"aborted");
                return NO;
            }
            if (resend && attempt < _options.maxRetries) {
                if (![self eva_sleep:EVABackoff(attempt) token:token]) {
                    if (error) *error = EVAConnectionError(@"aborted");
                    return NO;
                }
                continue;
            }
            if (error) *error = [self eva_readFailure:failure token:token];
            return NO;
        }
        if (success) {
            if (unread) *outResponse = response;
            else *outBody = body;
            return YES;
        }
        EVAError *apiError = EVAErrorFromResponse(status, call.answeredHeaders ?: @{}, body ?: [NSData data],
                                                  [self eva_now], _apiKey);
        // a 409 with Retry-After: the first upload with this Idempotency-Key is still being stored
        BOOL arriving = keyed && status == 409 && apiError.retryAfter;
        // a 429 or 503 of a proxy or gateway does not say whether the API got the request: like no answer
        BOOL ours = ![apiError.errorCode isEqualToString:@"unexpected_response"] && [apiError.requestId hasPrefix:@"req_"];
        BOOL unavailable = (status == 429 || status == 503) && ![apiError.errorCode isEqualToString:@"key_daily_cap"] &&
                           (ours || resend);
        if ((arriving || unavailable) && attempt < _options.maxRetries) {
            NSTimeInterval wait = apiError.retryAfter ? apiError.retryAfter.doubleValue : EVABackoff(attempt);
            if (wait <= _options.maxRetryWait) {
                if (![self eva_sleep:wait token:token]) {
                    if (error) *error = EVAConnectionError(@"aborted");
                    return NO;
                }
                continue;
            }
        }
        if (error) *error = apiError;
        return NO;
    }
}

- (id<EVATransportResponse>)eva_open:(EVACall *)call error:(NSError **)error {
    id<EVATransportResponse> response = nil;
    NSData *body = nil;
    return [self eva_send:call response:&response body:&body error:error] ? response : nil;
}

- (id)eva_JSON:(EVACall *)call error:(NSError **)error {
    id<EVATransportResponse> response = nil;
    NSData *body = nil;
    if (![self eva_send:call response:&response body:&body error:error]) return nil;
    id json = body.length ? [NSJSONSerialization JSONObjectWithData:body options:0 error:NULL] : nil;
    if (![json isKindOfClass:[NSDictionary class]]) {
        if (error) *error = EVAMakeError(EVAErrorKindUnexpected, call.answeredStatus, @"unexpected_response", EVA_MSG_NOT_JSON,
                                         call.answeredHeaders[@"x-request-id"], nil, nil);
        return nil;
    }
    return json;
}

#pragma mark Operations

- (EVAValidationResult *)validateEmail:(NSString *)email options:(EVAValidateOptions *)options error:(NSError **)error {
    if (![self eva_checkOptions:options error:error]) return nil;
    if (![email isKindOfClass:[NSString class]]) {
        if (error) *error = EVAArgumentError(@"email must be a string.");
        return nil;
    }
    NSMutableArray *pairs = [NSMutableArray arrayWithObjects:@"email", email, nil];
    if ([options isKindOfClass:[EVAValidateOptions class]]) {
        if (options.ipAddress) [pairs addObjectsFromArray:@[ @"ip_address", options.ipAddress ]];
        if (options.timeout) [pairs addObjectsFromArray:@[ @"timeout", @(options.timeout.longLongValue) ]];
        if (options.fresh) [pairs addObjectsFromArray:@[ @"fresh", options.fresh.boolValue ? @YES : @NO ]];
    }
    EVACall *call = [[EVACall alloc] init];
    call.method = @"POST";
    call.path = @"/v1/validate";
    call.body = EVAJSONEncode([EVAOrderedObject objectWithKeysAndValues:pairs]);
    call.options = options;
    id json = [self eva_JSON:call error:error];
    return json ? [EVAValidationResult eva_fromJSON:json] : nil;
}

- (id)eva_get:(NSString *)path query:(NSArray *)query options:(EVARequestOptions *)options error:(NSError **)error {
    if (![self eva_checkOptions:options error:error]) return nil;
    EVACall *call = [[EVACall alloc] init];
    call.method = @"GET";
    call.path = path;
    call.query = query;
    call.options = options;
    return [self eva_JSON:call error:error];
}

- (EVACredits *)creditsWithOptions:(EVARequestOptions *)options error:(NSError **)error {
    id json = [self eva_get:@"/v1/credits" query:@[] options:options error:error];
    return json ? [EVACredits eva_fromJSON:json] : nil;
}

- (EVAUsageResponse *)usageWithOptions:(EVAUsageOptions *)options error:(NSError **)error {
    NSMutableArray *query = [NSMutableArray array];
    if ([options isKindOfClass:[EVAUsageOptions class]]) {
        if (options.from) [query addObjectsFromArray:@[ @"from", options.from ]];
        if (options.to) [query addObjectsFromArray:@[ @"to", options.to ]];
        if (options.groupBy) [query addObjectsFromArray:@[ @"group_by", options.groupBy ]];
    }
    id json = [self eva_get:@"/v1/usage" query:query options:options error:error];
    return json ? [EVAUsageResponse eva_fromJSON:json] : nil;
}

- (EVAServiceStatus *)statusWithOptions:(EVARequestOptions *)options error:(NSError **)error {
    id json = [self eva_get:@"/v1/status" query:@[] options:options error:error];
    return json ? [EVAServiceStatus eva_fromJSON:json] : nil;
}

@end
