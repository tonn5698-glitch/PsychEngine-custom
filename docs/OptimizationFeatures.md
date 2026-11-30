# Optimization Features

This document summarizes custom engine optimization behaviors and gives mod authors guidance on using them safely.

## Instant reload / cache reuse

The custom build can reuse cached sprite and sound assets when restarting/retrying a song, reducing repeated loading work. This is a performance behavior, not a guarantee that every asset stays cached: cache invalidation, memory pressure, song/mod changes, and asset lifecycle still apply. Keep assets reasonably sized and avoid assumptions about cache persistence.

## Loading pipeline

The custom LoadingState coordinates required assets and tracks loading progress. The fork has safeguards around concurrent loading counters and required cache verification. Mod loading screens may use `data/LoadingScreen.hx`, with optional `loadingScreen.json` configuration when the script override is not active. A loading screen should remain lightweight and avoid blocking operations.

## Render Studio

- PNG/BMP: frame-by-frame image sequence.
- Raw RGBA stream: contiguous raw frames; this is not a compressed video container.
- Worker count: more parallel image-writing workers can improve throughput but consume memory and I/O bandwidth. Stream output is sequential.
- Resolution/FPS: increasing either raises rendering time, storage use, and memory pressure.

## Mod author recommendations

- Prefer compressed, appropriately sized assets and avoid unnecessary duplicate textures.
- Limit large preload lists to assets actually needed by the song or stage.
- Keep script callbacks short; avoid tight loops and synchronous file access on every frame.
- Use callbacks for timing instead of polling or sleeps.
- Test songs repeatedly, including transitions, retries, and songs with different characters/stages.
- Measure performance on the target device rather than assuming desktop metrics.
