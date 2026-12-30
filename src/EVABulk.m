#import "EVAInternal.h"

#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdlib.h>
#include <sys/stat.h>
#include <unistd.h>

typedef NS_ENUM(NSInteger, EVAInputKind) { EVAInputEmails, EVAInputData, EVAInputText, EVAInputStream, EVAInputFile };

@implementation EVABulkInput {
@public
    EVAInputKind _kind;
    id _value;
}
+ (instancetype)eva_input:(EVAInputKind)kind value:(id)value {
    EVABulkInput *input = [[self alloc] initForEVA];
    input->_kind = kind;
    input->_value = value;
    return input;
}
- (instancetype)initForEVA {
    return [super init];
}
+ (instancetype)inputWithEmails:(NSArray<NSString *> *)emails {
    return [self eva_input:EVAInputEmails value:emails];
}
+ (instancetype)inputWithData:(NSData *)data {
    return [self eva_input:EVAInputData value:data];
}
+ (instancetype)inputWithText:(NSString *)text {
    return [self eva_input:EVAInputText value:text];
}
+ (instancetype)inputWithStream:(NSInputStream *)stream {
    return [self eva_input:EVAInputStream value:stream];
}
+ (instancetype)inputWithFileURL:(NSURL *)fileURL {
    return [self eva_input:EVAInputFile value:fileURL];
}
- (NSString *)description {
    return @"EVABulkInput"; // never the addresses or the file's content
}
@end

@implementation EVABulkCreateOptions
@end
@implementation EVAResultsOptions
@end
@implementation EVAWaitOptions
@end
@implementation EVADownloadOptions
- (instancetype)init {
    if ((self = [super init])) _resume = YES;
    return self;
}
@end

static NSError *EVAFileError(int code, NSString *path, NSString *what) {
    NSString *message = [NSString stringWithFormat:@"%@: %@", what, path];
    return [NSError errorWithDomain:NSPOSIXErrorDomain
                               code:code
                           userInfo:@{NSLocalizedDescriptionKey : message, NSFilePathErrorKey : path}];
}

/// The filter's query value, or nil with an argument error. `shape` gets the filter part of the download shape key.
static BOOL EVACheckFilter(id filter, NSString **query, NSString **shape, NSError **error) {
    *query = nil;
    *shape = @"all";
    if (!filter) return YES;
    NSString *problem = nil;
    if (![filter isKindOfClass:[NSArray class]] || [filter count] == 0) {
        problem = @"filter must be a non-empty array of statuses, or @[EVAResultsFilterAll].";
    } else {
        for (id item in filter)
            if (![item isKindOfClass:[NSString class]]) problem = @"filter must hold strings.";
        if (!problem) {
            NSArray<NSString *> *list = filter;
            if (list.count == 1 && [list[0] isEqualToString:EVAResultsFilterAll]) {
                *query = EVAResultsFilterAll;
                return YES;
            }
            for (NSString *item in list)
                if (!EVAIsStatus(item))
                    problem = [NSString stringWithFormat:@"filter holds \"%@\", which is not one of all, valid, "
                                                         @"invalid, catch_all, unknown, disposable (all alone).",
                                                         item];
            if (!problem) {
                *query = [list componentsJoinedByString:@","];
                *shape = [list componentsJoinedByString:@"+"];
                return YES;
            }
        }
    }
    if (error) *error = EVAArgumentError(problem);
    return NO;
}

#pragma mark - Results stream

@implementation EVAResultsStream {
    EVAClient *_client;
    id<EVATransportResponse> _response;
    EVACall *_call;
}

- (instancetype)initWithEVAClient:(EVAClient *)client response:(id<EVATransportResponse>)response call:(EVACall *)call {
    if ((self = [super init])) {
        _client = client;
        _response = response;
        _call = call;
    }
    return self;
}

- (NSInteger)statusCode {
    return _response.statusCode;
}

