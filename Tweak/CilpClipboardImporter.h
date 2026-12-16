#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef void (^CilpImportCompletion)(BOOL success, NSString *message);

@interface CilpClipboardImporter : NSObject

+ (instancetype)sharedImporter;
- (void)importCurrentClipboardWithCompletion:(CilpImportCompletion)completion;

@end

NS_ASSUME_NONNULL_END
