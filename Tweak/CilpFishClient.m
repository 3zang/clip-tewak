#import "CilpFishClient.h"
#import "CilpConfig.h"
#import <AVFoundation/AVFoundation.h>

@implementation CilpFishVoice
@end

static NSError *CilpFishError(NSString *message) {
    return [NSError errorWithDomain:CilpErrorDomain
                               code:CilpErrorServer
                           userInfo:@{NSLocalizedDescriptionKey: message ?: @"请求失败"}];
}

static NSString *CilpFishStringValue(id value) {
    return [value isKindOfClass:[NSString class]] ? value : @"";
}

@implementation CilpFishClient

+ (instancetype)sharedClient {
    static CilpFishClient *client;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        client = [[self alloc] init];
    });
    return client;
}

+ (NSString *)voiceAudioDirectory {
    NSArray<NSString *> *paths =
        NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    NSString *dir = [paths.firstObject stringByAppendingPathComponent:@"CilpVoice"];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir
                              withIntermediateDirectories:YES
                                               attributes:nil
                                                    error:nil];
    return dir;
}

- (NSURLSession *)session {
    static NSURLSession *session;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSURLSessionConfiguration *configuration =
            [NSURLSessionConfiguration defaultSessionConfiguration];
        configuration.timeoutIntervalForRequest = 60.0;
        configuration.timeoutIntervalForResource = 180.0;
        session = [NSURLSession sessionWithConfiguration:configuration];
    });
    return session;
}

/// 按配置的反代地址拼接口 URL；path 以 / 开头。
- (nullable NSURL *)urlForPath:(NSString *)path
                    queryItems:(nullable NSArray<NSURLQueryItem *> *)queryItems
                         error:(NSError **)error {
    CilpConfig *config = [CilpConfig sharedConfig];
    NSURL *base = [CilpConfig endpointURLForServerURLString:config.fishBaseURLString
                                                       path:path
                                                      error:error];
    if (!base) return nil;
    if (queryItems.count == 0) return base;
    NSURLComponents *components =
        [NSURLComponents componentsWithURL:base resolvingAgainstBaseURL:NO];
    components.queryItems = queryItems;
    return components.URL;
}

- (nullable NSMutableURLRequest *)requestForPath:(NSString *)path
                                      queryItems:(nullable NSArray<NSURLQueryItem *> *)queryItems
                                           error:(NSError **)error {
    CilpConfig *config = [CilpConfig sharedConfig];
    if (config.fishAPIKey.length == 0) {
        if (error) *error = CilpFishError(@"请先在语音合成里填写 fish.audio API Key");
        return nil;
    }
    NSURL *url = [self urlForPath:path queryItems:queryItems error:error];
    if (!url) return nil;
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
    [request setValue:[@"Bearer " stringByAppendingString:config.fishAPIKey]
        forHTTPHeaderField:@"Authorization"];
    return request;
}

/// 统一处理响应：非 2xx 时尽量把服务器返回的错误信息带出来。
- (void)performRequest:(NSURLRequest *)request
            completion:(void (^)(NSData * _Nullable data, NSError * _Nullable error))completion {
    NSURLSessionDataTask *task =
        [[self session] dataTaskWithRequest:request
                          completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (error) {
                completion(nil, CilpFishError([NSString stringWithFormat:@"网络请求失败：%@",
                                               error.localizedDescription]));
                return;
            }
            NSHTTPURLResponse *http = (NSHTTPURLResponse *)response;
            if (http.statusCode < 200 || http.statusCode >= 300) {
                NSString *detail = @"";
                if (data.length > 0) {
                    id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
                    if ([json isKindOfClass:[NSDictionary class]]) {
                        detail = CilpFishStringValue(json[@"message"]);
                        if (detail.length == 0) detail = CilpFishStringValue(json[@"detail"]);
                        if (detail.length == 0 && [json[@"detail"] isKindOfClass:[NSArray class]]) {
                            detail = [NSString stringWithFormat:@"%@", json[@"detail"]];
                        }
                    }
                    if (detail.length == 0) {
                        detail = [[NSString alloc] initWithData:data
                                                       encoding:NSUTF8StringEncoding] ?: @"";
                        if (detail.length > 200) detail = [detail substringToIndex:200];
                    }
                }
                NSString *hint = @"";
                if (http.statusCode == 401 || http.statusCode == 403) {
                    hint = @"（API Key 可能无效）";
                } else if (http.statusCode == 402) {
                    hint = @"（余额不足，可换免费模型 s2.1-pro-free）";
                }
                completion(nil, CilpFishError([NSString stringWithFormat:@"服务器返回 %ld%@%@",
                                               (long)http.statusCode, hint,
                                               detail.length ? [@"：" stringByAppendingString:detail] : @""]));
                return;
            }
            completion(data, nil);
        });
    }];
    [task resume];
}