- (NSData *)readChunk:(NSError **)error {
    EVACancellationToken *token = _call.options.cancellationToken;
    if (token.isCancelled) {
        [_response close];
        if (error) *error = EVAConnectionError(@"aborted");
        return nil;
    }
    NSError *failure = nil;
    NSData *chunk = [_response readChunk:&failure];
    if (!chunk) {
        [_response close];
        if (error) *error = [_client eva_readFailure:failure token:token];
    }
    return chunk;
}

- (void)close {
    [_response close];
}

- (void)dealloc {
    [_response close];
}

@end

#pragma mark - Bulk

@implementation EVABulk {
    // Strong: the client keeps its bulk only weakly (EVAClient.m), so `client.bulk` alone keeps the client alive.
    EVAClient *_client;
}

- (instancetype)initWithEVAClient:(EVAClient *)client {
    if ((self = [super init])) _client = client;
    return self;
}

- (EVAClient *)client {
    return _client;
}

- (BOOL)eva_checkJob:(NSString *)jobId options:(EVARequestOptions *)options error:(NSError **)error {
    if (![self.client eva_checkOptions:options error:error]) return NO;
    if (!EVAIsJobId(jobId)) {
        if (error)
            *error = EVAMakeError(EVAErrorKindInvalidRequest, 0, @"invalid_request", EVA_MSG_BAD_JOB_ID, nil, nil, nil);
        return NO;
    }
    return YES;
}

- (EVABulkJob *)eva_job:(NSString *)method path:(NSString *)path options:(EVARequestOptions *)options error:(NSError **)error {
    EVACall *call = [[EVACall alloc] init];
    call.method = method;
    call.path = path;
    call.options = options;
    id json = [self.client eva_JSON:call error:error];
    return json ? [EVABulkJob eva_fromJSON:json] : nil;
}

- (EVABulkJob *)getJob:(NSString *)jobId options:(EVARequestOptions *)options error:(NSError **)error {
    if (![self eva_checkJob:jobId options:options error:error]) return nil;
    return [self eva_job:@"GET" path:[@"/v1/bulk/" stringByAppendingString:jobId] options:options error:error];
}

- (EVABulkJob *)startJob:(NSString *)jobId options:(EVARequestOptions *)options error:(NSError **)error {
    if (![self eva_checkJob:jobId options:options error:error]) return nil;
    return [self eva_job:@"POST" path:[NSString stringWithFormat:@"/v1/bulk/%@/start", jobId] options:options error:error];
}

- (EVABulkJob *)cancelJob:(NSString *)jobId options:(EVARequestOptions *)options error:(NSError **)error {
    if (![self eva_checkJob:jobId options:options error:error]) return nil;
    return [self eva_job:@"DELETE" path:[@"/v1/bulk/" stringByAppendingString:jobId] options:options error:error];
}

/// The caller's Idempotency-Key, checked (a line break would add a header), a new random one, or nil with an error.
static NSString *EVAListKey(NSString *given, NSError **error) {
    if (!given) {
        uint8_t bytes[16];
        arc4random_buf(bytes, sizeof bytes); // the system's secure random source
        NSMutableString *key = [NSMutableString string];
        for (size_t i = 0; i < sizeof bytes; i++) [key appendFormat:@"%02x", bytes[i]];
        return key;
    }
    BOOL valid = [given isKindOfClass:[NSString class]] && given.length >= 1 && given.length <= 255;
    for (NSUInteger i = 0; valid && i < given.length; i++) {
        unichar c = [given characterAtIndex:i];
        valid = c >= '!' && c <= '~';
    }
    if (valid) return given;
    if (error) *error = EVAArgumentError(@"idempotencyKey must be 1 to 255 visible ASCII characters without spaces.");
    return nil;
}

