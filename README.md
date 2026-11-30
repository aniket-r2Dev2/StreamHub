# StreamHub

A free, open-source, native macOS streaming companion. Access official streaming services in one place, with local preferences and no StreamHub account, tracking, ads or subscription.

## Status

v1.3 introduces a native home dashboard and platform navigation, on top of the dynamic offline-capable catalogue. See the [development roadmap](https://github.com/aniket-r2Dev2/StreamHub/issues/1). Embedded playback and sign-in vary by provider; StreamHub does not bypass DRM, subscriptions or regional restrictions. Use **Open in Browser** when a provider requires a supported browser.

## Features

- Native SwiftUI home dashboard with platform cards, favorites and recently opened services
- Platform command palette (Cmd+K), home shortcut (Cmd+0), system/light/dark appearance
- Native sidebar filters, window fullscreen and improved loading feedback
- Updated built-in platforms including JioHotstar, YouTube, Netflix, Prime Video, ZEE5, SonyLIV, Airtel Xstream, Apple TV and WAVES
- Custom HTTPS platforms stored locally; JSON clipboard import/export
- Region/category filters, favorites and ordering
- Daily catalogue refresh, last-known-good cache and bundled fallback; manual refresh available
- Browser-first routing for Netflix, Prime Video and Apple TV (embedded DRM not verified)
- Persistent WebKit website data; separate application browser sessions from Safari
- Standard WebKit video fullscreen where supported
- Current website hostname, navigation controls, retry and default-browser fallback
- No camera or microphone access; sandboxed with outgoing network access

## Catalogue maintenance

The bundled and remote catalogue share `StreamHub/platforms.json`. The app fetches the public GitHub raw main-branch file over HTTPS, without redirects, cookies or credentials. Updates must increment `revision`; invalid, downgraded or same-revision changed data is rejected. A reviewed main-branch update is the trust boundary for provider URLs. Region metadata is a broad discovery hint, not a guarantee of service or title availability. "All regions" is the default. Custom platforms and favorites stay local.

The daily Catalogue health workflow reports HEAD responses without following redirects or altering URLs. HTTP failures may reflect regional access or bot blocking rather than a broken service. GitHub can disable scheduled workflows on inactive public repositories; monitor the last run. The core app needs no API key or server.

`python3 scripts/check_catalogue.py` validates the file locally; add `--health` for advisory live checks.

## Build from source (free)

Requires macOS 15.5+ and Xcode 16.4+.

```sh
git clone https://github.com/aniket-r2Dev2/StreamHub.git
cd StreamHub
open StreamHub.xcodeproj
```

Select the StreamHub scheme and My Mac, then press Cmd+R. Use local development signing if prompted. No paid developer membership is required for local development. No notarized public release is currently provided.

## Tests

```sh
xcodebuild test -project StreamHub.xcodeproj -scheme StreamHub \
  -destination 'platform=macOS' -only-testing:StreamHubTests \
  CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO DEVELOPMENT_TEAM= \
  -parallel-testing-enabled NO
```

## Keyboard shortcuts

- Cmd+K: search all platforms (name, host, category)
- Cmd+0: home
- Cmd+N: add platform
- Cmd+[ / Cmd+]: navigate back / forward
- Cmd+R: reload
- Use the macOS green window button for app fullscreen and provider controls for video fullscreen.

## Privacy and limitations

StreamHub stores custom platforms and WebKit website data on your Mac. Providers may collect data according to their own policies. Only HTTPS navigation is supported; older custom HTTP entries must be removed and added again with HTTPS. Some embedded login flows and DRM playback may not work; browser fallback is always available for valid platforms. Subscription costs are separate from StreamHub.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Report bugs or propose improvements in [GitHub Issues](https://github.com/aniket-r2Dev2/StreamHub/issues). MIT licensed.
