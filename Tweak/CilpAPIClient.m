#import "CilpAPIClient.h"
#import "CilpConfig.h"

static NSTimeInterval const kCilpListCacheTTL = 86400.0;
static NSString * const kCilpListCacheKey = @"com.oaife.cilptweak.cloudListCache";

static void CilpDeliverOnMain(dispatch_block_t block) {
    if (!block) return;
    if ([NSThread isMainThread]) {
        block();
    } else {
        dispatch_async(dispatch_get_main_queue(), block);
    }
}

static NSError *CilpAPIError(NSInteger code, NSString *message, NSError * _Nullable underlying) {
    NSMutableDictionary *userInfo = [@{
        NSLocalizedDescriptionKey: message ?: @"请求失败"
    } mutableCopy];
    if (underlying) userInfo[NSUnderlyingErrorKey] = underlying;
    return [NSError errorWithDomain:CilpErrorDomain code:code userInfo:userInfo];
}

static NSString *CilpResponseMessage(id json) {
    if (![json isKindOfClass:[NSDictionary class]]) return nil;
    id message = ((NSDictionary *)json)[@"message"];
    if ([message isKindOfClass:[NSString class]] && [message length] > 0) return message;
    message = ((NSDictionary *)json)[@"msg"];
    if ([message isKindOfClass:[NSString class]] && [message length] > 0) return message;
    return nil;
}

static NSInteger CilpResponseStatus(id json) {
    if (![json isKindOfClass:[NSDictionary class]]) return 0;
    id status = ((NSDictionary *)json)[@"status"];
    if ([status isKindOfClass:[NSNumber class]]) return [(NSNumber *)status integerValue];
    if ([status isKindOfClass:[NSString class]]) return [(NSString *)status integerValue];
    return 0;
}

static NSString *CilpTrimmedString(NSString * _Nullable value) {
    if (![value isKindOfClass:[NSString class]]) return @"";
    return [value stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

static NSString *CilpResponseText(NSData *data) {
    if (data.length == 0) return @"";
    NSString *text = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    if (!text) return @"";
    text = CilpTrimmedString(text);
    if (text.length > 500) text = [text substringToIndex:500];
    return text;
}

static NSError *CilpHTTPError(NSInteger statusCode, id json, NSData *data) {
    NSString *message = CilpResponseMessage(json);
    if (!message.length && !json) message = CilpResponseText(data);
    if (!message.length) {
        message = [NSString stringWithFormat:@"服务器请求失败（%ld）", (long)statusCode];
    }
    return CilpAPIError(CilpErrorServer, message, nil);
}

static NSString *CilpCacheSignature(void) {
    CilpConfig *config = [CilpConfig sharedConfig];
    return [NSString stringWithFormat:@"%@\x1F%@\x1F%@",
            [CilpConfig normalizedServerURLString:config.serverURLString],
            config.headerName ?: @"",
            config.headerValue ?: @""];
}

static NSArray<NSString *> * _Nullable CilpCachedListItems(void) {
    NSDictionary *cache = [[NSUserDefaults standardUserDefaults] dictionaryForKey:kCilpListCacheKey];
    if (![cache isKindOfClass:[NSDictionary class]]) return nil;

    id items = cache[@"items"];
    if (![items isKindOfClass:[NSArray class]]) return nil;
    id timestamp = cache[@"timestamp"];
    id signature = cache[@"signature"];
    if (![timestamp isKindOfClass:[NSNumber class]]) return nil;
    if (![signature isKindOfClass:[NSString class]]) return nil;

    NSTimeInterval age = [[NSDate date] timeIntervalSince1970] - [(NSNumber *)timestamp doubleValue];
    if (age < 0 || age > kCilpListCacheTTL) return nil;
    if (![(NSString *)signature isEqualToString:CilpCacheSignature()]) return nil;

    NSMutableArray<NSString *> *result = [NSMutableArray arrayWithCapacity:[(NSArray *)items count]];
    for (id item in (NSArray *)items) {
        if ([item isKindOfClass:[NSString class]]) [result addObject:(NSString *)item];
    }
    return [result copy];
}

static void CilpCacheListItems(NSArray<NSString *> *items) {
    [[NSUserDefaults standardUserDefaults] setObject:@{
        @"items": items ?: @[],
        @"timestamp": @([[NSDate date] timeIntervalSince1970]),
        @"signature": CilpCacheSignature(),
    } forKey:kCilpListCacheKey];
}

static NSArray<NSString *> *CilpParsedListItems(id json) {
    NSArray *rawItems = nil;
    if ([json isKindOfClass:[NSArray class]]) {
        rawItems = (NSArray *)json;
    } else if ([json isKindOfClass:[NSDictionary class]]) {
        id dataObject = ((NSDictionary *)json)[@"data"];
        if ([dataObject isKindOfClass:[NSArray class]]) rawItems = (NSArray *)dataObject;
    }
    if (!rawItems) return nil;

    NSMutableArray<NSString *> *items = [NSMutableArray arrayWithCapacity:rawItems.count];
    for (id item in rawItems) {
        if (![item isKindOfClass:[NSString class]]) continue;
        NSString *text = (NSString *)item;
        while ([text hasPrefix:@"#."]) {
            text = [text substringFromIndex:2];
        }
        [items addObject:text];
    }
    return [items copy];
}

@implementation CilpAPIClient

+ (instancetype)sharedClient {
    static CilpAPIClient *sharedClient;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sharedClient = [[self alloc] init];
    });
    return sharedClient;
}

