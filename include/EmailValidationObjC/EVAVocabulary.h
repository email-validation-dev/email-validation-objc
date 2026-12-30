// The closed vocabularies of the email-validation.org API as string constants. Values that are not listed here (a
// reason or status added after this release) still reach you as their raw string: compare with these constants,
// never assume the list is complete.

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// The SDK version, also sent in the User-Agent header.
FOUNDATION_EXPORT NSString *const EVASDKVersion;
/// https://api.email-validation.org
FOUNDATION_EXPORT NSString *const EVADefaultBaseURL;
/// https://api-eu.email-validation.org: the same API, with checks validated and stored in the EU.
FOUNDATION_EXPORT NSString *const EVAEUBaseURL;
/// sandbox.email-validation.org: addresses `<reason>@` this domain are free and answer that reason.
FOUNDATION_EXPORT NSString *const EVASandboxDomain;
/// The default webhook timestamp tolerance: 300 seconds.
FOUNDATION_EXPORT const NSTimeInterval EVADefaultWebhookTolerance;

/// `filter` value for every row of a bulk results file.
FOUNDATION_EXPORT NSString *const EVAResultsFilterAll;
/// `columns` values of a bulk results file.
FOUNDATION_EXPORT NSString *const EVAColumnsOriginal;
FOUNDATION_EXPORT NSString *const EVAColumnsEmailOnly;
/// Content types of a bulk upload.
FOUNDATION_EXPORT NSString *const EVAContentTypeCSV;
FOUNDATION_EXPORT NSString *const EVAContentTypePlainText;
/// `groupBy` values of usage.
FOUNDATION_EXPORT NSString *const EVAGroupByDay;
FOUNDATION_EXPORT NSString *const EVAGroupByKey;

FOUNDATION_EXPORT NSString *const EVAStatusValid;
FOUNDATION_EXPORT NSString *const EVAStatusInvalid;
FOUNDATION_EXPORT NSString *const EVAStatusCatchAll;
FOUNDATION_EXPORT NSString *const EVAStatusUnknown;
FOUNDATION_EXPORT NSString *const EVAStatusDisposable;

FOUNDATION_EXPORT NSString *const EVAReasonAccepted;
FOUNDATION_EXPORT NSString *const EVAReasonAlias;
FOUNDATION_EXPORT NSString *const EVAReasonNormalized;
FOUNDATION_EXPORT NSString *const EVAReasonLowEngagement;
FOUNDATION_EXPORT NSString *const EVAReasonHighEngagement;
FOUNDATION_EXPORT NSString *const EVAReasonTrustedCatchAll;
FOUNDATION_EXPORT NSString *const EVAReasonAiAgent;
FOUNDATION_EXPORT NSString *const EVAReasonRoleAccount;
FOUNDATION_EXPORT NSString *const EVAReasonAbuseLinked;
FOUNDATION_EXPORT NSString *const EVAReasonSuppressed;
FOUNDATION_EXPORT NSString *const EVAReasonTrapPattern;
FOUNDATION_EXPORT NSString *const EVAReasonSpamtrap;
FOUNDATION_EXPORT NSString *const EVAReasonComplainer;
FOUNDATION_EXPORT NSString *const EVAReasonNoMailbox;
FOUNDATION_EXPORT NSString *const EVAReasonNoInboundMail;
FOUNDATION_EXPORT NSString *const EVAReasonInvalidSyntax;
FOUNDATION_EXPORT NSString *const EVAReasonLikelyTypo;
FOUNDATION_EXPORT NSString *const EVAReasonNoDns;
FOUNDATION_EXPORT NSString *const EVAReasonMailboxFull;
FOUNDATION_EXPORT NSString *const EVAReasonUnroutable;
FOUNDATION_EXPORT NSString *const EVAReasonUnspecified;
FOUNDATION_EXPORT NSString *const EVAReasonCatchAll;
FOUNDATION_EXPORT NSString *const EVAReasonRoleCatchAll;
FOUNDATION_EXPORT NSString *const EVAReasonForwardingDomain;
FOUNDATION_EXPORT NSString *const EVAReasonDisposable;
FOUNDATION_EXPORT NSString *const EVAReasonServerUnavailable;
FOUNDATION_EXPORT NSString *const EVAReasonTemporaryError;
FOUNDATION_EXPORT NSString *const EVAReasonGreylisted;
FOUNDATION_EXPORT NSString *const EVAReasonAntiSpamBlock;
FOUNDATION_EXPORT NSString *const EVAReasonTimeout;
FOUNDATION_EXPORT NSString *const EVAReasonInternalError;