- (EVABulkJob *)createWithInput:(EVABulkInput *)input options:(EVABulkCreateOptions *)options error:(NSError **)error {
    EVAClient *client = self.client;
    if (![client eva_checkOptions:options error:error]) return nil;
    if (![input isKindOfClass:[EVABulkInput class]]) {
        if (error) *error = EVAArgumentError(@"Pass exactly one input: a list of addresses or a file.");
        return nil;
    }
    EVABulkCreateOptions *opts = [options isKindOfClass:[EVABulkCreateOptions class]] ? options : nil;
    NSString *contentType = opts.contentType ?: EVAContentTypeCSV;
    if (![contentType isKindOfClass:[NSString class]] ||
        !([contentType isEqualToString:EVAContentTypeCSV] || [contentType isEqualToString:EVAContentTypePlainText])) {
        if (error) *error = EVAArgumentError(@"contentType must be text/csv or text/plain.");
        return nil;
    }
    NSMutableArray *query = [NSMutableArray array];
    if (opts.column) {
        if ([opts.column isKindOfClass:[NSNumber class]] && !EVAIsJSONBool(opts.column)) {
            [query addObjectsFromArray:@[ @"column", [NSString stringWithFormat:@"%lld", [opts.column longLongValue]] ]];
        } else if ([opts.column isKindOfClass:[NSString class]]) {
            [query addObjectsFromArray:@[ @"column", opts.column ]];
        } else {
            if (error) *error = EVAArgumentError(@"column must be a column number or a header name.");
            return nil;
        }
    }
    if (opts.hasHeader) [query addObjectsFromArray:@[ @"has_header", opts.hasHeader.boolValue ? @"true" : @"false" ]];
    if (opts.start) [query addObjectsFromArray:@[ @"start", opts.start.boolValue ? @"true" : @"false" ]];
    if (opts.webhookEndpointId) [query addObjectsFromArray:@[ @"webhook_endpoint_id", opts.webhookEndpointId ]];

    EVACall *call = [[EVACall alloc] init];
    call.method = @"POST";
    call.path = @"/v1/bulk";
    call.query = query;
    call.options = options;
    call.idempotencyKey = EVAListKey(opts.idempotencyKey, error);
    if (!call.idempotencyKey) return nil;
    id value = input->_value;
    NSData *body = nil;
    switch (input->_kind) {
    case EVAInputEmails: {
        BOOL ok = [value isKindOfClass:[NSArray class]];
        for (id item in ok ? value : @[])
            if (![item isKindOfClass:[NSString class]]) ok = NO;
        if (!ok) {
            if (error) *error = EVAArgumentError(@"emails must be an array of strings.");
            return nil;
        }
        call.body = EVAJSONEncode([EVAOrderedObject objectWithKeysAndValues:@[ @"emails", value ]]);
        call.contentType = @"application/json";
        id json = [client eva_JSON:call error:error];
        return json ? [EVABulkJob eva_fromJSON:json] : nil;
    }
    case EVAInputData:
        body = [value isKindOfClass:[NSData class]] ? value : nil;
        break;
    case EVAInputText:
        body = [value isKindOfClass:[NSString class]] ? [value dataUsingEncoding:NSUTF8StringEncoding] : nil;
        break;
    case EVAInputStream: {
        if (![value isKindOfClass:[NSInputStream class]]) break;
        NSInputStream *stream = value;
        if (stream.streamStatus == NSStreamStatusNotOpen) [stream open];
        NSMutableData *buffer = [NSMutableData data];
        uint8_t chunk[65536];
        NSInteger n;
        while ((n = [stream read:chunk maxLength:sizeof chunk]) > 0) [buffer appendBytes:chunk length:(NSUInteger)n];
        if (n < 0) {
            if (error) *error = stream.streamError ?: EVAFileError(EIO, @"stream", @"The stream could not be read");
            return nil;
        }
        body = buffer;
        break;
    }
    case EVAInputFile: {
        if (![value isKindOfClass:[NSURL class]] || ![value isFileURL]) break;
        NSError *readError = nil;
        body = [NSData dataWithContentsOfURL:value options:NSDataReadingMappedIfSafe error:&readError];
        if (!body) {
            if (error) *error = readError;
            return nil;
        }
        break;
    }
    }
    if (!body) {
        if (error) *error = EVAArgumentError(@"The file input has the wrong type.");
        return nil;
    }
    call.body = body;
    call.contentType = contentType;
    call.transfer = YES;
    // The answer is read inside the retry loop, so one cut part-way is sent again too.
    id json = [client eva_JSON:call error:error];
    return json ? [EVABulkJob eva_fromJSON:json] : nil;
}

