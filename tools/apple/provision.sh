#!/usr/bin/env bash
# A tvOS development profile for a bundle id, with the capabilities an entitlements file asks for, made by
# Xcode's automatic signing - so a CMake/Ninja build can sign with it (XBE_APPLE_PROFILE, XBE_APPLE_ENTITLEMENTS).
#
#   provision.sh <bundle id> <entitlements.plist> <out dir> [team id]
#
# Writes into <out dir>:
#   embedded.mobileprovision   the profile, to embed in the .app
#   signing.entitlements       the entitlements to sign with: the requested ones plus application-identifier,
#                              team identifier and get-task-allow, exactly as Xcode signed with them
#   identity.txt               the signing identity ("Apple Development: ...")
#
# How: builds a stub tvOS app with that bundle id and those entitlements through xcodebuild
# -allowProvisioningUpdates -allowProvisioningDeviceRegistration. With the Apple ID signed in to Xcode
# (Settings > Accounts), Xcode registers the App ID, enables the capabilities on it, registers the paired
# devices and makes the profile - this changes the developer account. A profile that is still valid for 14
# days and was made for the same bundle id and entitlements is reused without asking Xcode again.
set -euo pipefail

[ $# -ge 3 ] || { sed -n '2,20p' "$0" >&2; exit 2; }
BUNDLE_ID="$1"
ENTITLEMENTS="$(cd "$(dirname "$2")" && pwd)/$(basename "$2")"
OUT="$3"
TEAM="${4:-$(security find-certificate -c "Apple Development" -p 2>/dev/null | openssl x509 -noout -subject 2>/dev/null |
             sed -nE 's/.*OU ?= ?([A-Z0-9]{10}).*/\1/p')}"
[ -n "$TEAM" ] || { echo "provision: no Apple Development certificate - pass the team id" >&2; exit 1; }
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"

# reuse: same request, profile valid for two more weeks
request="$BUNDLE_ID $TEAM $(shasum "$ENTITLEMENTS" | cut -d' ' -f1)"
if [ -f "$OUT/request.txt" ] && [ "$(cat "$OUT/request.txt")" = "$request" ] && [ -f "$OUT/embedded.mobileprovision" ]; then
    expiry="$(security cms -D -i "$OUT/embedded.mobileprovision" 2>/dev/null | plutil -extract ExpirationDate raw -o - - 2>/dev/null || true)"
    if [ -n "$expiry" ] && [ "$(date -j -f '%Y-%m-%dT%H:%M:%SZ' "$expiry" +%s 2>/dev/null || echo 0)" -gt "$(( $(date +%s) + 14 * 86400 ))" ]; then
        echo "provision: reusing the profile for $BUNDLE_ID (valid until $expiry)"
        exit 0
    fi
fi

