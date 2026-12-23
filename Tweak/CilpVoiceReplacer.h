#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// 语音替换 + 输入框前缀触发。
/// 替换逻辑参考 AWECommentAudioTweak：合成好的 m4a 先「待命」，
/// 用户录音结束后在录音完成 / 预览气泡 / 上传前三个时机把录音文件
/// 覆盖成合成音频，并修正时长，抖音便把合成语音当作语音评论发出。
@interface CilpVoiceReplacer : NSObject

+ (instancetype)shared;

/// 安装抖音录音/上传 Hook 并开始监听输入框前缀。重复调用无副作用。
+ (void)setup;

/// 把合成好的 m4a 设为待命替换音频（一次性，上传后自动解除，2 分钟过期）。
- (void)armReplacementAudioAtPath:(NSString *)path;

- (void)disarm;

/// 诊断文本（不含 API Key）：Hook 类是否找到、待命状态、当前配置摘要。
- (NSString *)diagnosticText;
@property (nonatomic, readonly) BOOL isArmed;

@end

NS_ASSUME_NONNULL_END
