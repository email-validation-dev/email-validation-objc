#import "EVAInternal.h"

NSString *const EVASDKVersion = @"1.0.2";
NSString *const EVADefaultBaseURL = @"https://api.email-validation.org";
NSString *const EVAEUBaseURL = @"https://api-eu.email-validation.org";
NSString *const EVASandboxDomain = @"sandbox.email-validation.org";
const NSTimeInterval EVADefaultWebhookTolerance = 300;
NSString *const EVAResultsFilterAll = @"all";
NSString *const EVAColumnsOriginal = @"original";
NSString *const EVAColumnsEmailOnly = @"email_only";
NSString *const EVAContentTypeCSV = @"text/csv";
NSString *const EVAContentTypePlainText = @"text/plain";
NSString *const EVAGroupByDay = @"day";
NSString *const EVAGroupByKey = @"key";

NSString *const EVAStatusValid = @"valid";
NSString *const EVAStatusInvalid = @"invalid";
NSString *const EVAStatusCatchAll = @"catch_all";
NSString *const EVAStatusUnknown = @"unknown";
NSString *const EVAStatusDisposable = @"disposable";

NSString *const EVAReasonAccepted = @"accepted";
NSString *const EVAReasonAlias = @"alias";
NSString *const EVAReasonNormalized = @"normalized";
NSString *const EVAReasonLowEngagement = @"low_engagement";
NSString *const EVAReasonHighEngagement = @"high_engagement";
NSString *const EVAReasonTrustedCatchAll = @"trusted_catch_all";
NSString *const EVAReasonAiAgent = @"ai_agent";
NSString *const EVAReasonRoleAccount = @"role_account";
NSString *const EVAReasonAbuseLinked = @"abuse_linked";
NSString *const EVAReasonSuppressed = @"suppressed";
NSString *const EVAReasonTrapPattern = @"trap_pattern";
NSString *const EVAReasonSpamtrap = @"spamtrap";
NSString *const EVAReasonComplainer = @"complainer";
NSString *const EVAReasonNoMailbox = @"no_mailbox";
NSString *const EVAReasonNoInboundMail = @"no_inbound_mail";
NSString *const EVAReasonInvalidSyntax = @"invalid_syntax";
NSString *const EVAReasonLikelyTypo = @"likely_typo";
NSString *const EVAReasonNoDns = @"no_dns";
NSString *const EVAReasonMailboxFull = @"mailbox_full";
NSString *const EVAReasonUnroutable = @"unroutable";
NSString *const EVAReasonUnspecified = @"unspecified";
NSString *const EVAReasonCatchAll = @"catch_all";
NSString *const EVAReasonRoleCatchAll = @"role_catch_all";
NSString *const EVAReasonForwardingDomain = @"forwarding_domain";
NSString *const EVAReasonDisposable = @"disposable";
NSString *const EVAReasonServerUnavailable = @"server_unavailable";
NSString *const EVAReasonTemporaryError = @"temporary_error";
NSString *const EVAReasonGreylisted = @"greylisted";
NSString *const EVAReasonAntiSpamBlock = @"anti_spam_block";
NSString *const EVAReasonTimeout = @"timeout";
NSString *const EVAReasonInternalError = @"internal_error";

NSString *const EVAActionSend = @"send";
NSString *const EVAActionSendWithCaution = @"send_with_caution";
NSString *const EVAActionRemove = @"remove";
NSString *const EVAActionRetryLater = @"retry_later";

NSString *const EVASMTPProviderGoogle = @"google";
NSString *const EVASMTPProviderMicrosoft = @"microsoft";
NSString *const EVASMTPProviderYahoo = @"yahoo";
NSString *const EVASMTPProviderApple = @"apple";
NSString *const EVASMTPProviderZoho = @"zoho";
NSString *const EVASMTPProviderProton = @"proton";
NSString *const EVASMTPProviderFastmail = @"fastmail";
NSString *const EVASMTPProviderGmx = @"gmx";
NSString *const EVASMTPProviderYandex = @"yandex";
NSString *const EVASMTPProviderMailru = @"mailru";
NSString *const EVASMTPProviderAmazon = @"amazon";
NSString *const EVASMTPProviderMimecast = @"mimecast";
NSString *const EVASMTPProviderProofpoint = @"proofpoint";
NSString *const EVASMTPProviderBarracuda = @"barracuda";
NSString *const EVASMTPProviderOther = @"other";

