TARGET := iphone:clang:16.5:15.0
ARCHS = arm64 arm64e

ifeq ($(THEOS_PACKAGE_SCHEME),roothide)
CS_SCHEME_CFLAGS = -DCS_ROOTHIDE=1 -DDISABLE_ROOTLESS_COMPAT_WARNING
else
CS_SCHEME_CFLAGS = -DCS_ROOTHIDE=0
endif

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = CarSplitAudio

$(TWEAK_NAME)_FILES = Tweak.x
$(TWEAK_NAME)_CFLAGS = -fobjc-arc -I../src $(CS_SCHEME_CFLAGS) -Wno-deprecated-declarations
$(TWEAK_NAME)_FRAMEWORKS = Foundation AVFoundation

include $(THEOS_MAKE_PATH)/tweak.mk
