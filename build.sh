#!/bin/zsh
# Build ContinuityCapture.app (universal, locally signed, Sparkle embedded)
# and install it to ~/Applications so shortcuts can launch it by NAME
# (works from any clone location, any username, any machine).
set -e
cd "$(dirname "$0")"

APP=ContinuityCapture.app
BIN="$APP/Contents/MacOS/ContinuityCapture"

# /Applications is the expected home for an app and is group-writable for
# admin users, so no sudo is needed on a normal Mac. Fall back to ~/Applications
# on a managed machine where it is locked down. Override with:
#   CC_INSTALL_DIR=~/Applications ./build.sh
INSTALL_DIR="${CC_INSTALL_DIR:-}"
if [ -z "$INSTALL_DIR" ]; then
  if [ -w /Applications ]; then
    INSTALL_DIR=/Applications
  else
    INSTALL_DIR="$HOME/Applications"
  fi
fi
INSTALL_DIR="${INSTALL_DIR%/}"
INSTALLED="$INSTALL_DIR/$APP"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"

# Sparkle — the auto-updater, embedded in the bundle. If it cannot be fetched
# (offline, say) the build still succeeds: main.swift guards the updater on
# `#if canImport(Sparkle)`, so the app simply ships without update checking
# rather than failing to build.
SPARKLE_VERSION=2.9.5
SPARKLE_SHA256=015336b601493e05c237964954bff6191370003d94edefe663724c88840d73cc
# Only the signed archive is cached, never an extracted tree. ~/Library/Caches is
# ordinary user-writable space with no TCC protection — unlike the source repo,
# anything running as this user can write there without a consent prompt — and
# whatever comes out of it is re-signed with the release certificate and shipped.
# A tree cached between runs would therefore be a place to drop code that we then
# sign ourselves. Re-verifying costs 60ms and re-extracting 840ms.
SPARKLE_TARBALL="$HOME/Library/Caches/space.techjuicelab.sparkle/Sparkle-${SPARKLE_VERSION}.tar.xz"

SPARKLE_FRAMEWORKS=""

sparkle_fetch() {
  # An explicit override wins, so release.sh can hand down a copy it has already
  # verified instead of every build re-doing the work.
  if [ -n "${SPARKLE_DIR:-}" ] && [ -d "$SPARKLE_DIR/Sparkle.framework" ]; then
    print -r -- "$SPARKLE_DIR"
    return 0
  fi

  mkdir -p "$(dirname "$SPARKLE_TARBALL")"
  if [ ! -f "$SPARKLE_TARBALL" ]; then
    curl -fsSL -o "$SPARKLE_TARBALL" \
      "https://github.com/sparkle-project/Sparkle/releases/download/${SPARKLE_VERSION}/Sparkle-${SPARKLE_VERSION}.tar.xz" \
      || { rm -f "$SPARKLE_TARBALL"; return 1; }
  fi

  # Checked on every build, not once at download time. The pinned hash is the
  # trust anchor, so verifying a cached archive is exactly as strong as fetching
  # it again.
  local actual
  actual=$(shasum -a 256 "$SPARKLE_TARBALL" | awk '{print $1}')
  if [ "$actual" != "$SPARKLE_SHA256" ]; then
    print -u2 "error:     Sparkle archive failed verification (expected $SPARKLE_SHA256, got $actual)"
    rm -f "$SPARKLE_TARBALL"
    return 1
  fi

  local dir
  dir=$(mktemp -d "${TMPDIR:-/tmp}/sparkle-XXXXXX") || return 1
  if ! tar -xf "$SPARKLE_TARBALL" -C "$dir" || [ ! -d "$dir/Sparkle.framework" ]; then
    rm -rf "$dir"
    return 1
  fi
  print -r -- "$dir"
}

