# v1.1 manual acceptance checks

Run on macOS 15.5+ using a local development build.

- Launch, select each default platform; verify hostname and navigation.
- Add a valid HTTPS site; restart and verify it persists; remove it.
- Confirm HTTP, file URLs, embedded credentials and empty fields are rejected.
- Confirm legacy custom HTTP entries cannot load and can be removed.
- Toggle sidebar and system appearance; use Cmd+N, Cmd+R and navigation shortcuts.
- Test legitimate sign-in, logout, restart and account persistence with your own accounts.
- Test video playback and provider fullscreen entry/exit, resize and repeated platform switching.
- Verify unsupported DRM or login flows can be opened in the default browser.
- Verify network failure shows retry and browser fallback; test rapid switching and back/forward.
- Confirm camera/microphone requests are denied and sandbox entitlements are minimal.

Record macOS, Xcode, provider, playback, sign-in, fullscreen and fallback results. Do not treat a successful page load as proof of DRM compatibility.

CI includes a synthetic H.264 decode/seek smoke test using the production WebKit configuration (no provider or DRM) and captures an actual app launch screenshot. The development artifact is locally signed for CI, not Developer ID signed or notarized; it is not a public release.