/// The results call, checked; nil with an error.
- (EVACall *)eva_resultsCall:(NSString *)jobId
                      filter:(id)filter
                     columns:(NSString *)columns
              escapeFormulas:(NSNumber *)escapeFormulas
                     options:(EVARequestOptions *)options
                       shape:(NSString **)shape
                       error:(NSError **)error {
    if (![self eva_checkJob:jobId options:options error:error]) return nil;
    NSString *filterQuery = nil, *filterShape = nil;
    if (!EVACheckFilter(filter, &filterQuery, &filterShape, error)) return nil;
    NSMutableArray *query = [NSMutableArray array];
    if (filterQuery) [query addObjectsFromArray:@[ @"filter", filterQuery ]];
    if (columns) [query addObjectsFromArray:@[ @"columns", columns ]];
    if (escapeFormulas) [query addObjectsFromArray:@[ @"escape_formulas", escapeFormulas.boolValue ? @"true" : @"false" ]];
    if (shape) {
        NSString *cols = [columns isEqualToString:EVAColumnsEmailOnly] ? EVAColumnsEmailOnly : EVAColumnsOriginal;
        NSString *escaping = (!escapeFormulas || escapeFormulas.boolValue) ? @"escaped" : @"raw";
        *shape = [NSString stringWithFormat:@"%@-%@-%@", filterShape, cols, escaping];
    }
    EVACall *call = [[EVACall alloc] init];
    call.method = @"GET";
    call.path = [NSString stringWithFormat:@"/v1/bulk/%@/results", jobId];
    call.query = query;
    call.accept = @"text/csv";
    call.transfer = YES;
    call.options = options;
    return call;
}

- (id<EVATransportResponse>)eva_openResults:(NSString *)jobId options:(EVAResultsOptions *)options error:(NSError **)error {
    EVAResultsOptions *opts = [options isKindOfClass:[EVAResultsOptions class]] ? options : nil;
    EVACall *call = [self eva_resultsCall:jobId
                                   filter:opts.filter
                                  columns:opts.columns
                           escapeFormulas:opts.escapeFormulas
                                  options:options
                                    shape:NULL
                                    error:error];
    if (!call) return nil;
    call.range = opts.range;
    id<EVATransportResponse> response = [self.client eva_open:call error:error];
    if (!response) return nil;
    if (opts.range && response.statusCode != 206) {
        // The whole file came back: refused without reading it.
        NSInteger status = response.statusCode;
        NSString *requestId = call.answeredHeaders[@"x-request-id"];
        [response close];
        if (error)
            *error = EVAMakeError(EVAErrorKindInvalidRequest, status, @"invalid_request", EVA_MSG_RANGE_REFUSED,
                                  requestId, nil, nil);
        return nil;
    }
    return response;
}

- (NSData *)resultsForJob:(NSString *)jobId options:(EVAResultsOptions *)options error:(NSError **)error {
    id<EVATransportResponse> response = [self eva_openResults:jobId options:options error:error];
    if (!response) return nil;
    EVACall *call = [[EVACall alloc] init];
    call.options = options;
    return [self.client eva_readAll:response call:call error:error];
}

- (EVAResultsStream *)openResultsForJob:(NSString *)jobId options:(EVAResultsOptions *)options error:(NSError **)error {
    id<EVATransportResponse> response = [self eva_openResults:jobId options:options error:error];
    if (!response) return nil;
    EVACall *call = [[EVACall alloc] init];
    call.options = options;
    return [[EVAResultsStream alloc] initWithEVAClient:self.client response:response call:call];
}