sparkle_embed() {
  local src
  if ! src=$(sparkle_fetch); then
    print "sparkle:   unavailable — building without the auto-updater"
    return 0
  fi
  mkdir -p "$APP/Contents/Frameworks"
  ditto "$src/Sparkle.framework" "$APP/Contents/Frameworks/Sparkle.framework"
  SPARKLE_FRAMEWORKS="$APP/Contents/Frameworks"
  # Clean up here, via $src, and not through a variable set inside
  # sparkle_fetch: that function runs in a command substitution, so any
  # assignment it makes dies with the subshell and the extracted tree would
  # survive every build — which is exactly what "never cache a tree" forbids.
  # A SPARKLE_DIR handed down by release.sh belongs to the caller, so never
  # remove that one.
  if [ -n "$src" ] && [ "$src" != "${SPARKLE_DIR:-}" ]; then
    rm -rf "$src"
  fi
  print "sparkle:   ${SPARKLE_VERSION} embedded"
}

sparkle_embed

SPARKLE_FLAGS=()
if [ -n "$SPARKLE_FRAMEWORKS" ]; then
  SPARKLE_FLAGS=(-F "$SPARKLE_FRAMEWORKS" -framework Sparkle
                 -Xlinker -rpath -Xlinker @executable_path/../Frameworks)
fi

# Universal binary (Apple Silicon + Intel), deployment target macOS 14
swiftc -O -target arm64-apple-macos14.0  "${SPARKLE_FLAGS[@]}" -o /tmp/cc-arm64  main.swift
swiftc -O -target x86_64-apple-macos14.0 "${SPARKLE_FLAGS[@]}" -o /tmp/cc-x86_64 main.swift
lipo -create /tmp/cc-arm64 /tmp/cc-x86_64 -output "$BIN"
rm -f /tmp/cc-arm64 /tmp/cc-x86_64

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleExecutable</key><string>ContinuityCapture</string>
	<key>CFBundleIdentifier</key><string>com.techjuicelab.continuitycapture</string>
	<key>CFBundleName</key><string>ContinuityCapture</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>CFBundleShortVersionString</key><string>1.8</string>
	<key>CFBundleVersion</key><string>9</string>
	<key>CFBundleIconFile</key><string>AppIcon</string>
	<key>LSMinimumSystemVersion</key><string>14.0</string>
	<key>LSUIElement</key><true/>
	<key>NSHighResolutionCapable</key><true/>
	<key>NSPrincipalClass</key><string>NSApplication</string>
	<!-- Sparkle. SUPublicEDKey is what makes an update trustworthy: Sparkle
	     accepts a download only if its EdDSA signature verifies against the key
	     the *installed* copy shipped with. Changing either of these two values
	     strands everyone running an older build, so they are effectively
	     permanent once a version is out. -->
	<key>SUFeedURL</key><string>https://raw.githubusercontent.com/techjuicelab/continuity-capture/main/appcast.xml</string>
	<key>SUPublicEDKey</key><string>Efqk/yyyq+Br71amu6/POKoiYz6RH4cpOhE7cpva94Q=</string>
	<key>SUEnableAutomaticChecks</key><true/>
	<key>SUScheduledCheckInterval</key><integer>86400</integer>
	<!-- Silent automatic installs. This app is hotkey-launched, lives for the
	     duration of one capture and owns no persistent UI, so there is nowhere
	     to hang an update button. Instead Sparkle downloads a found update in
	     the background during a capture run and installs it after the process
	     exits (Autoupdate outlives us; relaunch is already disabled). A cut-off
	     download resumes on a later run. The --check-updates mode remains for
	     checking on demand. -->
	<key>SUAutomaticallyUpdate</key><true/>
</dict>
</plist>
PLIST

# App icon (generated from icon.png with stock sips/iconutil)
if [ -f icon.png ]; then
  ICONSET=/tmp/cc-appicon.iconset
  rm -rf "$ICONSET"; mkdir -p "$ICONSET"
  for s in 16 32 128 256 512; do
    sips -z $s $s icon.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
    d=$((s * 2))
    sips -z $d $d icon.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
  done
  mkdir -p "$APP/Contents/Resources"
  iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
  rm -rf "$ICONSET"
fi

SIGN_IDENTITY="${CODESIGN_IDENTITY:-TechJuice Local Code Signing}"
if security find-identity -v -p codesigning 2>/dev/null | grep -Fq "\"$SIGN_IDENTITY\""; then
  echo "signing:   $SIGN_IDENTITY (stable permissions across updates)"
