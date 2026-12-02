# Build the sideloaded library using only Apple's iPhoneOS SDK and the
# freshly built FFmpeg prefix. Jailbreak packaging stays in the root Makefile.
include Scripts/sources.mk
build := .build/ipa
sdk := $(shell xcrun --sdk iphoneos --show-sdk-path)
ffmpeg := .build/ffmpeg-ios
version := $(shell awk '/^Version:/ {print $$2}' control)
flags := -target arm64-apple-ios17.0 -isysroot "$(sdk)" -Os -fobjc-arc -fmodules -fmodules-cache-path=$(build)/modules \
    -include UIKit/UIKit.h -I$(ffmpeg)/include -IVendor/DuoKit \
    -DYTKACE_COMBINED_SABR=1 -DYTKACE_VERSION_STRING='"$(version)"' -Wno-module-import-in-extern-c
objects := $(addprefix $(build)/,$(addsuffix .o,$(YTKACE_FILES)))
frameworks := Foundation UIKit JavaScriptCore AVFoundation AVKit AudioToolbox Photos QuartzCore \
    MediaPlayer Security SystemConfiguration UniformTypeIdentifiers VideoToolbox CoreMedia CoreGraphics ImageIO
libs := $(addprefix $(ffmpeg)/lib/lib,avformat.a avcodec.a avutil.a swscale.a)

$(build)/YTKACE.dylib: $(objects) $(libs)
	xcrun --sdk iphoneos clang++ -target arm64-apple-ios17.0 -isysroot "$(sdk)" -dynamiclib \
	    -install_name @rpath/YTKACE.dylib -o "$@" $(objects) $(libs) \
	    $(addprefix -framework ,$(frameworks)) -lz -licucore

$(build)/%.mm.o: %.mm
	@mkdir -p "$(@D)"
	xcrun --sdk iphoneos clang++ $(flags) -std=c++17 -MMD -MP -c "$<" -o "$@"

$(build)/%.m.o: %.m
	@mkdir -p "$(@D)"
	xcrun --sdk iphoneos clang $(flags) -MMD -MP -c "$<" -o "$@"

-include $(objects:.o=.d)
