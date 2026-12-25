# Change Log

## [Unreleased]

### Added

- Optional battery saving in Appearance when macOS Low Power Mode is on.
  Mini breaks fade to black. Long breaks can turn displays off and request
  wake before dismissal. Both reveal waves now ease towards the pointer.

- Caesura: an independent native macOS menu bar app for pauses and progressive
  poetry reading, with 465 bundled public-domain poems and persistent progress.
- Swift/AppKit/SwiftUI application, Foundation core, command-line client, isolated
  core tests, Apple Silicon packaging and macOS-only GitHub Actions.
- Original two-slash application/menu bar artwork, Caesura modules, executable
  names, documentation and project links.
- Safe replacement of the existing local trial, preserving its stable identity,
  settings, custom assets and migration state.
- A radial reveal for the break window: the blurred background and the poem
  arrive together in one soft wave that crosses the display boundaries as one
  wave. The wave follows the pointer: it is read once per frame,
  every display shares that one centre, and the wave covers the last corner of
  the last display from wherever the pointer is. The reveal never repeats
  itself and never bounces.
- A signing identity for the packaged bundles: `CAESURA_NATIVE_SIGN_IDENTITY`
  or the git-ignored `native/scripts/signing-identity.local` name the
  certificate. `package-app.sh` and `install-dist.sh` share it, the installer
  never signs a signed bundle ad-hoc, and the packaging step checks the
  authority, the team and the stable designated requirement of the signature.
- A `status` command for the command line client: it asks the running
  instance and answers with the identity of the process that is really
  running — its bundle, its executable, the system media policy and the
  allowed applications.
- A preference for the pace of the radial reveal of a break: Preferences ▸
  Appearance ▸ Break reveal offers a slider for how long the opening wave
  takes (0.3–5 s, step 0.1 s, default 1.6 s). The closing wave keeps its
  share of that time (700 ms of 900 ms, never faster than the small feedback
  of the app), Reduced Motion always answers with its short fade, a missing
  or unsafe value falls back to the default and a value outside the range is
  clamped when it is read — the stored value is never rewritten. The next
  break uses the new duration; a running break keeps the one it started with.
- A black/white break colour that follows the theme: Preferences ▸ Appearance ▸
  Break colour offers the system colour picker for any colour, or **Black/white
  (follows the theme)** — white in the light theme, black in the dark one (the
  system theme, unless Light or Dark is forced). The custom colour is kept for
  when the option is switched off again. A break is painted with one palette —
  colour, background mode and readable ink — captured when it opens; a
  translucent black/white is drawn at least as opaque as the text needs to stay
  readable over any desktop (WCAG AA, about half), the opacity you set is kept,
  and a custom colour is drawn exactly as chosen. The scroller of the reading
  area carries the ink of the verses, so it stays visible on a white break too.

### Changed

- Pausing breaks is one toggle in the menu bar menu: **Pause breaks** carries
  a checkbox that shows whether breaks are paused right now, and one click
  flips it. The menu bar icon changes with the pause at once — the two
  slashes become the pause bars in every icon style — and the item's symbol
  says what the next click does. The pause belongs to the running app: it is
  never written to the settings, it ends when Caesura quits, and a restart
  always begins unpaused and plans its breaks again.
- The radial reveal of a break is slower and adjustable: the opening wave
  takes about 1.6 s by default (it was about 900 ms) and the closing wave
  about 1.25 s (it was about 700 ms), both on the same at-rest ripple curve,
  the same pointer-following centre, the same multi-display wave and the same
  short fade under Reduced Motion. Preferences ▸ Appearance ▸ Break reveal
  sets the duration of the opening wave.
- The pause toggle, the slower reveal and its preference were written with AI
  assistance (OpenCode) and verified locally: the core suite covers the
  duration policy, the icon that follows the pause and the pause that ends
  with the app; no window or menu was opened on a display during the checks.
- The edge of the radial reveal of a break is a wide, gradual fade now: the
  blurred background and the poem arrive along a broad band — a sixth of the
  reach of the wave — whose profile is at rest at both ends, so the wave has
  no rim where it begins and none where it ends. The band keeps the same
  proportion on every display, never gets narrower than before and never
  grows so wide that a break spends the whole wave inside the fade. The
  blurred background and the poem still arrive by one and the same disc, the
  hidden and full endpoints stay exact, and the timing of the wave, the
  pointer-following centre, the multi-display
  wave, the plain fade of Reduced Motion and the cancellation of a running
  wave are unchanged.
- The softer edge of the reveal and the removal of the persistent rollback were
  written with AI assistance (OpenCode) and verified locally: the check
  compares the rendered pixels of the mask with the profile of the core, and
  the core suite covers the plan of the wave.
- The reading focus of the poem follows the reading position itself: the top
  of the poem reads at its first line, its end at its last one, and the
  wheel, the trackpad, the slider, the track and the keyboard all place the
  focus the same way. The newest words of a growing poem stay the brightest
  focus — including on its very first appearance.
