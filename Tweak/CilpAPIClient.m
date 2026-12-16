#import "CilpAPIClient.h"
#import "CilpConfig.h"

static void CilpDeliverOnMain(dispatch_block_t block) {
    if (!block) return;
    if ([NSThread isMainThread]) {
        block();
    } else {
        dispatch_async(dispatch_get_main_queue(), block);
    }
}

static NSError *CilpAPIError(CilpErrorCode code, NSString *message, NSError * _Nullable underlying) {
    NSMutableDictionary *userInfo = [@{
        NSLocalizedDescriptionKey: message.length > 0 ? message : @"请求失败"
    } mutableCopy];
    if (underlying) userInfo[NSUnderlyingErrorKey] = underlying;
    return [NSError errorWithDomain:CilpErrorDomain code:code userInfo:userInfo];
}

static NSString *CilpResponseMessage(id json) {
    if (![json isKindOfClass:[NSDictionary class]]) return nil;
    id message = json[@"message"];
    if ([message isKindOfClass:[NSString class]] && [message length] > 0) return message;
    message = json[@"msg"];
    if ([message isKindOfClass:[NSString class]] && [message length] > 0) return message;
    return nil;
}

static NSInteger CilpResponseStatus(id json) {
    if (![json isKindOfClass:[NSDictionary class]]) return 0;
    id status = json[@"status"];
    if ([status isKindOfClass:[NSNumber class]]) return [status integerValue];
    if ([status isKindOfClass:[NSString class]]) return [status integerValue];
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
    if (text.length > 500) {
        text = [[text substringToIndex:500] stringByAppendingString:@"…"];
    }
    return text;
}

static NSError *CilpHTTPError(NSInteger statusCode, id json, NSData *data) {
    NSString *serverMessage = CilpResponseMessage(json);
    if (!serverMessage.length && !json) serverMessage = CilpResponseText(data);
    NSString *message = serverMessage.length > 0
        ? [NSString stringWithFormat:@"服务器返回错误：%@", serverMessage]
        : [NSString stringWithFormat:@"服务器请求失败（HTTP %ld）", (long)statusCode];
    return CilpAPIError(CilpErrorServer, message, nil);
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
    CilpConfig *config = [CilpConfig sharedConfig];
    NSError *configurationError = nil;
    NSURL *url = [config endpointURLForPath:@"/api/list" error:&configurationError];
    if (!url) {
        CilpDeliverOnMain(^{
            completion(nil, configurationError);
        });
        return;
    }

    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url
                                                           cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                                       timeoutInterval:20.0];
    request.HTTPMethod = @"GET";
    [request setValue:@"application/json" forHTTPHeaderField:@"Accept"];

    if (![config applyHeadersToRequest:request error:&configurationError]) {
        CilpDeliverOnMain(^{
            completion(nil, configurationError);
        });
        return;
    }

    NSURLSessionDataTask *task = [[NSURLSession sharedSession] dataTaskWithRequest:request
        completionHandler:^(NSData *data, NSURLResponse *response, NSError *networkError) {
            if (networkError) {
                NSString *message = [NSString stringWithFormat:@"网络请求失败：%@", networkError.localizedDescription];
                NSError *error = CilpAPIError(CilpErrorNetwork, message, networkError);
                CilpDeliverOnMain(^{
                    completion(nil, error);
                });
                return;
            }

            NSHTTPURLResponse *httpResponse = [response isKindOfClass:[NSHTTPURLResponse class]]
                ? (NSHTTPURLResponse *)response : nil;
            NSInteger statusCode = httpResponse ? httpResponse.statusCode : 0;

            id json = nil;
            if (data.length > 0) {
                json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            }

            if (statusCode < 200 || statusCode >= 300) {
                NSError *error = CilpHTTPError(statusCode, json, data);
                CilpDeliverOnMain(^{
                    completion(nil, error);
                });
                return;
            }

            NSInteger apiStatus = CilpResponseStatus(json);
            if (apiStatus >= 400) {
                NSError *error = CilpHTTPError(apiStatus, json, data);
                CilpDeliverOnMain(^{
                    completion(nil, error);
                });
                return;
            }

            NSArray *rawItems = nil;
            if ([json isKindOfClass:[NSArray class]]) {
                rawItems = (NSArray *)json;
            } else if ([json isKindOfClass:[NSDictionary class]]) {
                id dataObject = ((NSDictionary *)json)[@"data"];
                if ([dataObject isKindOfClass:[NSArray class]]) rawItems = (NSArray *)dataObject;
            }

            if (!rawItems) {
                NSError *error = CilpAPIError(CilpErrorInvalidResponse, @"服务器返回的数据格式无效。", nil);
                CilpDeliverOnMain(^{
                    completion(nil, error);
                });
                return;
            }

            NSMutableArray<NSString *> *items = [NSMutableArray arrayWithCapacity:rawItems.count];
            for (id item in rawItems) {
                if (![item isKindOfClass:[NSString class]]) continue;

                NSString *text = (NSString *)item;
                if ([text hasPrefix:@"#."]) {
                    text = [text substringFromIndex:2];
                }
                [items addObject:text];
            }

            CilpDeliverOnMain(^{
                completion([items copy], nil);
            });
        }];
    [task resume];
}