STUB="$OUT/stub"
rm -rf "$STUB"
mkdir -p "$STUB/Stub.xcodeproj"
cp "$ENTITLEMENTS" "$STUB/stub.entitlements"
cat > "$STUB/main.m" <<'EOF'
#import <UIKit/UIKit.h>
int main(int argc, char* argv[]) { @autoreleasepool { return UIApplicationMain(argc, argv, nil, nil); } }
EOF
cat > "$STUB/Stub.xcodeproj/project.pbxproj" <<EOF
// !\$*UTF8*\$!
{
	archiveVersion = 1;
	classes = {};
	objectVersion = 56;
	objects = {
		B10000000000000000000001 = {isa = PBXBuildFile; fileRef = B20000000000000000000001; };
		B20000000000000000000001 = {isa = PBXFileReference; lastKnownFileType = sourcecode.c.objc; path = main.m; sourceTree = "<group>"; };
		B20000000000000000000002 = {isa = PBXFileReference; lastKnownFileType = text.plist.entitlements; path = stub.entitlements; sourceTree = "<group>"; };
		B20000000000000000000003 = {isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = Stub.app; sourceTree = BUILT_PRODUCTS_DIR; };
		B30000000000000000000001 = {isa = PBXGroup; children = (B20000000000000000000001, B20000000000000000000002, B30000000000000000000002); sourceTree = "<group>"; };
		B30000000000000000000002 = {isa = PBXGroup; children = (B20000000000000000000003); name = Products; sourceTree = "<group>"; };
		B40000000000000000000001 = {isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; files = (B10000000000000000000001); runOnlyForDeploymentPostprocessing = 0; };
		B50000000000000000000001 = {isa = PBXNativeTarget; buildConfigurationList = B60000000000000000000002; buildPhases = (B40000000000000000000001); buildRules = (); dependencies = (); name = Stub; productName = Stub; productReference = B20000000000000000000003; productType = "com.apple.product-type.application"; };
		B70000000000000000000001 = {isa = PBXProject; attributes = {LastUpgradeCheck = 2600; TargetAttributes = {B50000000000000000000001 = {DevelopmentTeam = $TEAM; ProvisioningStyle = Automatic; }; }; }; buildConfigurationList = B60000000000000000000001; compatibilityVersion = "Xcode 14.0"; developmentRegion = en; hasScannedForEncodings = 0; knownRegions = (en, Base); mainGroup = B30000000000000000000001; productRefGroup = B30000000000000000000002; projectDirPath = ""; projectRoot = ""; targets = (B50000000000000000000001); };
		B80000000000000000000001 = {isa = XCBuildConfiguration; buildSettings = {SDKROOT = appletvos; TVOS_DEPLOYMENT_TARGET = 17.0; CLANG_ENABLE_OBJC_ARC = YES; ALWAYS_SEARCH_USER_PATHS = NO; }; name = Release; };
		B80000000000000000000002 = {isa = XCBuildConfiguration; buildSettings = {
			PRODUCT_NAME = Stub;
			PRODUCT_BUNDLE_IDENTIFIER = $BUNDLE_ID;
			CODE_SIGN_STYLE = Automatic;
			CODE_SIGN_IDENTITY = "Apple Development";
			DEVELOPMENT_TEAM = $TEAM;
			CODE_SIGN_ENTITLEMENTS = stub.entitlements;
			GENERATE_INFOPLIST_FILE = YES;
			INFOPLIST_KEY_UILaunchScreen_Generation = YES;
			MARKETING_VERSION = 1.0;
			CURRENT_PROJECT_VERSION = 1;
			TARGETED_DEVICE_FAMILY = 3;
			ARCHS = arm64;
			OTHER_LDFLAGS = ("-framework", UIKit);
		}; name = Release; };
		B60000000000000000000001 = {isa = XCConfigurationList; buildConfigurations = (B80000000000000000000001); defaultConfigurationName = Release; };
		B60000000000000000000002 = {isa = XCConfigurationList; buildConfigurations = (B80000000000000000000002); defaultConfigurationName = Release; };
	};
	rootObject = B70000000000000000000001;
}
EOF

echo "provision: asking Xcode for a tvOS profile for $BUNDLE_ID (team $TEAM) ..."
if ! xcodebuild -project "$STUB/Stub.xcodeproj" -target Stub -configuration Release -sdk appletvos \
        -allowProvisioningUpdates -allowProvisioningDeviceRegistration SYMROOT="$STUB/build" build >"$STUB/xcodebuild.log" 2>&1; then
    grep -E "error" "$STUB/xcodebuild.log" >&2 || tail -20 "$STUB/xcodebuild.log" >&2
    exit 1
fi
APP="$STUB/build/Release-appletvos/Stub.app"
cp "$APP/embedded.mobileprovision" "$OUT/embedded.mobileprovision"
codesign -d --entitlements :- "$APP" 2>/dev/null > "$OUT/signing.entitlements"
codesign -dvv "$APP" 2>&1 | sed -nE 's/^Authority=(Apple Development: .*)$/\1/p' | head -1 > "$OUT/identity.txt"
echo "$request" > "$OUT/request.txt"
name="$(security cms -D -i "$OUT/embedded.mobileprovision" | plutil -extract Name raw -o - -)"
echo "provision: \"$name\", signing as $(cat "$OUT/identity.txt")"
