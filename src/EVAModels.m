#import "EVAInternal.h"

// JSON helpers.

BOOL EVAIsJSONBool(id value) {
    return [value isKindOfClass:[NSNumber class]] && CFGetTypeID((__bridge CFTypeRef)value) == CFBooleanGetTypeID();
}

@implementation EVAOrderedObject

+ (instancetype)objectWithKeysAndValues:(NSArray *)pairs {
    EVAOrderedObject *object = [[self alloc] init];
    NSMutableArray *keys = [NSMutableArray array];
    NSMutableArray *values = [NSMutableArray array];
    for (NSUInteger i = 0; i + 1 < pairs.count; i += 2) {
        [keys addObject:pairs[i]];
        [values addObject:pairs[i + 1]];
    }
    object->_keys = keys;
    object->_values = values;
    return object;
}

- (NSDictionary *)dictionary {
    NSMutableDictionary *d = [NSMutableDictionary dictionary];
    for (NSUInteger i = 0; i < self.keys.count; i++) d[self.keys[i]] = EVAJSONPlain(self.values[i]);
    return d;
}

@end

id EVAJSONPlain(id value) {
    if ([value isKindOfClass:[EVAOrderedObject class]]) return [value dictionary];
    if ([value conformsToProtocol:@protocol(EVAJSONEncodable)]) return [value JSONObject];
    if ([value isKindOfClass:[NSArray class]]) {
        NSMutableArray *out = [NSMutableArray array];
        for (id item in value) [out addObject:EVAJSONPlain(item)];
        return out;
    }
    if ([value isKindOfClass:[NSDictionary class]]) {
        NSMutableDictionary *out = [NSMutableDictionary dictionary];
        [value enumerateKeysAndObjectsUsingBlock:^(id key, id obj, BOOL *stop) {
            (void)stop;
            out[key] = EVAJSONPlain(obj);
        }];
        return out;
    }
    return value;
}

static void EVAWriteString(NSMutableData *out, NSString *s) {
    NSMutableString *e = [NSMutableString stringWithString:@"\""];
    for (NSUInteger i = 0; i < s.length; i++) {
        unichar c = [s characterAtIndex:i];
        switch (c) {
        case '"': [e appendString:@"\\\""]; break;
        case '\\': [e appendString:@"\\\\"]; break;
        case '\n': [e appendString:@"\\n"]; break;
        case '\r': [e appendString:@"\\r"]; break;
        case '\t': [e appendString:@"\\t"]; break;
        default:
            if (c < 0x20) [e appendFormat:@"\\u%04x", c];
            else [e appendFormat:@"%C", c];
        }
    }
    [e appendString:@"\""];
    [out appendData:[e dataUsingEncoding:NSUTF8StringEncoding]];
}

static void EVAWrite(NSMutableData *out, id value) {
    if (value == nil || value == [NSNull null]) {
        [out appendBytes:"null" length:4];
    } else if ([value isKindOfClass:[NSString class]]) {
        EVAWriteString(out, value);
    } else if (EVAIsJSONBool(value)) {
        if ([value boolValue]) [out appendBytes:"true" length:4];
        else [out appendBytes:"false" length:5];
    } else if ([value isKindOfClass:[NSNumber class]]) {
        NSNumber *n = value;
        const char *type = n.objCType;
        NSString *text = (strcmp(type, "f") == 0 || strcmp(type, "d") == 0) ? [n stringValue]
                                                                            : [NSString stringWithFormat:@"%lld", n.longLongValue];
        [out appendData:[text dataUsingEncoding:NSUTF8StringEncoding]];
    } else if ([value isKindOfClass:[EVAOrderedObject class]] || [value isKindOfClass:[NSDictionary class]]) {
        NSArray *keys;
        NSArray *values;
        if ([value isKindOfClass:[EVAOrderedObject class]]) {
            keys = [value keys];
            values = [value values];
        } else {
            keys = [[value allKeys] sortedArrayUsingSelector:@selector(compare:)];
            NSMutableArray *v = [NSMutableArray array];
            for (id k in keys) [v addObject:value[k]];
            values = v;
        }
        [out appendBytes:"{" length:1];
        for (NSUInteger i = 0; i < keys.count; i++) {
            if (i) [out appendBytes:"," length:1];
            EVAWriteString(out, keys[i]);
            [out appendBytes:":" length:1];
            EVAWrite(out, values[i]);
        }
        [out appendBytes:"}" length:1];
    } else if ([value isKindOfClass:[NSArray class]]) {
        [out appendBytes:"[" length:1];
        NSUInteger i = 0;
        for (id item in value) {
            if (i++) [out appendBytes:"," length:1];
            EVAWrite(out, item);
        }
        [out appendBytes:"]" length:1];
    } else if ([value conformsToProtocol:@protocol(EVAJSONEncodable)]) {
        [out appendData:[value JSONData]];
    } else {
        [out appendBytes:"null" length:4];
    }
}