- Every transition of the app shares one set of durations and one small
  family of gentle curves: the reveal of a break (on its dedicated wave curve
  that starts and ends at rest — the ripple
  neither bursts out of its origin nor pops its last pixels), the brightness
  handover between the
  lines of a poem (300 ms) and the small feedback of the menu bar (250–300 ms).
  Reduced
  Motion replaces the wave of the break with a short fade, Reduced Transparency
  keeps an opaque, readable background behind the poem, and the poem, the
  deadlines and the shortcuts keep their own timing.
- The break window gives the poem a reading focus: while the poem grows, the
  line with the newest words is the brightest and the lines before it step
  back smoothly with reading distance (about 0.55 one line away, levelling
  near 0.22, higher with Increased Contrast), with the lines that hold the new
  words of the break keeping a secondary emphasis. The newest word stays
  readable at the soft edge. Type size, weight and spacing never move.
- The reading area listens to every way of scrolling — the wheel, the
  trackpad, the slider, the track and the keyboard all read at your position
  as you move and keep it there. Scrolling never reveals words, never
  switches the poem and never counts extra readings. The brightness follows
  only the actual reading position: the poem's first appearance keeps the
  newest words brightest even under a resting cursor, and hovering never
  brightens the old lines back — it only keeps the poem visible.
- The complete poem that fits the reading area shows clearly as one; a longer
  one opens at its last lines and keeps the reading position as its focus.
  The hover retention keeps the whole poem visible without brightening the old
  lines back, and Reduced Motion keeps the focus hierarchy without the
  transitions.
- The break window keeps the already revealed text of the poem readable
  from its beginning: earlier lines and stanza breaks survive in a scrollable
  reading area of stable, comfortable type, with the newest word at the soft
  edge.
- The complete poem is visible for about its reading time (a calm 220 words
  a minute), capped by the captured duration of the break. Reading semantics are
  unchanged: the break that completes a poem shows it once ("1"), and the
  poem is repeated the configured number of extra full readings ("+ n",
  0–9, default 2) before the next poem of the rotation begins. Skipped,
  postponed or cancelled breaks still do not count.
- Replace all website-specific and AX video-control adapters with a system
  Now Playing media backend. Mini and Long breaks pause participating audio or
  video sessions and resume only the same session paused for that break.
- Add an editable application allowlist in Breaks settings. Spotify and the
  local AlgerMusic trial keep playing by default; adding or removing apps does
  not pause or otherwise change the break schedule. Remove obsolete media
  Accessibility prompts and website-specific test fixtures.
- The cursor on the poem or on its author line keeps both visible as one
  group; moving it away fades them out softly (never earlier than the
  planned schedule), and pointing at the hidden text calls the poem back
  until the break ends. A hover that calls a hidden or partly faded poem
  back eases it in over about 250 ms from its current brightness instead of
  snapping it to full strength, and a leave during that fade continues from
  the brightness reached. Hovering never moves the poem and never extends the
  break.
- The reading area opens at the end of the poem: the slider of the viewport
  stands at the bottom and the newest words are the ones that are read — in
  both modes, also when the last line wraps over a large part of the area.
  Nothing travels on its own any more: only the reader moves the poem, and
  the line they read is the brightest. A rebuilt window restores the reading
  position of its reader.
- The reading viewport's vertical scroller draws no track in either scroll
  bar style: only a slim white capsule thumb moves over the poem. The native
  scroller keeps its knob geometry and every interaction, and the reader's
  overlay preference is kept (the drawing subclass declares overlay
  compatibility).
- The poem's lines breathe a little wider: the body of a poem is laid out at
  1.2 times the base spacing of the window by default, and Preferences offers
  a labelled multiplier (1.0–2.0, step 0.1) persisted as a Double. A missing,
  mistyped or out-of-range value falls back to the default or is clamped, in
  the store and again at every read. The multiplier is captured with the
  settings of a break and the reading window reads it when it opens: a new
  value reaches the next break, and the reading window applies it when it is
  reopened — without restarting the scheduler or moving the poem's timing.
  The measurement, the line centres, the drawn stack and the layout/content
  cache keys share one exact spacing (nearby multipliers that share a rounded
  value measure two different heights, never one cached layout).
- The menu bar menu merges the countdown of the next break and the former
  Skip submenu into two direct items: "Skip n min — start a Mini break now"
  and "Skip n min — start a Long break now" (natural Chinese wording in the
  Chinese locale). The minutes are shown only for the type that is planned
  right now — the scheduler's own countdown — and a type without an exact
  plan starts without a number; the long break never wears the countdown of
  the short one. Pause, Do Not Disturb, exclusions, Strict Mode, disabled
  types and the immediate-skip behaviour are unchanged.
- Documentation and this changelog entry were drafted with AI assistance
  (OpenCode) and verified locally by the maintainer.
