# CilpTweak - 抖音评论顶栏云端剪切板插件

ARCHS = arm64
TARGET := iphone:clang:latest:15.0

# 优先使用 Homebrew 安装的 ldid，避免非登录 shell 中找不到签名工具
ifneq ($(wildcard /opt/homebrew/bin/ldid),)
export PATH := /opt/homebrew/bin:$(PATH)
else ifneq ($(wildcard /usr/local/bin/ldid),)
export PATH := /usr/local/bin:$(PATH)
endif

include $(THEOS)/makefiles/common.mk

LIBRARY_NAME = CilpTweak
ICLOUD_TWEAK_DIR := $(HOME)/Library/Mobile Documents/com~apple~CloudDocs/应用插件/抖音插件

CilpTweak_FILES = Tweak/Tweak.x \
	Tweak/CilpConfig.m \
	Tweak/CilpAPIClient.m \
	Tweak/CilpLocalStore.m \
	Tweak/CilpTheme.m \
	Tweak/CilpToast.m \
	Tweak/CilpClipboardImporter.m \
	Tweak/CilpSettingsViewController.m \
	Tweak/CilpManagerViewController.m \
	Tweak/CilpHeaderButton.m \
	Tweak/CilpFishClient.m \
	Tweak/CilpVoiceReplacer.m \
	Tweak/CilpVoiceViewController.m \
	Tweak/CilpSubSettingsViewController.m

CilpTweak_CFLAGS = -fobjc-arc
CilpTweak_LDFLAGS = -Xlinker -not_for_dyld_shared_cache
CilpTweak_FRAMEWORKS = UIKit Foundation AVFoundation UniformTypeIdentifiers
CilpTweak_LIBRARIES = objc

include $(THEOS_MAKE_PATH)/library.mk

# 将产物复制到项目根目录，便于直接注入
after-all::
	$(ECHO_NOTHING)cp -f "$(THEOS_OBJ_DIR)/$(LIBRARY_NAME).dylib" "$(THEOS_PROJECT_DIR)/$(LIBRARY_NAME).dylib"$(ECHO_END)
	$(ECHO_NOTHING)mkdir -p "$(ICLOUD_TWEAK_DIR)" && cp -f "$(THEOS_PROJECT_DIR)/$(LIBRARY_NAME).dylib" "$(ICLOUD_TWEAK_DIR)/$(LIBRARY_NAME).dylib"$(ECHO_END)
