#import <Foundation/Foundation.h>
#import "CilpHeaderButton.h"
#import "CilpVoiceReplacer.h"

%ctor {
    @autoreleasepool {
        CilpSetupHeaderButton();
        [CilpVoiceReplacer setup];
    }
}
