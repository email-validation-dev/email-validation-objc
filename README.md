# email-validation.org Objective-C SDK

The official Objective-C client for the email-validation.org API: validate addresses, run bulk jobs, read credits,
usage and service status, and verify webhooks. Foundation only (NSURLSession, NSJSONSerialization, CommonCrypto), no
other dependency, ARC. Minimum macOS 11 and iOS 14; the test suite runs on macOS with Apple clang.

Docs: https://email-validation.org/docs/sdks/objective-c/

## Install

On a Mac, build the library and link your program with it:

```bash
git clone --depth 1 --branch v1.0.2 https://github.com/email-validation-dev/email-validation-objc.git
make -C email-validation-objc
clang -fobjc-arc -Iemail-validation-objc/include app.m email-validation-objc/build/libEmailValidationObjC.a -framework Foundation -o app
```

In Xcode, drag the folders `include` and `src` into your project instead, and add `include` to the header search paths.

It is not in CocoaPods' own list of pods. A `Podfile` can name the repository (not tried with CocoaPods yet):

```ruby
pod 'EmailValidationObjC', :git => 'https://github.com/email-validation-dev/email-validation-objc.git', :tag => 'v1.0.2'
```

In your code, `#import <EmailValidationObjC/EmailValidationObjC.h>`. Every call is
synchronous: it blocks the calling thread, so call it from a background queue, never from the main thread.

## Quick start

```objc
#import <EmailValidationObjC/EmailValidationObjC.h>
#include <stdio.h>

int main(void) {
    @autoreleasepool {
        NSString *apiKey = NSProcessInfo.processInfo.environment[@"EV_API_KEY"];
        NSError *error = nil;
        EVAClient *client = [[EVAClient alloc] initWithAPIKey:apiKey ?: @"" options:nil error:&error];
        EVAValidationResult *result =
            [client validateEmail:@"accepted@sandbox.email-validation.org" options:nil error:&error];
        if (!result) {
            fprintf(stderr, "%s\n", error.description.UTF8String);
            return 1;
        }
        printf("%s %s %s\n", result.status.UTF8String, result.reason.UTF8String, result.action.UTF8String);
        return 0;
    }
}
```

Every result has one of five statuses: `valid`, `invalid`, `catch_all`, `unknown` or `disposable`, with a reason and
the action to take (`send`, `send_with_caution`, `remove` or `retry_later`).

## Client options

```objc
EVAClientOptions *options = [[EVAClientOptions alloc] init];
options.baseURL = EVAEUBaseURL;  // EU data residency; EVADefaultBaseURL otherwise
options.timeout = 30;            // seconds per attempt
options.maxRetries = 2;          // retries after the first attempt
options.maxRetryWait = 10;       // the longest Retry-After wait accepted
NSError *error = nil;
EVAClient *euClient = [[EVAClient alloc] initWithAPIKey:@"..." options:options error:&error];
NSLog(@"%@ %@", euClient, client);
```

- `apiKey`: required, visible ASCII characters only (no whitespace). An empty key, a bad base URL or a timeout that is not above 0 returns nil
  with an `EVAArgumentErrorDomain` error.
- `baseURL`: `https://` only (`http://` to `localhost`, `127.0.0.1` or `[::1]` for local tests).
- `timeout`: for JSON calls it bounds the whole attempt (connect, send, the full answer); for transfers (a file upload,
  results, a download) it is an idle timeout: the attempt fails only when no byte moved for that long.
- `requestTimeout` on any call's options replaces `timeout` for that call.
- `maxRetries`, `maxRetryWait`: see "Retries, timeouts and cancellation".
- `transport`: your own HTTP layer (see "Bring your own HTTP client").

## Validate an address

Keep the API key on your server: never ship it inside an app. An iOS or macOS app you give to other people calls
your own backend, which holds the key and calls the API.

