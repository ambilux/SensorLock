APP_NAME := SensorLock
BUILD_DIR := build
APP_DIR := $(BUILD_DIR)/$(APP_NAME).app
CONTENTS_DIR := $(APP_DIR)/Contents
MACOS_DIR := $(CONTENTS_DIR)/MacOS
RESOURCES_DIR := $(CONTENTS_DIR)/Resources

CC := clang
CFLAGS := -Wall -Wextra -O2 -fobjc-arc -mmacosx-version-min=13.0
FRAMEWORKS := -framework Cocoa -framework IOKit -framework ServiceManagement

SRCS := src/main.m src/AppDelegate.m src/SensorManager.m

.PHONY: all clean verify-bin

all: $(APP_DIR)

$(APP_DIR): $(SRCS) Resources/Info.plist Resources/AppIcon.icns
	mkdir -p $(MACOS_DIR) $(RESOURCES_DIR)
	$(CC) $(CFLAGS) $(FRAMEWORKS) $(SRCS) -o $(MACOS_DIR)/$(APP_NAME)
	cp Resources/Info.plist $(CONTENTS_DIR)/Info.plist
	cp Resources/AppIcon.icns $(RESOURCES_DIR)/AppIcon.icns
	codesign --force --deep --sign - $(APP_DIR)

verify-bin: src/SensorManager.m tests/verify.m
	mkdir -p $(BUILD_DIR)
	$(CC) $(CFLAGS) -framework Cocoa -framework IOKit src/SensorManager.m tests/verify.m -o $(BUILD_DIR)/verify_sensorlock

clean:
	rm -rf $(BUILD_DIR)