NSString *const EVABulkJobStatusAnalyzing = @"analyzing";
NSString *const EVABulkJobStatusReady = @"ready";
NSString *const EVABulkJobStatusQueued = @"queued";
NSString *const EVABulkJobStatusRunning = @"running";
NSString *const EVABulkJobStatusCancelling = @"cancelling";
NSString *const EVABulkJobStatusFinalizing = @"finalizing";
NSString *const EVABulkJobStatusCompleted = @"completed";
NSString *const EVABulkJobStatusFailed = @"failed";
NSString *const EVABulkJobStatusCancelled = @"cancelled";
NSString *const EVABulkJobStatusExpired = @"expired";

NSString *const EVABulkJobErrorCodeInvalidCsv = @"invalid_csv";
NSString *const EVABulkJobErrorCodeTooManyRows = @"too_many_rows";
NSString *const EVABulkJobErrorCodeEmptyFile = @"empty_file";
NSString *const EVABulkJobErrorCodeEmailColumnNotFound = @"email_column_not_found";
NSString *const EVABulkJobErrorCodeUploadMissing = @"upload_missing";
NSString *const EVABulkJobErrorCodePipelineMismatch = @"pipeline_mismatch";
NSString *const EVABulkJobErrorCodeMissingResults = @"missing_results";
NSString *const EVABulkJobErrorCodeInternalError = @"internal_error";
NSString *const EVABulkJobErrorCodeInsufficientCredits = @"insufficient_credits";
NSString *const EVABulkJobErrorCodeUpstreamCapacity = @"upstream_capacity";
NSString *const EVABulkJobErrorCodeAccountSuspended = @"account_suspended";
NSString *const EVABulkJobErrorCodeBillingHold = @"billing_hold";
NSString *const EVABulkJobErrorCodeInvalidKey = @"invalid_key";
NSString *const EVABulkJobErrorCodeForbiddenScope = @"forbidden_scope";
NSString *const EVABulkJobErrorCodeKeyDailyCap = @"key_daily_cap";
NSString *const EVABulkJobErrorCodeUploadExpired = @"upload_expired";

NSString *const EVAErrorCodeInvalidRequest = @"invalid_request";
NSString *const EVAErrorCodeUnauthorized = @"unauthorized";
NSString *const EVAErrorCodeInsufficientCredits = @"insufficient_credits";
NSString *const EVAErrorCodeForbidden = @"forbidden";
NSString *const EVAErrorCodeForbiddenOrigin = @"forbidden_origin";
NSString *const EVAErrorCodeNotFound = @"not_found";
NSString *const EVAErrorCodeConflict = @"conflict";
NSString *const EVAErrorCodeLengthRequired = @"length_required";
NSString *const EVAErrorCodePayloadTooLarge = @"payload_too_large";
NSString *const EVAErrorCodeRateLimited = @"rate_limited";
NSString *const EVAErrorCodeAbuseThrottled = @"abuse_throttled";
NSString *const EVAErrorCodeKeyDailyCap = @"key_daily_cap";
NSString *const EVAErrorCodeInternalError = @"internal_error";
NSString *const EVAErrorCodeServiceUnavailable = @"service_unavailable";
NSString *const EVAErrorCodeUpstreamCapacity = @"upstream_capacity";
NSString *const EVAErrorCodeConnectionError = @"connection_error";
NSString *const EVAErrorCodeTimeout = @"timeout";
NSString *const EVAErrorCodeUnexpectedResponse = @"unexpected_response";
NSString *const EVAErrorCodeAborted = @"aborted";

NSString *const EVAWebhookEventBulkCompleted = @"bulk.completed";
NSString *const EVAWebhookEventBulkFailed = @"bulk.failed";
NSString *const EVAWebhookEventCreditsLow = @"credits.low";
NSString *const EVAWebhookEventCreditsExpiring = @"credits.expiring";
NSString *const EVAWebhookEventWebhookTest = @"webhook.test";

NSString *const EVAComponentStateOperational = @"operational";
NSString *const EVAComponentStateDegraded = @"degraded";
NSString *const EVAComponentStateOutage = @"outage";
NSArray<NSString *> *EVAStatuses(void) { return @[ EVAStatusValid, EVAStatusInvalid, EVAStatusCatchAll, EVAStatusUnknown, EVAStatusDisposable ]; }