NSData *EVAJSONEncode(id value) {
    NSMutableData *out = [NSMutableData data];
    EVAWrite(out, value);
    return out;
}

static NSString *EVAStr(NSDictionary *j, NSString *key) {
    id v = j[key];
    return [v isKindOfClass:[NSString class]] ? v : nil;
}

static NSNumber *EVANum(NSDictionary *j, NSString *key) {
    id v = j[key];
    return ([v isKindOfClass:[NSNumber class]] && !EVAIsJSONBool(v)) ? @([v longLongValue]) : nil;
}

static NSNumber *EVABool(NSDictionary *j, NSString *key) {
    id v = j[key];
    return [v isKindOfClass:[NSNumber class]] ? @([v boolValue]) : nil;
}

static int64_t EVAInt(NSDictionary *j, NSString *key) { return EVANum(j, key).longLongValue; }

static id EVAOrNull(id value) { return value ?: [NSNull null]; }

#define EVA_OBJ(json)                                                                                                 \
    if (![json isKindOfClass:[NSDictionary class]]) return nil;                                                       \
    NSDictionary *j = json;

// Every model keeps its fields in API order as an EVAOrderedObject.
@protocol EVAModelInternal <NSObject>
+ (nullable instancetype)eva_fromJSON:(id)json;
- (EVAOrderedObject *)eva_ordered;
@end

@interface EVAStatusCounts ()
+ (instancetype)eva_fromJSON:(id)json;
@end

@implementation EVAStatusCounts
+ (instancetype)eva_fromJSON:(id)json {
    EVAStatusCounts *c = [[self alloc] init];
    if ([json isKindOfClass:[NSDictionary class]]) {
        c->_valid = EVAInt(json, @"valid");
        c->_invalid = EVAInt(json, @"invalid");
        c->_catchAll = EVAInt(json, @"catch_all");
        c->_unknown = EVAInt(json, @"unknown");
        c->_disposable = EVAInt(json, @"disposable");
    }
    return c;
}
- (EVAOrderedObject *)eva_ordered {
    return [EVAOrderedObject objectWithKeysAndValues:@[
        @"valid", @(_valid), @"invalid", @(_invalid), @"catch_all", @(_catchAll), @"unknown", @(_unknown),
        @"disposable", @(_disposable)
    ]];
}
- (id)JSONObject {
    return [[self eva_ordered] dictionary];
}
- (NSData *)JSONData {
    return EVAJSONEncode([self eva_ordered]);
}
@end

@implementation EVAValidationResult
+ (instancetype)eva_fromJSON:(id)json {
    EVA_OBJ(json)
    EVAValidationResult *r = [[self alloc] init];
    r->_email = EVAStr(j, @"email") ?: @"";
    r->_status = EVAStr(j, @"status") ?: @"";
    r->_reason = EVAStr(j, @"reason") ?: @"";
    r->_action = EVAStr(j, @"action") ?: @"";
    r->_account = EVAStr(j, @"account");
    r->_domain = EVAStr(j, @"domain");
    r->_didYouMean = EVAStr(j, @"did_you_mean");
    r->_freeEmail = EVABool(j, @"free_email");
    r->_roleAccount = EVABool(j, @"role_account");
    r->_disposable = EVABool(j, @"disposable");
    r->_catchAllDomain = EVABool(j, @"catch_all_domain");
    r->_mxFound = EVABool(j, @"mx_found");
    r->_mxRecord = EVAStr(j, @"mx_record");
    r->_smtpProvider = EVAStr(j, @"smtp_provider");
    r->_domainAgeDays = EVANum(j, @"domain_age_days");
    r->_processedAt = EVAStr(j, @"processed_at") ?: @"";
    r->_creditsUsed = EVAInt(j, @"credits_used");
    r->_requestId = EVAStr(j, @"request_id") ?: @"";
    return r;
}
- (EVAOrderedObject *)eva_ordered {
    return [EVAOrderedObject objectWithKeysAndValues:@[
        @"email", _email, @"status", _status, @"reason", _reason, @"action", _action, @"account", EVAOrNull(_account),
        @"domain", EVAOrNull(_domain), @"did_you_mean", EVAOrNull(_didYouMean), @"free_email",
        EVAOrNull(_freeEmail), @"role_account", EVAOrNull(_roleAccount), @"disposable", EVAOrNull(_disposable),
        @"catch_all_domain", EVAOrNull(_catchAllDomain), @"mx_found", EVAOrNull(_mxFound), @"mx_record",
        EVAOrNull(_mxRecord), @"smtp_provider", EVAOrNull(_smtpProvider), @"domain_age_days",
        EVAOrNull(_domainAgeDays), @"processed_at", _processedAt, @"credits_used", @(_creditsUsed), @"request_id",
        _requestId
    ]];
}
- (id)JSONObject {
    return [[self eva_ordered] dictionary];
}
- (NSData *)JSONData {
    return EVAJSONEncode([self eva_ordered]);
}
- (NSString *)description {
    return [NSString stringWithFormat:@"EVAValidationResult(status=%@, reason=%@, action=%@)", _status, _reason, _action];
}
@end

