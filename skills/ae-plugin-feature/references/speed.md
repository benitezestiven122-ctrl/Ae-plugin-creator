# Make an effect faster

What worked, and what did not, in the effects of several plugins at 1920x1080 on the processor. Times depend on the
computer.

## Before

- Set a goal by kind of effect (30 ms for a glitch, 100 ms for light were reachable) and measure each look, not only the
  default: the slowest one is what a person will complain about.
- Keep the old version callable and compare **bit for bit** over many random settings, sizes and crops while you work. If a
  change must alter the picture, say by how much, and have it approved if it can be seen.
- Measure the middle and the best of several runs, with nothing else running. Then measure in After Effects too: its
  copies and conversions count, and the render queue with multi-frame rendering on takes about a third of the time per
  frame (50-54 ms against 117-168 in one plugin). Change the content each time, or the disk cache answers.

## What helped

1. **Compute once per block, dot, line or cell** what does not change inside it, instead of once per pixel.
2. **Copy less.** Return and pass the large picture by move. A copy on one thread was a good part of the frame.
3. **Four pixels at a time** with SSE2, which every 64-bit processor has, in one small header of operations.
4. **Walk memory in its order.** For vertical passes take 4 to 8 columns together instead of one at a time.
5. **Store the choice, not the result:** which triangle or cell is visible at each pixel, and shade once at the end.
6. **No branches in the innermost loop** (minimum, maximum and masks instead of `if`).
7. **Skip what is neutral:** a stage at zero must cost nothing.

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