```objc
EVAValidateOptions *options = [[EVAValidateOptions alloc] init];
options.ipAddress = @"203.0.113.7";
options.timeout = @10;   // seconds the service may spend (5-15, server default 10)
options.fresh = @YES;    // skip a reused result
NSError *error = nil;
EVAValidationResult *result = [client validateEmail:@"accepted@sandbox.email-validation.org" options:options error:&error];
if ([result.action isEqualToString:EVAActionRemove]) printf("remove %s\n", result.email.UTF8String);
if (result.didYouMean) printf("did you mean %s?\n", result.didYouMean.UTF8String);
```

The address always goes in a POST body, never in a URL.

## Credits, usage and status

```objc
NSError *error = nil;
EVACredits *credits = [client creditsWithOptions:nil error:&error];
printf("balance %lld\n", credits.balance);

EVAUsageOptions *usageOptions = [[EVAUsageOptions alloc] init];
usageOptions.from = @"2026-10-01";
usageOptions.to = @"2026-10-31";
usageOptions.groupBy = EVAGroupByKey;
EVAUsageResponse *usage = [client usageWithOptions:usageOptions error:&error];
for (EVAUsageByKey *key in usage.keys) printf("%s %lld\n", key.keyId.UTF8String, key.creditsUsed);

EVAServiceStatus *status = [client statusWithOptions:nil error:&error];
printf("%s\n", status.status.UTF8String);
```

## Bulk jobs

Create a job from a list (sent as JSON) and wait for it:

```objc
NSError *error = nil;
EVABulkInput *list = [EVABulkInput inputWithEmails:@[
    @"accepted@sandbox.email-validation.org", @"catch_all@sandbox.email-validation.org"
]];
EVABulkJob *job = [client.bulk createWithInput:list options:nil error:&error];
EVAWaitOptions *wait = [[EVAWaitOptions alloc] init];
wait.onProgress = ^(EVABulkJob *polled) {
    printf("%s %lld\n", polled.status.UTF8String, polled.processed);
};
job = job ? [client.bulk waitForJob:job.jobId options:wait error:&error] : nil;

if ([job.status isEqualToString:EVABulkJobStatusCompleted]) {
    // all rows, to a file, resumed after an interruption: mail only the rows whose ev_action is "send"
    int64_t bytes = 0;
    if (![client.bulk downloadJob:job.jobId
                        toFileURL:[NSURL fileURLWithPath:@"results.csv"]
                          options:nil
                     bytesWritten:&bytes
                            error:&error]) {
        fprintf(stderr, "%s\n", error.description.UTF8String);
        exit(1);
    }
    printf("%lld bytes in results.csv\n", bytes);
} else if (job) {
    // failed, cancelled or expired; or still ready: it could not start, e.g. insufficient_credits
    // (buy credits, then startJob:)
    fprintf(stderr, "job %s: %s (%s)\n", job.jobId.UTF8String, job.status.UTF8String, (job.errorCode ?: @"-").UTF8String);
    exit(1);
} else {
    fprintf(stderr, "%s\n", error.description.UTF8String);
    exit(1);
}
```

A file goes as is, with its length: `inputWithData:`, `inputWithText:` (content, never a path), `inputWithStream:`
(read to its end once, then sent from memory) or `inputWithFileURL:`. Create it without starting and poll until it is
`ready` (with a deadline):

```objc
NSError *error = nil;
EVABulkCreateOptions *create = [[EVABulkCreateOptions alloc] init];
create.contentType = EVAContentTypeCSV;
create.column = @"email";
create.start = @NO;
EVABulkJob *job = [client.bulk createWithInput:[EVABulkInput inputWithFileURL:[NSURL fileURLWithPath:@"list.csv"]]
                                       options:create
                                         error:&error];
NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:300];
while (job && [job.status isEqualToString:EVABulkJobStatusAnalyzing] && deadline.timeIntervalSinceNow > 0) {
    [NSThread sleepForTimeInterval:2];
    job = [client.bulk getJob:job.jobId options:nil error:&error];
}
if (![job.status isEqualToString:EVABulkJobStatusReady]) {
    // still analyzing at the deadline, or failed
    printf("not ready: %s\n", job ? job.status.UTF8String : error.description.UTF8String);
    return;
}
printf("%s: %lld addresses to check\n", job.jobId.UTF8String, job.uniqueEmails.longLongValue);
```

