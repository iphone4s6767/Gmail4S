# Gmail4S: liquid-glass Gmail client for old iPhones (iOS 6.0+, armv7/armv7s).
# Same toolchain as Jana4S / WA4s.67 (SDK 9.3). IMAP/SMTP, login with an
# app-specific password. See CLAUDE.md.
TARGET := iphone:clang:9.3:6.0
ARCHS = armv7 armv7s

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = Gmail4S

Gmail4S_FILES = $(wildcard Sources/*.m)
Gmail4S_FRAMEWORKS = UIKit Foundation CoreGraphics QuartzCore Security CFNetwork
Gmail4S_CFLAGS = -fobjc-arc -ISources -Wno-deprecated-declarations -fno-objc-exceptions -fno-exceptions
Gmail4S_CODESIGN_FLAGS = -Sentitlements.plist
Gmail4S_RESOURCE_DIRS = Resources

include $(THEOS_MAKE_PATH)/application.mk
