#import "EVAInternal.h"

NSErrorDomain const EVATransportErrorDomain = @"org.email-validation.EVATransportError";

#define EVA_TRANSPORT_CANCELLED 3
/// Buffered body bytes above which a transfer pauses until the reader catches up.
#define EVA_BUFFER_LIMIT (1024 * 1024)
/// URLRequest.timeoutInterval of a transfer, whose idle timeout the exchange keeps itself.
#define EVA_TRANSFER_BACKSTOP (7.0 * 24 * 3600)

static NSError *EVATransportError(NSInteger code, NSError *underlying) {
    return [NSError errorWithDomain:EVATransportErrorDomain
                               code:code
                           userInfo:underlying ? @{NSUnderlyingErrorKey : underlying} : nil];
}

@implementation EVATransportRequest

- (instancetype)initWithMethod:(NSString *)method
                           URL:(NSURL *)URL
                       headers:(NSDictionary<NSString *, NSString *> *)headers
                          body:(NSData *)body
                       timeout:(NSTimeInterval)timeout
                      deadline:(NSTimeInterval)deadline
             cancellationToken:(EVACancellationToken *)cancellationToken {
    if ((self = [super init])) {
        _method = [method copy];
        _URL = [URL copy];
        _headers = [headers copy];
        _body = body;
        _timeout = timeout;
        _deadline = deadline;
        _cancellationToken = cancellationToken;
    }
    return self;
}

- (NSString *)description {
    // No headers (the key) and no body (checked addresses).
    return [NSString stringWithFormat:@"EVATransportRequest(%@ %@)", _method, _URL.absoluteString];
}

- (NSString *)debugDescription {
    return self.description;
}

@end

/// One request on a session: its head, the body bytes buffered for the reader, and the bounds of the attempt.
@interface EVAExchange : NSObject <EVATransportResponse>
@property (nonatomic, readonly) NSURLSessionDataTask *task;
@end

@implementation EVAExchange {
    NSCondition *_condition;
    NSHTTPURLResponse *_head;
    NSMutableArray<NSData *> *_chunks;
    NSUInteger _buffered;
    NSUInteger _limit;
    BOOL _finished;
    NSError *_failure;
    NSTimeInterval _lastActivity, _readSince, _idle, _endsAt, _drain;
    BOOL _uploadStarted;
    EVACancellationToken *_token;
    id _registration;
}

- (instancetype)initWithTask:(NSURLSessionDataTask *)task
                     request:(EVATransportRequest *)request
                       limit:(NSUInteger)limit
                       drain:(NSTimeInterval)drain {
    if ((self = [super init])) {
        _task = task;
        _condition = [[NSCondition alloc] init];
        _chunks = [NSMutableArray array];
        _limit = limit;
        _drain = drain;
        _lastActivity = EVAMonotonicNow();
        _idle = request.deadline > 0 ? 0 : request.timeout;
        _endsAt = request.deadline > 0 ? _lastActivity + request.deadline : 0;
        _token = request.cancellationToken;
        __weak EVAExchange *weakSelf = self;
        _registration = [_token addCancellationHandler:^{
            [weakSelf fail:EVATransportError(EVA_TRANSPORT_CANCELLED, nil)];
        }];
    }
    return self;
}

- (void)dealloc {
    [_token removeCancellationHandler:_registration];
    [_task cancel];
}

- (BOOL)ended {
    return _failure != nil || _finished;
}

- (void)fail:(NSError *)error {
    [_condition lock];
    if (self.ended) {
        [_condition unlock];
        return;
    }
    _failure = error;
    [_condition broadcast];
    [_condition unlock];
    [_task cancel];
}

/// With the lock held: NO (after failing the exchange) when a bound has passed; else the time to wait until.
- (BOOL)checkBoundsWaitingSince:(NSTimeInterval)since until:(NSTimeInterval *)until {
    NSTimeInterval now = EVAMonotonicNow();
    NSTimeInterval next = now + 3600;
    if (_endsAt > 0) {
        if (now >= _endsAt) return NO;
        next = MIN(next, _endsAt);
    }
    if (_idle > 0) {
        NSTimeInterval limit = (!_head && _uploadStarted) ? _idle + _drain : _idle;
        NSTimeInterval from = MAX(_lastActivity, since);
        if (now - from > limit) return NO;
        next = MIN(next, from + limit + 0.001);
    }
    *until = next;
    return YES;
}

- (void)timedOutLocked {
    if (!self.ended) _failure = EVATransportError(EVATransportErrorTimeout, nil);
    [_condition broadcast];
}

- (BOOL)waitHead:(NSError **)error {
    [_condition lock];
    while (!_head && !self.ended) {
        NSTimeInterval until = 0;
        if (![self checkBoundsWaitingSince:0 until:&until]) {
            [self timedOutLocked];
            break;
        }
        [_condition waitUntilDate:[NSDate dateWithTimeIntervalSinceNow:until - EVAMonotonicNow()]];
    }
    // With a head, the exchange is returned even when the body failed meanwhile: its reads give the bytes, then the
    // failure.
    BOOL ok = _head != nil;
    NSError *failure = _failure ?: EVATransportError(EVATransportErrorConnection, nil);
    [_condition unlock];
    if (!ok) {
        [_task cancel];
        if (error) *error = failure;
    }
    return ok;
}