- Releases can be notarized: a `Developer ID Application` signature carries
  the hardened runtime, `native/scripts/notarize-app.sh` uploads the bundle
  to Apple's notary service, staples the ticket and writes the distributable
  zip with its SHA-256 — a downloaded Caesura then opens without a Gatekeeper
  detour. The local trial keeps its development signature.
- The persistent trial profile lives at
  `~/Library/Application Support/Caesura` and the ordinary native profile at
  `~/Library/Application Support/CaesuraNative`. A first run imports the
  previous native profiles (`StretchlyNativeTrial`, then `StretchlyNative`
  for the trial; `StretchlyNative` for the ordinary app) non-destructively,
  preserving config, custom assets and migration state; existing profiles
  are never overwritten and sources are never modified.
- The macOS implementation becomes the standalone project's `main` snapshot.
- Update checks and feedback links target `dingjee/caesura`.
- Default content is poetry; optional user-provided content remains supported.
- Preferences ▸ Appearance shows the appearance of the app (System/Light/Dark)
  in the Appearance group instead of the menu bar group, next to the
  background, the colour of the breaks and the sounds.
- The media pause/resume ordering, the pause that counts once its command was
  sent, the simplified Preferences and the black/white break colour were
  written with AI assistance (OpenCode) and verified locally: the media
  controller is driven by its own harness with a fake transport (no real media
  is read or controlled), the core suite covers the timeline of a break that
  starts with its first frame and the palette of a break, and the installed
  trial was replaced after the checks.

### Fixed

- A media session that was paused for a break plays again when the break is
  over, even when the player reported the pause late. The pause counts as soon
  as its command was sent — the state of a browser may follow later than the
  short confirmation of the helper — and it is watched for a few seconds until
  the session shows it. The end of the break reads the session again when it
  cannot be read or when the helper refuses the resume, and sends the resume
  again while the very same session with the very same item is still paused.
  Only a fresh read decides: a session that plays again, another application
  and another item are left untouched, exactly as before. (The installed trial
  had logged nine breaks with a sent but unconfirmed pause and no resume.)
- The system media is paused before a break opens and resumed after its closing
  wave is gone: the reveal never runs over playing media any more. The break
  waits for the pause only for a moment (a helper that hangs cannot hold it
  back) and lasts its full duration from its first frame. A cancelled break
  ends the pause at once, and the dismissal of a break never ends the pause of
  a newer one.
- The blurred background of a break follows the wave of the reveal again
  instead of showing a grey strip: the mask image of the wave now carries the
  cap insets AppKit needs, so the material mask of the effect view maps the
  raster onto the window instead of degenerating into a rectangle. The blurred
  background and the poem are revealed by one and the same disc — at the same
  global point, with the same feather and the same hidden and full endpoints —
  and no part of the background survives outside the wave. The timing of the
  wave, the pointer-following centre, the plain
  fade of Reduced Motion and the cancellation of a running wave are unchanged.
- This fix and its documentation were written with AI assistance (OpenCode)
  and verified locally; the check renders the mask of the real AppKit
  consumer offscreen and compares it with the mask of the poem.
- Long verses in the break window wrap before the scrollbar and retain their
  final words and punctuation. Continuation lines sit closer together than
  separate verses. Implemented with OpenCode and verified offscreen.

### Removed

- The About page of Preferences. The version, the links and the licence notes
  are not shown in the app any more — the licence and the third-party notices
  still ship inside the application bundle (`LICENSE.txt`,
  `ThirdPartyNotices.txt`). The one preference it carried, the automatic check
  for app updates, moved to Preferences ▸ General.
- The fixed list of six break colours: Preferences ▸ Appearance ▸ Break colour
  opens the system colour picker instead, and the setting keeps its `#RRGGBB`
  value.
- The submenu of pause durations that **Pause breaks** used to open (30
  minutes, 1 hour, 2 hours, 5 hours, until morning, indefinitely): the item
  is a toggle with a checkbox now, so resting the pointer on it no longer
  opens and reopens a submenu. The timed pauses stay in the shortcuts and in
  the command line (`pause -d 1h`, until morning), and the separate
  "Resume breaks" item is gone with the submenu — the toggle resumes.
- The persistent application rollback: the copies of earlier revisions that
  were kept beside the trial in `dist/` are gone, and the installer prunes
  them after every successful install. The replacement of the trial is safe
  on its own — the previous bundle is moved aside for the swap only and is
  restored when the swap or the verification fails — so exactly one usable
  trial remains without a second copy of the application.
- The quiet "Back to the newest words" entry of the reading viewport, with
  its style, its strings, the resume it triggered and the probe that guarded
  it. The reading position belongs to the reader alone.
- The automatic travel of the complete poem and the pause that the cursor
  caused in it.
- The previous cross-platform application, JavaScript/Node dependencies,
  Windows/Linux packaging, inherited release automation and old brand assets.
- Hosted contributor login/settings sync, account windows, sponsorship controls,
  WebKit bridge and bundled exercise tips and sound themes.
