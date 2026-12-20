# Option D with retained LVGL widgets

On Apple Silicon macOS with Xcode Command Line Tools, run these commands from the project root.

```sh
./vid-lvgl-counter/build.sh
.build/vid-lvgl-counter/counter
```

The build stages the original [counter view](../vid-counter/app.zig) and [entry point](../vid-counter/main.zig) unchanged alongside the LVGL implementation of [vid.zig](vid.zig). It uses the existing LVGL build in library-only mode. Edit the shared view to change both applications.

On first use, the backend mounts LVGL flex containers, buttons and labels. Later calls reuse widgets by position and update changed label strings. An LVGL click is returned once by the corresponding button. A second pass updates earlier labels before the window waits for input. Keep side effects inside button actions.

This prototype supports a fixed tree, fixed layout options, up to 128 nodes, 31 nested containers and 511-byte labels. It does not reconcile conditional layouts or keyed lists. The event loop waits for input, so animation and timers would require timed wakeups.

The build tests synthetic pointer presses and releases, widget identity, label output, partial texture uploads and zero uploads for an unchanged view. Raylib still draws the cached texture on presentation.

## Compare

Run `./vid-counter/build.sh` and `./vid-lvgl-counter/build.sh`, then `./vid-lvgl-counter/compare.sh`. The first PID is Clay, the second LVGL. The script prints executable bytes and samples RSS in KiB and CPU at 3, 8 and 13 seconds before closing both windows. Idle samples do not measure interactive performance. The two backends use different fonts and drawing paths.
