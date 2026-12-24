TARGET := iphone:clang:16.5:15.0
ARCHS = arm64 arm64e

ifeq ($(THEOS_PACKAGE_SCHEME),roothide)
CS_SCHEME_CFLAGS = -DCS_ROOTHIDE=1 -DDISABLE_ROOTLESS_COMPAT_WARNING
else
CS_SCHEME_CFLAGS = -DCS_ROOTHIDE=0
endif

include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = CarSplitPrefs

$(BUNDLE_NAME)_FILES = CSRootListController.m
$(BUNDLE_NAME)_FRAMEWORKS = UIKit
$(BUNDLE_NAME)_PRIVATE_FRAMEWORKS = Preferences
$(BUNDLE_NAME)_INSTALL_PATH = /Library/PreferenceBundles
$(BUNDLE_NAME)_CFLAGS = -fobjc-arc -I../src $(CS_SCHEME_CFLAGS) -Wno-deprecated-declarations

include $(THEOS_MAKE_PATH)/bundle.mk