- (void)fetchListWithCompletion:(CilpListCompletion)completion {
    [self fetchListForcingRefresh:NO completion:completion];
}

- (void)fetchListForcingRefresh:(BOOL)forceRefresh
                     completion:(CilpListCompletion)completion {
    if (!forceRefresh) {
        NSArray<NSString *> *cached = CilpCachedListItems();
        if (cached) {
            CilpDeliverOnMain(^{ completion(cached, nil); });
            return;
        }
    }

    CilpConfig *config = [CilpConfig sharedConfig];
    NSError *configurationError = nil;
    NSURL *url = [config endpointURLForPath:@"/api/list" error:&configurationError];
    if (!url) {
        CilpDeliverOnMain(^{ completion(nil, configurationError); });
        return;
    }

    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url
                                                           cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                                       timeoutInterval:20.0];
    request.HTTPMethod = @"GET";
    [request setValue:@"application/json" forHTTPHeaderField:@"Accept"];
    if (![config applyHeadersToRequest:request error:&configurationError]) {
        CilpDeliverOnMain(^{ completion(nil, configurationError); });
        return;
    }

    NSURLSessionDataTask *task = [[NSURLSession sharedSession] dataTaskWithRequest:request
        completionHandler:^(NSData *data, NSURLResponse *response, NSError *networkError) {
            if (networkError) {
                NSError *error = CilpAPIError(CilpErrorNetwork,
                    [NSString stringWithFormat:@"网络请求失败：%@", networkError.localizedDescription], networkError);
                CilpDeliverOnMain(^{ completion(nil, error); });
                return;
            }

            NSHTTPURLResponse *httpResponse = [response isKindOfClass:[NSHTTPURLResponse class]]
                ? (NSHTTPURLResponse *)response : nil;
            NSInteger statusCode = httpResponse ? httpResponse.statusCode : 0;
            id json = nil;
            if (data.length > 0) json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];

            if (statusCode < 200 || statusCode >= 300) {
                CilpDeliverOnMain(^{ completion(nil, CilpHTTPError(statusCode, json, data)); });
                return;
            }
            NSInteger apiStatus = CilpResponseStatus(json);
            if (apiStatus >= 400) {
                CilpDeliverOnMain(^{ completion(nil, CilpHTTPError(apiStatus, json, data)); });
                return;
            }

            NSArray<NSString *> *items = CilpParsedListItems(json);
            if (!items) {
                CilpDeliverOnMain(^{
                    completion(nil, CilpAPIError(CilpErrorInvalidResponse, @"服务器返回的数据格式无效。", nil));
                });
                return;
            }

            CilpCacheListItems(items);
            CilpDeliverOnMain(^{ completion(items, nil); });
        }];
    [task resume];
}

