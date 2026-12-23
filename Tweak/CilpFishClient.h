#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// fish.audio 音色模型（服务器音色列表 / 克隆结果）。
@interface CilpFishVoice : NSObject
@property (nonatomic, copy) NSString *voiceID;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *voiceDescription;
@property (nonatomic, copy, nullable) NSString *sampleAudioURLString;
@property (nonatomic, copy, nullable) NSString *authorName;
@property (nonatomic, assign) NSInteger taskCount;
@end

/// fish.audio 官方 API 客户端。
/// 接口依据官方文档 https://docs.fish.audio ：
/// - 文字转语音 POST /v1/tts，模型放 model 请求头，音色放 reference_id
/// - 音色列表 GET /model（self=true 为自己克隆的音色）
/// - 上传音频克隆音色 POST /model（multipart，voices 文件 + texts 可选）
/// 基础地址可配置为反代地址，API Key 由用户填写。
@interface CilpFishClient : NSObject

+ (instancetype)sharedClient;

/// 从服务器获取音色列表。selfOnly=YES 只看自己克隆的，NO 看公开音色库。
- (void)fetchVoicesWithSearchText:(nullable NSString *)searchText
                         selfOnly:(BOOL)selfOnly
                       pageNumber:(NSInteger)pageNumber
                       completion:(void (^)(NSArray<CilpFishVoice *> * _Nullable voices,
                                            BOOL hasMore,
                                            NSError * _Nullable error))completion;

/// 上传一段音频文件克隆音色，成功返回新音色（已可直接用于合成）。
- (void)createVoiceWithTitle:(NSString *)title
                   audioURL:(NSURL *)audioURL
                       text:(nullable NSString *)text
                 completion:(void (^)(CilpFishVoice * _Nullable voice,
                                      NSError * _Nullable error))completion;

/// 文字转语音：合成并转成 m4a 落盘，返回文件路径与时长（秒）。
- (void)synthesizeText:(NSString *)text
            completion:(void (^)(NSString * _Nullable audioPath,
                                 NSTimeInterval duration,
                                 NSError * _Nullable error))completion;

/// 把任意音频文件转成 m4a（语音替换需要 m4a/aac）。
+ (void)convertAudioAtPath:(NSString *)inputPath
              toOutputPath:(NSString *)outputPath
                completion:(void (^)(BOOL success))completion;

+ (NSTimeInterval)audioDurationAtPath:(NSString *)path;
+ (NSString *)voiceAudioDirectory;

@end

NS_ASSUME_NONNULL_END
