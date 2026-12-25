TARGET := iphone:clang:16.5:15.0
ARCHS = arm64 arm64e

ifeq ($(THEOS_PACKAGE_SCHEME),roothide)
CS_SCHEME_CFLAGS = -DCS_ROOTHIDE=1 -DDISABLE_ROOTLESS_COMPAT_WARNING
else
CS_SCHEME_CFLAGS = -DCS_ROOTHIDE=0
endif

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = CarSplit

CarSplit_FILES = \
	main.m \
	CSAppDelegate.m \
	../src/CSConfig.m \
	../src/CSLayoutEngine.m \
	../src/CSSceneHostManager.m \
	../src/CSAudioFocusManager.m \
	../src/CSThermalManager.m \
	../src/CSVoiceCommandManager.m \
	../src/CSPaneView.m \
	../src/CSAppPickerView.m \
	../src/CSContainerViewController.m

CarSplit_FRAMEWORKS = UIKit CoreGraphics QuartzCore Foundation AVFoundation Speech
CarSplit_CFLAGS = -fobjc-arc -I../src $(CS_SCHEME_CFLAGS) -Wno-deprecated-declarations -Wno-unused-variable
CarSplit_CODESIGN_FLAGS = -Sentitlements.plist
CarSplit_INSTALL_PATH = /Applications

include $(THEOS_MAKE_PATH)/application.mk