FOUNDATION_EXPORT NSString *const EVAActionSend;
FOUNDATION_EXPORT NSString *const EVAActionSendWithCaution;
FOUNDATION_EXPORT NSString *const EVAActionRemove;
FOUNDATION_EXPORT NSString *const EVAActionRetryLater;

FOUNDATION_EXPORT NSString *const EVASMTPProviderGoogle;
FOUNDATION_EXPORT NSString *const EVASMTPProviderMicrosoft;
FOUNDATION_EXPORT NSString *const EVASMTPProviderYahoo;
FOUNDATION_EXPORT NSString *const EVASMTPProviderApple;
FOUNDATION_EXPORT NSString *const EVASMTPProviderZoho;
FOUNDATION_EXPORT NSString *const EVASMTPProviderProton;
FOUNDATION_EXPORT NSString *const EVASMTPProviderFastmail;
FOUNDATION_EXPORT NSString *const EVASMTPProviderGmx;
FOUNDATION_EXPORT NSString *const EVASMTPProviderYandex;
FOUNDATION_EXPORT NSString *const EVASMTPProviderMailru;
FOUNDATION_EXPORT NSString *const EVASMTPProviderAmazon;
FOUNDATION_EXPORT NSString *const EVASMTPProviderMimecast;
FOUNDATION_EXPORT NSString *const EVASMTPProviderProofpoint;
FOUNDATION_EXPORT NSString *const EVASMTPProviderBarracuda;
FOUNDATION_EXPORT NSString *const EVASMTPProviderOther;

FOUNDATION_EXPORT NSString *const EVABulkJobStatusAnalyzing;
FOUNDATION_EXPORT NSString *const EVABulkJobStatusReady;
FOUNDATION_EXPORT NSString *const EVABulkJobStatusQueued;
FOUNDATION_EXPORT NSString *const EVABulkJobStatusRunning;
FOUNDATION_EXPORT NSString *const EVABulkJobStatusCancelling;
FOUNDATION_EXPORT NSString *const EVABulkJobStatusFinalizing;
FOUNDATION_EXPORT NSString *const EVABulkJobStatusCompleted;
FOUNDATION_EXPORT NSString *const EVABulkJobStatusFailed;
FOUNDATION_EXPORT NSString *const EVABulkJobStatusCancelled;
FOUNDATION_EXPORT NSString *const EVABulkJobStatusExpired;

FOUNDATION_EXPORT NSString *const EVABulkJobErrorCodeInvalidCsv;
FOUNDATION_EXPORT NSString *const EVABulkJobErrorCodeTooManyRows;
FOUNDATION_EXPORT NSString *const EVABulkJobErrorCodeEmptyFile;
FOUNDATION_EXPORT NSString *const EVABulkJobErrorCodeEmailColumnNotFound;
FOUNDATION_EXPORT NSString *const EVABulkJobErrorCodeUploadMissing;
FOUNDATION_EXPORT NSString *const EVABulkJobErrorCodePipelineMismatch;
FOUNDATION_EXPORT NSString *const EVABulkJobErrorCodeMissingResults;
FOUNDATION_EXPORT NSString *const EVABulkJobErrorCodeInternalError;
FOUNDATION_EXPORT NSString *const EVABulkJobErrorCodeInsufficientCredits;
FOUNDATION_EXPORT NSString *const EVABulkJobErrorCodeUpstreamCapacity;
FOUNDATION_EXPORT NSString *const EVABulkJobErrorCodeAccountSuspended;
FOUNDATION_EXPORT NSString *const EVABulkJobErrorCodeBillingHold;
FOUNDATION_EXPORT NSString *const EVABulkJobErrorCodeInvalidKey;
FOUNDATION_EXPORT NSString *const EVABulkJobErrorCodeForbiddenScope;
FOUNDATION_EXPORT NSString *const EVABulkJobErrorCodeKeyDailyCap;
FOUNDATION_EXPORT NSString *const EVABulkJobErrorCodeUploadExpired;

