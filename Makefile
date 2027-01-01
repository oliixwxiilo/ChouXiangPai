TARGET := iphone:clang:latest:15.0
ARCHS = arm64 arm64e
DEB_ARCH ?= iphoneos-arm64

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = ChouXiangPai
ChouXiangPai_FILES = App/main.m App/MainViewController.m App/RepoAPI.m
ChouXiangPai_FRAMEWORKS = UIKit Foundation UniformTypeIdentifiers Security SafariServices
ChouXiangPai_RESOURCE_FILES = Info.plist AppIcon60x60@2x.png AppIcon60x60@3x.png
ChouXiangPai_INSTALL_PATH = /Applications
ChouXiangPai_BUNDLE_IDENTIFIER = com.oliixwxiilo.chouxiangpai
ChouXiangPai_CFLAGS = -fobjc-arc -Wno-deprecated-declarations
ChouXiangPai_CODESIGN_FLAGS = -Sentitlements.plist

include $(THEOS_MAKE_PATH)/application.mk

before-package::
	@mkdir -p $(THEOS_STAGING_DIR)/Applications/ChouXiangPai.app
	@ldid -Sentitlements.plist $(THEOS_STAGING_DIR)/Applications/ChouXiangPai.app/ChouXiangPai
