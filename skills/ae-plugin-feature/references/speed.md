# Make an effect faster

What worked, and what did not, in the effects of several plugins at 1920x1080 on the processor. Times depend on the
computer.

## Before

- Set a goal by kind of effect (30 ms for a glitch, 100 ms for light were reachable) and measure each look, not only the
  default: the slowest one is what a person will complain about.
- Keep the old version callable and compare **bit for bit** over many random settings, sizes and crops while you work. If a
  change must alter the picture, say by how much, and have it approved if it can be seen.
- Rewriting the arithmetic (wider registers, fused multiply-add, blurs at another size) cannot stay bit for bit. Fix a
  tolerance before starting, keep the old program, and compare every look on two real 1080p pictures after each step. In
  one plugin 54 looks ended within 3 steps of 255, and the same check caught a shortcut that moved glows by 10.
- Measure the middle and the best of several runs, with nothing else running. If the computer cannot be left quiet, run the
  old and the new program in turns on the same picture and compare the best of 5: single runs there varied by a quarter.
- Then measure in After Effects too: its
  copies and conversions count, and the render queue with multi-frame rendering on takes about a third of the time per
  frame (50-54 ms against 117-168 in one plugin). Change the content each time, or the disk cache answers.

## What helped

1. **Compute once per block, dot, line or cell** what does not change inside it, instead of once per pixel.
2. **Copy less.** Return and pass the large picture by move. A copy on one thread was a good part of the frame.
3. **Several numbers at a time,** in one small header of operations: SSE2 (4 floats), which every 64-bit processor has, or
   AVX2 (8 floats, `/arch:AVX2`), which Adobe lists as a requirement of After Effects 2025. If it must also load in an older
   version, do not build everything with AVX2. Check the processor before registering the effects.
4. **Walk memory in its order.** For vertical passes take 4 to 8 columns together instead of one at a time.
5. **Store the choice, not the result:** which triangle or cell is visible at each pixel, and shade once at the end.
6. **No branches in the innermost loop** (minimum, maximum and masks instead of `if`).
7. **Skip what is neutral:** a stage at zero must cost nothing.
8. **Add wide blurs up while they are small.** For a glow made of several blurs, halve the picture step by step, add each
   blur at the size that is enough for it, and enlarge the sum once on the way back, not each blur by itself. Halve with
   weights 1-3-3-1, so that a light that moves does not go in steps. How soon to change to a smaller size decides the picture:
   try it against the references.
9. **Row by row instead of whole pictures.** Let a stage hand over a function that adds its row `y` to a buffer. Bending,
   darkening and the final mix then share one row in the cache, with no large pictures in between.
10. **A table for what depends on one number,** such as the brightness of rays by angle, made once per frame.

Together, 3 and 8 to 10 made a pack of light effects 2 to 5 times faster in most looks. Shifting red and blue
apart by a long way stayed the slowest: it reads many samples per pixel.

What did not pay: radix sort instead of the library's for short rows, aligned loads, and keeping the memory of each
band from one frame to the next.

The graphics card was used for finding movement, which repeats many times per pixel. For light passes the trip there and
back was estimated, not measured, to cost what it saves. Without a card or after a failure the processor must give the
same picture.

## Faults that speed work brought

- **The number of samples changed how far something moved,** so the look depended on resolution. The distance comes from
  the setting; the samples only divide it.
- **Bands in 8 bits** in soft glows: add a little noise tied to the position before rounding.
- **A test against the peak** fails when the look itself swaps bits, although nothing can be seen: compare the mean there.