- (NSInteger)statusCode {
    return _head.statusCode;
}

- (NSDictionary<NSString *, NSString *> *)headers {
    NSMutableDictionary *out = [NSMutableDictionary dictionary];
    [_head.allHeaderFields enumerateKeysAndObjectsUsingBlock:^(id key, id value, BOOL *stop) {
        (void)stop;
        if ([key isKindOfClass:[NSString class]]) out[[key lowercaseString]] = [NSString stringWithFormat:@"%@", value];
    }];
    return out;
}

- (NSData *)readChunk:(NSError **)error {
    [_condition lock];
    NSTimeInterval since = EVAMonotonicNow();
    while (_chunks.count == 0 && !self.ended) {
        NSTimeInterval until = 0;
        if (![self checkBoundsWaitingSince:since until:&until]) {
            [self timedOutLocked];
            break;
        }
        [_condition waitUntilDate:[NSDate dateWithTimeIntervalSinceNow:until - EVAMonotonicNow()]];
    }
    NSData *result = nil;
    NSError *failure = nil;
    if (_chunks.count) {
        if (_chunks.count == 1) {
            result = _chunks[0];
        } else {
            NSMutableData *joined = [NSMutableData dataWithCapacity:_buffered];
            for (NSData *chunk in _chunks) [joined appendData:chunk];
            result = joined;
        }
        [_chunks removeAllObjects];
        _buffered = 0;
        [_condition broadcast];
    } else if (_failure) {
        failure = _failure;
    } else {
        result = [NSData data];
    }
    [_condition unlock];
    if (failure) {
        [_task cancel];
        if (error) *error = failure;
    }
    return result;
}

- (void)close {
    [self fail:EVATransportError(EVATransportErrorConnection, nil)];
}

// Events from the session delegate.

- (void)receiveResponse:(NSURLResponse *)response {
    if (![response isKindOfClass:[NSHTTPURLResponse class]]) {
        [self fail:EVATransportError(EVATransportErrorConnection, nil)];
        return;
    }
    [_condition lock];
    _lastActivity = EVAMonotonicNow();
    if (!_head) _head = (NSHTTPURLResponse *)response;
    [_condition broadcast];
    [_condition unlock];
}

- (void)progressed {
    [_condition lock];
    _uploadStarted = YES;
    _lastActivity = EVAMonotonicNow();
    [_condition unlock];
}

- (void)append:(NSData *)data {
    if (data.length == 0) return;
    [_condition lock];
    _lastActivity = EVAMonotonicNow();
    if (!self.ended) {
        [_chunks addObject:[data copy]];
        _buffered += data.length;
        [_condition broadcast];
        // Waiting here, on the session's delegate queue, stops the session reading from the socket.
        while (_limit > 0 && _buffered > _limit && !self.ended) [_condition wait];
        _lastActivity = EVAMonotonicNow();
    }
    [_condition unlock];
}

- (void)completeWithError:(NSError *)error {
    [_condition lock];
    if (!_head && !error && [_task.response isKindOfClass:[NSHTTPURLResponse class]])
        _head = (NSHTTPURLResponse *)_task.response;
    if (!self.ended) {
        if (!error) {
            _finished = YES;
        } else if ([error.domain isEqualToString:NSURLErrorDomain] && error.code == NSURLErrorTimedOut) {
            _failure = EVATransportError(EVATransportErrorTimeout, error);
        } else {
            _failure = EVATransportError(EVATransportErrorConnection, error);
        }
    }
    [_condition broadcast];
    [_condition unlock];
    [_token removeCancellationHandler:_registration];
}

@end

/// The session delegate: hands each task's events to its exchange and refuses every redirect.
@interface EVASessionRouter : NSObject <NSURLSessionDataDelegate>
- (void)registerExchange:(EVAExchange *)exchange;
@end

@implementation EVASessionRouter {
    NSLock *_lock;
    NSMutableDictionary<NSNumber *, EVAExchange *> *_exchanges;
}

- (instancetype)init {
    if ((self = [super init])) {
        _lock = [[NSLock alloc] init];
        _exchanges = [NSMutableDictionary dictionary];
    }
    return self;
}

- (void)registerExchange:(EVAExchange *)exchange {
    [_lock lock];
    _exchanges[@(exchange.task.taskIdentifier)] = exchange;
    [_lock unlock];
}

- (EVAExchange *)exchangeFor:(NSURLSessionTask *)task remove:(BOOL)remove {
    [_lock lock];
    NSNumber *key = @(task.taskIdentifier);
    EVAExchange *exchange = _exchanges[key];
    if (remove) [_exchanges removeObjectForKey:key];
    [_lock unlock];
    return exchange;
}

- (void)URLSession:(NSURLSession *)session
                          task:(NSURLSessionTask *)task
    willPerformHTTPRedirection:(NSHTTPURLResponse *)response
                    newRequest:(NSURLRequest *)request
             completionHandler:(void (^)(NSURLRequest *))completionHandler {
    (void)session, (void)task, (void)response, (void)request;
    completionHandler(nil);
}

