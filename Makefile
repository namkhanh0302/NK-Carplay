THEOS_PACKAGE_SCHEME ?= rootless
TARGET := iphone:clang:16.5:15.0
INSTALL_TARGET_PROCESSES = SpringBoard CarPlay

ARCHS = arm64 arm64e

ifeq ($(THEOS_PACKAGE_SCHEME),roothide)
CS_SCHEME_CFLAGS = -DCS_ROOTHIDE=1 -DDISABLE_ROOTLESS_COMPAT_WARNING
else
CS_SCHEME_CFLAGS = -DCS_ROOTHIDE=0
endif

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = CarSplit

$(TWEAK_NAME)_FILES = \
	Tweak.x \
	src/CSConfig.m \
	src/CSLayoutEngine.m \
	src/CSSceneHostManager.m \
	src/CSAudioFocusManager.m \
	src/CSThermalManager.m \
	src/CSVoiceCommandManager.m \
	src/CSPaneView.m \
	src/CSAppPickerView.m \
	src/CSContainerViewController.m

$(TWEAK_NAME)_CFLAGS = -fobjc-arc -Isrc $(CS_SCHEME_CFLAGS) -Wno-deprecated-declarations -Wno-unused-variable
$(TWEAK_NAME)_FRAMEWORKS = UIKit CoreGraphics QuartzCore Foundation AVFoundation Speech
$(TWEAK_NAME)_PRIVATE_FRAMEWORKS = FrontBoard FrontBoardServices BackBoardServices BaseBoard

include $(THEOS_MAKE_PATH)/tweak.mk

SUBPROJECTS += prefs audiofocus app
include $(THEOS_MAKE_PATH)/aggregate.mk
