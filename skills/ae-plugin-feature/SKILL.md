---
name: ae-plugin-feature
description: Checklist to code, debug, speed up and check a native After Effects effect or panel in C++ whose design is already decided - how to lay out a new plugin, the places to touch for a control or a look, the rules the picture must keep, how to make it faster, and the SDK mistakes that cost the most. Use it when setting up a new plugin's project, when writing or reviewing the code of a control, engine, look, button or panel, when it is slow, and when something fails - "the effect crashes", "differs in preview", "cambia con la resolución", "sale distinto al recortar", "el panel no se actualiza", "va lento", "crea el proyecto del plugin", "new parameter breaks old projects". Not for designing: when the question is what to add, how it should look or which controls it needs, work from the project's code and design documents instead.
---

# Code and check a change in an After Effects plugin

The costly mistakes in this work are finding out late that a look is not what the person wanted, or
that After Effects behaves differently from the unit tests. The order below puts both answers early.

| Read | When |
|---|---|
| `references/new-plugin.md` | setting up a new plugin, or adding a second effect to one |
| `references/sdk-pitfalls.md` | before changing rendering, controls, flags or a panel; on an error, a black frame or a stale panel |
| `references/speed.md` | the frame takes longer than the goal |

## Order

1. **Design, approved first, without this skill.** When it was measured, it made design slower and
   no better, because the project's own code and design documents already say what matters.
2. **Core with tests.** Write the drawing code with no After Effects headers, plus a small command
   line program that renders an image with it. Then nearly all the work can be tested in seconds.
   If a doubt about After Effects decides how it must be built, answer it first with a throwaway test.
3. **Contact sheet.** Render the new looks over two or three inputs into one image with the command
   line program and show it **before** touching the panel. Change it until approved.
4. **Panel.** Add the controls, presets and rules for greying (list below).
5. **Reference images.** Store the approved looks as golden images only after approval. A reference
   nobody approved protects a mistake.
6. **After Effects.** Build, install and test with the `ae-plugin-test` skill, without a window.
7. **Speed** of every look at 1920x1080, against the goal.
8. **Look, once,** at what a script cannot see. Then update the user guide and the notes.
9. **Ask** before merging. It is the user's decision, even when everything passes.

Work on a branch, with a commit for each step that stands on its own.

## Places to touch

Miss one and the tests may still pass while the panel is wrong. For a control:

- settings of the core: field, default, limits, and a clamp for values out of range
- the command line option that sets it
- control id: **append only**. Ids and menu numbers are stored in projects; changing one breaks them
- creation in the panel, the reading into settings, and the rule that greys it
- is it of the look or of the shot? Applying a look must not touch the controls that a person sets for each clip
  (exposure, seed, mix, layers chosen)
- presets: does each old preset still mean the same with the new default?
- tests: default, limits, greying, presets
- After Effects tests: a case that uses it
- the user guide

For a look: the preset itself, its golden images, the script that checks presets, the script that
renders each one, the guide. If the drawing now reaches outside the layer or depends on time, also
the rectangles and the cache key; see the pitfalls.

## Rules the picture must keep

Turn each into a test for the new code.

- **Same picture at any preview resolution.** Sizes are in layer pixels, or a share of the layer's height,
  scaled when drawing; choose one for the whole plugin. Thin lines and tight light are where this fails, and
  also a count of samples that changes how far something moves.
- **Anchored to the layer,** not to the rectangle asked for: a crop equals the same part of the whole.
- **The same with any number of threads and any order of frames.** A frame depends only on the
  project; random numbers come from position, frame and seed. If it needs the frames before it, as a
  datamosh or a feedback does, resuming from a stored one must equal going straight.
- **Old projects look the same.** New controls start at the value that changes nothing.
- **Alpha respected,** with transparent and half-transparent edges and an empty layer.
- **A greyed control does nothing.** If moving it changes the picture, the rule is wrong.
- **Values above white** in 32 bits keep their order and are not cut.
- **Bounded time and memory** at the worst setting on a large layer, and it stops when cancelled.
- **No failure reaches After Effects:** exceptions become an error code.

Test extremes together: smallest size with highest count, 1x1 layer, empty layer, all black, all
white. With several effects or engines, write each rule once and run it over all of them.

## Write down what was learnt

When something new is learnt about After Effects, write it in the project's notes with how it was
checked, and mark what is only a guess. These notes are what saves time in the next function. If it
would hold for any plugin, add it to the pitfalls too.
