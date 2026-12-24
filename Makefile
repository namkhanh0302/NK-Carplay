THEOS_PACKAGE_SCHEME = rootless
TARGET := iphone:clang:16.5:15.0
INSTALL_TARGET_PROCESSES = SpringBoard

ARCHS = arm64 arm64e

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = CarSplit

$(TWEAK_NAME)_FILES = \
	Tweak.x \
	src/CSConfig.m \
	src/CSLayoutEngine.m \
	src/CSSceneHostManager.m \
	src/CSPaneView.m \
	src/CSAppPickerView.m \
	src/CSContainerViewController.m

$(TWEAK_NAME)_CFLAGS = -fobjc-arc -Isrc -Wno-deprecated-declarations -Wno-unused-variable
$(TWEAK_NAME)_FRAMEWORKS = UIKit CoreGraphics QuartzCore Foundation
$(TWEAK_NAME)_PRIVATE_FRAMEWORKS = FrontBoard FrontBoardServices BackBoardServices BaseBoard

include $(THEOS_MAKE_PATH)/tweak.mk

SUBPROJECTS += prefs
include $(THEOS_MAKE_PATH)/aggregate.mk