- (void)URLSession:(NSURLSession *)session
              dataTask:(NSURLSessionDataTask *)dataTask
    didReceiveResponse:(NSURLResponse *)response
     completionHandler:(void (^)(NSURLSessionResponseDisposition))completionHandler {
    (void)session;
    [[self exchangeFor:dataTask remove:NO] receiveResponse:response];
    completionHandler(NSURLSessionResponseAllow);
}

- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)dataTask didReceiveData:(NSData *)data {
    (void)session;
    [[self exchangeFor:dataTask remove:NO] append:data];
}

- (void)URLSession:(NSURLSession *)session
                        task:(NSURLSessionTask *)task
             didSendBodyData:(int64_t)bytesSent
              totalBytesSent:(int64_t)totalBytesSent
    totalBytesExpectedToSend:(int64_t)totalBytesExpectedToSend {
    (void)session, (void)bytesSent, (void)totalBytesSent, (void)totalBytesExpectedToSend;
    [[self exchangeFor:task remove:NO] progressed];
}

- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error {
    (void)session;
    [[self exchangeFor:task remove:YES] completeWithError:error];
}

@end

@implementation EVAURLSessionTransport {
    NSURLSessionConfiguration *_configuration;
    NSURLSession *_session;
    EVASessionRouter *_router;
    double _drainRate;
}

- (instancetype)init {
    return [self initWithConfiguration:[NSURLSessionConfiguration ephemeralSessionConfiguration]];
}

- (instancetype)initWithConfiguration:(NSURLSessionConfiguration *)configuration {
    if ((self = [super init])) {
        NSURLSessionConfiguration *config = [configuration copy];
        config.HTTPShouldSetCookies = NO;
        config.HTTPCookieAcceptPolicy = NSHTTPCookieAcceptPolicyNever;
        config.HTTPCookieStorage = nil;
        config.URLCache = nil;
        config.URLCredentialStorage = nil;
        config.requestCachePolicy = NSURLRequestReloadIgnoringLocalCacheData;
        _configuration = config;
        _router = [[EVASessionRouter alloc] init];
        _session = [NSURLSession sessionWithConfiguration:config delegate:_router delegateQueue:[self serialQueue]];
        _drainRate = EVA_UPLOAD_RATE;
    }
    return self;
}

- (void)dealloc {
    [_session finishTasksAndInvalidate];
}

- (NSOperationQueue *)serialQueue {
    NSOperationQueue *queue = [[NSOperationQueue alloc] init];
    queue.maxConcurrentOperationCount = 1;
    return queue;
}

- (double)drainRate {
    return _drainRate;
}

- (void)setDrainRate:(double)drainRate {
    _drainRate = drainRate;
}

- (NSString *)description {
    return @"EVAURLSessionTransport";
}

- (id<EVATransportResponse>)sendRequest:(EVATransportRequest *)request error:(NSError **)error {
    if (request.cancellationToken.isCancelled) {
        if (error) *error = EVATransportError(EVA_TRANSPORT_CANCELLED, nil);
        return nil;
    }
    NSMutableURLRequest *urlRequest = [NSMutableURLRequest requestWithURL:request.URL];
    urlRequest.HTTPMethod = request.method;
    urlRequest.timeoutInterval =
        request.deadline > 0 ? MAX(request.timeout, request.deadline) : EVA_TRANSFER_BACKSTOP;
    urlRequest.HTTPShouldHandleCookies = NO;
    urlRequest.cachePolicy = NSURLRequestReloadIgnoringLocalCacheData;
    [request.headers enumerateKeysAndObjectsUsingBlock:^(NSString *name, NSString *value, BOOL *stop) {
        (void)stop;
        [urlRequest setValue:value forHTTPHeaderField:name];
    }];
    urlRequest.HTTPBody = request.body;

    BOOL get = [request.method isEqualToString:@"GET"];
    BOOL transfer = request.deadline <= 0;
    // A non-GET request goes on a session (so a connection) of its own, never reused: CFNetwork cannot resend it on
    // another connection when a reused one dies. A transfer gets its own session too, whose delegate queue waits
    // while the reader is behind.
    NSURLSession *session = _session;
    EVASessionRouter *router = _router;
    if (!get || transfer) {
        router = [[EVASessionRouter alloc] init];
        session = [NSURLSession sessionWithConfiguration:_configuration delegate:router delegateQueue:[self serialQueue]];
    }
    NSURLSessionDataTask *task = [session dataTaskWithRequest:urlRequest];
    EVAExchange *exchange = [[EVAExchange alloc] initWithTask:task
                                                      request:request
                                                        limit:transfer ? EVA_BUFFER_LIMIT : 0
                                                        drain:EVADrainAllowance(request.body.length, _drainRate)];
    [router registerExchange:exchange];
    [task resume];
    if (session != _session) [session finishTasksAndInvalidate];
    return [exchange waitHead:error] ? exchange : nil;
}

@end
