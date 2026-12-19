#import "CilpClipboardImporter.h"
#import "CilpAPIClient.h"
#import "CilpConfig.h"
#import "CilpLocalStore.h"

#import <UIKit/UIKit.h>

@interface CilpClipboardImporter ()

@property (nonatomic, assign) BOOL importing;
@property (nonatomic, strong) UINotificationFeedbackGenerator *feedbackGenerator;

- (void)cilp_finishWithSuccess:(BOOL)success
                       message:(NSString *)message
                    completion:(CilpImportCompletion)completion;

@end

@implementation CilpClipboardImporter

// 导入成功（本地保存 / 本地已存在 / 云端上传成功）统一在这里触发触感反馈，
// 面板内导入按钮和双击入口图标两个入口都会生效。
- (void)cilp_finishWithSuccess:(BOOL)success
                       message:(NSString *)message
                    completion:(CilpImportCompletion)completion {
    if (success) {
        if (!self.feedbackGenerator) {
            self.feedbackGenerator = [[UINotificationFeedbackGenerator alloc] init];
        }
        [self.feedbackGenerator notificationOccurred:UINotificationFeedbackTypeSuccess];
        [self.feedbackGenerator prepare];
    }
    if (completion) completion(success, message);
}

+ (instancetype)sharedImporter {
    static CilpClipboardImporter *sharedImporter;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sharedImporter = [[self alloc] init];
    });
    return sharedImporter;
}

- (void)importCurrentClipboardWithCompletion:(CilpImportCompletion)completion {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self importCurrentClipboardWithCompletion:completion];
        });
        return;
    }

    if (self.importing) {
        [self cilp_finishWithSuccess:NO message:@"正在导入，请稍候" completion:completion];
        return;
    }

    if (!self.feedbackGenerator) {
        self.feedbackGenerator = [[UINotificationFeedbackGenerator alloc] init];
    }
    [self.feedbackGenerator prepare];

    NSString *text = [UIPasteboard generalPasteboard].string;
    NSString *trimmed = [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (![text isKindOfClass:[NSString class]] || text.length == 0 || trimmed.length == 0) {
        [self cilp_finishWithSuccess:NO message:@"剪贴板中没有文本" completion:completion];
        return;
    }

    CilpConfig *config = [CilpConfig sharedConfig];
    if (!config.cloudEnabled) {
        CilpLocalAddResult result = [[CilpLocalStore sharedStore] addText:text];
        if (result == CilpLocalAddResultAdded) {
            [self cilp_finishWithSuccess:YES message:@"已保存到本地" completion:completion];
        } else if (result == CilpLocalAddResultDuplicate) {
            [self cilp_finishWithSuccess:YES message:@"本地已存在，未重复保存" completion:completion];
        } else {
            [self cilp_finishWithSuccess:NO message:@"剪贴板中没有文本" completion:completion];
        }
        return;
    }

    self.importing = YES;
    [[CilpAPIClient sharedClient] addText:text completion:^(NSInteger statusCode, NSString *message, NSError *error) {
        (void)statusCode;
        self.importing = NO;

        if (error) {
            NSString *detail = error.localizedDescription.length > 0 ? error.localizedDescription : @"上传失败";
            [self cilp_finishWithSuccess:NO message:detail completion:completion];
            return;
        }

        NSString *serverMessage = message.length > 0 ? message : @"操作成功";
        [self cilp_finishWithSuccess:YES
                             message:[NSString stringWithFormat:@"已上传到云端：%@", serverMessage]
                          completion:completion];
    }];
}

@end
