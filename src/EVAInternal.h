// Private to the SDK and its tests: not installed, not part of the public API.

#import <EmailValidationObjC/EmailValidationObjC.h>

NS_ASSUME_NONNULL_BEGIN

// Fixed messages.
#define EVA_MSG_NOT_JSON @"The API answered with something other than JSON."
#define EVA_MSG_CONNECTION @"The API could not be reached."
#define EVA_MSG_TIMEOUT @"The request timed out."
#define EVA_MSG_ABORTED @"The request was aborted."
#define EVA_MSG_BAD_JOB_ID @"Not a bulk job id (expected job_ followed by 22 letters and digits)."
#define EVA_MSG_RANGE_REFUSED                                                                                         \
    @"This download cannot be fetched in parts: use filter \"all\" (or valid, invalid or unknown alone with "         \
    @"escapeFormulas NO) and columns \"original\" with a range."
#define EVA_MSG_PART_MISMATCH @"The partial download does not match the result file."

/// Seconds on a monotonic clock.
FOUNDATION_EXPORT NSTimeInterval EVAMonotonicNow(void);

FOUNDATION_EXPORT EVAError *EVAMakeError(EVAErrorKind kind, NSInteger status, NSString *code, NSString *message,
                                         NSString *_Nullable requestId, NSNumber *_Nullable retryAfter,
                                         NSError *_Nullable cause);
FOUNDATION_EXPORT EVAError *EVAConnectionError(NSString *code);
FOUNDATION_EXPORT EVAError *EVAErrorFromResponse(NSInteger status, NSDictionary<NSString *, NSString *> *headers,
                                                 NSData *body, NSDate *now, NSString *key);
/// Whether a text holds 12 characters of the key in a row, a shorter key as a whole, or an address (an @, or the %40 a
/// URL has for it): a proxy in front of the API can repeat the request.
FOUNDATION_EXPORT BOOL EVAQuotesRequest(NSString *text, NSString *key);
FOUNDATION_EXPORT NSError *EVAArgumentError(NSString *message);
FOUNDATION_EXPORT EVAErrorKind EVAKindForStatus(NSInteger status);
/// Whole seconds from a Retry-After value against `now`, or nil.
FOUNDATION_EXPORT NSNumber *_Nullable EVAParseRetryAfter(NSString *_Nullable value, NSDate *now);
FOUNDATION_EXPORT BOOL EVAIsJobId(NSString *_Nullable value);

/// An object written with its keys in this order by EVAJSONEncode.
@interface EVAOrderedObject : NSObject
@property (nonatomic, readonly) NSArray<NSString *> *keys;
@property (nonatomic, readonly) NSArray *values;
+ (instancetype)objectWithKeysAndValues:(NSArray *)pairs;
- (NSDictionary *)dictionary;
@end

/// Compact JSON of NSDictionary, EVAOrderedObject, NSArray, NSString, NSNumber, NSNull.
FOUNDATION_EXPORT NSData *EVAJSONEncode(id value);
/// Plain JSON values (EVAOrderedObject turned into NSDictionary).
FOUNDATION_EXPORT id EVAJSONPlain(id value);
FOUNDATION_EXPORT BOOL EVAIsJSONBool(id _Nullable value);

@interface EVAValidationResult (EVAInternal)
+ (nullable instancetype)eva_fromJSON:(id)json;
@end
@interface EVACredits (EVAInternal)
+ (nullable instancetype)eva_fromJSON:(id)json;
@end
@interface EVAUsageResponse (EVAInternal)
+ (nullable instancetype)eva_fromJSON:(id)json;
@end
@interface EVAServiceStatus (EVAInternal)
+ (nullable instancetype)eva_fromJSON:(id)json;
@end
@interface EVABulkJob (EVAInternal)
+ (nullable instancetype)eva_fromJSON:(id)json;
@end
@interface EVAWebhookEvent (EVAInternal)
+ (nullable instancetype)eva_fromJSON:(id)json;
@end

