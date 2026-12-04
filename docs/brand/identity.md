# Watchvane identity

Find. Save. Watch.

Watchvane combines watch with vane, a guide to what to watch next. This is an entertainment discovery and personal library companion, not a streaming provider.

![Watchvane mark](mark.svg)

## Brand system

Use the original W and direction marker with a restrained charcoal background, warm off-white foreground and muted sage accent. Use system typography, generous whitespace, consistent spacing and minimal motion. The CSS token file is a starting point for the web design system, not a claim that the new UI has shipped. Validate contrast and native/web rendering in subsequent PRs. Use the mark at small sizes with clear space; do not imitate streaming provider logos. Native app icon PNGs reproduce the vector mark at all required macOS sizes. The SVG favicon and wordmark are provided for future web use; they are not deployed. The native accent asset follows the light and dark CSS accent values. `python3 scripts/check_brand_assets.py` verifies icon dimensions, integrity, colors, contrast pairs, and native/web accent consistency; CI also checks the compiled application icon and unchanged bundle identifier. Automated token contrast does not establish full interface accessibility; visual review and VoiceOver checks remain required.

No em dashes in native display copy, documentation or commit messages. Preserve raw user and provider data, and normalize only displayed text. No version numbers in commit messages.

## Naming checks

Preliminary exact-name web and indexed app-store/Product Hunt searches and GitHub repository screening on December 4, 2026 did not identify a conflicting application or prominent brand. This is not legal clearance. Before public rollout, review identical and similar marks in relevant software and entertainment classes using WIPO Global Brand Database and IP India official search (including phonetic matches).

## Compatibility and migration

The existing GitHub repository now uses the canonical watchvane name. The original Xcode target, module, app package filename, bundle identifier (com.aniket.StreamHub), sandbox container, UserDefaults keys, SwiftData schema and store name remain unchanged. This avoids a new data container and unnecessary schema migration. Do not rename those identifiers without a tested upgrade and rollback plan.

The native window and display name use Watchvane, help links use the canonical GitHub location and the catalogue client fetches the canonical raw URL directly. Old installed clients may still request the former raw URL; if it fails or redirects, existing offline and last-known-good fallback should remain available. Do not follow arbitrary redirects to compensate. Validate the exact canonical endpoint in live CI. Test an upgrade using existing library and preference data before releasing. Roll back by reverting the brand commit, retaining the canonical catalogue URL if the old URL no longer works.

The planned web application is watchvane.heyaniket.com. It is not yet deployed. Do not publish the custom domain, portfolio link or public release until the name review, privacy requirements, live checks and deployment smoke tests pass. See the master roadmap.
