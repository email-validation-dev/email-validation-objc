// Bulk jobs: upload a list, start it, wait for it, fetch or download its results.

#import <Foundation/Foundation.h>
#import <EmailValidationObjC/EVAClient.h>

NS_ASSUME_NONNULL_BEGIN

/// What a bulk job checks: a list of addresses (sent as JSON) or a file (sent as is, with its length).
@interface EVABulkInput : NSObject
+ (instancetype)inputWithEmails:(NSArray<NSString *> *)emails;
/// File bytes.
+ (instancetype)inputWithData:(NSData *)data;
/// File content (sent as UTF-8); never a path.
+ (instancetype)inputWithText:(NSString *)text;
/// A stream, read to its end once when the job is created, then sent from memory.
+ (instancetype)inputWithStream:(NSInputStream *)stream;
/// A file on disk (a file URL).
+ (instancetype)inputWithFileURL:(NSURL *)fileURL;
- (instancetype)init NS_UNAVAILABLE;
@end

@interface EVABulkCreateOptions : EVARequestOptions
/// EVAContentTypeCSV (the default) or EVAContentTypePlainText; files only.
@property (nonatomic, copy, nullable) NSString *contentType;
/// The address column: an NSNumber (1-512) or an NSString header name.
@property (nonatomic, strong, nullable) id column;
@property (nonatomic, strong, nullable) NSNumber *hasHeader;
/// NO to create the job without starting it; the server default is YES.
@property (nonatomic, strong, nullable) NSNumber *start;
@property (nonatomic, copy, nullable) NSString *webhookEndpointId;
/// Your own Idempotency-Key for this list, 1 to 255 visible ASCII characters without spaces: use the same key for the
/// same list, such as the SHA-256 of the file, and a second run of your program gets the first job instead of a second
/// one. nil sends a new random key, which protects only this call's own retries.
@property (nonatomic, copy, nullable) NSString *idempotencyKey;
@end

@interface EVAResultsOptions : EVARequestOptions
/// nil or @[EVAResultsFilterAll] for every row, @[status] for one status, or several statuses (in this order).
@property (nonatomic, copy, nullable) NSArray<NSString *> *filter;
/// EVAColumnsOriginal (the server default) or EVAColumnsEmailOnly.
@property (nonatomic, copy, nullable) NSString *columns;
/// The server default is YES.
@property (nonatomic, strong, nullable) NSNumber *escapeFormulas;
/// A Range header value such as @"bytes=0-1048575": the answer must then be 206.
@property (nonatomic, copy, nullable) NSString *range;
@end

@interface EVAWaitOptions : EVARequestOptions
/// Seconds between polls; default 5, at least 1.
@property (nonatomic, strong, nullable) NSNumber *interval;
/// Seconds before the wait gives up (EVAErrorKindConnection, code timeout); nil waits without a deadline.
@property (nonatomic, strong, nullable) NSNumber *timeout;
/// Called with every polled job, on the calling thread.
@property (nonatomic, copy, nullable) void (^onProgress)(EVABulkJob *job);
@end

@interface EVADownloadOptions : EVARequestOptions
@property (nonatomic, copy, nullable) NSArray<NSString *> *filter;
@property (nonatomic, copy, nullable) NSString *columns;
@property (nonatomic, strong, nullable) NSNumber *escapeFormulas;
/// Continue this job's partial file (default YES); NO starts it over.
@property (nonatomic) BOOL resume;
@end

/// A results body read in chunks. Each read that waits longer than the timeout fails with code timeout.
@interface EVAResultsStream : NSObject
@property (nonatomic, readonly) NSInteger statusCode;
/// The next bytes, an empty NSData at the end, or nil with an EVAError.
- (nullable NSData *)readChunk:(NSError **)error;
/// Stops the download. Safe more than once.
- (void)close;
- (instancetype)init NS_UNAVAILABLE;
@end

@interface EVABulk : NSObject
- (instancetype)init NS_UNAVAILABLE;

/// Creates a job. It sends an Idempotency-Key, the same on every attempt of the call, so a list sent again after a
/// lost answer makes no second job.
- (nullable EVABulkJob *)createWithInput:(EVABulkInput *)input
                                 options:(nullable EVABulkCreateOptions *)options
                                   error:(NSError **)error;
- (nullable EVABulkJob *)getJob:(NSString *)jobId options:(nullable EVARequestOptions *)options error:(NSError **)error;
/// Starts a job created with start NO, once it is `ready`.
- (nullable EVABulkJob *)startJob:(NSString *)jobId
                          options:(nullable EVARequestOptions *)options
                            error:(NSError **)error;
- (nullable EVABulkJob *)cancelJob:(NSString *)jobId
                           options:(nullable EVARequestOptions *)options
                             error:(NSError **)error;
/// The whole results CSV, unchanged.
- (nullable NSData *)resultsForJob:(NSString *)jobId
                           options:(nullable EVAResultsOptions *)options
                             error:(NSError **)error;
/// The results CSV as a stream; close it when done.
- (nullable EVAResultsStream *)openResultsForJob:(NSString *)jobId
                                         options:(nullable EVAResultsOptions *)options
                                           error:(NSError **)error;
/// Polls the job until it ends, or until it waits in `ready` with an error code (its start was refused).
- (nullable EVABulkJob *)waitForJob:(NSString *)jobId
                            options:(nullable EVAWaitOptions *)options
                              error:(NSError **)error;
/// Downloads the results into `fileURL` through the partial file `<path>.<job id>.<shape>.part` beside it, then
/// moves it onto `fileURL`. On success `bytesWritten` (if given) holds the file's length.
- (BOOL)downloadJob:(NSString *)jobId
          toFileURL:(NSURL *)fileURL
            options:(nullable EVADownloadOptions *)options
       bytesWritten:(nullable int64_t *)bytesWritten
              error:(NSError **)error;
@end

NS_ASSUME_NONNULL_END