else
  SIGN_IDENTITY=-
  echo "signing:   ad-hoc (permissions may need reapproval after updates)"
fi

# Sign inside out. codesign seals nested bundles into the outer signature, so
# Sparkle's updater app, helper tool and XPC services have to carry our
# signature before the app is signed over them. Getting this backwards builds
# and installs fine, then fails at the moment an update is applied.
if [ -d "$APP/Contents/Frameworks/Sparkle.framework" ]; then
  for nested in \
      "$APP/Contents/Frameworks/Sparkle.framework/Versions/B/XPCServices/Downloader.xpc" \
      "$APP/Contents/Frameworks/Sparkle.framework/Versions/B/XPCServices/Installer.xpc" \
      "$APP/Contents/Frameworks/Sparkle.framework/Versions/B/Updater.app" \
      "$APP/Contents/Frameworks/Sparkle.framework/Versions/B/Autoupdate"; do
    [ -e "$nested" ] || continue
    codesign --force --sign "$SIGN_IDENTITY" --timestamp=none "$nested"
  done
  codesign --force --sign "$SIGN_IDENTITY" --timestamp=none \
    "$APP/Contents/Frameworks/Sparkle.framework/Versions/B"
fi
codesign --force --sign "$SIGN_IDENTITY" --timestamp=none "$APP"

# Read both designated requirements before the install overwrites the old copy.
# The previous install may live at either Applications location (installs went
# to ~/Applications before the move to /Applications), and TCC keys its grants
# on the requirement, not the path — so whichever copy exists speaks for the
# grants the user already made.
NEW_REQUIREMENT=$(codesign -d -r- "$APP" 2>&1 | sed -n 's/^.*designated => //p')
OLD_REQUIREMENT=""
for existing in "$INSTALLED" "/Applications/$APP" "$HOME/Applications/$APP"; do
  [ -e "$existing" ] || continue
  OLD_REQUIREMENT=$(codesign -d -r- "$existing" 2>&1 | sed -n 's/^.*designated => //p')
  if [ -z "$OLD_REQUIREMENT" ]; then
    # Never treat an unreadable installed signature as an identity match.
    OLD_REQUIREMENT="<unreadable-installed-requirement>"
  fi
  break
done
if [ -z "$NEW_REQUIREMENT" ]; then
  echo "error:     could not read the new app's signing requirement"
  exit 1
fi

# Install and register with LaunchServices
mkdir -p "$INSTALL_DIR"
rm -rf "$INSTALLED"
ditto "$APP" "$INSTALLED"
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
[ -x "$LSREGISTER" ] && "$LSREGISTER" -f "$INSTALLED" || true

# Keep exactly one installed copy: two bundles sharing a bundle ID make
# `open -na ContinuityCapture` and the TCC identity resolve ambiguously.
for other in /Applications "$HOME/Applications"; do
  [ "$other" = "$INSTALL_DIR" ] && continue
  [ -e "$other/$APP" ] || continue
  [ -x "$LSREGISTER" ] && "$LSREGISTER" -f -u "$other/$APP" || true
  rm -rf "$other/$APP"
  echo "cleanup:   removed the earlier install at $other/$APP"
done

echo "built:     $PWD/$APP"
echo "installed: $INSTALLED"
echo "launch:    open -na ContinuityCapture --args photo"
echo "updates:   open -na ContinuityCapture --args --check-updates"

# A changed designated requirement invalidates TCC grants while System Settings
# can still show them enabled — this app needs Accessibility to auto-paste and
# Files and Folders to save. Reset only on that identity transition; a stable
# local signing certificate keeps permissions valid across later updates.
if [ "$NEW_REQUIREMENT" != "$OLD_REQUIREMENT" ]; then
  if tccutil reset All com.techjuicelab.continuitycapture >/dev/null 2>&1; then
    echo "note:      signing identity changed — permissions were reset once"
  else
    echo "warning:   signing identity changed but TCC reset failed; re-add ContinuityCapture permissions manually"
  fi
else
  echo "note:      signing identity unchanged — existing permissions kept"
fi