NSArray<NSString *> *EVAReasons(void) { return @[ EVAReasonAccepted, EVAReasonAlias, EVAReasonNormalized, EVAReasonLowEngagement, EVAReasonHighEngagement, EVAReasonTrustedCatchAll, EVAReasonAiAgent, EVAReasonRoleAccount, EVAReasonAbuseLinked, EVAReasonSuppressed, EVAReasonTrapPattern, EVAReasonSpamtrap, EVAReasonComplainer, EVAReasonNoMailbox, EVAReasonNoInboundMail, EVAReasonInvalidSyntax, EVAReasonLikelyTypo, EVAReasonNoDns, EVAReasonMailboxFull, EVAReasonUnroutable, EVAReasonUnspecified, EVAReasonCatchAll, EVAReasonRoleCatchAll, EVAReasonForwardingDomain, EVAReasonDisposable, EVAReasonServerUnavailable, EVAReasonTemporaryError, EVAReasonGreylisted, EVAReasonAntiSpamBlock, EVAReasonTimeout, EVAReasonInternalError ]; }

NSArray<NSString *> *EVAActions(void) { return @[ EVAActionSend, EVAActionSendWithCaution, EVAActionRemove, EVAActionRetryLater ]; }

NSArray<NSString *> *EVASMTPProviders(void) { return @[ EVASMTPProviderGoogle, EVASMTPProviderMicrosoft, EVASMTPProviderYahoo, EVASMTPProviderApple, EVASMTPProviderZoho, EVASMTPProviderProton, EVASMTPProviderFastmail, EVASMTPProviderGmx, EVASMTPProviderYandex, EVASMTPProviderMailru, EVASMTPProviderAmazon, EVASMTPProviderMimecast, EVASMTPProviderProofpoint, EVASMTPProviderBarracuda, EVASMTPProviderOther ]; }

NSArray<NSString *> *EVABulkJobStatuses(void) { return @[ EVABulkJobStatusAnalyzing, EVABulkJobStatusReady, EVABulkJobStatusQueued, EVABulkJobStatusRunning, EVABulkJobStatusCancelling, EVABulkJobStatusFinalizing, EVABulkJobStatusCompleted, EVABulkJobStatusFailed, EVABulkJobStatusCancelled, EVABulkJobStatusExpired ]; }

NSArray<NSString *> *EVATerminalBulkJobStatuses(void) { return @[ EVABulkJobStatusCompleted, EVABulkJobStatusFailed, EVABulkJobStatusCancelled, EVABulkJobStatusExpired ]; }

NSArray<NSString *> *EVABulkJobErrorCodes(void) { return @[ EVABulkJobErrorCodeInvalidCsv, EVABulkJobErrorCodeTooManyRows, EVABulkJobErrorCodeEmptyFile, EVABulkJobErrorCodeEmailColumnNotFound, EVABulkJobErrorCodeUploadMissing, EVABulkJobErrorCodePipelineMismatch, EVABulkJobErrorCodeMissingResults, EVABulkJobErrorCodeInternalError, EVABulkJobErrorCodeInsufficientCredits, EVABulkJobErrorCodeUpstreamCapacity, EVABulkJobErrorCodeAccountSuspended, EVABulkJobErrorCodeBillingHold, EVABulkJobErrorCodeInvalidKey, EVABulkJobErrorCodeForbiddenScope, EVABulkJobErrorCodeKeyDailyCap, EVABulkJobErrorCodeUploadExpired ]; }

NSArray<NSString *> *EVAErrorCodes(void) { return @[ EVAErrorCodeInvalidRequest, EVAErrorCodeUnauthorized, EVAErrorCodeInsufficientCredits, EVAErrorCodeForbidden, EVAErrorCodeForbiddenOrigin, EVAErrorCodeNotFound, EVAErrorCodeConflict, EVAErrorCodeLengthRequired, EVAErrorCodePayloadTooLarge, EVAErrorCodeRateLimited, EVAErrorCodeAbuseThrottled, EVAErrorCodeKeyDailyCap, EVAErrorCodeInternalError, EVAErrorCodeServiceUnavailable, EVAErrorCodeUpstreamCapacity ]; }

NSArray<NSString *> *EVAClientErrorCodes(void) { return @[ EVAErrorCodeConnectionError, EVAErrorCodeTimeout, EVAErrorCodeUnexpectedResponse, EVAErrorCodeAborted ]; }

NSArray<NSString *> *EVAWebhookEvents(void) { return @[ EVAWebhookEventBulkCompleted, EVAWebhookEventBulkFailed, EVAWebhookEventCreditsLow, EVAWebhookEventCreditsExpiring, EVAWebhookEventWebhookTest ]; }

