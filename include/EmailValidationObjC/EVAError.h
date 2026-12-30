// Errors of the email-validation.org SDK.
//
// Every failure of an API call comes back as an EVAError (an NSError subclass) in EVAErrorDomain; its `code` is an
// EVAErrorKind. Branch on `kind` or `errorCode`, never on the message. Argument mistakes (an empty API key, a bad
// base URL, a timeout of 0, a bad results filter, ...) are a separate form: a plain NSError in
// EVAArgumentErrorDomain, returned before any request is sent. A bulk download's file problems (a directory at the
// destination, a dangling link, a disk error) are NSErrors in NSPOSIXErrorDomain with the errno as their code.

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// The domain of every API call failure (EVAError).
FOUNDATION_EXPORT NSErrorDomain const EVAErrorDomain;
/// The domain of argument errors, refused before any request.
FOUNDATION_EXPORT NSErrorDomain const EVAArgumentErrorDomain;

/// userInfo keys of an EVAError (also readable as properties).
FOUNDATION_EXPORT NSString *const EVAErrorStatusKey;
FOUNDATION_EXPORT NSString *const EVAErrorCodeKey;
FOUNDATION_EXPORT NSString *const EVAErrorRequestIdKey;
FOUNDATION_EXPORT NSString *const EVAErrorRetryAfterKey;

/// The kind of an EVAError, also its NSError `code`.
typedef NS_ENUM(NSInteger, EVAErrorKind) {
    /// The base kind: a 2xx answer that is not JSON, or a download whose parts do not match (unexpected_response).
    EVAErrorKindUnexpected = 1,
    /// 400, 411, 413, any other 4xx, a malformed bulk job id (status 0), a range answered without 206.
    EVAErrorKindInvalidRequest = 2,
    /// 401
    EVAErrorKindAuthentication = 3,
    /// 402: nothing was charged.
    EVAErrorKindInsufficientCredits = 4,
    /// 403
    EVAErrorKindPermissionDenied = 5,
    /// 404
    EVAErrorKindNotFound = 6,
    /// 409
    EVAErrorKindConflict = 7,
    /// 429
    EVAErrorKindRateLimit = 8,
    /// 503
    EVAErrorKindServiceUnavailable = 9,
    /// 500, any other status of 500 or more, and any other non-2xx status such as a 3xx redirect.
    EVAErrorKindServer = 10,
    /// No HTTP answer: connection_error, timeout, aborted (cancelled), or a wait deadline (timeout).
    EVAErrorKindConnection = 11,
};

/// The codes of EVAArgumentErrorDomain.
typedef NS_ENUM(NSInteger, EVAArgumentErrorCode) {
    EVAArgumentErrorInvalidArgument = 1,
};

/// A failed API call. Its description shows kind, status, code and request id, never the API key, a request body or
/// a checked address; `message` (= localizedDescription) is the bare message.
@interface EVAError : NSError

@property (nonatomic, readonly) EVAErrorKind kind;
/// The HTTP status, or 0 when no answer arrived (or the call was refused before sending).
@property (nonatomic, readonly) NSInteger status;
/// An API error code (EVAErrorCodeRateLimited, ...) or a client code: connection_error, timeout,
/// unexpected_response, aborted.
@property (nonatomic, readonly, copy) NSString *errorCode;
/// The API's message (for people; it may change), or the SDK's fixed text.
@property (nonatomic, readonly, copy) NSString *message;
@property (nonatomic, readonly, copy, nullable) NSString *requestId;
/// Whole seconds from the Retry-After header, or nil when the answer had none (or no usable one).
@property (nonatomic, readonly, nullable) NSNumber *retryAfter;

/// The name of a kind: "RateLimit", "Connection", ...
+ (NSString *)nameOfKind:(EVAErrorKind)kind;

@end

NS_ASSUME_NONNULL_END
