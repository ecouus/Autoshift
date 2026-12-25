#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="Autoshift"
BUNDLE_ID="com.autoshift.app"
VERSION="1.1.2"
BUILD_NUMBER="4"

INSTALL_TO_APPLICATIONS=false
LAUNCH_AFTER_BUILD=false
BUILD_DMG=false
UNIVERSAL_BUILD=false

for arg in "$@"; do
  case "$arg" in
    --install)
      INSTALL_TO_APPLICATIONS=true
      ;;
    --open|--launch)
      LAUNCH_AFTER_BUILD=true
      ;;
    --dmg)
      BUILD_DMG=true
      ;;
    --universal)
      UNIVERSAL_BUILD=true
      ;;
    *)
      echo "Unknown option: $arg"
      echo "Usage: $0 [--install] [--open] [--dmg] [--universal]"
      exit 1
      ;;
  esac
done

echo "==> Building ${APP_NAME} (Release)..."
cd "${ROOT_DIR}"
mkdir -p /tmp/autoshift-build-cache/clang /tmp/autoshift-build-cache/tmp
export TMPDIR="${TMPDIR:-/tmp/autoshift-build-cache/tmp}"
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-/tmp/autoshift-build-cache/clang}"
export SWIFT_MODULE_CACHE_PATH="${SWIFT_MODULE_CACHE_PATH:-/tmp/autoshift-build-cache/clang}"
# SwiftPM embeds the build directory in the binary, so build outside the home folder.
SWIFT_BUILD=(swift build -c release --disable-sandbox --cache-path /tmp/autoshift-build-cache/spm --scratch-path /tmp/autoshift-build-cache/build)

build_binary() {
  "${SWIFT_BUILD[@]}" "$@" >&2 || return
  local bin_dir
  bin_dir="$("${SWIFT_BUILD[@]}" "$@" --show-bin-path)" || return
  if [[ ! -f "${bin_dir}/${APP_NAME}" ]]; then
    echo "Error: Built binary not found at ${bin_dir}/${APP_NAME}" >&2
    return 1
  fi
  printf '%s\n' "${bin_dir}/${APP_NAME}"
}

if [[ "${UNIVERSAL_BUILD}" == "true" ]]; then
  ARM_BINARY="$(build_binary --arch arm64)"
  INTEL_BINARY="$(build_binary --arch x86_64)"
else
  NATIVE_BINARY="$(build_binary)"
fi

DIST_DIR="${ROOT_DIR}/dist"
APP_BUNDLE="${DIST_DIR}/${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"

rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"

if [[ "${UNIVERSAL_BUILD}" == "true" ]]; then
  lipo -create "${ARM_BINARY}" "${INTEL_BINARY}" -output "${MACOS_DIR}/${APP_NAME}"
  RESOURCE_BINARY="${ARM_BINARY}"
else
  cp "${NATIVE_BINARY}" "${MACOS_DIR}/${APP_NAME}"
  RESOURCE_BINARY="${NATIVE_BINARY}"
fi
ditto "$(dirname "${RESOURCE_BINARY}")/${APP_NAME}_${APP_NAME}.bundle" "${RESOURCES_DIR}/${APP_NAME}_${APP_NAME}.bundle"
strip -x "${MACOS_DIR}/${APP_NAME}" 2>/dev/null || true
chmod +x "${MACOS_DIR}/${APP_NAME}"

echo "==> Generating AppIcon.icns..."
swift "${ROOT_DIR}/scripts/generate_icon.swift" "${RESOURCES_DIR}/AppIcon.icns"