@implementation EVACreditLot
+ (instancetype)eva_fromJSON:(id)json {
    EVA_OBJ(json)
    EVACreditLot *l = [[self alloc] init];
    l->_remaining = EVAInt(j, @"remaining");
    l->_expiresAt = EVAStr(j, @"expires_at") ?: @"";
    return l;
}
- (EVAOrderedObject *)eva_ordered {
    return [EVAOrderedObject objectWithKeysAndValues:@[ @"remaining", @(_remaining), @"expires_at", _expiresAt ]];
}
- (id)JSONObject {
    return [[self eva_ordered] dictionary];
}
- (NSData *)JSONData {
    return EVAJSONEncode([self eva_ordered]);
}
@end

static NSArray *EVAList(id json, Class cls) {
    NSMutableArray *out = [NSMutableArray array];
    if (![json isKindOfClass:[NSArray class]]) return out;
    for (id item in json) {
        id model = [(Class<EVAModelInternal>)cls eva_fromJSON:item];
        if (model) [out addObject:model];
    }
    return out;
}

static NSArray *EVAOrderedList(NSArray *models) {
    NSMutableArray *out = [NSMutableArray array];
    for (id<EVAModelInternal> m in models) [out addObject:[m eva_ordered]];
    return out;
}

@implementation EVACredits
+ (instancetype)eva_fromJSON:(id)json {
    EVA_OBJ(json)
    EVACredits *c = [[self alloc] init];
    c->_balance = EVAInt(j, @"balance");
    c->_debt = EVAInt(j, @"debt");
    c->_pending = EVAInt(j, @"pending");
    c->_lots = EVAList(j[@"lots"], [EVACreditLot class]);
    return c;
}
- (EVAOrderedObject *)eva_ordered {
    return [EVAOrderedObject objectWithKeysAndValues:@[
        @"balance", @(_balance), @"debt", @(_debt), @"pending", @(_pending), @"lots", EVAOrderedList(_lots)
    ]];
}
- (id)JSONObject {
    return [[self eva_ordered] dictionary];
}
- (NSData *)JSONData {
    return EVAJSONEncode([self eva_ordered]);
}
@end

@implementation EVAUsageTotals
+ (instancetype)eva_fromJSON:(id)json {
    EVAUsageTotals *t = [[self alloc] init];
    NSDictionary *j = [json isKindOfClass:[NSDictionary class]] ? json : @{};
    t->_creditsUsed = EVAInt(j, @"credits_used");
    t->_byStatus = [EVAStatusCounts eva_fromJSON:j[@"by_status"]];
    return t;
}
- (EVAOrderedObject *)eva_ordered {
    return [EVAOrderedObject
        objectWithKeysAndValues:@[ @"credits_used", @(_creditsUsed), @"by_status", [(id<EVAModelInternal>)_byStatus eva_ordered] ]];
}
- (id)JSONObject {
    return [[self eva_ordered] dictionary];
}
- (NSData *)JSONData {
    return EVAJSONEncode([self eva_ordered]);
}
@end

@implementation EVAUsageDay
+ (instancetype)eva_fromJSON:(id)json {
    EVA_OBJ(json)
    EVAUsageDay *d = [[self alloc] init];
    d->_date = EVAStr(j, @"date") ?: @"";
    d->_creditsUsed = EVAInt(j, @"credits_used");
    d->_byStatus = [EVAStatusCounts eva_fromJSON:j[@"by_status"]];
    return d;
}
- (EVAOrderedObject *)eva_ordered {
    return [EVAOrderedObject objectWithKeysAndValues:@[
        @"date", _date, @"credits_used", @(_creditsUsed), @"by_status", [(id<EVAModelInternal>)_byStatus eva_ordered]
    ]];
}
- (id)JSONObject {
    return [[self eva_ordered] dictionary];
}
- (NSData *)JSONData {
    return EVAJSONEncode([self eva_ordered]);
}
@end

