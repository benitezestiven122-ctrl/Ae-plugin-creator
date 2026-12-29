# After Effects SDK: what cost time

Seen in After Effects 25.3 on Windows with the C++ SDK, unless marked as documentation. Guide:
<https://ae-plugins.docsforadobe.dev/>.

Contents: rendering · cache and time · geometry · depths and alpha · controls and panel · build ·
threads and errors

## Rendering (Smart Render)

| Symptom | Cause |
|---|---|
| Black, internal error about `GuidMixInPtr` | with `I_MIX_GUID_DEPENDENCIES`, `GuidMixInPtr` must be called in **every** PreRender, even with a constant |
| "must check out at least one input before the output" (25 :: 244), empty frame | `checkout_output` goes after `checkout_layer_pixels` of some input |
| Blocks cut at a mask's edge | input rectangles arrive cropped to the mask; widen the output up to the layer's limits |
| Glow cut at the layer's edge | enlarge `result_rect` and `max_result_rect` by the reach at the preview's resolution, and set `I_EXPAND_BUFFER` |
| Risk of a crash on an empty layer (from the headers) | with `I_EXPAND_BUFFER` the input world may be missing: draw nothing |

- After Effects numbers the controls from 1; 0 is the input layer. One off when checking out a layer control gives an
  error or no frame, and only in the cases that use another layer: unit tests do not see it.
- PreRender gets no parameters: read them with `PF_CHECKOUT_PARAM`, and check in what you check out.
- Ask in PreRender for every layer you will read. An empty rectangle asks only for its size.
- `result_rect` stays inside the request; `max_result_rect` does not depend on the request.
- Rectangles are in layer coordinates at the preview's resolution and can be negative.

## Cache and time

Mix into the GUID whatever changes the picture and is not a parameter: the time when something moves,
a constant when nothing does. Then a still layer is not drawn again for every frame. This works with
multi-frame rendering; `NON_PARAM_VARY` would need deciding in the interface instead.

`current_time / time_scale` is in seconds, in the layer's own time.

## Geometry

- `in_data->width/height` is the full layer; `downsample_x/y` gives preview pixels per layer pixel.
- Point controls: **when rendering**, in preview pixels and shifted by `pre_effect_source_origin`.
  **In the panel**, in full layer pixels with no shift. Mixing them up moves the point at half
  resolution only.
- Preview shrinks its input by keeping one pixel in each group, not by averaging.

## Depths and alpha

- 8 bit 0-255, 16 bit 0-**32768**, 32 bit float; ARGB; rows advance by `rowbytes`, not by width.
- The effect receives straight alpha (inferred from the headers and confirmed by comparing frames).
- `REVEALS_ZERO_ALPHA` is needed to keep colour under alpha 0.

## Controls and panel

- Give every control, group end included, a fixed id. Ids and menu positions are saved in projects.
- Text is Windows-1252: `×` and `°` need its codes. Menus are split by `|` and count from 1.
- A preset menu: `PF_ParamFlag_SUPERVISE`, then write in `PF_Cmd_USER_CHANGED_PARAM` and mark
  `CHANGED_VALUE` only where the value differs. One Undo brings everything back.
- Greying: `SEND_UPDATE_PARAMS_UI`, then `PF_UpdateParamUI` on a copy for **all** controls every
  time. After an Undo the flags can say one thing and the panel show another.
- That call also sends whether the row is unfolded: create sliders with `START_COLLAPSED` or they all
  open at the first change.
- A plugin cannot add or remove keyframes: on an animated control the value becomes a key.
- A custom-drawn row must do without its drawing if a suite is missing.

## Build

- PiPL: `cl /EP` → `PiPLtool.exe` → `cl /EP` → `rc`. Its flags and version must match the code's, so
  keep them in one header of `#define`s that both read.
- The match name is stored in projects: choose it once.
- The SDK may not be redistributed: keep it out of the repository and take its folder as an option.
- `/fp:precise` and no fast-math, or pictures differ between builds and thread counts.

## Threads and errors

- `SUPPORTS_THREADED_RENDERING` only with no writable globals and no sequence data.
- Check `PF_ABORT` in long loops and return `PF_Interrupt_CANCEL`; never hand over half a frame.
- Catch every exception at the entry point; no memory is `PF_Err_OUT_OF_MEMORY`.

## Frames that depend on other frames

Checked in After Effects 2025 on 2026-12-29 with a throwaway datamosh, 8 bits, no graphics card.

- Ask for every frame in PreRender (`checkout_layer`, one id each): 53 took 0.6 ms. After Effects draws
  only those whose pixels are read, so skip `checkout_layer_pixels` for what is already stored.
- The pixels of an id can be read **once per render**. A second read gives error 3, even after check-in:
  keep what was read until the render ends. To be able to start over (the graphics card failed), ask in
  PreRender for each frame twice, under two ids.
- Another layer asked for before the zero of the layer with the effect comes empty, unless that layer has
  time remapping. A layer control with nothing chosen gives `ref_width` 0 for an empty rectangle.
- Keep the last picture as well as one every few frames: playing in order is then one step a frame.
- `PF_GetCurrentState` of the layer at each time makes the key without drawing. Chain the keys: the key
  of frame N includes that of N-1. It takes about 3 ms per frame the first time.
- `AEGP_ComputeIfNeededAndCheckout` needs its receipt pointer to be null on entry, or it gives error 3.
- The Compute Cache throws entries away early when several frames render at once. 60 frames at 1080p took
  46 s with it and 12 s with a bounded store of our own (one run each).
- Never hold a lock of ours while calling the host.
- To time the render queue, change the content each time: the disk cache serves a repeated one.

## Several effects, and pictures from other layers

- Several effects fit in one file with one PiPL and one registration each, with its own entry point.
- A composition used as a layer keeps drawing past its own end. If the clip inside is trimmed there, it
  arrives transparent, with no error: decide what to show then.
- In a script, removing an effect invalidates variables that hold others of the same layer. Remove first, then
  find or add.
- A script that finds an effect to reuse must also turn it on: it may be off, and the change would not show.
- Do not return a large picture from a const reference: the copy, on one thread, was a good part of the time
  at 1080p. Take it by value and move it.

## Native panel (AEGP)

- `AEGP_PanelSuite1` gives a real After Effects tab. Subclass the window it hands over and draw in WM_PAINT;
  a 33 ms timer works. `GetDpiForWindow` gives the true scale.
- `AEGP_ExecuteScript` from a button applies an effect to the layer.
- Read the values of effects **only from the idle hook**. From a window message After Effects opens an error,
  "no current context", and the read ends with error 3. Let a click leave an errand and call
  `AEGP_CauseIdleRoutinesToBeCalled`.
- Test it without the mouse: open a project with `AfterFX.exe -m`, show the panel from an idle hook, find
  its button by its text, `PostMessage` BM_CLICK, and capture with `PrintWindow`. `-r script` opens no window.
- In each test step, list the windows of the process: a dialog in the way explains failures that look random.
- Docking by dragging and restarting with the panel open work (tried by hand). Not checked: a text field.

## Testing without a window

- `app.executeCommand` (Undo is 16) and `app.newProject()` end a windowless After Effects. Test Undo in a
  windowed one: `AfterFX.exe project.aep`, then `AfterFX.exe -r script.jsx`, with no spaces in that path.
- After a bad exit the next windowed start offers to repair itself. Press only "Continuar": the others touch
  the preferences. Then close it well, so that the person does not see it.
- `saveFrameToPng` in a 32 bit project stores the colour divided by 10.
