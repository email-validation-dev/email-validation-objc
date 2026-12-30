// Immutable models of the API's answers. Open vocabularies (status, reason, action, provider, job status, error code)
// are NSStrings: a value this release does not know is kept as its raw string. Nullable JSON fields are nil; numbers
// that can be null are NSNumber. `JSONObject` gives the answer back with the API's field names (null as NSNull) and
// `JSONData` as compact JSON with the fields in the API's order.

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// The JSON forms every model has.
@protocol EVAJSONEncodable <NSObject>
/// The model as JSON values: NSDictionary, NSArray, NSString, NSNumber, NSNull.
- (id)JSONObject;
/// Compact UTF-8 JSON, fields in the API's order.
- (NSData *)JSONData;
@end

/// The result of one check.
@interface EVAValidationResult : NSObject <EVAJSONEncodable>
@property (nonatomic, readonly, copy) NSString *email;
@property (nonatomic, readonly, copy) NSString *status;
@property (nonatomic, readonly, copy) NSString *reason;
@property (nonatomic, readonly, copy) NSString *action;
@property (nonatomic, readonly, copy, nullable) NSString *account;
@property (nonatomic, readonly, copy, nullable) NSString *domain;
@property (nonatomic, readonly, copy, nullable) NSString *didYouMean;
@property (nonatomic, readonly, nullable) NSNumber *freeEmail;
@property (nonatomic, readonly, nullable) NSNumber *roleAccount;
@property (nonatomic, readonly, nullable) NSNumber *disposable;
@property (nonatomic, readonly, nullable) NSNumber *catchAllDomain;
@property (nonatomic, readonly, nullable) NSNumber *mxFound;
@property (nonatomic, readonly, copy, nullable) NSString *mxRecord;
@property (nonatomic, readonly, copy, nullable) NSString *smtpProvider;
@property (nonatomic, readonly, nullable) NSNumber *domainAgeDays;
/// When this result was produced (ISO 8601 UTC, as sent).
@property (nonatomic, readonly, copy) NSString *processedAt;
/// 0 or 1.
@property (nonatomic, readonly) int64_t creditsUsed;
@property (nonatomic, readonly, copy) NSString *requestId;
@end

@interface EVACreditLot : NSObject <EVAJSONEncodable>
@property (nonatomic, readonly) int64_t remaining;
@property (nonatomic, readonly, copy) NSString *expiresAt;
@end

@interface EVACredits : NSObject <EVAJSONEncodable>
@property (nonatomic, readonly) int64_t balance;
@property (nonatomic, readonly) int64_t debt;
@property (nonatomic, readonly) int64_t pending;
/// Soonest-expiring first.
@property (nonatomic, readonly, copy) NSArray<EVACreditLot *> *lots;
@end

/// Counts by status.
@interface EVAStatusCounts : NSObject <EVAJSONEncodable>
@property (nonatomic, readonly) int64_t valid;
@property (nonatomic, readonly) int64_t invalid;
@property (nonatomic, readonly) int64_t catchAll;
@property (nonatomic, readonly) int64_t unknown;
@property (nonatomic, readonly) int64_t disposable;
@end

@interface EVAUsageTotals : NSObject <EVAJSONEncodable>
@property (nonatomic, readonly) int64_t creditsUsed;
@property (nonatomic, readonly) EVAStatusCounts *byStatus;
@end

@interface EVAUsageDay : NSObject <EVAJSONEncodable>
@property (nonatomic, readonly, copy) NSString *date;
@property (nonatomic, readonly) int64_t creditsUsed;
@property (nonatomic, readonly) EVAStatusCounts *byStatus;
@end

@interface EVAUsageByKey : NSObject <EVAJSONEncodable>
@property (nonatomic, readonly, copy) NSString *keyId;
/// Nil for a deleted key.
@property (nonatomic, readonly, copy, nullable) NSString *name;
@property (nonatomic, readonly, copy, nullable) NSString *last4;
@property (nonatomic, readonly) int64_t creditsUsed;
@end

