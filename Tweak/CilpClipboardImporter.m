#import "CilpClipboardImporter.h"
#import "CilpAPIClient.h"
#import "CilpConfig.h"
#import "CilpLocalStore.h"

#import <UIKit/UIKit.h>

@interface CilpClipboardImporter ()

@property (nonatomic, assign) BOOL importing;

@end

@implementation CilpClipboardImporter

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
        if (completion) completion(NO, @"正在导入，请稍候");
        return;
    }

    NSString *text = [UIPasteboard generalPasteboard].string;
    NSString *trimmed = [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (![text isKindOfClass:[NSString class]] || text.length == 0 || trimmed.length == 0) {
        if (completion) completion(NO, @"剪贴板中没有文本");
        return;
    }

    CilpConfig *config = [CilpConfig sharedConfig];
    if (!config.cloudEnabled) {
        CilpLocalAddResult result = [[CilpLocalStore sharedStore] addText:text];
        if (result == CilpLocalAddResultAdded) {
            if (completion) completion(YES, @"已保存到本地");
        } else if (result == CilpLocalAddResultDuplicate) {
            if (completion) completion(YES, @"本地已存在，未重复保存");
        } else {
            if (completion) completion(NO, @"剪贴板中没有文本");
        }
        return;
    }

    self.importing = YES;
    [[CilpAPIClient sharedClient] addText:text completion:^(NSInteger statusCode, NSString *message, NSError *error) {
        (void)statusCode;
        self.importing = NO;

        if (error) {
            NSString *detail = error.localizedDescription.length > 0 ? error.localizedDescription : @"上传失败";
            if (completion) completion(NO, detail);
            return;
        }

        NSString *serverMessage = message.length > 0 ? message : @"操作成功";
        if (completion) {
            completion(YES, [NSString stringWithFormat:@"已上传到云端：%@", serverMessage]);
        }
    }];
}

@end
