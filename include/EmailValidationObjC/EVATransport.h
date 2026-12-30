// The HTTP layer of the client. The built-in EVAURLSessionTransport is used unless you pass your own.

#import <Foundation/Foundation.h>

@class EVACancellationToken;

NS_ASSUME_NONNULL_BEGIN

/// The domain of the two errors a transport returns when no HTTP answer arrived.
FOUNDATION_EXPORT NSErrorDomain const EVATransportErrorDomain;

typedef NS_ENUM(NSInteger, EVATransportErrorCode) {
    /// No answer within the request's bounds.
    EVATransportErrorTimeout = 1,
    /// Network failure: DNS, refused or reset connection, TLS, ...
    EVATransportErrorConnection = 2,
};

/// One HTTP request built by the client. Its description hides the headers (they carry the API key) and the body (it
/// carries checked addresses).
@interface EVATransportRequest : NSObject

@property (nonatomic, readonly, copy) NSString *method;
@property (nonatomic, readonly, copy) NSURL *URL;
/// Header names in lower case; holds `authorization`.
@property (nonatomic, readonly, copy) NSDictionary<NSString *, NSString *> *headers;
/// Nil when the request has no body.
@property (nonatomic, readonly, nullable) NSData *body;
/// Seconds. As an idle timeout it always applies: the attempt fails when connecting takes longer, or when no byte
/// was sent or received for this long.
@property (nonatomic, readonly) NSTimeInterval timeout;
/// Seconds from the moment the request is handed to the transport within which the whole attempt (connect, send,
/// the full answer) must end, or 0 for none. Set for JSON calls, 0 for transfers (a file upload, a results
/// download), which may take longer than `timeout` as long as bytes keep moving.
@property (nonatomic, readonly) NSTimeInterval deadline;
/// The caller's cancellation token, or nil.
@property (nonatomic, readonly, nullable) EVACancellationToken *cancellationToken;

- (instancetype)initWithMethod:(NSString *)method
                           URL:(NSURL *)URL
                       headers:(NSDictionary<NSString *, NSString *> *)headers
                          body:(nullable NSData *)body
                       timeout:(NSTimeInterval)timeout
                      deadline:(NSTimeInterval)deadline
             cancellationToken:(nullable EVACancellationToken *)cancellationToken NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;

@end

/// An HTTP answer whose body is read in chunks, pulled by the reader.
@protocol EVATransportResponse <NSObject>
@property (nonatomic, readonly) NSInteger statusCode;
/// Header names in lower case; several values of one name joined with ", ".
@property (nonatomic, readonly, copy) NSDictionary<NSString *, NSString *> *headers;
/// The next bytes of the body (waiting for them), an empty NSData at the end of the body, or nil with an error.
- (nullable NSData *)readChunk:(NSError **)error;
/// Stops the transfer and releases the connection; a read waiting now returns. Safe from any thread, more than once.
- (void)close;
@end

/// The HTTP layer. Rules for an implementation: send the request as given and never follow redirects (return the
/// 3xx answer); send every non-GET request on a fresh connection that is never reused and never resend a request by
/// yourself; return an EVATransportErrorDomain error (timeout or connection) when no answer arrived; return as soon
/// as the request's cancellation token is cancelled. The client also enforces the request's bounds and its
/// cancellation around a caller's transport, so a transport that ignores them cannot hang a call.
@protocol EVATransport <NSObject>
/// Sends the request and waits for the head of the answer.
- (nullable id<EVATransportResponse>)sendRequest:(EVATransportRequest *)request error:(NSError **)error;
@end

/// The built-in transport on NSURLSession: an ephemeral configuration (no cookies, no cache, no credential storage),
/// a delegate that refuses every redirect (a 3xx comes back as an error), and a session of its own for every non-GET
/// request, so a POST or DELETE is never sent twice on a reused connection. A results download is read from the
/// network only as fast as it is consumed.
@interface EVAURLSessionTransport : NSObject <EVATransport>
- (instancetype)init;
/// Uses a copy of `configuration` (a proxy, for example); cookies, caching and credential storage are turned off.
- (instancetype)initWithConfiguration:(NSURLSessionConfiguration *)configuration NS_DESIGNATED_INITIALIZER;
@end

NS_ASSUME_NONNULL_END
