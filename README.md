# Caesura

<img src="assets/caesura.svg" width="128" align="right" alt="Caesura's two-slash mark">

**A pause for poetry.**

Caesura is a native macOS menu bar app that makes room for a poem between periods
of work. Each completed short pause reveals one word; a long pause reveals four.
A poem stays with you until it has been read in full and repeated, then the next
poem follows. The name refers to a pause within a line of poetry.

This independent project supports **macOS 13 or later**, on Apple Silicon (arm64).
Its interface uses Swift, AppKit and SwiftUI, with no embedded browser,
account, subscription or hosted settings service. Poetry is bundled for offline
reading. Source and feedback: [dingjee/caesura](https://github.com/dingjee/caesura).

## Using Caesura

Launch `Caesura.app` and look for the two-slash menu bar icon. The menu opens
Preferences, the current poem, and the pause controls. Pausing is one toggle —
**Pause breaks**, with a checkbox that shows whether breaks are paused right
now, and the menu bar icon changes with it (the two slashes become the pause
bars). One click pauses, the next click resumes; the pause belongs to the
running app, so it ends when Caesura quits and a restart always begins
unpaused. Timed pauses stay in the shortcuts and in the command line
(`pause -d 1h`, `until morning`). While breaks run, the menu also offers one
direct item per break type — "Skip n min — start a Mini/Long
break now" — that starts that break at once; the minutes are shown only for
the type that is planned right now, and a type without an exact plan starts
without a number. By default, a short
pause lasts 20 seconds and starts every 10 minutes; every third pause is a
5-minute long pause. Preferences changes the schedule, displays, background,
the colour of the breaks (any colour of the system colour picker, or
black/white that follows the theme), sounds, the
number of full-poem repetitions (0–9, default 2), the poem
line spacing (a 1.0–2.0 multiplier of the base spacing, default 1.2 — a new
value reaches the next break, and the reading window applies it when it is
reopened) and the duration of the reveal that opens a break.

The catalog contains 465 public-domain poems. Seasonal lines and author
anniversaries influence selection. Opening **Current poem** reads the full text
without advancing it. Skipped, postponed or cancelled breaks do not count as
completed readings. Progress survives restarts. A break shows the revealed text
in a scrollable reading area of stable, comfortable type — the line with the
newest words is the brightest focus, earlier lines step back smoothly with
reading distance and keep their brightness floor, and the newest word stays
readable at the soft edge. The reading area opens at the end of the poem, so
the slider of the viewport stands at the bottom and the newest words are the
ones that are read. Nothing travels on its own: only the reader moves the poem.
The focus follows only the actual reading position — the top of the poem reads
at its first line, its end at its last one, and every way of moving the
reading area (wheel, trackpad, the slider, the track or the keyboard) places it
the same way. Resting the pointer on the poem or on its author line keeps both
visible; it never moves the poem, never changes the reading position and never
brightens the old lines back. Moving the pointer away lets them fade out
softly, and pointing at the hidden text calls the poem back with a brief
gentle fade-in (about a quarter of a second, seeded from its current
brightness) until the break ends. The reading area's scroll bar is a slim white
capsule without a track. Long verses wrap at word boundaries within the reading
area. Continuation lines sit closer together than separate verses.
Reduced Motion keeps the focus hierarchy without the
transitions; Increased Contrast raises the brightness floor behind the focus.
Once a poem is complete it is shown in full on that break and repeated the
configured number of times (the "1 + n" readings: one unlocking break plus 0–9,
default 2, extra full readings before the next poem begins). A short complete
poem shows clearly as one; a longer one is visible for about its reading time,
capped by the break, and opens at its last lines — the same reading position a
reader sees when they move the reading area themselves.

**Preferences ▸ Appearance ▸ Save battery during breaks** is off by default.
Turn it on to use full-screen overlays on the selected displays when a break
opens on battery with macOS Low Power Mode enabled. Regular windows are exempt.
The background fades to black with the poem. Move the pointer to show the
controls for three seconds, or rest it over the poem after moving to read
at your own pace. The button skips the break on black unless Strict Mode
applies. Manual Finish brings the controls back at the deadline.

Mini breaks keep the display awake. A Long break can request display sleep
once, after all screens are covered and the fade has settled, with more than
three seconds left. Movement wakes the display over black. Otherwise Caesura
requests wake just before the closing wave. Connecting power or leaving Low
Power Mode cancels dimming. macOS may require unlocking after display sleep.
Caesura leaves your password and lock settings unchanged.

Idle time, sleep, lock, app exclusions and the Focus heuristic can pause the
schedule. Strict Mode restricts dismissal; Manual Finish waits for your action.
An optional media feature pauses the current macOS Now Playing session during
Mini and Long breaks, then resumes only the same playback that Caesura paused.
It covers audio and video that participate in system media controls, including
normal and fullscreen browser playback. The pause is sent before the break
opens and the resume after its closing wave is gone, so media never plays
under the reveal; the break waits for the pause only for a moment and lasts
its full time from its first frame. A pause counts as soon as its command was
sent — a player whose state follows late, as browsers do, is still resumed.
Settings → Breaks → Media during breaks
lets you add or remove apps that keep playing. Spotify and the local AlgerMusic
trial are allowed by default. The allowlist affects media only, not scheduling.
The backend uses a bundled MediaRemote bridge; it does not inspect website
buttons, request Accessibility permission or maintain per-site adapters.

A break opens with a soft radial reveal: the blurred background and the poem
appear together in one wave that crosses the display boundaries, and they leave
the same way — about 1.6 s to open and 1.25 s to close by default, on a
dedicated curve that starts and ends at rest, so the wave neither bursts out of
the origin nor pops its last pixels. Preferences ▸ Appearance ▸ Break reveal
sets how long the opening wave takes (0.3–5 s, default 1.6 s); the closing wave
keeps its share of that time, and the next break uses the new duration.
The edge of the wave is a wide, gradual fade: the
blurred material and the poem arrive along a broad band that is at rest at
both ends, so there is no rim where the wave begins and none where it ends.
The centre eases towards the pointer, sampled once per frame.
Every display shares that one centre, and the wave covers the last
corner of the last display from wherever the pointer is. The wave never
repeats itself and never bounces. When the break ends, the pointer is read
again and the wave contracts towards it. The wave stops sampling between transitions. The blurred background and the poem are revealed by one and the same
disc, so no part of the background survives outside the wave. Reduced Motion
presents and dismisses the break with a short fade instead of
the wave, and Reduced Transparency keeps an opaque, readable background
behind the poem. Every transition of the app — the reveal of the break, the
brightness handover between the lines of a poem and the small feedback of the
menu bar — answers to one shared set of durations and one small family of
gentle curves, with a dedicated at-rest curve for the wave.

### Break colours

A break is painted with one palette, captured when it opens: the custom colour
or the black/white of the theme, the background mode (Solid, Translucent or
Frosted) and the ink that reads on it.

Black/white follows the appearance the window is drawn with — the system theme,
unless Light or Dark is forced in Preferences ▸ Appearance ▸ Theme — so its
blurred backdrop and glass controls always agree with it; a theme change
reaches the next break. A custom colour is an explicit choice and never changes
with the theme.

A translucent black or white lets the desktop through and would drift towards
whatever is behind it. It is therefore drawn at least as opaque as the text
needs to stay readable over any desktop (about half, the exact share comes from
the contrast rule); the opacity you set is kept, and a custom colour is drawn
exactly as chosen. The scroller of the reading area carries the ink of the
verses, so it stays visible on a white break too.

## Build and verification

Install an Xcode or Command Line Tools Swift toolchain, then use:

```sh
native/scripts/test.sh
native/scripts/radial-mask-test.sh
native/scripts/package-app.sh
native/scripts/verify-app.sh native/dist/Caesura.app
open native/dist/Caesura.app
```

`native/scripts/system-media-playback-test.sh` drives the actual media
controller and parser with a fake transport. `native/scripts/mediaremote-guard-test.sh`
checks the native command guard with a fake system API. Neither controls real
media. The older website-specific AX fixtures have been removed.

`test.sh` compiles the application and runs the custom `caesura-core-tests`
executable; this package does not use `swift test`. `radial-mask-test.sh`
compiles the actual mask raster of the break reveal together with a small
pixel check and asserts its real pixels — the opaque centre, the clear
exterior, the feathered edge, the exact hidden and full endpoints and the
bounded allocation. It renders the mask of the real AppKit consumer
(`NSVisualEffectView.maskImage`) offscreen as well and compares it with the
mask of the poem: the blurred background has to follow the very same disc,
without a strip outside the wave. It renders offscreen and never shows a
window. The
offscreen probe (`CAESURA_POEM_PROBE=<directory>`) renders the poem, the
reading viewport and the reveal into images
and a JSON report, again without showing a window. Build scripts select an
installed Xcode for their own process when available, without changing global
developer-tool selection. The releases are Apple Silicon only: the packaging
builds arm64 and refuses a universal build, and the verification accepts
nothing but arm64 in the packaged executables and media framework:

```sh
native/scripts/package-app.sh
native/scripts/verify-app.sh native/dist/Caesura.app
```

### The signature of the bundles

Without any configuration the bundles are signed ad-hoc, which needs no
identity and no keychain access. A checkout can sign with a real certificate:
the identity is resolved from `CAESURA_NATIVE_SIGN_IDENTITY` (the environment
wins) or from `native/scripts/signing-identity.local` — a one-line file with
the name of the certificate, ignored by git so that the choice of one machine
never reaches the project:

```sh
printf 'Apple Development: Your Name (TEAMID)\n' > native/scripts/signing-identity.local
native/scripts/package-app.sh
```

`package-app.sh` and `install-dist.sh` share that identity: the executable is
signed with the same certificate as the bundle, and the installer never signs
a signed bundle ad-hoc behind the back of the build. The packaging step checks
the signature itself — the authority of the bundle and of both executables,
their common team, the leaf certificate of the signature and the stable
designated requirement of the certificate (the team and the fingerprint are
read from the signature, never written down in the project).
`verify-app.sh` only proves that a bundle is valid; it checks the identity
only when the caller asks for it:

```sh
native/scripts/verify-app.sh native/dist/Caesura.app --expect-identity "Apple Development: Your Name (TEAMID)"
```

A signed bundle matters for the permissions of macOS: an ad-hoc signature has
a designated requirement of nothing but the hash of the binary, so macOS asks
for the accessibility permission again after every rebuild.

### Notarized releases

A bundle signed with a `Developer ID Application` certificate can be
notarized, and a notarized bundle is the only kind Gatekeeper opens without a
warning: whoever downloads the release unzips it and opens the app. This path
stays separate from the local trial — a `Developer ID Application` signature
carries the hardened runtime (`sign_bundle` adds `--options runtime` for that
identity alone), while the trial keeps its ordinary development signature.

After the one-time setup of a machine — create the certificate in Xcode
(Settings → Accounts → Manage Certificates), name it in
`signing-identity.local`, and store the notary credentials with
`xcrun notarytool store-credentials caesura-notary` — a release is two
commands:

```sh
CAESURA_NATIVE_SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
  native/scripts/package-app.sh
native/scripts/notarize-app.sh
```

The script uploads the bundle to the notary service, staples the ticket back
onto it, verifies the result with `spctl`, and writes
`Caesura-macOS-arm64.zip` next to the bundle together with its SHA-256, which
the release notes quote.

CI runs core checks on macOS and packages builds from `main` or a manual
dispatch. Artifacts are workflow downloads, not automatically published
releases; a public release is packaged and notarized locally.

GUI checks are optional development tools. Use a temporary `--data-dir` profile,
a secondary display, no activation and no sounds. With no secondary display,
skip GUI checks; never silently use the working display. Real media control
and fullscreen checks require explicit opt-in.

## Persistent local installation

```sh
native/scripts/install-dist.sh
```

The installer stages and verifies `dist/Caesura.app` before replacing a usable
trial. It can retire the previous `dist/Stretchly.app` copy, stops only its exact
executable, unregisters the obsolete login registration through the replacement's
stable identity, and restores the old app if replacement or restart fails.
A previously running trial is restarted, with one CLI socket and one scheduler.
The replacement is safe on its own: the previous bundle is moved aside for the
swap only and restored when the swap or the verification fails. No persistent
rollback copy is kept — `dist/` holds the trial alone, and the owned copies of
earlier revisions are pruned after every successful install.

`dist/Caesura.app` is the only long-term trial entry point: the installer
creates no `/Applications` copy, alias or symlink, and nothing is written to
`~/Applications`. Launch the bundle in the repository directly. The trial is
rebuilt and replaced after a new application version has been compiled and
the checks of that version passed; routine maintenance needs no new build.

The local trial retains bundle ID `net.hovancik.stretchly.trial` and profile
`~/Library/Application Support/Caesura`. These are deliberately stable
migration identifiers; the application is visibly named **Caesura**. The
ordinary package uses `io.github.dingjee.caesura` and
`~/Library/Application Support/CaesuraNative`. On 2026-11-03 the two previous
native directories (`StretchlyNativeTrial`, `StretchlyNative`) were migrated
into this layout by the explicit maintenance helper
`native/scripts/migrate-local-profiles.py` and retired; recoverable copies of
both stay under `~/Library/Application Support/Caesura/Migration Backup/`.
When a checkout itself has moved, `CAESURA_RETIRED_TRIAL_APP` can identify the
former trial URL for exact login-registration retirement. The maintenance
helper uses ServiceManagement without starting a scheduler or opening windows.

Existing trial settings, custom audio/images, poem progress and migration state
are preserved. First-run import copies an existing ordinary native profile, or
imports legacy settings non-destructively; it never overwrites an existing
profile or changes the source. Legacy names survive only where needed for data
compatibility or attribution. No account or contributor entitlement is used.

`--data-dir <directory>` and `CAESURA_NATIVE_DATA_DIR` are for isolated testing,
not the persistent trial's launch mode. Isolated runs never import real profiles,
register login items or request notification authorization.

## Command line

The CLI bundled with each application resolves its own profile and forwards to
the running instance:

```sh
dist/Caesura.app/Contents/MacOS/caesura-cli help
dist/Caesura.app/Contents/MacOS/caesura-cli pause -d 1h
dist/Caesura.app/Contents/MacOS/caesura-cli resume
dist/Caesura.app/Contents/MacOS/caesura-cli logs
```

Commands include `help`, `version`, `logs`, `reset`, `pause`, `resume`, `toggle`,
`mini`, `long`, `last`, `postpone`, `skip`, `finish`, `preferences` and
`status`. `status` asks the running instance and answers with the identity of
the process that is really running — its bundle, its executable, whether media
pause is enabled, and the allowed application identities:

```sh
dist/Caesura.app/Contents/MacOS/caesura-cli status
```

## Settings and custom content

Settings are stored in `config.json` within the profile. Quit the app and keep a
backup before editing it manually. Durations use milliseconds; unknown keys and
valid advanced values survive updates. The supported defaults and validation
rules are in [DefaultSettings.swift](native/Sources/CaesuraCore/DefaultSettings.swift).

Custom audio goes in `audio/`, images in `images/`. Default sounds use macOS
`Glass`; `silence` disables a sound. Imported custom content remains usable through
`useIdeasFromSettings`, `microbreakIdeas` and `breakIdeas`; new profiles contain no
exercise-tip collection. UI translations remain bundled, while the poetry
catalog and current Preferences release are English-first.

## Development

See [CONTRIBUTING.md](CONTRIBUTING.md) and [architecture](docs/ARCHITECTURE.md).
`CaesuraCore` contains Foundation-only scheduling, settings, poetry, IPC and the
shared tween tokens (the transition durations and their small curve family);
`CaesuraApp` owns macOS integration and the adapters that turn them into
SwiftUI animations and Core Animation timing functions; `caesura-cli` forwards
commands.
Run `native/scripts/clean.sh --apply` as the last maintenance step after changes.
It removes owned build/test residue and preserves source, packaged applications
and all persistent profiles.

The macOS implementation and its independent-project migration were developed
with AI assistance, including OpenCode models (MiniMax M3.1 Flash) and Codex
review and implementation. Contributors must understand and be able to maintain
submitted changes, disclose assistance and distinguish observed checks from
suggested ones.

## License and attribution

BSD-2-Clause; see [LICENSE](LICENSE). Original copyright notices are retained.
PoetryDB data is CC BY 4.0. See [third-party notices](THIRD_PARTY_NOTICES.md) for
provenance and credits; both documents ship inside the application bundle.

## Known issues

Focus detection is a heuristic. Media pause covers applications that report a
Now Playing session to macOS; applications outside that system remain
uncontrolled. MediaRemote is a private framework, so OS updates may require
bridge maintenance. A pause is resumed only while the very same session with
the very same item is found paused; a session that plays again, another
application or another item is left untouched, and so is a session that can no
longer be read. Quitting Caesura during a break leaves the media paused.
Physical display hot-plug and sleep/lock need manual integration verification.
Distribution is not notarized. Report issues with the macOS version,
CPU architecture, build revision and relevant logs with private data removed.
