// Webhook verification (the Standard Webhooks scheme).

#import <Foundation/Foundation.h>
#import <EmailValidationObjC/EVAModels.h>

NS_ASSUME_NONNULL_BEGIN

/// The domain of webhook verification failures (not an EVAError).
FOUNDATION_EXPORT NSErrorDomain const EVAWebhookErrorDomain;

typedef NS_ENUM(NSInteger, EVAWebhookErrorCode) {
    EVAWebhookErrorMissingHeaders = 1,
    EVAWebhookErrorInvalidTimestamp = 2,
    EVAWebhookErrorTimestampOutOfTolerance = 3,
    EVAWebhookErrorMissingSecret = 4,
    EVAWebhookErrorInvalidSecret = 5,
    EVAWebhookErrorNoMatchingSignature = 6,
    EVAWebhookErrorInvalidBody = 7,
};

@interface EVAWebhooks : NSObject
- (instancetype)init NS_UNAVAILABLE;

/// Verifies a delivery and returns its event. `payload` is the raw request body. `headers` is an NSDictionary whose
/// values are NSString or NSArray<NSString *>, an NSHTTPURLResponse or an NSURLRequest; names match in any case.
+ (nullable EVAWebhookEvent *)verifyPayload:(NSData *)payload
                                    headers:(id)headers
                                     secret:(NSString *)secret
                                      error:(NSError **)error;
/// The same with a tolerance in seconds (EVADefaultWebhookTolerance by default) and a "now" (nil: the current time).
+ (nullable EVAWebhookEvent *)verifyPayload:(NSData *)payload
                                    headers:(id)headers
                                     secret:(NSString *)secret
                                  tolerance:(NSTimeInterval)tolerance
                                        now:(nullable NSDate *)now
                                      error:(NSError **)error;
/// The payload as a string (its UTF-8 bytes are verified).
+ (nullable EVAWebhookEvent *)verifyPayloadString:(NSString *)payload
                                          headers:(id)headers
                                           secret:(NSString *)secret
                                            error:(NSError **)error;
/// "v1,<base64>" for local testing.
+ (nullable NSString *)signMessageId:(NSString *)messageId
                           timestamp:(int64_t)timestamp
                             payload:(NSData *)payload
                              secret:(NSString *)secret
                               error:(NSError **)error;
@end

NS_ASSUME_NONNULL_END