Stop here and look at the number: nothing has started, and nothing is charged yet. Starting a list of your own spends
credits, at most one for each address counted. To start it, use the id printed above:

```objc
NSError *error = nil;
NSString *jobId = @"job_3Fv8QpL2xM7nC1rT9kW4yB"; // the id printed above
EVABulkJob *job = [client.bulk startJob:jobId options:nil error:&error];
job = job ? [client.bulk waitForJob:jobId options:nil error:&error] : nil;
printf("%s\n", job ? job.status.UTF8String : error.description.UTF8String);
```

`waitForJob:` also returns a job that waits in `ready` with an `errorCode` (its start was refused, e.g.
`insufficient_credits`); check `job.status` before fetching results.

Results, once the job is `completed`, as a whole body, a range (the answer must be 206: only filter `all`, or `valid`,
`invalid` or `unknown` alone with `escapeFormulas` NO, with columns `original`) or a stream:

```objc
NSError *error = nil;
NSString *jobId = @"job_3Fv8QpL2xM7nC1rT9kW4yB";
NSData *csv = [client.bulk resultsForJob:jobId options:nil error:&error];

EVAResultsOptions *part = [[EVAResultsOptions alloc] init];
part.range = @"bytes=0-1048575";
NSData *firstMiB = [client.bulk resultsForJob:jobId options:part error:&error];

EVAResultsOptions *filtered = [[EVAResultsOptions alloc] init];
filtered.filter = @[ EVAStatusValid, EVAStatusCatchAll ];
filtered.columns = EVAColumnsEmailOnly;
EVAResultsStream *stream = [client.bulk openResultsForJob:jobId options:filtered error:&error];
NSData *chunk;
while ((chunk = [stream readChunk:&error]).length > 0) fwrite(chunk.bytes, 1, chunk.length, stdout);
[stream close];
printf("%lu %lu\n", (unsigned long)csv.length, (unsigned long)firstMiB.length);
```

Download to a file, resuming after an interruption:

```objc
NSError *error = nil;
int64_t size = 0;
EVADownloadOptions *download = [[EVADownloadOptions alloc] init];
download.resume = YES;
if ([client.bulk downloadJob:@"job_3Fv8QpL2xM7nC1rT9kW4yB"
                   toFileURL:[NSURL fileURLWithPath:@"results.csv"]
                     options:download
                bytesWritten:&size
                       error:&error])
    printf("%lld bytes\n", size);
```

The download is written into `results.csv.<job id>.<shape>.part` beside the file (the shape names the filter, the
columns and the formula escaping), then moved onto `results.csv`, replacing what was there; a failed call leaves
`results.csv` as it was and keeps the part file, which the next call continues (a shape that cannot be fetched in
parts starts over). A symbolic link at the path is followed and its target replaced; a directory, FIFO or device
there is refused before any request, as an `NSPOSIXErrorDomain` error. A replaced file keeps its permission bits; a
new one gets `0600`. If a call fails with "The partial download does not match the result file.", call again with
`resume` NO. Run one download per destination at a time. Leftover `*.part` files beside the destination hold result
rows and can be deleted.

## Handle errors

Every API failure is an `EVAError` (an `NSError` in `EVAErrorDomain`) with `kind`, `status` (0 when no answer
arrived), `errorCode`, `message`, `requestId` and `retryAfter`. Branch on `kind` or `errorCode`, never on the message:

