# Blueprint Suite

Native iPadOS app and WidgetKit suite based on the original iPadOS 26 Developer Blueprint HTML design.

## Included

- System Telemetry (medium widget): battery state/level, iPadOS version, and HTTPS round-trip timing.
- GitHub Pulse (medium widget): public GitHub events for the configured username, including an 84-day activity matrix.
- Dev Scratchpad (large widget): shared checklist, Unix epoch, ISO-8601 time, and app URL launchers. Checklist items can be toggled directly from the widget.
- IPA Library: imports IPA files from Files, stores them in the app's Documents/IPAs directory, and exports them with the share sheet.
- GitHub Builds: reads recent Actions runs for a configured repository.
- Customization: Sky, Midnight CAD, and Monochrome themes; grid overlay, glass opacity, corner radius, and GitHub sources.

## Build

The GitHub Actions workflow uses macOS and XcodeGen to compile the iOS app and WidgetKit extension. It packages the app as BlueprintSuite-unsigned.ipa and uploads it as a workflow artifact.

The generated IPA is unsigned. An Apple Development or Distribution signing identity and provisioning profile are required before the package can be installed on a device. This repository does not include signing credentials.

## Platform constraints

- WidgetKit controls widget refresh timing; requested refresh intervals are not guaranteed.
- The telemetry widget reports battery information and HTTPS timing. Public iPadOS APIs do not provide a reliable third-party widget interface for current brightness, system volume, Wi-Fi SSID, or VPN state.
- GitHub Pulse uses the public events endpoint, which is not the official contribution graph and does not include private activity.
- The IPA Library manages files. iPadOS does not permit an ordinary app to install arbitrary IPA packages itself.
- The checklist uses the shared app-group container on this device. It does not claim to sync with iCloud Drive.

## Development

- iOS deployment target: 17.0
- App bundle ID: com.frxzn.blueprintsuite
- Widget extension bundle ID: com.frxzn.blueprintsuite.widgets
- App Group: group.com.frxzn.blueprintsuite