NSDictionary<NSString *, NSArray<NSString *> *> *EVAReasonsByStatus(void) {
    return @{
        EVAStatusValid : @[ EVAReasonAccepted, EVAReasonAlias, EVAReasonNormalized, EVAReasonLowEngagement, EVAReasonHighEngagement, EVAReasonTrustedCatchAll, EVAReasonAiAgent, EVAReasonRoleAccount, EVAReasonAbuseLinked, EVAReasonSuppressed, EVAReasonTrapPattern, EVAReasonSpamtrap, EVAReasonComplainer ],
        EVAStatusInvalid : @[ EVAReasonNoMailbox, EVAReasonNoInboundMail, EVAReasonInvalidSyntax, EVAReasonLikelyTypo, EVAReasonNoDns, EVAReasonMailboxFull, EVAReasonUnroutable, EVAReasonUnspecified ],
        EVAStatusCatchAll : @[ EVAReasonCatchAll, EVAReasonRoleCatchAll, EVAReasonForwardingDomain ],
        EVAStatusUnknown : @[ EVAReasonServerUnavailable, EVAReasonTemporaryError, EVAReasonGreylisted, EVAReasonAntiSpamBlock, EVAReasonTimeout, EVAReasonInternalError ],
        EVAStatusDisposable : @[ EVAReasonDisposable ]
    };
}

NSString *_Nullable EVAActionForReason(NSString *reason) {
    NSDictionary<NSString *, NSString *> *map = @{
        EVAReasonAccepted : EVAActionSend,
        EVAReasonAlias : EVAActionSend,
        EVAReasonNormalized : EVAActionSend,
        EVAReasonLowEngagement : EVAActionSendWithCaution,
        EVAReasonHighEngagement : EVAActionSend,
        EVAReasonTrustedCatchAll : EVAActionSend,
        EVAReasonAiAgent : EVAActionSendWithCaution,
        EVAReasonRoleAccount : EVAActionSendWithCaution,
        EVAReasonAbuseLinked : EVAActionRemove,
        EVAReasonSuppressed : EVAActionRemove,
        EVAReasonTrapPattern : EVAActionRemove,
        EVAReasonSpamtrap : EVAActionRemove,
        EVAReasonComplainer : EVAActionRemove,
        EVAReasonNoMailbox : EVAActionRemove,
        EVAReasonNoInboundMail : EVAActionRemove,
        EVAReasonInvalidSyntax : EVAActionRemove,
        EVAReasonLikelyTypo : EVAActionRemove,
        EVAReasonNoDns : EVAActionRemove,
        EVAReasonMailboxFull : EVAActionRemove,
        EVAReasonUnroutable : EVAActionRemove,
        EVAReasonUnspecified : EVAActionRemove,
        EVAReasonCatchAll : EVAActionSendWithCaution,
        EVAReasonRoleCatchAll : EVAActionSendWithCaution,
        EVAReasonForwardingDomain : EVAActionSendWithCaution,
        EVAReasonDisposable : EVAActionRemove,
        EVAReasonServerUnavailable : EVAActionRetryLater,
        EVAReasonTemporaryError : EVAActionRetryLater,
        EVAReasonGreylisted : EVAActionRetryLater,
        EVAReasonAntiSpamBlock : EVAActionRetryLater,
        EVAReasonTimeout : EVAActionRetryLater,
        EVAReasonInternalError : EVAActionRetryLater
    };
    return [reason isKindOfClass:[NSString class]] ? map[reason] : nil;
}

BOOL EVAIsStatus(NSString *value) { return [value isKindOfClass:[NSString class]] && [EVAStatuses() containsObject:value]; }

BOOL EVAIsReason(NSString *value) { return [value isKindOfClass:[NSString class]] && [EVAReasons() containsObject:value]; }

NSString *EVAStatusForReason(NSString *reason) {
    __block NSString *found = nil;
    [EVAReasonsByStatus() enumerateKeysAndObjectsUsingBlock:^(NSString *status, NSArray<NSString *> *reasons, BOOL *stop) {
        if ([reasons containsObject:reason]) {
            found = status;
            *stop = YES;
        }
    }];
    return found;
}

NSString *EVASandboxAddress(NSString *reason) { return [NSString stringWithFormat:@"%@@%@", reason, EVASandboxDomain]; }