@implementation EVAUsageByKey
+ (instancetype)eva_fromJSON:(id)json {
    EVA_OBJ(json)
    EVAUsageByKey *k = [[self alloc] init];
    k->_keyId = EVAStr(j, @"key_id") ?: @"";
    k->_name = EVAStr(j, @"name");
    k->_last4 = EVAStr(j, @"last4");
    k->_creditsUsed = EVAInt(j, @"credits_used");
    return k;
}
- (EVAOrderedObject *)eva_ordered {
    return [EVAOrderedObject objectWithKeysAndValues:@[
        @"key_id", _keyId, @"name", EVAOrNull(_name), @"last4", EVAOrNull(_last4), @"credits_used", @(_creditsUsed)
    ]];
}
- (id)JSONObject {
    return [[self eva_ordered] dictionary];
}
- (NSData *)JSONData {
    return EVAJSONEncode([self eva_ordered]);
}
@end

@implementation EVAUsageResponse
+ (instancetype)eva_fromJSON:(id)json {
    EVA_OBJ(json)
    EVAUsageResponse *u = [[self alloc] init];
    u->_from = EVAStr(j, @"from") ?: @"";
    u->_to = EVAStr(j, @"to") ?: @"";
    u->_groupBy = EVAStr(j, @"group_by") ?: @"day";
    u->_totals = [EVAUsageTotals eva_fromJSON:j[@"totals"]];
    if ([u->_groupBy isEqualToString:@"key"]) u->_keys = EVAList(j[@"items"], [EVAUsageByKey class]);
    else u->_days = EVAList(j[@"items"], [EVAUsageDay class]);
    return u;
}
- (EVAOrderedObject *)eva_ordered {
    return [EVAOrderedObject objectWithKeysAndValues:@[
        @"from", _from, @"to", _to, @"group_by", _groupBy, @"totals", [(id<EVAModelInternal>)_totals eva_ordered], @"items",
        EVAOrderedList(_keys ?: _days ?: @[])
    ]];
}
- (id)JSONObject {
    return [[self eva_ordered] dictionary];
}
- (NSData *)JSONData {
    return EVAJSONEncode([self eva_ordered]);
}
@end

@implementation EVAServiceComponents
+ (instancetype)eva_fromJSON:(id)json {
    EVAServiceComponents *c = [[self alloc] init];
    NSDictionary *j = [json isKindOfClass:[NSDictionary class]] ? json : @{};
    c->_website = EVAStr(j, @"website") ?: @"";
    c->_api = EVAStr(j, @"api") ?: @"";
    c->_bulk = EVAStr(j, @"bulk") ?: @"";
    c->_signIn = EVAStr(j, @"sign_in") ?: @"";
    c->_payments = EVAStr(j, @"payments") ?: @"";
    c->_support = EVAStr(j, @"support") ?: @"";
    return c;
}
- (EVAOrderedObject *)eva_ordered {
    return [EVAOrderedObject objectWithKeysAndValues:@[
        @"website", _website, @"api", _api, @"bulk", _bulk, @"sign_in", _signIn, @"payments", _payments, @"support",
        _support
    ]];
}
- (id)JSONObject {
    return [[self eva_ordered] dictionary];
}
- (NSData *)JSONData {
    return EVAJSONEncode([self eva_ordered]);
}
@end

@implementation EVAServiceStatus
+ (instancetype)eva_fromJSON:(id)json {
    EVA_OBJ(json)
    EVAServiceStatus *s = [[self alloc] init];
    s->_status = EVAStr(j, @"status") ?: @"";
    s->_components = [EVAServiceComponents eva_fromJSON:j[@"components"]];
    s->_updatedAt = EVAStr(j, @"updated_at") ?: @"";
    return s;
}
- (EVAOrderedObject *)eva_ordered {
    return [EVAOrderedObject objectWithKeysAndValues:@[
        @"status", _status, @"components", [(id<EVAModelInternal>)_components eva_ordered], @"updated_at", _updatedAt
    ]];
}
- (id)JSONObject {
    return [[self eva_ordered] dictionary];
}
- (NSData *)JSONData {
    return EVAJSONEncode([self eva_ordered]);
}
@end

