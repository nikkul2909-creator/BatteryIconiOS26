TARGET := iphone:clang:latest:14.0
ARCHS = arm64 arm64e
THEOS_PACKAGE_SCHEME = rootless
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = iOS26Battery
iOS26Battery_FILES = Tweak.x
iOS26Battery_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/tweak.mk