- (void)addText:(NSString *)text completion:(CilpAddCompletion)completion {
    if (![text isKindOfClass:[NSString class]] || CilpTrimmedString(text).length == 0) {
        CilpDeliverOnMain(^{
            completion(0, nil, CilpAPIError(CilpErrorEmptyText, @"剪贴板中没有可上传的文本。", nil));
        });
        return;
    }

    CilpConfig *config = [CilpConfig sharedConfig];
    NSError *configurationError = nil;
    NSURL *url = [config endpointURLForPath:@"/api/add" error:&configurationError];
    if (!url) {
        CilpDeliverOnMain(^{ completion(0, nil, configurationError); });
        return;
    }

    NSError *jsonError = nil;
    NSData *body = [NSJSONSerialization dataWithJSONObject:@{@"text": text} options:0 error:&jsonError];
    if (!body) {
        CilpDeliverOnMain(^{
            completion(0, nil, CilpAPIError(CilpErrorInvalidResponse, @"无法生成上传数据。", jsonError));
        });
        return;
    }

    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url
                                                           cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                                       timeoutInterval:30.0];
    request.HTTPMethod = @"POST";
    request.HTTPBody = body;
    [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    [request setValue:@"application/json" forHTTPHeaderField:@"Accept"];
    if (![config applyHeadersToRequest:request error:&configurationError]) {
        CilpDeliverOnMain(^{ completion(0, nil, configurationError); });
        return;
    }

    NSURLSessionDataTask *task = [[NSURLSession sharedSession] dataTaskWithRequest:request
        completionHandler:^(NSData *data, NSURLResponse *response, NSError *networkError) {
            if (networkError) {
                NSString *message = [NSString stringWithFormat:@"网络请求失败：%@", networkError.localizedDescription];
                CilpDeliverOnMain(^{ completion(0, nil, CilpAPIError(CilpErrorNetwork, message, networkError)); });
                return;
            }
            NSHTTPURLResponse *httpResponse = [response isKindOfClass:[NSHTTPURLResponse class]]
                ? (NSHTTPURLResponse *)response : nil;
            NSInteger statusCode = httpResponse ? httpResponse.statusCode : 0;
            id json = data.length > 0 ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            if (statusCode < 200 || statusCode >= 300) {
                CilpDeliverOnMain(^{ completion(statusCode, nil, CilpHTTPError(statusCode, json, data)); });
                return;
            }
            NSInteger apiStatus = CilpResponseStatus(json);
            if (apiStatus >= 400) {
                CilpDeliverOnMain(^{ completion(statusCode, nil, CilpHTTPError(apiStatus, json, data)); });
                return;
            }

            [self invalidateListCache];
            NSString *message = CilpResponseMessage(json);
            if (!message.length && [json isKindOfClass:[NSString class]]) message = CilpTrimmedString((NSString *)json);
            if (!message.length && !json) message = CilpResponseText(data);
            if (!message.length) message = @"操作成功";
            CilpDeliverOnMain(^{ completion(statusCode, message, nil); });
        }];
    [task resume];
}

- (void)deleteItemAtIndex:(NSUInteger)index
               completion:(CilpAddCompletion)completion {
    if (index == NSNotFound) {
        NSError *error = CilpAPIError(CilpErrorEmptyText, @"删除序号无效。", nil);
        CilpDeliverOnMain(^{ completion(0, nil, error); });
        return;
    }

    CilpConfig *config = [CilpConfig sharedConfig];
    NSError *configurationError = nil;
    NSString *path = [NSString stringWithFormat:@"/api/del/%lu", (unsigned long)(index + 1)];
    NSURL *url = [config endpointURLForPath:path error:&configurationError];
    if (!url) {
        CilpDeliverOnMain(^{ completion(0, nil, configurationError); });
        return;
    }

    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url
                                                           cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                                       timeoutInterval:30.0];
    request.HTTPMethod = @"DELETE";
    [request setValue:@"application/json" forHTTPHeaderField:@"Accept"];
    if (![config applyHeadersToRequest:request error:&configurationError]) {
        CilpDeliverOnMain(^{ completion(0, nil, configurationError); });
        return;
    }

    NSURLSessionDataTask *task = [[NSURLSession sharedSession] dataTaskWithRequest:request
        completionHandler:^(NSData *data, NSURLResponse *response, NSError *networkError) {
            if (networkError) {
                NSString *message = [NSString stringWithFormat:@"网络请求失败：%@", networkError.localizedDescription];
                CilpDeliverOnMain(^{ completion(0, nil, CilpAPIError(CilpErrorNetwork, message, networkError)); });
                return;
            }
            NSHTTPURLResponse *httpResponse = [response isKindOfClass:[NSHTTPURLResponse class]]
                ? (NSHTTPURLResponse *)response : nil;
            NSInteger statusCode = httpResponse ? httpResponse.statusCode : 0;
            id json = data.length > 0 ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            if (statusCode < 200 || statusCode >= 300) {
                CilpDeliverOnMain(^{ completion(statusCode, nil, CilpHTTPError(statusCode, json, data)); });
                return;
            }
            NSInteger apiStatus = CilpResponseStatus(json);
            if (apiStatus >= 400) {
                CilpDeliverOnMain(^{ completion(statusCode, nil, CilpHTTPError(apiStatus, json, data)); });
                return;
            }

            [self invalidateListCache];
            NSString *message = CilpResponseMessage(json);
            if (!message.length && [json isKindOfClass:[NSString class]]) message = CilpTrimmedString((NSString *)json);
            if (!message.length && !json) message = CilpResponseText(data);
            if (!message.length) message = @"删除成功";
            CilpDeliverOnMain(^{ completion(statusCode, message, nil); });
        }];
    [task resume];
}

- (void)invalidateListCache {
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:kCilpListCacheKey];
}

@end