- (EVABulkJob *)waitForJob:(NSString *)jobId options:(EVAWaitOptions *)options error:(NSError **)error {
    EVAClient *client = self.client;
    if (![self eva_checkJob:jobId options:options error:error]) return nil;
    EVAWaitOptions *opts = [options isKindOfClass:[EVAWaitOptions class]] ? options : nil;
    NSTimeInterval interval = opts.interval ? MAX(1.0, opts.interval.doubleValue) : 5.0;
    if (!(interval >= 1.0)) interval = 5.0;
    BOOL hasDeadline = opts.timeout != nil;
    NSTimeInterval deadline = hasDeadline ? [client eva_monotonicNow] + opts.timeout.doubleValue : 0;
    while (YES) {
        EVABulkJob *job = [self getJob:jobId options:options error:error];
        if (!job) return nil;
        if (opts.onProgress) opts.onProgress(job);
        if (job.terminal) return job;
        if ([job.status isEqualToString:EVABulkJobStatusReady] && job.errorCode.length > 0) return job;
        if (hasDeadline && [client eva_monotonicNow] + interval > deadline) {
            // the status only when it is one of ours: the answer could quote the key
            NSString *state = [EVABulkJobStatuses() containsObject:job.status] ? job.status : @"in an unknown state";
            if (error)
                *error = EVAMakeError(EVAErrorKindConnection, 0, @"timeout",
                                      [NSString stringWithFormat:@"Bulk job %@ is still %@.", jobId, state], nil,
                                      nil, nil);
            return nil;
        }
        if (![client eva_sleep:interval token:options.cancellationToken]) {
            if (error) *error = EVAConnectionError(@"aborted");
            return nil;
        }
    }
}

#pragma mark Download

static BOOL EVAWriteAll(int fd, NSData *data) {
    const uint8_t *bytes = data.bytes;
    NSUInteger left = data.length;
    while (left > 0) {
        ssize_t n = write(fd, bytes, left);
        if (n < 0) {
            if (errno == EINTR) continue;
            return NO;
        }
        bytes += n;
        left -= (NSUInteger)n;
    }
    return YES;
}

/// "bytes <start>-<last>/<total>" with start == size, last >= start, total > last.
static BOOL EVAContentRange(NSString *value, long long size, long long *total) {
    if (![value hasPrefix:@"bytes "]) return NO;
    NSString *rest = [value substringFromIndex:6];
    NSArray<NSString *> *slash = [rest componentsSeparatedByString:@"/"];
    if (slash.count != 2) return NO;
    NSArray<NSString *> *dash = [slash[0] componentsSeparatedByString:@"-"];
    if (dash.count != 2) return NO;
    long long numbers[3];
    NSArray<NSString *> *parts = @[ dash[0], dash[1], slash[1] ];
    for (NSUInteger i = 0; i < 3; i++) {
        NSString *p = parts[i];
        if (p.length == 0 || p.length > 18) return NO;
        long long v = 0;
        for (NSUInteger k = 0; k < p.length; k++) {
            unichar c = [p characterAtIndex:k];
            if (c < '0' || c > '9') return NO;
            v = v * 10 + (c - '0');
        }
        numbers[i] = v;
    }
    if (numbers[0] != size || numbers[1] < numbers[0] || numbers[2] <= numbers[1]) return NO;
    *total = numbers[2];
    return YES;
}