@interface EVAUsageResponse : NSObject <EVAJSONEncodable>
@property (nonatomic, readonly, copy) NSString *from;
@property (nonatomic, readonly, copy) NSString *to;
/// EVAGroupByDay or EVAGroupByKey.
@property (nonatomic, readonly, copy) NSString *groupBy;
@property (nonatomic, readonly) EVAUsageTotals *totals;
/// The items when groupBy is "day", else nil.
@property (nonatomic, readonly, copy, nullable) NSArray<EVAUsageDay *> *days;
/// The items when groupBy is "key", else nil.
@property (nonatomic, readonly, copy, nullable) NSArray<EVAUsageByKey *> *keys;
@end

@interface EVAServiceComponents : NSObject <EVAJSONEncodable>
@property (nonatomic, readonly, copy) NSString *website;
@property (nonatomic, readonly, copy) NSString *api;
@property (nonatomic, readonly, copy) NSString *bulk;
@property (nonatomic, readonly, copy) NSString *signIn;
@property (nonatomic, readonly, copy) NSString *payments;
@property (nonatomic, readonly, copy) NSString *support;
@end

@interface EVAServiceStatus : NSObject <EVAJSONEncodable>
/// operational, degraded or outage.
@property (nonatomic, readonly, copy) NSString *status;
@property (nonatomic, readonly) EVAServiceComponents *components;
@property (nonatomic, readonly, copy) NSString *updatedAt;
@end

/// A bulk job.
@interface EVABulkJob : NSObject <EVAJSONEncodable>
/// The job id (`job_` and 22 letters and digits): the API's `id` field.
@property (nonatomic, readonly, copy) NSString *jobId;
@property (nonatomic, readonly, copy) NSString *status;
@property (nonatomic, readonly, copy, nullable) NSString *filename;
@property (nonatomic, readonly, nullable) NSNumber *totalRows;
@property (nonatomic, readonly, nullable) NSNumber *uniqueEmails;
@property (nonatomic, readonly, nullable) NSNumber *duplicates;
@property (nonatomic, readonly, nullable) NSNumber *syntaxInvalid;
@property (nonatomic, readonly, nullable) NSNumber *localAnswered;
@property (nonatomic, readonly) int64_t processed;
@property (nonatomic, readonly) int64_t creditsReserved;
@property (nonatomic, readonly) int64_t creditsCharged;
/// Counts by status with exactly the keys the API sent (a status added later included).
@property (nonatomic, readonly, copy) NSDictionary<NSString *, NSNumber *> *counts;
/// Why the job failed or waits in `ready`, or nil.
@property (nonatomic, readonly, copy, nullable) NSString *errorCode;
@property (nonatomic, readonly, copy, nullable) NSString *webhookEndpointId;
@property (nonatomic, readonly, copy) NSString *createdAt;
@property (nonatomic, readonly, copy, nullable) NSString *startedAt;
@property (nonatomic, readonly, copy, nullable) NSString *finishedAt;
@property (nonatomic, readonly, copy) NSString *expiresAt;
/// completed, failed, cancelled or expired.
@property (nonatomic, readonly, getter=isTerminal) BOOL terminal;
@end

/// A verified webhook delivery: any JSON object (a type added later included).
@interface EVAWebhookEvent : NSObject <EVAJSONEncodable>
/// bulk.completed, bulk.failed, credits.low, credits.expiring, webhook.test; nil when the body has no string type.
@property (nonatomic, readonly, copy, nullable) NSString *type;
@property (nonatomic, readonly, copy, nullable) NSString *timestamp;
/// The event's `data` object, or nil.
@property (nonatomic, readonly, copy, nullable) NSDictionary<NSString *, id> *data;
@end

NS_ASSUME_NONNULL_END
