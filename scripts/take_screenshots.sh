#!/bin/bash
# Automated App Store screenshot capture

set -e

SCREENSHOTS_DIR="$HOME/Desktop/WordGolf_Screenshots"
mkdir -p "$SCREENSHOTS_DIR"

# Device types needed for App Store
declare -a DEVICES=(
    "iPhone 15 Pro Max"    # 6.7"
    "iPhone 8 Plus"        # 5.5"
    "iPad Pro 13-inch (M4)" # 12.9" iPad
)

echo "Building app for simulators..."
xcodebuild -scheme WordGolf-iOS -configuration Release -destination 'generic/platform=iOS Simulator' build 2>/dev/null

APP_PATH=$(find ~/Library/Developer/Xcode/DerivedData/WordGolf-*/Build/Products/Release-iphonesimulator -name "WordGolf-iOS.app" -type d | head -1)

if [ -z "$APP_PATH" ]; then
    echo "Error: Could not find built app"
    exit 1
fi

echo "App found at: $APP_PATH"

for DEVICE in "${DEVICES[@]}"; do
    echo ""
    echo "=== Processing: $DEVICE ==="

    # Get device UDID (create if doesn't exist)
    UDID=$(xcrun simctl list devices available | grep "$DEVICE" | grep -oE '[0-9A-F-]{36}' | head -1)

    if [ -z "$UDID" ]; then
        echo "Creating simulator for $DEVICE..."
        # Get the device type ID
        DEVICE_TYPE=$(xcrun simctl list devicetypes | grep "$DEVICE" | grep -oE 'com.apple.CoreSimulator.SimDeviceType.[^)]+' | head -1)
        if [ -z "$DEVICE_TYPE" ]; then
            echo "Warning: Device type not found for $DEVICE, skipping..."
            continue
        fi
        UDID=$(xcrun simctl create "$DEVICE" "$DEVICE_TYPE")
    fi

    echo "Booting $DEVICE ($UDID)..."
    xcrun simctl boot "$UDID" 2>/dev/null || true

    # Wait for boot
    sleep 3

    echo "Installing app..."
    xcrun simctl install "$UDID" "$APP_PATH"

    echo "Launching app..."
    xcrun simctl launch "$UDID" com.palefire.wordgolf

    # Wait for app to fully render
    sleep 3

    # Create safe filename
    SAFE_NAME=$(echo "$DEVICE" | tr ' ' '_' | tr -d '()')

    echo "Taking screenshot..."
    xcrun simctl io "$UDID" screenshot "$SCREENSHOTS_DIR/${SAFE_NAME}.png"

    echo "Shutting down simulator..."
    xcrun simctl shutdown "$UDID" 2>/dev/null || true

    echo "Saved: $SCREENSHOTS_DIR/${SAFE_NAME}.png"
done

echo ""
echo "=== Done! ==="
echo "Screenshots saved to: $SCREENSHOTS_DIR"
open "$SCREENSHOTS_DIR"
