#!/usr/bin/env bash
set -euo pipefail

# Cross-compile a Lin static library for iOS devices (aarch64-ios) and iOS Simulator
# (aarch64-iossim, plus optional x86_64-iossim via lipo) and package an XCFramework.

LIN_BIN="${LIN_BIN:-lin}"
LIN_PROJECT="${1:-.}"
MODULE_NAME="${MODULE_NAME:-LinBridge}"
LIB_NAME="${LIB_NAME:-lin_bridge}"
HEADERS_DIR="${HEADERS_DIR:-generated/ios}"
BUILD_DIR="${BUILD_DIR:-.lin/ios-build}"
XCFRAMEWORK_OUT="${XCFRAMEWORK_OUT:-Frameworks/${MODULE_NAME}.xcframework}"
INCLUDE_X86_64_SIM="${INCLUDE_X86_64_SIM:-auto}"

IOS_DIR="${BUILD_DIR}/ios-arm64"
SIM_ARM64_DIR="${BUILD_DIR}/iossim-arm64"
SIM_X64_DIR="${BUILD_DIR}/iossim-x86_64"
SIM_FAT_DIR="${BUILD_DIR}/iossim-universal"
HDR_STAGE="${BUILD_DIR}/headers"

rm -rf "${BUILD_DIR}" "${XCFRAMEWORK_OUT}"
mkdir -p "${IOS_DIR}" "${SIM_ARM64_DIR}" "${SIM_X64_DIR}" "${SIM_FAT_DIR}" "${HDR_STAGE}" "$(dirname "${XCFRAMEWORK_OUT}")"

echo "[ios-bridge] Building iOS device static archive (aarch64-ios)..."
"${LIN_BIN}" build "${LIN_PROJECT}" \
    --target aarch64-ios \
    --static \
    -o "${IOS_DIR}/lib${LIB_NAME}.a"

echo "[ios-bridge] Building iOS Simulator arm64 static archive (aarch64-iossim)..."
"${LIN_BIN}" build "${LIN_PROJECT}" \
    --target aarch64-iossim \
    --static \
    -o "${SIM_ARM64_DIR}/lib${LIB_NAME}.a"

SIM_LIB_PATH="${SIM_ARM64_DIR}/lib${LIB_NAME}.a"

if [ "${INCLUDE_X86_64_SIM}" != "0" ]; then
    echo "[ios-bridge] Attempting iOS Simulator x86_64 static archive (x86_64-iossim)..."
    if "${LIN_BIN}" build "${LIN_PROJECT}" \
        --target x86_64-iossim \
        --static \
        -o "${SIM_X64_DIR}/lib${LIB_NAME}.a"; then
        echo "[ios-bridge] Combining simulator archives with lipo..."
        lipo -create \
            "${SIM_ARM64_DIR}/lib${LIB_NAME}.a" \
            "${SIM_X64_DIR}/lib${LIB_NAME}.a" \
            -output "${SIM_FAT_DIR}/lib${LIB_NAME}.a"
        SIM_LIB_PATH="${SIM_FAT_DIR}/lib${LIB_NAME}.a"
    else
        if [ "${INCLUDE_X86_64_SIM}" = "1" ]; then
            echo "[ios-bridge] ERROR: x86_64-iossim build failed and INCLUDE_X86_64_SIM=1." >&2
            exit 1
        fi
        echo "[ios-bridge] Note: x86_64-iossim not supported by this Lin toolchain; using arm64 simulator slice only."
    fi
fi

# Stage C header and Clang modulemap for xcodebuild
cp "${HEADERS_DIR}/${MODULE_NAME}.h" "${HDR_STAGE}/"
cp "${HEADERS_DIR}/module.modulemap" "${HDR_STAGE}/"

echo "[ios-bridge] Creating ${XCFRAMEWORK_OUT}..."
xcodebuild -create-xcframework \
    -library "${IOS_DIR}/lib${LIB_NAME}.a" \
    -headers "${HDR_STAGE}" \
    -library "${SIM_LIB_PATH}" \
    -headers "${HDR_STAGE}" \
    -output "${XCFRAMEWORK_OUT}"

echo "[ios-bridge] Done: ${XCFRAMEWORK_OUT}"