#pragma mark - 音色列表

- (CilpFishVoice *)voiceFromDictionary:(NSDictionary *)dict {
    CilpFishVoice *voice = [[CilpFishVoice alloc] init];
    voice.voiceID = CilpFishStringValue(dict[@"_id"]);
    voice.title = CilpFishStringValue(dict[@"title"]);
    voice.voiceDescription = CilpFishStringValue(dict[@"description"]);
    voice.taskCount = [dict[@"task_count"] integerValue];
    id author = dict[@"author"];
    if ([author isKindOfClass:[NSDictionary class]]) {
        voice.authorName = CilpFishStringValue(author[@"nickname"]);
        if (voice.authorName.length == 0) {
            voice.authorName = CilpFishStringValue(author[@"name"]);
        }
    }
    id samples = dict[@"samples"];
    if ([samples isKindOfClass:[NSArray class]]) {
        for (id sample in samples) {
            if (![sample isKindOfClass:[NSDictionary class]]) continue;
            NSString *audio = CilpFishStringValue(sample[@"audio"]);
            if (audio.length > 0) {
                voice.sampleAudioURLString = audio;
                break;
            }
        }
    }
    return voice;
}

- (void)fetchVoicesWithSearchText:(NSString *)searchText
                         selfOnly:(BOOL)selfOnly
                       pageNumber:(NSInteger)pageNumber
                       completion:(void (^)(NSArray<CilpFishVoice *> *,
                                            BOOL, NSError *))completion {
    NSMutableArray<NSURLQueryItem *> *items = [NSMutableArray array];
    [items addObject:[NSURLQueryItem queryItemWithName:@"page_size" value:@"30"]];
    [items addObject:[NSURLQueryItem queryItemWithName:@"page_number"
                                                 value:[NSString stringWithFormat:@"%ld",
                                                        (long)MAX(1, pageNumber)]]];
    [items addObject:[NSURLQueryItem queryItemWithName:@"self"
                                                 value:selfOnly ? @"true" : @"false"]];
    NSString *trimmed = [searchText stringByTrimmingCharactersInSet:
                         [NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length > 0) {
        [items addObject:[NSURLQueryItem queryItemWithName:@"title" value:trimmed]];
    }
    NSError *error = nil;
    NSMutableURLRequest *request = [self requestForPath:@"/model"
                                             queryItems:items
                                                  error:&error];
    if (!request) {
        completion(nil, NO, error);
        return;
    }
    request.HTTPMethod = @"GET";
    [self performRequest:request completion:^(NSData *data, NSError *requestError) {
        if (requestError) {
            completion(nil, NO, requestError);
            return;
        }
        id json = data.length
            ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        if (![json isKindOfClass:[NSDictionary class]]) {
            completion(nil, NO, CilpFishError(@"音色列表返回格式异常"));
            return;
        }
        NSMutableArray<CilpFishVoice *> *voices = [NSMutableArray array];
        id rawItems = json[@"items"];
        if ([rawItems isKindOfClass:[NSArray class]]) {
            for (id item in rawItems) {
                if (![item isKindOfClass:[NSDictionary class]]) continue;
                CilpFishVoice *voice = [self voiceFromDictionary:item];
                if (voice.voiceID.length > 0) [voices addObject:voice];
            }
        }
        completion(voices, [json[@"has_more"] boolValue], nil);
    }];
}

#pragma mark - 上传音频克隆音色

- (void)createVoiceWithTitle:(NSString *)title
                   audioURL:(NSURL *)audioURL
                       text:(NSString *)text
                 completion:(void (^)(CilpFishVoice *, NSError *))completion {
    BOOL accessing = [audioURL startAccessingSecurityScopedResource];
    NSData *audioData = [NSData dataWithContentsOfURL:audioURL];
    if (accessing) [audioURL stopAccessingSecurityScopedResource];
    if (audioData.length == 0) {
        completion(nil, CilpFishError(@"读取音频文件失败"));
        return;
    }
    if (audioData.length > 30 * 1024 * 1024) {
        completion(nil, CilpFishError(@"音频文件太大，请选 30MB 以内的文件"));
        return;
    }
    NSError *error = nil;
    NSMutableURLRequest *request = [self requestForPath:@"/model"
                                             queryItems:nil
                                                  error:&error];
    if (!request) {
        completion(nil, error);
        return;
    }
    NSString *boundary = [@"CilpBoundary" stringByAppendingString:
                          [[NSUUID UUID] UUIDString]];
    request.HTTPMethod = @"POST";
    [request setValue:[NSString stringWithFormat:@"multipart/form-data; boundary=%@", boundary]
        forHTTPHeaderField:@"Content-Type"];

    NSMutableData *body = [NSMutableData data];
    void (^appendField)(NSString *, NSString *) = ^(NSString *name, NSString *value) {
        [body appendData:[[NSString stringWithFormat:
            @"--%@\r\nContent-Disposition: form-data; name=\"%@\"\r\n\r\n%@\r\n",
            boundary, name, value] dataUsingEncoding:NSUTF8StringEncoding]];
    };
    appendField(@"type", @"tts");
    appendField(@"title", title.length ? title : @"我的音色");
    appendField(@"train_mode", @"fast");
    appendField(@"visibility", @"private");
    appendField(@"enhance_audio_quality", @"true");
    NSString *trimmedText = [text stringByTrimmingCharactersInSet:
                             [NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmedText.length > 0) {
        appendField(@"texts", trimmedText);
    }
    NSString *fileName = audioURL.lastPathComponent.length
        ? audioURL.lastPathComponent : @"voice.m4a";
    NSString *ext = fileName.pathExtension.lowercaseString;
    NSString *mime = @"audio/mpeg";
    if ([ext isEqualToString:@"wav"]) mime = @"audio/wav";
    else if ([ext isEqualToString:@"m4a"]) mime = @"audio/mp4";
    else if ([ext isEqualToString:@"aac"]) mime = @"audio/aac";
    else if ([ext isEqualToString:@"ogg"] || [ext isEqualToString:@"opus"]) mime = @"audio/ogg";
    else if ([ext isEqualToString:@"flac"]) mime = @"audio/flac";
    [body appendData:[[NSString stringWithFormat:
        @"--%@\r\nContent-Disposition: form-data; name=\"voices\"; filename=\"%@\"\r\n"
         "Content-Type: %@\r\n\r\n", boundary, fileName, mime]
        dataUsingEncoding:NSUTF8StringEncoding]];
    [body appendData:audioData];
    [body appendData:[[NSString stringWithFormat:@"\r\n--%@--\r\n", boundary]
                      dataUsingEncoding:NSUTF8StringEncoding]];
    request.HTTPBody = body;

    [self performRequest:request completion:^(NSData *data, NSError *requestError) {
        if (requestError) {
            completion(nil, requestError);
            return;
        }
        id json = data.length
            ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        if (![json isKindOfClass:[NSDictionary class]]) {
            completion(nil, CilpFishError(@"克隆结果返回格式异常"));
            return;
        }
        CilpFishVoice *voice = [self voiceFromDictionary:json];
        if (voice.voiceID.length == 0) {
            completion(nil, CilpFishError(@"克隆成功但没拿到音色 ID，请到音色列表里刷新看看"));
            return;
        }
        if (voice.title.length == 0) voice.title = title;
        completion(voice, nil);
    }];
}

#pragma mark - 文字转语音

- (void)synthesizeText:(NSString *)text
            completion:(void (^)(NSString *, NSTimeInterval, NSError *))completion {
    CilpConfig *config = [CilpConfig sharedConfig];
    NSString *trimmed = [text stringByTrimmingCharactersInSet:
                         [NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length == 0) {
        completion(nil, 0, CilpFishError(@"要合成的文字是空的"));
        return;
    }
    NSError *error = nil;
    NSMutableURLRequest *request = [self requestForPath:@"/v1/tts"
                                             queryItems:nil
                                                  error:&error];
    if (!request) {
        completion(nil, 0, error);
        return;
    }
    request.HTTPMethod = @"POST";
    [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    // 模型放请求头（官方文档约定），不在 body 里。
    [request setValue:config.fishModel forHTTPHeaderField:@"model"];

    NSMutableDictionary *payload = [NSMutableDictionary dictionary];
    payload[@"text"] = trimmed;
    payload[@"format"] = @"mp3";
    payload[@"mp3_bitrate"] = @128;
    payload[@"normalize"] = @YES;
    payload[@"latency"] = @"balanced";
    if (config.fishVoiceID.length > 0) {
        payload[@"reference_id"] = config.fishVoiceID;
    }
    request.HTTPBody = [NSJSONSerialization dataWithJSONObject:payload options:0 error:nil];

    [self performRequest:request completion:^(NSData *data, NSError *requestError) {
        if (requestError) {
            completion(nil, 0, requestError);
            return;
        }
        if (data.length < 1024) {
            completion(nil, 0, CilpFishError(@"合成返回的音频太小，可能失败了"));
            return;
        }
        NSString *dir = [CilpFishClient voiceAudioDirectory];
        NSString *stamp = [NSString stringWithFormat:@"%.0f",
                           [[NSDate date] timeIntervalSince1970] * 1000];
        NSString *mp3Path = [dir stringByAppendingPathComponent:
                             [NSString stringWithFormat:@"tts_%@.mp3", stamp]];
        NSString *m4aPath = [dir stringByAppendingPathComponent:
                             [NSString stringWithFormat:@"tts_%@.m4a", stamp]];
        if (![data writeToFile:mp3Path atomically:YES]) {
            completion(nil, 0, CilpFishError(@"保存合成音频失败"));
            return;
        }
        [CilpFishClient convertAudioAtPath:mp3Path
                              toOutputPath:m4aPath
                                completion:^(BOOL success) {
            [[NSFileManager defaultManager] removeItemAtPath:mp3Path error:nil];
            if (!success) {
                completion(nil, 0, CilpFishError(@"音频转码 m4a 失败"));
                return;
            }
            completion(m4aPath, [CilpFishClient audioDurationAtPath:m4aPath], nil);
        }];
    }];
}

#pragma mark - 转码与时长

+ (void)convertAudioAtPath:(NSString *)inputPath
              toOutputPath:(NSString *)outputPath
                completion:(void (^)(BOOL))completion {
    NSString *ext = inputPath.pathExtension.lowercaseString;
    if ([ext isEqualToString:@"m4a"] || [ext isEqualToString:@"aac"]) {
        [[NSFileManager defaultManager] removeItemAtPath:outputPath error:nil];
        BOOL ok = [[NSFileManager defaultManager] copyItemAtPath:inputPath
                                                          toPath:outputPath
                                                           error:nil];
        dispatch_async(dispatch_get_main_queue(), ^{ completion(ok); });
        return;
    }
    AVAsset *asset = [AVAsset assetWithURL:[NSURL fileURLWithPath:inputPath]];
    AVAssetExportSession *session =
        [[AVAssetExportSession alloc] initWithAsset:asset
                                         presetName:AVAssetExportPresetAppleM4A];
    if (!session) {
        dispatch_async(dispatch_get_main_queue(), ^{ completion(NO); });
        return;
    }
    [[NSFileManager defaultManager] removeItemAtPath:outputPath error:nil];
    session.outputURL = [NSURL fileURLWithPath:outputPath];
    session.outputFileType = AVFileTypeAppleM4A;
    [session exportAsynchronouslyWithCompletionHandler:^{
        BOOL ok = session.status == AVAssetExportSessionStatusCompleted;
        dispatch_async(dispatch_get_main_queue(), ^{ completion(ok); });
    }];
}

+ (NSTimeInterval)audioDurationAtPath:(NSString *)path {
    if (path.length == 0) return 0;
    AVURLAsset *asset = [AVURLAsset URLAssetWithURL:[NSURL fileURLWithPath:path]
                                            options:nil];
    CMTime duration = asset.duration;
    if (!CMTIME_IS_VALID(duration) || CMTIME_IS_INDEFINITE(duration)) return 0;
    double seconds = CMTimeGetSeconds(duration);
    return isfinite(seconds) && seconds > 0 ? seconds : 0;
}

@end
