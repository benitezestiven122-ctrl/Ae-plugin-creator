---
name: ae-plugin-test
description: Build, install, test and look at an After Effects plugin (.aex) on Windows, mostly without a window or the mouse. Use it whenever an After Effects effect or script must be checked in the real program - "pruébalo en After Effects", "instálalo", "compila el plugin", "sale negro", "no se ve el efecto", "comprueba el panel", "run the smoke test", "render a frame in AE", "why is the effect black or stale" - and before driving After Effects with computer use, because nearly everything can be done faster by a script. Also covers writing a project's After Effects tests, trying a plugin that is not installed, pressing its buttons or panel from a script, comparing frames with a reference, and the few checks that do need the screen.
---

# Test an After Effects plugin

After Effects can run a script in a process of its own with no window. It loads the plugin that is
installed, leaves any After Effects the user has open alone, and needs no permission to use the
screen. Driving menus by mouse took minutes per attempt and broke whenever the person touched the
mouse; the windowless run takes 15 to 75 s and does not break that way. So:

1. **Script without a window** for everything a script can see: errors, frames, values, renders.
2. **Read the PNG** the script saved to judge how it looks.
3. **Screen control** only for what is left: Undo, greyed controls, custom-drawn UI, playback.

Scripts below are in this skill's `scripts/`. Run them with
`powershell -NoProfile -ExecutionPolicy Bypass -File <script> ...`.

## 1. Build and install

- Run the unit tests first. They are faster than After Effects and say more when they fail.
- See what is open and whether it is current:
  `ae-status.ps1 -Plugin MyPlugin.aex`
- A plugin is loaded when After Effects starts, and Windows then locks the file. To install over it
  every After Effects that loaded it must be closed. If it is the user's window, ask them to save
  and close it; closing it yourself can lose work. A window you started, with nothing of theirs in
  it, you may close by its process id. Ask it to close first (`CloseMainWindow()`): a forced close
  makes the next start stop at "Crash Repair Options", which the person would meet. If you had to
  force it, open After Effects again, press **Continue** there (`app_click` does it in the background;
  the other buttons reset preferences or turn plugins off) and close it normally.
- Keep a copy of the last good `.aex` before replacing it, outside the Plug-ins folder. Two copies
  under Plug-ins or MediaCore make After Effects load only one, perhaps the old one.
- Writing to `Program Files` needs administrator rights: ask first. A folder link from
  `Plug-ins\<Name>` to the build output, made once, makes every later build the installation.

### Or only while it is tested

A project that is not installed for use is tested with one command, which puts the plugin in place, runs the
scripts, takes it away even if they fail, and judges logs and frames:

```
verify-plugin.ps1 -Out out\ae -Install out\aex\My.aex -Folder <plug-ins folder> tests\ae\smoke.jsx tests\ae\looks.jsx
```

- Without `-Install` it tests what is already installed. `<plug-ins folder>` is one where writing needs no
  administrator, such as the target of a folder link under `Plug-ins`.
- It refuses to replace a file that is there. If it says `STILL INSTALLED`, tell the user: their next After Effects
  would load it.
- Several projects may share that folder. Look at it first, and do not take away what another one put there.
- To try a new version of a plugin that is installed for use, the project's own `verify.ps1` moves the installed file aside,
  outside the Plug-ins folder, and puts it back in a `finally`. It stops if a copy from an earlier run is still there, or
  if any After Effects is open. Tell the person not to open After Effects until it ends.