FOUNDATION_EXPORT NSString *const EVAErrorCodeInvalidRequest;
FOUNDATION_EXPORT NSString *const EVAErrorCodeUnauthorized;
FOUNDATION_EXPORT NSString *const EVAErrorCodeInsufficientCredits;
FOUNDATION_EXPORT NSString *const EVAErrorCodeForbidden;
FOUNDATION_EXPORT NSString *const EVAErrorCodeForbiddenOrigin;
FOUNDATION_EXPORT NSString *const EVAErrorCodeNotFound;
FOUNDATION_EXPORT NSString *const EVAErrorCodeConflict;
FOUNDATION_EXPORT NSString *const EVAErrorCodeLengthRequired;
FOUNDATION_EXPORT NSString *const EVAErrorCodePayloadTooLarge;
FOUNDATION_EXPORT NSString *const EVAErrorCodeRateLimited;
FOUNDATION_EXPORT NSString *const EVAErrorCodeAbuseThrottled;
FOUNDATION_EXPORT NSString *const EVAErrorCodeKeyDailyCap;
FOUNDATION_EXPORT NSString *const EVAErrorCodeInternalError;
FOUNDATION_EXPORT NSString *const EVAErrorCodeServiceUnavailable;
FOUNDATION_EXPORT NSString *const EVAErrorCodeUpstreamCapacity;
FOUNDATION_EXPORT NSString *const EVAErrorCodeConnectionError;
FOUNDATION_EXPORT NSString *const EVAErrorCodeTimeout;
FOUNDATION_EXPORT NSString *const EVAErrorCodeUnexpectedResponse;
FOUNDATION_EXPORT NSString *const EVAErrorCodeAborted;

FOUNDATION_EXPORT NSString *const EVAWebhookEventBulkCompleted;
FOUNDATION_EXPORT NSString *const EVAWebhookEventBulkFailed;
FOUNDATION_EXPORT NSString *const EVAWebhookEventCreditsLow;
FOUNDATION_EXPORT NSString *const EVAWebhookEventCreditsExpiring;
FOUNDATION_EXPORT NSString *const EVAWebhookEventWebhookTest;

FOUNDATION_EXPORT NSString *const EVAComponentStateOperational;
FOUNDATION_EXPORT NSString *const EVAComponentStateDegraded;
FOUNDATION_EXPORT NSString *const EVAComponentStateOutage;
/// The five public statuses, in order.
FOUNDATION_EXPORT NSArray<NSString *> *EVAStatuses(void);
/// Every reason, grouped by status, `unknown` last.
FOUNDATION_EXPORT NSArray<NSString *> *EVAReasons(void);
FOUNDATION_EXPORT NSDictionary<NSString *, NSArray<NSString *> *> *EVAReasonsByStatus(void);
FOUNDATION_EXPORT NSArray<NSString *> *EVAActions(void);
FOUNDATION_EXPORT NSArray<NSString *> *EVASMTPProviders(void);
FOUNDATION_EXPORT NSArray<NSString *> *EVABulkJobStatuses(void);
/// completed, failed, cancelled, expired.
FOUNDATION_EXPORT NSArray<NSString *> *EVATerminalBulkJobStatuses(void);
/// Why a bulk job failed or waits in `ready`.
FOUNDATION_EXPORT NSArray<NSString *> *EVABulkJobErrorCodes(void);
/// The 15 API error codes, in order.
FOUNDATION_EXPORT NSArray<NSString *> *EVAErrorCodes(void);
/// connection_error, timeout, unexpected_response, aborted.
FOUNDATION_EXPORT NSArray<NSString *> *EVAClientErrorCodes(void);
FOUNDATION_EXPORT NSArray<NSString *> *EVAWebhookEvents(void);

FOUNDATION_EXPORT BOOL EVAIsStatus(NSString *_Nullable value);
FOUNDATION_EXPORT BOOL EVAIsReason(NSString *_Nullable value);
/// The status a reason belongs to, or nil for a reason this release does not know.
FOUNDATION_EXPORT NSString *_Nullable EVAStatusForReason(NSString *reason);
/// The fixed action of a reason, or nil for a reason this release does not know.
FOUNDATION_EXPORT NSString *_Nullable EVAActionForReason(NSString *reason);
/// `<reason>@sandbox.email-validation.org`.
FOUNDATION_EXPORT NSString *EVASandboxAddress(NSString *reason);

NS_ASSUME_NONNULL_END