- (BOOL)downloadJob:(NSString *)jobId
          toFileURL:(NSURL *)fileURL
            options:(EVADownloadOptions *)options
       bytesWritten:(int64_t *)bytesWritten
              error:(NSError **)error {
    EVAClient *client = self.client;
    EVADownloadOptions *opts = [options isKindOfClass:[EVADownloadOptions class]] ? options : nil;
    BOOL resume = opts ? opts.resume : YES;
    NSString *shape = nil;
    EVACall *call = [self eva_resultsCall:jobId
                                   filter:opts.filter
                                  columns:opts.columns
                           escapeFormulas:opts.escapeFormulas
                                  options:options
                                    shape:&shape
                                    error:error];
    if (!call) return NO;
    if (![fileURL isKindOfClass:[NSURL class]] || !fileURL.isFileURL || fileURL.path.length == 0) {
        if (error) *error = EVAArgumentError(@"fileURL must be a file URL.");
        return NO;
    }
    BOOL oneStatus = opts.filter.count == 1 && [@[ EVAStatusValid, EVAStatusInvalid, EVAStatusUnknown ]
                                                   containsObject:opts.filter[0]];
    BOOL all = !opts.filter || [opts.filter isEqualToArray:@[ EVAResultsFilterAll ]];
    BOOL raw = opts.escapeFormulas && !opts.escapeFormulas.boolValue;
    BOOL resumable = [shape containsString:@"-original-"] && (all || (oneStatus && raw));

    // The destination: a symbolic link is resolved; anything but a regular file is refused.
    NSString *dest = fileURL.path;
    struct stat st;
    BOOL destExists = NO;
    mode_t destMode = 0;
    if (lstat(dest.fileSystemRepresentation, &st) == 0) {
        if (S_ISLNK(st.st_mode)) {
            char resolved[PATH_MAX];
            if (!realpath(dest.fileSystemRepresentation, resolved)) {
                if (error) *error = EVAFileError(errno, dest, @"The destination link does not resolve");
                return NO;
            }
            dest = [[NSFileManager defaultManager] stringWithFileSystemRepresentation:resolved length:strlen(resolved)];
            if (stat(resolved, &st) != 0) {
                if (error) *error = EVAFileError(errno, dest, @"The destination cannot be read");
                return NO;
            }
        }
        if (!S_ISREG(st.st_mode)) {
            if (error)
                *error = EVAFileError(S_ISDIR(st.st_mode) ? EISDIR : EINVAL, dest, @"The destination is not a regular file");
            return NO;
        }
        destExists = YES;
        destMode = st.st_mode & 07777;
    } else if (errno != ENOENT) {
        if (error) *error = EVAFileError(errno, dest, @"The destination cannot be read");
        return NO;
    }

    // The partial file: never opened through a link; continued only when it is ours, with one name.
    NSString *part = [NSString stringWithFormat:@"%@.%@.%@.part", dest, jobId, shape];
    const char *partPath = part.fileSystemRepresentation;
    int fd = -1;
    long long size = 0;
    struct stat ps;
    if (lstat(partPath, &ps) == 0) {
        if (!S_ISREG(ps.st_mode)) {
            if (error) *error = EVAFileError(EEXIST, part, @"The partial file's name holds something else than a file");
            return NO;
        }
        if (resume && resumable && ps.st_uid == geteuid() && ps.st_nlink == 1 && ps.st_size > 0) {
            fd = open(partPath, O_WRONLY | O_NOFOLLOW | O_CLOEXEC);
            struct stat fs;
            if (fd < 0 || fstat(fd, &fs) != 0 || fs.st_dev != ps.st_dev || fs.st_ino != ps.st_ino ||
                fs.st_nlink != 1 || fs.st_size != ps.st_size || !S_ISREG(fs.st_mode) || fchmod(fd, 0600) != 0) {
                int code = fd < 0 ? errno : EBUSY;
                if (fd >= 0) close(fd);
                if (error) *error = EVAFileError(code, part, @"The partial file changed while it was opened");
                return NO;
            }
            size = ps.st_size;
        }
    } else if (errno != ENOENT) {
        if (error) *error = EVAFileError(errno, part, @"The partial file cannot be read");
        return NO;
    }

    if (size > 0) call.range = [NSString stringWithFormat:@"bytes=%lld-", size];
    NSError *failure = nil;
    id<EVATransportResponse> response = [client eva_open:call error:&failure];
    BOOL complete = NO;
    if (!response) {
        EVAError *apiError = [failure isKindOfClass:[EVAError class]] ? (EVAError *)failure : nil;
        if (size > 0 && apiError.status == 416) {
            if ([call.answeredHeaders[@"content-range"] isEqualToString:[NSString stringWithFormat:@"bytes */%lld", size]]) {
                complete = YES;
            } else {
                // Another 416: the part is not this file's; dropped. fd is closed here once, never again below.
                close(fd);
                fd = -1;
                unlink(partPath);
            }
        }
        if (!complete) {
            if (fd >= 0) close(fd);
            if (error) *error = failure;
            return NO;
        }
    }
    struct stat mine;
    if (!complete) {
        NSInteger status = response.statusCode;
        long long total = -1;
        if (size > 0 && status == 206) {
            if (!EVAContentRange(response.headers[@"content-range"], size, &total)) {
                NSString *requestId = call.answeredHeaders[@"x-request-id"];
                [response close];
                close(fd);
                if (error)
                    *error = EVAMakeError(EVAErrorKindUnexpected, status, @"unexpected_response", EVA_MSG_PART_MISMATCH,
                                          requestId, nil, nil);
                return NO;
            }
            off_t end = lseek(fd, 0, SEEK_END);
            if (end != size) {
                // Not where the part ended when it was opened: it changed meanwhile (or cannot be seeked).
                int code = end < 0 ? errno : EBUSY;
                [response close];
                close(fd);
                if (error) *error = EVAFileError(code, part, @"The partial file cannot be written");
                return NO;
            }
        } else if (fd >= 0) {
            // The whole file came back: the part starts over.
            if (ftruncate(fd, 0) != 0 || lseek(fd, 0, SEEK_SET) != 0) {
                int code = errno;
                [response close];
                close(fd);
                if (error) *error = EVAFileError(code, part, @"The partial file cannot be written");
                return NO;
            }
        } else {
            unlink(partPath);
            fd = open(partPath, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0600);
            if (fd < 0) {
                int code = errno;
                [response close];
                if (error) *error = EVAFileError(code, part, @"The partial file cannot be created");
                return NO;
            }
        }
        // The body, chunk by chunk, into the part.
        while (YES) {
            NSError *readError = nil;
            NSData *chunk = [response readChunk:&readError];
            NSError *stop = nil;
            if (!chunk) stop = [client eva_readFailure:readError token:options.cancellationToken];
            else if (chunk.length == 0) break;
            else if (!EVAWriteAll(fd, chunk)) stop = EVAFileError(errno, part, @"The partial file cannot be written");
            if (stop) {
                [response close];
                close(fd);
                if (!resumable) unlink(partPath);
                if (error) *error = stop;
                return NO;
            }
        }
        [response close];
        if (total >= 0) {
            struct stat now;
            if (fstat(fd, &now) != 0 || now.st_size != total) {
                close(fd);
                if (error)
                    *error = EVAMakeError(EVAErrorKindUnexpected, status, @"unexpected_response", EVA_MSG_PART_MISMATCH,
                                          call.answeredHeaders[@"x-request-id"], nil, nil);
                return NO;
            }
        }
    }
    // Still the very file written, by name and without following a link; then the destination's mode, and the move.
    struct stat byName;
    if (fstat(fd, &mine) != 0 || lstat(partPath, &byName) != 0 || !S_ISREG(byName.st_mode) ||
        byName.st_dev != mine.st_dev || byName.st_ino != mine.st_ino || byName.st_nlink != 1) {
        close(fd);
        if (error) *error = EVAFileError(EBUSY, part, @"The partial file was replaced during the download");
        return NO;
    }
    if (destExists && fchmod(fd, destMode) != 0) {
        int code = errno;
        close(fd);
        if (error) *error = EVAFileError(code, part, @"The partial file's permissions cannot be set");
        return NO;
    }
    close(fd);
    if (rename(partPath, dest.fileSystemRepresentation) != 0) {
        if (error) *error = EVAFileError(errno, dest, @"The download cannot be moved onto the destination");
        return NO;
    }
    if (stat(dest.fileSystemRepresentation, &st) != 0) {
        if (error) *error = EVAFileError(errno, dest, @"The destination cannot be read");
        return NO;
    }
    if (bytesWritten) *bytesWritten = (int64_t)st.st_size;
    return YES;
}

@end
