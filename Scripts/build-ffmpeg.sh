#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
THEOS="${THEOS:-$HOME/theos}"
SDK="${SDK:-$THEOS/sdks/iPhoneOS16.5.sdk}"
if [[ ! -d "$SDK" ]]; then
    SDK="$(xcrun -sdk iphoneos --show-sdk-path)"
fi
TOOLCHAIN="$THEOS/toolchain/linux/iphone/bin"
if [[ ! -x "$TOOLCHAIN/clang" ]] || ! "$TOOLCHAIN/clang" --version >/dev/null 2>&1; then
    TOOLCHAIN="$(dirname "$(xcrun -sdk iphoneos -f clang)")"
fi
AR="$TOOLCHAIN/ar"
RANLIB="$TOOLCHAIN/ranlib"
if [[ "$(uname -s)" == Darwin ]]; then
    AR="$(xcrun --sdk iphoneos -f ar)"
    RANLIB="$(xcrun --sdk iphoneos -f ranlib)"
elif [[ -x "$TOOLCHAIN/llvm-ar" && -x "$TOOLCHAIN/llvm-ranlib" ]]; then
    AR="$TOOLCHAIN/llvm-ar"
    RANLIB="$TOOLCHAIN/llvm-ranlib"
fi
VERSION=8.1.4
SHA256=8155bdaf6640bfcec206d543a152832d1737a225eb64edf7d9e4f912f0f04bac
MINOS="${FFMPEG_MIN_IOS:-15.0}"
BUILD="$ROOT/.build/ffmpeg"
SOURCE="$BUILD/ffmpeg-$VERSION"
OUTPUT="${FFMPEG_OUTPUT:-$ROOT/Vendor/FFmpeg}"
JOBS="${JOBS:-$(getconf _NPROCESSORS_ONLN 2>/dev/null || sysctl -n hw.ncpu)}"

mkdir -p "$BUILD" "$OUTPUT/lib"
if [[ ! -f "$BUILD/ffmpeg-$VERSION.tar.xz" ]]; then
    curl --proto "=https" --proto-redir "=https" -L --fail "https://ffmpeg.org/releases/ffmpeg-$VERSION.tar.xz" \
        -o "$BUILD/ffmpeg-$VERSION.tar.xz"
fi
echo "$SHA256  $BUILD/ffmpeg-$VERSION.tar.xz" | shasum -a 256 -c -
rm -rf "$SOURCE"
tar -xf "$BUILD/ffmpeg-$VERSION.tar.xz" -C "$BUILD"

build_arch() {
    local arch="$1"
    local target="$2"
    local directory="$BUILD/build-$arch"
    local prefix="$BUILD/install-$arch"
    rm -rf "$directory" "$prefix"
    mkdir -p "$directory" "$prefix"
    cd "$directory"
    "$SOURCE/configure" \
        --prefix="$prefix" \
        --target-os=darwin \
        --arch=aarch64 \
        --enable-cross-compile \
        --sysroot="$SDK" \
        --cc="$TOOLCHAIN/clang" \
        --cxx="$TOOLCHAIN/clang++" \
        --ar="$AR" \
        --ranlib="$RANLIB" \
        --nm="$TOOLCHAIN/nm" \
        --strip="$TOOLCHAIN/strip" \
        --extra-cflags="-isysroot $SDK -target $target -miphoneos-version-min=$MINOS -fPIC -fvisibility=hidden" \
        --extra-cxxflags="-isysroot $SDK -target $target -miphoneos-version-min=$MINOS -fPIC -fvisibility=hidden" \
        --extra-ldflags="-isysroot $SDK -target $target -miphoneos-version-min=$MINOS" \
        --enable-static \
        --disable-shared \
        --enable-pic \
        --enable-small \
        --disable-asm \
        --disable-programs \
        --disable-doc \
        --disable-debug \
        --disable-autodetect \
        --disable-network \
        --disable-everything \
        --enable-avutil \
        --enable-avcodec \
        --enable-avformat \
        --disable-avdevice \
        --disable-avfilter \
        --enable-swscale \
        --disable-swresample \
        --enable-protocol=file \
        --enable-demuxer=mov,matroska,image2 \
        --enable-muxer=mp4 \
        --enable-bsf=aac_adtstoasc \
        --enable-parser=h264,hevc,vp9,av1,aac,mjpeg,png \
        --enable-decoder=h264,hevc,vp9,av1,aac,mjpeg,png \
        --enable-encoder=h264_videotoolbox,hevc_videotoolbox \
        --enable-hwaccel=h264_videotoolbox,hevc_videotoolbox,vp9_videotoolbox,av1_videotoolbox \
        --disable-iconv \
        --enable-zlib \
        --disable-bzlib \
        --disable-lzma \
        --disable-securetransport \
        --enable-videotoolbox \
        --disable-audiotoolbox \
        --disable-avfoundation
    # The muxer handles local files only. Reject unexpected protocol support.
    enabled_protocols="$(awk '/^#define CONFIG_.*_PROTOCOL 1$/ {print $2}' config_components.h)"
    [[ "$enabled_protocols" == "CONFIG_FILE_PROTOCOL" ]]
    for feature in MOV_DEMUXER MATROSKA_DEMUXER MP4_MUXER PNG_DECODER H264_VIDEOTOOLBOX_ENCODER HEVC_VIDEOTOOLBOX_ENCODER; do
        grep -qx "#define CONFIG_${feature} 1" config_components.h
    done
    make -j"$JOBS"
    make install
}

build_arch arm64 "arm64-apple-ios$MINOS"

rm -rf "$OUTPUT/include"
cp -R "$BUILD/install-arm64/include" "$OUTPUT/include"
for library in avformat avcodec avutil swscale; do
    cp "$BUILD/install-arm64/lib/lib$library.a" "$OUTPUT/lib/lib$library.a"
done
cp "$SOURCE/COPYING.LGPLv2.1" "$OUTPUT/COPYING.LGPLv2.1"
cp "$SOURCE/COPYING.LGPLv3" "$OUTPUT/COPYING.LGPLv3"
