# Radial soft edge and the end of the persistent rollback — result

Date: 2026-11-14 · Xcode toolchain (`DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`)

Two changes in one task, both requested by the user:

1. the edge of the radial reveal of a break is softened — a wider, gradual
   transition instead of a rim;
2. the persistent application rollback is gone: the mechanism is removed from
   the agent rules and from the installer, and the owned historical copies in
   `dist/` are removed after the latest installed app has been verified.

No Issue/PR, no commit, no push, no contact with anyone. The trial keeps its
identity (`net.hovancik.stretchly.trial`), its profile
(`~/Library/Application Support/Caesura`) and its migration state; no profile,
migration backup, malformed setting or legacy data backup was touched.

## The soft edge

### What it was

`RadialReveal.alpha` fell **linearly** across the band of `feather` points:
fully opaque at and inside `radius - feather`, then a straight line down to
fully clear at `radius`. The band was a fixed 48 points wide. A straight line
has a kink at both ends: the slope jumps from 0 to 1/feather where the opaque
interior meets the fade, and back to 0 where the fade reaches the clear
exterior. On screen that is a rim: the blurred material arrives with a visible
border, and the poem appears inside a hard-edged disc.

### What it is now

- **Wide.** The band is a share of the reach of the wave (a sixth), so it
  keeps the same proportion on every display. It never falls below the old
  48 points and never grows beyond 240 points, so a small window keeps a
  readable edge and a very large one does not spend the whole wave inside the
  fade. For a break window of 1632×918 (85 % of a 1920×1080 display) with the
  pointer in the middle the band grows from 48 to about 150 points.
- **Smooth.** The alpha follows a smoothstep curve (`t·t·(3−2t)`) instead of a
  straight line: the slope is zero at both ends of the band, so the
  transition has no kink anywhere — it reads as one gradual, blurred fade.
- **Exact endpoints.** Still 1 at and inside `radius − feather` and 0 from
  `radius` outwards, so at progress 0 the wave shows nothing at all and at
  progress 1 the furthest corner of the last display is fully opaque. The
  wave still emerges out of the origin instead of appearing as a hard dot
  while its radius is inside the band.

Everything else of the reveal is untouched: one wave over all windows of the
break, one shared centre (the pointer, read once per frame), the covering
radius measured from that centre, the durations (900 ms in, 700 ms out), the
ripple curve, the plain fade of Reduced Motion, the opaque background of
Reduced Transparency, the cancellation, the early exit and the teardown of the
tail. The blurred material and the poem still arrive through one and the same
raster, so they stay aligned pixel for pixel.

### Files

- `native/Sources/CaesuraCore/RadialReveal.swift`: the plan derives the width
  of the band from the reach of the wave (`featherShare` 0.16, `minimumFeather`
  48, `maximumFeather` 240) and the profile of the band became the smooth
  curve of the new `RadialReveal.softEdge`. The explicit `feather:` of the
  plan still wins.
- `native/Sources/CaesuraApp/RadialMaskRaster.swift`: the raster draws the
  band as one gradient of 33 stops sampled from the same curve (the file
  stays free of a CaesuraCore import, so the probe can compile it alone).
  The allocation stays bounded (≤ 256 px on the longest edge) and the hidden
  and full endpoints stay exact.
- `native/Tests/CaesuraCoreTests/MotionTests.swift`: two new checks — the
  width of the band and its smoothness.
- `native/Tests/RadialMaskRasterTests/main.swift`: the new pixel checks — the
  rendered band against the profile of the core, the exact rims and the
  gradual fade.
- `native/scripts/radial-mask-test.sh`: compiles the core beside the raster,
  so the rendered pixels and the profile of the core cannot drift apart.

### The check (behaviour, not a property)

`native/scripts/radial-mask-test.sh` renders the real production raster and
compares the alpha of every sampled pixel of the band with the profile of the
core (`RadialReveal.alpha`) — the two may not differ by more than 8 of 255
steps (Core Graphics samples the gradient a fraction of a pixel away from the
centre of the pixel), and by more than 3 steps on average. It asserts the
exact rims (opaque inside, clear outside) and that the fade is at rest at
both ends. The existing checks of the endpoints, of the material mask of the
real AppKit consumer and of the bounded allocation are unchanged.

With the fix in place:

```
== radial mask pixel checks ==
PASS: 45 radial raster, offscreen layer and AppKit material mask checks; no window was ever shown
failures=0
```

With the profile of the raster temporarily changed back to the straight line
(the temporary change was reverted afterwards):

```
FAIL: the rendered soft edge follows the smooth profile of the core (off by 27)
FAIL: the rendered soft edge follows the smooth profile of the core on average
FAIL: the soft edge is opaque at its inner rim (got 251)
FAIL: the soft edge starts at rest (got 243)
FAIL: the soft edge ends at rest (got 13)
failures=5
```

The core suite catches the same regression on its own: with the profile of
the core changed back to the straight line, `motion: the soft edge of the wave
is smooth` fails (237/238 passed); with the fix, 238/238 pass.

## The end of the persistent rollback

### What it was

The agent rules asked for exactly one verified usable application rollback
(`dist/Caesura.app.rollback-*`) at the end of every task: the newest copy was
verified and the older owned copies were pruned. The installer itself never
created one — the copies were made by hand around the install — but the rule
kept them alive, and one copy (`dist/Caesura.app.rollback-20261107-062322`)
was on disk.

### What it is now