- (void)addText:(NSString *)text completion:(CilpAddCompletion)completion {
    if (![text isKindOfClass:[NSString class]] ||
        CilpTrimmedString(text).length == 0) {
        NSError *error = CilpAPIError(CilpErrorEmptyText, @"剪贴板中没有可上传的文本。", nil);
        CilpDeliverOnMain(^{
            completion(0, nil, error);
        });
        return;
    }

    CilpConfig *config = [CilpConfig sharedConfig];
    NSError *configurationError = nil;
    NSURL *url = [config endpointURLForPath:@"/api/add" error:&configurationError];
    if (!url) {
        CilpDeliverOnMain(^{
            completion(0, nil, configurationError);
        });
        return;
    }

    NSError *jsonError = nil;
    NSData *body = [NSJSONSerialization dataWithJSONObject:@{@"text": text}
                                                   options:0
                                                     error:&jsonError];
    if (!body) {
        NSError *error = CilpAPIError(CilpErrorInvalidResponse, @"无法生成上传数据。", jsonError);
        CilpDeliverOnMain(^{
            completion(0, nil, error);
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
        CilpDeliverOnMain(^{
            completion(0, nil, configurationError);
        });
        return;
    }

    NSURLSessionDataTask *task = [[NSURLSession sharedSession] dataTaskWithRequest:request
        completionHandler:^(NSData *data, NSURLResponse *response, NSError *networkError) {
            if (networkError) {
                NSString *message = [NSString stringWithFormat:@"网络请求失败：%@", networkError.localizedDescription];
                NSError *error = CilpAPIError(CilpErrorNetwork, message, networkError);
                CilpDeliverOnMain(^{
                    completion(0, nil, error);
                });
                return;
            }

            NSHTTPURLResponse *httpResponse = [response isKindOfClass:[NSHTTPURLResponse class]]
                ? (NSHTTPURLResponse *)response : nil;
            NSInteger statusCode = httpResponse ? httpResponse.statusCode : 0;

            id json = nil;
            if (data.length > 0) {
                json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            }

            if (statusCode < 200 || statusCode >= 300) {
                NSError *error = CilpHTTPError(statusCode, json, data);
                CilpDeliverOnMain(^{
                    completion(statusCode, nil, error);
                });
                return;
            }

            NSInteger apiStatus = CilpResponseStatus(json);
            if (apiStatus >= 400) {
                NSError *error = CilpHTTPError(apiStatus, json, data);
                CilpDeliverOnMain(^{
                    completion(statusCode, nil, error);
                });
                return;
            }

            NSString *message = CilpResponseMessage(json);
            if (!message.length && [json isKindOfClass:[NSString class]]) {
                message = CilpTrimmedString((NSString *)json);
            }
            if (!message.length && !json) {
                message = CilpResponseText(data);
            }
            if (!message.length) message = @"操作成功";

            CilpDeliverOnMain(^{
                completion(statusCode, message, nil);
            });
        }];
    [task resume];
}

@end
