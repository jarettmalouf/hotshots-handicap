#!/bin/bash
# Runs on the GitHub Mac after `npx cap add ios`. Sets name, permissions, icon, team.
set -euo pipefail
cd "$(dirname "$0")/ios/App"
PL=App/Info.plist
pb(){ /usr/libexec/PlistBuddy -c "$1" "$PL" 2>/dev/null || true; }
pb "Delete :CFBundleDisplayName"; pb "Add :CFBundleDisplayName string Quick 18"
pb "Delete :NSCameraUsageDescription"; pb "Add :NSCameraUsageDescription string Take a photo of your scorecard to post a round."
pb "Delete :NSPhotoLibraryUsageDescription"; pb "Add :NSPhotoLibraryUsageDescription string Choose scorecard photos to post your rounds."
pb "Delete :ITSAppUsesNonExemptEncryption"; pb "Add :ITSAppUsesNonExemptEncryption bool false"
pb "Delete :UIUserInterfaceStyle"; pb "Add :UIUserInterfaceStyle string Light"
# iPhone only, portrait
pb "Delete :UISupportedInterfaceOrientations"; pb "Add :UISupportedInterfaceOrientations array"; pb "Add :UISupportedInterfaceOrientations:0 string UIInterfaceOrientationPortrait"
pb "Delete :UISupportedInterfaceOrientations~ipad"
# Icon: replace every png in the app icon set with the 1024 icon
ICON=App/Assets.xcassets/AppIcon.appiconset
for f in "$ICON"/*.png; do cp ../../assets/AppIcon-1024.png "$f"; done
# Team, bundle id, version, device family
PBX=App.xcodeproj/project.pbxproj
sed -i '' -e 's/TARGETED_DEVICE_FAMILY = "1,2";/TARGETED_DEVICE_FAMILY = 1;/g' "$PBX"
sed -i '' -e "s/MARKETING_VERSION = [^;]*;/MARKETING_VERSION = ${MARKETING_VERSION:-1.0};/g" "$PBX"
sed -i '' -e "s/CURRENT_PROJECT_VERSION = [^;]*;/CURRENT_PROJECT_VERSION = ${BUILD_NUMBER:-1};/g" "$PBX"
grep -E "PRODUCT_BUNDLE_IDENTIFIER|MARKETING_VERSION|CURRENT_PROJECT_VERSION|TARGETED_DEVICE_FAMILY" "$PBX" | sort -u
ls "$ICON"
