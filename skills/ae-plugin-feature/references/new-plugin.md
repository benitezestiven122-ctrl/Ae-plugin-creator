# Start a new After Effects plugin

What four plugins share (one effect with many looks, a color grade with buttons, five effects in one file, six
effects with a dockable panel). Following it saves deciding again; leave it where the plugin needs something else.

Contents: order · layout · build script · command line program · rule tests · decisions and notes

## Order

1. **Research and design,** approved by the person before any product code.
2. **A throwaway spike** when a doubt about After Effects decides the design: can an effect read the frame below
   it, can it use earlier frames, can a panel do this. It lives in `spike/`, is never reused, and its `README.md`
   holds the question, the answer, the date, the numbers and what stayed untried. Answer it before the plan: each of
   those doubts would have changed the whole plan.
3. **Plan,** with the control ids, their ranges and neutral values, and five lines of what is most likely to go
   wrong for a person using it. Each of those lines becomes a test.
4. **Core, tests and command line program,** then the contact sheet on the person's own images or clips. Approval.
5. **After Effects layer,** then tests without a window (`ae-plugin-test`), then speed at 1920x1080.
6. **Guide and notes.** Ask before merging.

Put off what the person has not asked for yet: graphics card, installer, trial, Mac.

## Layout

```
src/core/    the drawing: no After Effects headers, no files, no windows
src/cli/     command line program: renders, contact sheet, bench, compare
src/ae/      adapter: version.h, <Name>.r (PiPL), plugin.cpp (entry), params.*, render_ae.*, pixels.h, sdk.h
tests/       unit tests, golden/, and ae/ with the scripts for After Effects
docs/        <date>-<name>-{research,design,plan}.md, decisions, ae-notes.md
spike/       throwaway
build.ps1    tests | cli | aex
```

- `params.*` holds no SDK types: a table with id, name, kind, range and field of the settings. Then unit tests can check
  that ids do not repeat, names are under 32 characters, defaults are inside their range, and every look arrives whole
  through the panel's values and back.
- `version.h` holds only `#define`s, because the resource compiler reads it too. `static_assert` in `plugin.cpp` that its
  numbers equal the SDK's flags: a mismatch otherwise shows only when After Effects loads the file.
- Copy the small general files (threads, memory, waiting) from the nearest plugin and trim them; do not make a shared
  library until two plugins really change together. Change nothing in the plugin they come from.
- Out of git: `out/`, the SDK, logs, and any clip or picture that belongs to the person.

## Build script

- Tests and command line program: recompile a source only if it, any header or the script is newer than its object.
  The plugin always from nothing, so that what is delivered never holds an old object.
- Run the tests as `<exe> <part> <parts>` in 8 processes at once, and `-Only <text>` for the few of the moment.
  Touch `$process.Handle` after `Start-Process`, or the exit code is lost and a crash passes for success.
- `-Probe` builds a second plugin in its own folder with one extra `#define`, where a control's value presses a
  button (see "Press a button" in `ae-plugin-test`). It is never the one that is delivered.
- `/W4 /WX /fp:precise /MT`. The SDK's folder is an option; its headers go in `/external` with warnings off.

## Command line program

`render` with any control by name, `sheet` (one row per input, one column per look, the original first), `bench` at
1920x1080 (the middle and the best of several), `sample` (an input drawn by code, with skin, sky, a gray ramp and
lights: it needs no license), and `half` (references for half resolution).

## Rule tests

With several effects or engines, write each rule once and run it over all of them, at their strongest settings: a new
one is then covered from its first day. Those that found faults:

- empty layer, 1x1, one row, one column; a layer much smaller than what the effect reaches
- 0, 1, 1e9, -1, infinity and not-a-number: the output has no broken value
- nothing changes with Mix at 0 or a black mask; half a mask changes only its half
- a crop equals the same part of the whole; one thread equals many
- half resolution looks the same as the whole one reduced
- values above white keep their order; a transparent edge gets no dark or bright line
- cancelled in the middle, it stops and hands over nothing

## Decisions and notes

- `docs/<date>-decisions.md`: each choice made without the person, why, and what it costs if it was wrong. They can then
  correct one without reading the code.
- `docs/ae-notes.md` in two parts, **checked** (how, in which version, which date) and **not checked**. What is not in
  either has not been thought about.
