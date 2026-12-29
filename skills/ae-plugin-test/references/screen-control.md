# Controlling After Effects on the screen

Only for what a script cannot check: Undo, greyed controls, custom-drawn rows, menus as the user
sees them, playback with the space bar. List those checks first and do them in one sitting, so that
the person loses the screen once and for a short time.

## Before

- Have everything ready: project open with `open-ae.ps1`, frames already approved from the PNG.
- After Effects panels are drawn by the program itself: they give no element list and refused clicks
  sent in the background. Screenshots and the menu list do work in the background, so use them
  freely for looking. Clicking in a panel needs full control of the screen.
- Ask for full control once, saying what for and for how long. If nobody answers, do not ask again:
  finish the rest and report which check is pending.

## During

| What you see | Cause | What to do |
|---|---|---|
| Menu entries greyed, scripts do not start | the Home screen is open; a window screenshot may not show it | close it with its cross, or open a project with `open-ae.ps1` |
| File > Scripts greyed in the background | it needs the window in front | do not use the menu: `run-ae.ps1` |
| `AfterFX.exe -r script` does nothing, or opens another copy | it does not reach a window started with `-m` | `run-ae.ps1` |
| "mouse button is down", "pointer is not where..." | the person is using the mouse | take a screenshot, then repeat the step; if it goes on, stop and tell them |
| The program does not respond in the middle of a drag | it is rendering | wait, take a screenshot, go on from what it shows |
| Effect Controls empty | no layer selected | click the layer in the timeline |
| "Crash Repair Options" at the start | an earlier forced close | "Continue"; the other buttons change the preferences or the plugins. `app_click` does it in the background |

- Take a screenshot before trusting a coordinate: panels move with the workspace.
- Drag a number slowly in several steps; a jump may count as a click and open the text field.
- The interface may not be in English. Go by place and icon, or by the menu list, not by the text.
- Never choose Save for a project that is not yours, and do not change the user's preferences.

## After

Release control of the screen at once, say so, and close only the window you opened.
