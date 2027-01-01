TARGET := iphone:clang:latest:14.0
ARCHS = arm64 arm64e
THEOS_PACKAGE_SCHEME = rootless

include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = ChouXiangPaiPrefs
ChouXiangPaiPrefs_BUNDLE_EXTENSION = bundle
ChouXiangPaiPrefs_FILES = PreferenceBundle/RootListController.m PreferenceBundle/RepoAPI.m
ChouXiangPaiPrefs_FRAMEWORKS = UIKit Foundation UniformTypeIdentifiers Security
ChouXiangPaiPrefs_PRIVATE_FRAMEWORKS = Preferences
ChouXiangPaiPrefs_INSTALL_PATH = /Library/PreferenceBundles
ChouXiangPaiPrefs_CFLAGS = -fobjc-arc -Wno-deprecated-declarations
ChouXiangPaiPrefs_RESOURCE_FILES = PreferenceBundle/Root.plist

include $(THEOS_MAKE_PATH)/bundle.mk

before-package::
	@mkdir -p $(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences
	@cp layout/Library/PreferenceLoader/Preferences/ChouXiangPaiPrefs.plist $(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences/