```objc
NSError *error = nil;
EVAValidationResult *result = [client validateEmail:@"accepted@sandbox.email-validation.org" options:nil error:&error];
if (!result && [error isKindOfClass:[EVAError class]]) {
    EVAError *apiError = (EVAError *)error;
    switch (apiError.kind) {
    case EVAErrorKindRateLimit:
        if (apiError.retryAfter != nil) printf("rate limited, retry in %lld s\n", apiError.retryAfter.longLongValue);
        else printf("rate limited (%s)\n", apiError.errorCode.UTF8String);
        break;
    case EVAErrorKindInsufficientCredits: printf("buy credits: nothing was charged\n"); break;
    case EVAErrorKindConnection: printf("no answer: %s\n", apiError.errorCode.UTF8String); break;
    default: printf("%s\n", apiError.description.UTF8String); break;
    }
} else if (!result && [error.domain isEqualToString:EVAArgumentErrorDomain]) {
    printf("fix the call: %s\n", error.localizedDescription.UTF8String);
}
```

Kinds: `EVAErrorKindInvalidRequest` (400, 411, 413, other 4xx, a malformed job id), `Authentication` (401),
`InsufficientCredits` (402), `PermissionDenied` (403), `NotFound` (404), `Conflict` (409), `RateLimit` (429),
`ServiceUnavailable` (503), `Server` (500, other 5xx, a redirect), `Connection` (no answer: `connection_error`,
`timeout`, `aborted`) and `Unexpected` (a 2xx that is not JSON). Argument mistakes are a separate
`EVAArgumentErrorDomain` error, returned before any request; webhook failures use `EVAWebhookErrorDomain`.

## Retries, timeouts and cancellation

- The API's 429 and 503 answers are retried (they are never charged), up to `maxRetries` times, after `Retry-After` when
  the answer has one (if it is longer than `maxRetryWait`, the error comes back at once), else after a short growing
  pause. `key_daily_cap` is not retried: it resets the next day.
- A `429` or `503` of something in between (a proxy, a gateway) does not say whether the API got the request: after it
  only a read, and a list with its `Idempotency-Key`, are sent again. A check sent twice could be charged twice.
  Starting a list again yourself is safe: a list that has begun is returned as it is and charged once, so do not cancel
  it because of such an answer.
- Results are taken only from an answer that says `text/csv`. A web page in its place (a company proxy, the sign-in page
  of a hotel network) is an error that names the status and the type, and an older results file stays as it was. If you
  put an HTTP client of your own into the SDK, it has to pass the answer's `Content-Type` on: without it, results are
  refused.
- A request that got no answer is retried only when it is a GET or a bulk create. Any other POST or DELETE
  (validate, bulk start, cancel) is never sent again: it may already have been charged or applied.
- A bulk create sends an `Idempotency-Key`, the same on every attempt of one call, so a list whose answer was lost is
  sent again and still makes one job, charged once. That key is random and ends with the call. **If your program may
  run twice** (a cron job, a queue, a restart), pass your own `idempotencyKey` in `EVABulkCreateOptions`, the same for
  the same list, such as the SHA-256 of the file: within 24 hours the API answers with the first job, also when that
  one failed or was canceled. The API does not compare the content: another list of the same size under the same key
  gets the first job. The same key with another size, type or option is an error of kind `Conflict`. A conflict with a
  `Retry-After` means the first upload is still being stored: look for its job before you send the list without that
  key.
- After a bulk create that still ends in a `timeout`, a `connection_error` or a cancellation, the job may exist anyway
  (with start on it runs and is charged). Call it again with the same key of your own. Without one, before creating it
  again, look under Bulk lists in the dashboard (/app/bulk/), where an API job is an "Untitled list" with its upload
  time.
- `timeout` bounds each JSON attempt as a whole; transfers use it as an idle timeout. Keep it a few seconds above the
  validate `timeout` option (the time the service may spend, 10 s by default).
- Cancel with an `EVACancellationToken` in the call's options: a call waiting for an answer, a retry or a poll fails
  at once with kind `Connection`, code `aborted`, and is not retried.

