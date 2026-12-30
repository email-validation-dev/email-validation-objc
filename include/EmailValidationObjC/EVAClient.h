// The email-validation.org client. Every call is synchronous: it blocks the calling thread until the answer (or the
// error) is there. Call it from a background queue, never from the main thread. One client is safe to share between
// threads; construct it once.

#import <Foundation/Foundation.h>
#import <EmailValidationObjC/EVAModels.h>
#import <EmailValidationObjC/EVATransport.h>

@class EVABulk;

NS_ASSUME_NONNULL_BEGIN

/// Cancels calls it is passed to. A call cancelled while it waits for an answer, or between retries or polls, fails at
/// once with EVAErrorKindConnection, code `aborted`, and is never retried.
@interface EVACancellationToken : NSObject
@property (nonatomic, readonly, getter=isCancelled) BOOL cancelled;
/// Cancels every call using this token, now and later. Safe from any thread.
- (void)cancel;
/// Runs `handler` once when the token is cancelled (at once if it already is). For transports. Returns a
/// registration to pass to -removeCancellationHandler:.
- (id)addCancellationHandler:(dispatch_block_t)handler;
- (void)removeCancellationHandler:(id)registration;
@end

/// Client options. Durations are seconds.
@interface EVAClientOptions : NSObject <NSCopying>
/// EVADefaultBaseURL unless set (EVAEUBaseURL for EU data residency). Must be https://, or http:// to localhost,
/// 127.0.0.1 or [::1] only.
@property (nonatomic, copy) NSString *baseURL;
/// Per attempt; default 30. For JSON calls it bounds the whole attempt; for transfers (file upload, results,
/// download) it is an idle timeout. Must be finite and > 0.
@property (nonatomic) NSTimeInterval timeout;
/// Retries after the first attempt; default 2; negative counts as 0.
@property (nonatomic) NSInteger maxRetries;
/// The longest single wait accepted before a retry; default 10; negative counts as 0.
@property (nonatomic) NSTimeInterval maxRetryWait;
/// Your own HTTP layer, or nil for the built-in EVAURLSessionTransport.
@property (nonatomic, strong, nullable) id<EVATransport> transport;
@end

/// Options every call takes.
@interface EVARequestOptions : NSObject
/// Replaces the client's timeout for the attempts of this call (seconds, finite and > 0), or nil.
@property (nonatomic, strong, nullable) NSNumber *requestTimeout;
@property (nonatomic, strong, nullable) EVACancellationToken *cancellationToken;
@end

@interface EVAValidateOptions : EVARequestOptions
/// The IP address the address was submitted from, or nil.
@property (nonatomic, copy, nullable) NSString *ipAddress;
/// Seconds the service may spend on the check (5-15; the server default is 10). Not the client timeout, which should
/// stay a few seconds above it.
@property (nonatomic, strong, nullable) NSNumber *timeout;
/// YES to skip a reused result; the server default is NO.
@property (nonatomic, strong, nullable) NSNumber *fresh;
@end

@interface EVAUsageOptions : EVARequestOptions
/// YYYY-MM-DD (UTC), or nil.
@property (nonatomic, copy, nullable) NSString *from;
@property (nonatomic, copy, nullable) NSString *to;
/// EVAGroupByDay (the server default) or EVAGroupByKey.
@property (nonatomic, copy, nullable) NSString *groupBy;
@end

@interface EVAClient : NSObject

/// Returns nil and an EVAArgumentErrorDomain error for an empty key, a key with anything but visible ASCII, a bad base
/// URL or a timeout that is not finite and > 0. `options` nil means the defaults.
- (nullable instancetype)initWithAPIKey:(NSString *)apiKey
                                options:(nullable EVAClientOptions *)options
                                  error:(NSError **)error NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;

/// The base URL in use, trailing slashes removed.
@property (nonatomic, readonly, copy) NSString *baseURL;
/// Bulk jobs. It keeps its client alive, so it may be kept on its own (`EVABulk *bulk = client.bulk;`).
@property (nonatomic, readonly) EVABulk *bulk;

/// Checks one address (always a POST; the address is never put in a URL).
- (nullable EVAValidationResult *)validateEmail:(NSString *)email
                                        options:(nullable EVAValidateOptions *)options
                                          error:(NSError **)error;
- (nullable EVACredits *)creditsWithOptions:(nullable EVARequestOptions *)options error:(NSError **)error;
- (nullable EVAUsageResponse *)usageWithOptions:(nullable EVAUsageOptions *)options error:(NSError **)error;
- (nullable EVAServiceStatus *)statusWithOptions:(nullable EVARequestOptions *)options error:(NSError **)error;

@end

NS_ASSUME_NONNULL_END