typedef BOOL (^EVASleepBlock)(NSTimeInterval seconds, EVACancellationToken *_Nullable token);

/// Test seams.
@interface EVAClientOptions (EVATesting)
/// Waits `seconds`; returns NO when the token was cancelled meanwhile. Default: a real, cancellable wait.
@property (nonatomic, copy, nullable) EVASleepBlock sleeper;
/// "Now" for Retry-After dates. Default: the system clock.
@property (nonatomic, copy, nullable) NSDate * (^clock)(void);
/// A monotonic "now" in seconds for bulk wait deadlines. Default: EVAMonotonicNow.
@property (nonatomic, copy, nullable) NSTimeInterval (^monotonic)(void);
@end

@interface EVACancellationToken (EVAInternal)
/// Waits up to `seconds`; YES when cancelled.
- (BOOL)eva_waitCancelled:(NSTimeInterval)seconds;
@end

@interface EVAURLSessionTransport (EVATesting)
/// Bytes per second assumed for draining the send buffer (128 KiB/s); tests pass a faster rate.
@property (nonatomic) double drainRate;
@end

FOUNDATION_EXPORT NSTimeInterval EVADrainAllowance(NSUInteger size, double rate);
#define EVA_UPLOAD_RATE (128.0 * 1024.0)

/// One call as the client sends it.
@interface EVACall : NSObject
@property (nonatomic, copy) NSString *method;
@property (nonatomic, copy) NSString *path;
/// Name, value, name, value ...
@property (nonatomic, copy) NSArray<NSString *> *query;
@property (nonatomic, copy, nullable) NSData *body;
@property (nonatomic, copy, nullable) NSString *contentType;
@property (nonatomic, copy) NSString *accept;
@property (nonatomic, copy, nullable) NSString *range;
/// Bulk create only: the service makes one job per key, so the call may be sent again.
@property (nonatomic, copy, nullable) NSString *idempotencyKey;
/// A transfer: idle timeout instead of a whole-attempt deadline.
@property (nonatomic) BOOL transfer;
@property (nonatomic, strong, nullable) EVARequestOptions *options;
/// The status and headers of the last HTTP answer.
@property (nonatomic) NSInteger answeredStatus;
@property (nonatomic, copy, nullable) NSDictionary<NSString *, NSString *> *answeredHeaders;
@end

@interface EVAClient (EVAInternal)
@property (nonatomic, readonly) EVAClientOptions *eva_options;
/// Validates a call's request timeout; NO with an argument error.
- (BOOL)eva_checkOptions:(nullable EVARequestOptions *)options error:(NSError **)error;
/// Sends with the retry rules; a 2xx answer's head, its body unread, or nil with an EVAError.
- (nullable id<EVATransportResponse>)eva_open:(EVACall *)call error:(NSError **)error;
/// Reads a body to its end within the call's bounds (deadline: seconds left, 0 for an idle-bounded transfer).
- (nullable NSData *)eva_readAll:(id<EVATransportResponse>)response call:(EVACall *)call error:(NSError **)error;
/// A JSON call: the parsed JSON object of the 2xx answer.
- (nullable id)eva_JSON:(EVACall *)call error:(NSError **)error;
- (NSTimeInterval)eva_timeoutFor:(nullable EVARequestOptions *)options;
- (NSTimeInterval)eva_monotonicNow;
- (BOOL)eva_sleep:(NSTimeInterval)seconds token:(nullable EVACancellationToken *)token;
- (EVAError *)eva_readFailure:(NSError *)error token:(nullable EVACancellationToken *)token;
@end

@interface EVABulk (EVAInternal)
- (instancetype)initWithEVAClient:(EVAClient *)client;
@end

@interface EVAResultsStream (EVAInternal)
- (instancetype)initWithEVAClient:(EVAClient *)client
                          response:(id<EVATransportResponse>)response
                              call:(EVACall *)call;
@end

NS_ASSUME_NONNULL_END