- An After Effects that you did not start may be another session's test, which opens and closes one after another. See who
  started it with `Win32_Process` (`ParentProcessId`, then that one's `CommandLine`), leave it alone, and begin when none
  has been open for a minute or more, not at the first gap.
- A process that has ended can stay in the list, with `HasExited` true. It holds nothing: do not count it as open.
- Call this script from the project's own `verify.ps1`, which only draws the references. Do not copy it in.

## 2. Run the scripts

`verify-plugin.ps1` uses this one, which also works alone:

```
run-ae.ps1 [-Timeout 110] [-Parallel 3] a.jsx b.jsx c.jsx
```

It prints one line per script and exits with 1 unless all are `ok`:

| Result | Meaning | Next |
|---|---|---|
| `ok` | the script reached its end | read the script's own log: `ok` does not say its checks passed |
| `ERROR` | it threw; message and line follow | fix the script or the plugin |
| `CRASH` | After Effects ended before the script did | read the exit code it prints and the table below, then suspect the plugin |
| `HANG` | stopped at the timeout | a dialog, or a render that does not end |

Independent scripts go in one call so that they run at once. Each instance took about 2 GB of
memory with a small composition: keep `-Parallel` at 3 or less, and lower if memory is short. Two scripts that write the same
folder must not run together.

After Effects runs on a Windows desktop of its own. Do not start `AfterFX.com -noui` by hand: its hidden
windows can take the keyboard, and one key pressed by the person ends it with exit code 1, at a
different place each time.

Alerts are written to the output instead of waiting for a click. A script can ask
`$.getenv("AE_WINDOWLESS")` to know that it has no window.

**What does not work without a window** (tried one by one in 25.3):

| Call | Without a window | Do this |
|---|---|---|
| `app.newProject()` | ends After Effects | it starts with an empty project; to empty it, remove the items one by one |
| `app.executeCommand(...)`, tried with Undo | ends After Effects | skip it and log `NOT CHECKED`, or use a windowed After Effects of your own (`references/buttons-and-panels.md`) |
| `alert`, `confirm`, `prompt` | wait for ever | `run-ae.ps1` replaces them |
| render queue, `saveFrameToPng`, `openInViewer`, `purge`, multi-frame switch, `project.save` | work | |

A check that was skipped has not passed. Say so in the log and to the user.

## 3. Write a test script

For the tests a project keeps, copy `assets/common.jsxinc` to its `tests/ae` and start each script with it: a
`run(name, steps)` where a step that fails does not stop the others, `save`, `pair`, `check`, `control` and
`maskOn`. For one quick look, start from `assets/look.jsx`: it applies the effect with some values, saves a
frame and a project. What both do, and why it matters:

- It refuses to run in a project that is not empty, so that it can never touch the user's work.
- It logs each line at once, because a crash loses whatever was not written.
- It finds a control by group and name: names repeat between groups.
- It deletes the old PNG and then waits for the new one to stop growing: `saveFrameToPng` returns before the file
  is complete, and an old file of the same name would pass for the new one.
- `"text" + [1, 2]` throws in ExtendScript; use `String(value)`.

End each test's log with `finished with N error(s)`: a missing last line is a failure.

A good set for an effect: (a) frames of each feature in 8, 16 and 32 bpc, at two times, at half
resolution, with a mask, and with an effect before it that enlarges the layer; (b) every preset
writes the values it should; (c) the same frames alone, in sequence, and with multi-frame rendering
on and off, which must be identical; (d) a masked layer against a composition that holds it, and a layer
control with none, another size and the layer itself; (e) saved, opened again, with every value and frame equal.
Watch a new test fail once, with a wrong value put there on purpose.

Buttons, windows and panels: `references/buttons-and-panels.md`.

## 4. Compare frames

Compare with an independent renderer (a command line build of the same core) rather than by eye.
`compare-frames.ps1 list.pairs` reads lines `a.png b.png mean peak`, in steps of 255; `different` as the mean asks
that they are not equal. `verify-plugin.ps1` runs it by itself on what `pair` wrote.

When they differ, suspect the reference too. After Effects does things that look like plugin bugs:

- At half resolution it **keeps the last pixel of each pair**; it does not average. Shrink the
  reference in the same way.
- `saveFrameToPng` stores colour multiplied by alpha, and in 32 bpc divides it by 10.
- Point controls and the layer origin arrive in preview pixels when it renders.

Do not raise the tolerance to make a failure go away: find which side is wrong first.

## 5. Look at it

Read the PNG first. For the program itself, open the project the script saved:

`open-ae.ps1 look.aep` prints the process id when the window is ready. Opening a project skips the
Home screen. The selection is not kept, so Effect Controls is empty until the layer is clicked.

Read `references/screen-control.md` before using the screen. Close only the window you opened, by
its process id, when you finish.

## When the effect is black, missing or old

Go in this order; the first one was the cause most often:

1. `ae-status.ps1 -Plugin X.aex`: `STALE` means the open After Effects has another build in memory
   than the one on disk. The person saves under another name (the older plugin can drop the values
   of controls it does not know) and restarts it. `current` rules this cause out, whatever the file dates
   say: copying a file changes its date. Several copies, or `NOWHERE`, is an installation problem.
2. Run `assets/look.jsx` without a window. If its frame is right, the plugin is right, and the fault
   is in the open session: old instance, cache, or that composition.
3. If the frame is wrong too, the message names the cause more often than not. After Effects shows
   it as a dialog, so ask the user for a screenshot of any they saw. The usual rendering
   mistakes are in the `ae-plugin-feature` skill, `references/sdk-pitfalls.md`.

## Report

Say what ran, the counts, and what was not checked. "The tests pass" and "I looked at it in After
Effects" are different claims; make only the ones that are true.