- **No persistent copy.** `AGENTS.md` no longer asks for a rollback copy: the
  previous bundle is moved aside *only* for the swap and is restored when the
  swap or the verification fails — the transient safe replacement and the
  recovery on install failure stay, a second copy of the application does not.
- **The installer prunes the owned copies.** `install-dist.sh` removes
  `dist/Caesura.app.rollback-*` after the installed bundle has been verified
  (and after the restarted trial answers), so the copies cannot grow again.
  Only the copies this project owns are touched; nothing else in `dist/` is.
- **The owned history is gone.** `dist/Caesura.app.rollback-20261107-062322`
  was removed by the install above, after the new bundle had been verified.
  `dist/` now holds the trial alone (plus the release archive
  `dist/Caesura.zip`).

### Files

- `AGENTS.md`: the deployment rule (move aside for the swap only, restore on
  failure) and the new rule (no persistent application rollback; never touch
  the profile migration backup, the profiles, malformed settings, legacy data
  backups or unrelated files).
- `CONTRIBUTING.md`: the installer bullet states the safe replacement and the
  absence of a persistent rollback copy.
- `README.md`: the section about the persistent local installation says the
  same.
- `native/scripts/install-dist.sh`: `prune_owned_rollbacks` after the verified
  install, and the header and the dry-run output describe it.
- `CHANGELOG.md`: one entry under `Changed` (the soft edge), one under
  `Removed` (the persistent rollback) and the AI disclosure.

## Checks actually run

1. `native/scripts/test.sh` — **ran three times**: once with the change
   (238/238 core checks passed), once with a failing monotonicity assertion
   of the new test (237/238 — the assertion itself was wrong, not the code,
   and was corrected), and once with the profile of the core temporarily
   changed back to the straight line to prove the regression
   (`motion: the soft edge of the wave is smooth` failed, 237/238; the
   temporary change was reverted afterwards).
2. `native/scripts/radial-mask-test.sh` — **ran four times**: once with the
   change (45 checks, 0 failures), once with the profile of the raster
   temporarily changed back to the straight line to prove the regression
   (5 failures, listed above; reverted afterwards) and twice more with the
   change to show that the check is stable.
3. `CAESURA_NATIVE_UNIVERSAL=0 native/scripts/install-dist.sh` — **ran once**:
   release build, packaging, signing with the identity of the build
   (`Apple Development: JI DING (NA9R277JH4)`, team `MFMGY838LG`), staged
   package verification (plutil, both executables, resource bundle, signature,
   designated requirement), isolated `version` self-check, graceful stop of
   the running trial by its exact executable path (pid 876), move aside of the
   previous bundle, install, re-verification of the installed bundle, restart
   (pid 23146, one scheduler, responsive IPC), removal of the replaced copy
   and removal of the owned rollback copy.
4. Verification of the installed bundle after the install:
   `native/scripts/verify-app.sh dist/Caesura.app` → *Verified native app*;
   `lipo -archs` → `arm64` for **both** `Caesura` and `caesura-cli`;
   `codesign --verify --deep --strict` → *valid on disk*, *satisfies its
   Designated Requirement*; bundle identity `net.hovancik.stretchly.trial`,
   version `1.22.1`; isolated `version` self-check → `Caesura version 1.22.1`;
   `caesura-cli status` → the running instance reports the installed bundle,
   the exact executable path and pid 23146 (one instance).
5. `native/scripts/clean.sh --apply` — the final maintenance step: passed
   (exit 0), the generated build and test residue removed, `dist/`,
   `native/dist/`, the sources, the profiles and the unrelated files left
   alone.

Everything was offscreen and non-GUI: no window was ever shown, nothing was
activated, no sound, no permission prompt, no System Settings, no mouse
movement, no external window or media, no login item, no profile, no
fullscreen. The probe's application stays `.prohibited`.

## Not verified

- **The attached reference image was not visible to this session.** The
  request asked for an edge "similar to the attached reference"; no image was
  delivered to this session (the only clipboard image in the temporary
  directory of the machine is an unrelated picture of a document). The change
  therefore follows the written description — a wider, gradual blur
  transition — and the shape of the band was chosen from the geometry of the
  wave (a sixth of its reach, 48 to 240 points). If the reference shows a
  different proportion or a different curve, the two constants
  (`featherShare`, the curve of `softEdge`) are the single place to change.
- **No GUI run.** The band was never seen on a screen by this session: the
  evidence is the offscreen rendering of the real mask raster and of the mask
  layer AppKit builds for `NSVisualEffectView.maskImage`. The compositing of
  the window server itself was not exercised.
- The other geometries of the reveal were not re-tested behaviourally: the
  change touches the profile and the width of the band, so the
  pointer-following centre, the multi-display wave, Reduced Motion, Reduced
  Transparency, the cancellation, the early exit and the teardown of the tail
  are unchanged by construction, not by a new check. The core suite covers
  their compilation only.
- The persistence of the reveal on a real display after the install was not
  observed (no GUI run).
- The removal of the owned rollback copy is covered by the install above;
  the pruning of a *second* stale copy was not exercised (there was only one).
- No packaging of a release archive, no notarization, no migration, no
  profile, no settings and no login item were touched.

## AI assistance

The implementation, the checks and this report were written with AI assistance
(OpenCode, MiniMax M3.1 Flash) and are reported as they were run: every number
above comes from the runs described above. The changes are limited to the
profile of the soft edge of the radial reveal, the width of its band and the
removal of the persistent application rollback; no public API, no version bump
and no unrelated behaviour was touched.
