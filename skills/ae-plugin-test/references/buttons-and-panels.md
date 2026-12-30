# Test buttons, windows and panels with a script

What a script without a window cannot do directly: press a button of the effect, use a dockable panel, Undo.

## Press a button of the effect, without a window

ExtendScript cannot press a `PF_Param_BUTTON`. Build a second copy of the plugin with one extra `#define` (a "probe"
build, in its own folder) where a value out of the usual range in some harmless control, such as Seed, presses it:

- `9100 + n` runs what Browse does up to its window, and writes what it got to `frame-<n>.png` and `.txt`; other
  hundreds press other buttons. The folder comes from an environment variable set by the test.
- In that build a button never opens a dialog: it writes the result or the error to a file.
- The script deletes the answer first, sets the value, and takes a missing file as a failure.
- Test the ordinary build too, in a run of its own, and never deliver the probe one.

Cases that found faults: the frame in 8, 16 and 32 bits equals what After Effects shows without the effect; an animated
effect above, at a time that is not 0; a mask; all of the layer hidden; a very wide, very tall and 4x4 layer; a time
outside the layer; the file of the clip lost; the layer turned off; a text; a slow effect above (Median, 1080p).

## Drive a panel with window messages

It needs an After Effects with a window, but not the mouse, the keyboard or permission for the screen. Do nothing if one
is already open, and end only your own.

1. Start `AfterFX.exe empty.aep` with the plugin in place and wait for the title to show the project.
2. Steps on the project go as scripts: `AfterFX.exe -r step.jsx`, a path with no spaces. It reaches the open one.
3. Let the panel mark its window (`SetProp` with a name of its own) and find it with `EnumChildWindows` and `GetProp`.
4. Press with `PostMessage`: `WM_LBUTTONDOWN` and `UP`, wheel, right button. Work out each point from the panel's size
   and `GetDpiForWindow`, counting from the right or from below where the panel does.
5. Picture it with `PrintWindow(…, 2)`, which works with the window covered. Read the pictures.
6. Menus are windows of class `#32768` and take arrow and Enter messages; dialogs are `#32770` and take `WM_COMMAND`.
7. After each step, list the windows of the process. An unexpected dialog explains failures that look random.
8. Close it as a person would and check that it ends with code 0. A forced close makes the next start offer a repair.

Give the panel's own files another folder through an environment variable, so that a test never touches what the person
saved. Worth trying: closing the panel while it draws, a layer deleted right after the click, closing After Effects half
way, a damaged file among the saved ones, the same name twice, and No and Cancel in every question.

## Undo

`app.executeCommand(16)` ends an After Effects without a window. Use the windowed one above.
