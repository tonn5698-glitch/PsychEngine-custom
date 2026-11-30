# PsychEngine-Custom Modding Documentation

## Mod folder layout

A mod normally lives under `mods/<mod-folder>/`. Engine asset resolution is mod-first; assets can use conventional folders such as `images/`, `sounds/`, `music/`, `data/`, `scripts/`, `stages/`, `characters/`, and song/chart folders. Keep filenames and case consistent across platforms. Enable the mod through the engine's mod selector/list and check that its assets are resolved from the intended folder.

## Lua scripts

Lua support is build-flag dependent (`LUA_ALLOWED`). Scripts use the Psych Engine callback model: `onCreate`, `onCreatePost`, `onUpdate(elapsed)`, `onUpdatePost(elapsed)`, `onBeatHit`, `onStepHit`, `onSectionHit`, `onEvent(name,value1,value2)`, `onDestroy`, and other callbacks exposed by the Lua runtime. Callbacks and API availability can vary by fork/build. Prefer the engine's bundled examples and existing scripts as the authoritative reference. Avoid blocking loops; use timers, callbacks, and elapsed-time updates.

## HScript

HScript support is build-flag dependent (`HSCRIPT_ALLOWED`). The engine uses HScript hooks in some custom states, including the mod loading-screen hook `mods/<Mod>/data/LoadingScreen.hx`. The script can override its UI hooks and use exposed state variables/functions documented in the relevant engine source. HScript and Lua are separate runtime environments; APIs exposed to one are not necessarily available to the other.

## Events

Chart events are data-driven. Event name and parameter fields must match the event handler. Custom event scripts should validate values and provide safe defaults. The engine's built-in event implementations and example charts are the best source for exact names and parameters for the current fork.

## Engine APIs and custom features

Use the source and the docs in this folder for exact fork-specific API behavior. Custom APIs are not guaranteed to match upstream Psych Engine or other forks. Document function signatures, callback context, availability flags, and examples whenever adding an API. Existing custom documentation includes `LoadingOverlayModding.md`, `VideoManager.md`, and `EditorExtensions.md`.

## Gameplay Recorder and Render Studio

Render Studio supports image-sequence export (PNG/BMP) and a raw RGBA recording stream. The stream is a frame-data output and requires an external media conversion workflow; this engine does not encode it into a video file. Recording is ordered and uses one writer. PNG/BMP sequences can use configured export workers. Recorder input files are selected in Render Studio and are used to replay gameplay inputs during rendering.

## Testing and troubleshooting

- Test on the intended device and build flags; desktop behavior is not a guarantee of Android behavior.
- Verify asset paths and mod enablement before debugging script callbacks.
- Check engine logs for script errors and missing assets.
- Avoid expensive synchronous asset loads and filesystem operations during frame callbacks.
- Keep custom scripts compatible with the runtime flags enabled by the target build.