```objc
EVACancellationToken *token = [[EVACancellationToken alloc] init];
EVARequestOptions *options = [[EVARequestOptions alloc] init];
options.cancellationToken = token;
options.requestTimeout = @5;
dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0), ^{
    [token cancel];
});
NSError *error = nil;
EVACredits *credits = [client creditsWithOptions:options error:&error];
printf("%s\n", credits ? "done" : error.description.UTF8String);
```

## Verify webhooks

Pass the raw body, the headers (an `NSDictionary` with string or string-array values, an `NSURLRequest` or an
`NSHTTPURLResponse`; names in any case) and the endpoint's secret:

```objc
void handleDelivery(NSData *rawBody, NSDictionary<NSString *, id> *headers);
void handleDelivery(NSData *rawBody, NSDictionary<NSString *, id> *headers) {
    NSError *error = nil;
    EVAWebhookEvent *event = [EVAWebhooks verifyPayload:rawBody
                                                headers:headers
                                                 secret:NSProcessInfo.processInfo.environment[@"EV_WEBHOOK_SECRET"] ?: @""
                                                  error:&error];
    if (!event) {
        printf("refused: %s\n", error.localizedDescription.UTF8String);
        return;
    }
    if ([event.type isEqualToString:EVAWebhookEventBulkCompleted]) printf("job %s done\n", [event.data[@"job_id"] UTF8String]);
}
```

The timestamp must be within `EVADefaultWebhookTolerance` (300 s); pass `tolerance:now:` to change it. Deduplicate on
the `webhook-id` header (a retried delivery reuses it), answer 2xx quickly, and expect `webhook.test` events from
"Send test" in the dashboard. `signMessageId:timestamp:payload:secret:error:` signs a body for local tests.

## Constants

`EVADefaultBaseURL`, `EVAEUBaseURL`, `EVASandboxDomain`, `EVASandboxAddress(reason)`, `EVADefaultWebhookTolerance`,
`EVASDKVersion`; `EVAStatus…`, `EVAReason…`, `EVAAction…`, `EVASMTPProvider…`, `EVABulkJobStatus…`,
`EVABulkJobErrorCode…`, `EVAErrorCode…` and `EVAWebhookEvent…` string constants; the lists `EVAStatuses()`,
`EVAReasons()`, `EVAReasonsByStatus()`, `EVAActions()`, `EVASMTPProviders()`, `EVABulkJobStatuses()`,
`EVATerminalBulkJobStatuses()`, `EVAErrorCodes()`, `EVAWebhookEvents()`; `EVAIsStatus()`, `EVAIsReason()`,
`EVAStatusForReason()`, `EVAActionForReason()`. A value added to the API after this release reaches you as its raw
string.

## Bring your own HTTP client

Implement `EVATransport` (one method returning an `EVATransportResponse` whose body is read in chunks) and pass it as
`options.transport`. It must never follow redirects, must send every non-GET request on a fresh connection that is
never reused, must never resend a request by itself (no retrying layer), and returns an `EVATransportErrorDomain`
error (`EVATransportErrorTimeout` or `EVATransportErrorConnection`) when no answer arrived. The client enforces the
request's timeouts and the cancellation token around your transport too. The built-in `EVAURLSessionTransport` takes an
`NSURLSessionConfiguration` (a proxy, for example):

```objc
NSURLSessionConfiguration *configuration = [NSURLSessionConfiguration ephemeralSessionConfiguration];
configuration.connectionProxyDictionary = @{};
EVAClientOptions *options = [[EVAClientOptions alloc] init];
options.transport = [[EVAURLSessionTransport alloc] initWithConfiguration:configuration];
NSError *error = nil;
EVAClient *proxied = [[EVAClient alloc] initWithAPIKey:@"..." options:options error:&error];
NSLog(@"%@ %@", proxied, client);
```

## Privacy

The API key travels only in the `Authorization` header: never in a URL, a log line, an error or the description of
the client, its options or a request. The SDK writes nothing to stdout or stderr and has no telemetry.

## Licence

MIT, see `LICENSE`.