echo "==> Writing Info.plist..."
cat > "${CONTENTS_DIR}/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key>
	<string>zh_CN</string>
	<key>CFBundleDisplayName</key>
	<string>${APP_NAME}</string>
	<key>CFBundleExecutable</key>
	<string>${APP_NAME}</string>
	<key>CFBundleIconFile</key>
	<string>AppIcon</string>
	<key>CFBundleIdentifier</key>
	<string>${BUNDLE_ID}</string>
	<key>CFBundleInfoDictionaryVersion</key>
	<string>6.0</string>
	<key>CFBundleName</key>
	<string>${APP_NAME}</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>${VERSION}</string>
	<key>CFBundleVersion</key>
	<string>${BUILD_NUMBER}</string>
	<key>LSApplicationCategoryType</key>
	<string>public.app-category.utilities</string>
	<key>LSMinimumSystemVersion</key>
	<string>14.0</string>
	<key>LSUIElement</key>
	<true/>
	<key>NSHighResolutionCapable</key>
	<true/>
	<key>NSPrincipalClass</key>
	<string>NSApplication</string>
</dict>
</plist>
EOF

printf "APPL????" > "${CONTENTS_DIR}/PkgInfo"

echo "==> Checking for local paths..."
if LEAKS="$(grep -rlaF -e "${HOME}/" -e "${ROOT_DIR}" "${APP_BUNDLE}")"; then
  echo "Error: Local paths found in:" >&2
  echo "${LEAKS}" >&2
  exit 1
fi

echo "==> Ad-hoc code signing ${APP_BUNDLE}..."
codesign --force --deep --sign - --identifier "${BUNDLE_ID}" "${APP_BUNDLE}"
codesign --verify --deep --strict "${APP_BUNDLE}"

echo "==> Built: ${APP_BUNDLE}"

if [[ "${BUILD_DMG}" == "true" ]]; then
  (
    WORK_DIR="$(mktemp -d "${TMPDIR%/}/autoshift-dmg.XXXXXX")"
    trap 'rm -rf "${WORK_DIR}"' EXIT
    mkdir "${WORK_DIR}/volume"
    ditto "${APP_BUNDLE}" "${WORK_DIR}/volume/${APP_NAME}.app"
    ln -s /Applications "${WORK_DIR}/volume/Applications"

    if [[ "${UNIVERSAL_BUILD}" == "true" ]]; then
      ARCH_LABEL="universal"
    else
      ARCH_LABEL="$(lipo -archs "${MACOS_DIR}/${APP_NAME}")"
    fi
    DMG_NAME="${APP_NAME}-${VERSION}-macOS-${ARCH_LABEL}.dmg"
    echo "==> Creating ${DMG_NAME}..."
    hdiutil create -volname "${APP_NAME}" -fs HFS+ -srcfolder "${WORK_DIR}/volume" -format UDZO "${WORK_DIR}/${DMG_NAME}"
    hdiutil verify "${WORK_DIR}/${DMG_NAME}"
    mv -f "${WORK_DIR}/${DMG_NAME}" "${DIST_DIR}/${DMG_NAME}"
    cd "${DIST_DIR}"
    shasum -a 256 "${DMG_NAME}" > "${DMG_NAME}.sha256"
    echo "==> Disk image and checksum: ${DIST_DIR}/${DMG_NAME}"
  )
fi

TARGET_APP="${APP_BUNDLE}"
if [[ "${INSTALL_TO_APPLICATIONS}" == "true" ]]; then
  echo "==> Stopping running ${APP_NAME} instance (if any)..."
  pkill -x "${APP_NAME}" 2>/dev/null || true
  sleep 0.3

  echo "==> Installing to /Applications/${APP_NAME}.app..."
  rm -rf "/Applications/${APP_NAME}.app"
  mv "${APP_BUNDLE}" "/Applications/${APP_NAME}.app"
  rmdir "${DIST_DIR}" 2>/dev/null || true
  touch "/Applications/${APP_NAME}.app"
  TARGET_APP="/Applications/${APP_NAME}.app"
  echo "==> Installed (single copy): ${TARGET_APP}"
fi

if [[ "${LAUNCH_AFTER_BUILD}" == "true" ]]; then
  if [[ "${INSTALL_TO_APPLICATIONS}" != "true" ]]; then
    pkill -x "${APP_NAME}" 2>/dev/null || true
    sleep 0.3
  fi
  echo "==> Launching ${TARGET_APP}..."
  open -n "${TARGET_APP}" --args --show-window
fi