static EVAOrderedObject *EVACountsOrdered(NSDictionary<NSString *, NSNumber *> *counts) {
    NSMutableArray *pairs = [NSMutableArray array];
    for (NSString *status in EVAStatuses())
        if (counts[status]) [pairs addObjectsFromArray:@[ status, counts[status] ]];
    NSArray *rest = [[counts allKeys] sortedArrayUsingSelector:@selector(compare:)];
    for (NSString *key in rest)
        if (![EVAStatuses() containsObject:key]) [pairs addObjectsFromArray:@[ key, counts[key] ]];
    return [EVAOrderedObject objectWithKeysAndValues:pairs];
}

@implementation EVABulkJob
+ (instancetype)eva_fromJSON:(id)json {
    EVA_OBJ(json)
    EVABulkJob *b = [[self alloc] init];
    b->_jobId = EVAStr(j, @"id") ?: @"";
    b->_status = EVAStr(j, @"status") ?: @"";
    b->_filename = EVAStr(j, @"filename");
    b->_totalRows = EVANum(j, @"total_rows");
    b->_uniqueEmails = EVANum(j, @"unique_emails");
    b->_duplicates = EVANum(j, @"duplicates");
    b->_syntaxInvalid = EVANum(j, @"syntax_invalid");
    b->_localAnswered = EVANum(j, @"local_answered");
    b->_processed = EVAInt(j, @"processed");
    b->_creditsReserved = EVAInt(j, @"credits_reserved");
    b->_creditsCharged = EVAInt(j, @"credits_charged");
    NSMutableDictionary *counts = [NSMutableDictionary dictionary];
    id raw = j[@"counts"];
    if ([raw isKindOfClass:[NSDictionary class]]) {
        [raw enumerateKeysAndObjectsUsingBlock:^(id key, id obj, BOOL *stop) {
            (void)stop;
            if ([key isKindOfClass:[NSString class]] && [obj isKindOfClass:[NSNumber class]] && !EVAIsJSONBool(obj))
                counts[key] = @([obj longLongValue]);
        }];
    }
    b->_counts = counts;
    b->_errorCode = EVAStr(j, @"error_code");
    b->_webhookEndpointId = EVAStr(j, @"webhook_endpoint_id");
    b->_createdAt = EVAStr(j, @"created_at") ?: @"";
    b->_startedAt = EVAStr(j, @"started_at");
    b->_finishedAt = EVAStr(j, @"finished_at");
    b->_expiresAt = EVAStr(j, @"expires_at") ?: @"";
    return b;
}
- (BOOL)isTerminal {
    return [EVATerminalBulkJobStatuses() containsObject:_status];
}
- (EVAOrderedObject *)eva_ordered {
    return [EVAOrderedObject objectWithKeysAndValues:@[
        @"id", _jobId, @"status", _status, @"filename", EVAOrNull(_filename), @"total_rows", EVAOrNull(_totalRows),
        @"unique_emails", EVAOrNull(_uniqueEmails), @"duplicates", EVAOrNull(_duplicates), @"syntax_invalid",
        EVAOrNull(_syntaxInvalid), @"local_answered", EVAOrNull(_localAnswered), @"processed", @(_processed),
        @"credits_reserved", @(_creditsReserved), @"credits_charged", @(_creditsCharged), @"counts",
        EVACountsOrdered(_counts), @"error_code", EVAOrNull(_errorCode), @"webhook_endpoint_id",
        EVAOrNull(_webhookEndpointId), @"created_at", _createdAt, @"started_at", EVAOrNull(_startedAt),
        @"finished_at", EVAOrNull(_finishedAt), @"expires_at", _expiresAt
    ]];
}
- (id)JSONObject {
    return [[self eva_ordered] dictionary];
}
- (NSData *)JSONData {
    return EVAJSONEncode([self eva_ordered]);
}
- (NSString *)description {
    return [NSString stringWithFormat:@"EVABulkJob(%@, status=%@)", _jobId, _status];
}
@end

@implementation EVAWebhookEvent {
    NSDictionary *_raw;
}
+ (instancetype)eva_fromJSON:(id)json {
    EVA_OBJ(json)
    EVAWebhookEvent *e = [[self alloc] init];
    e->_raw = [j copy];
    e->_type = EVAStr(j, @"type");
    e->_timestamp = EVAStr(j, @"timestamp");
    e->_data = [j[@"data"] isKindOfClass:[NSDictionary class]] ? j[@"data"] : nil;
    return e;
}
- (id)JSONObject {
    return _raw;
}
- (NSData *)JSONData {
    return EVAJSONEncode(_raw);
}
@end
