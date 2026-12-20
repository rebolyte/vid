# Same todo view, two native backends

Run on Apple Silicon macOS with Xcode Command Line Tools, Python 3 and SDL2 (tested with Homebrew SDL2 2.32.10 and its static library).

```sh
./todo-comparison/build.sh
.build/vid-todo-clay/todo &
.build/vid-todo-lvgl/todo
```

The build copies [app.zig](../vid-todo/app.zig) unchanged into both build directories with [one test runner](main.zig). It stages the [model](../vid-todo/model.zig) with separate default folders under `~/Library/Application Support/` named `VID Todo clay` and `VID Todo lvgl`. Both use the same JSON format. Set `VID_TODO_DIR` to use a different directory. Only one process can own a directory at once.

- [Raylib + Clay](../vid-todo-clay/vid.zig) recomputes layout and redraws the 640 × 640 window on events. The field handles ASCII insertion, cursor movement, deletion and paste in Zig.
- [LVGL + SDL2](../vid-todo-lvgl/vid.zig) retains keyed LVGL widgets, including a text area. SDL2 supplies the window, events and presentation. Only invalidated rectangles are uploaded to the texture. The whole cached texture is presented.
- Both use the original input-driven updates, a 64-character ASCII draft and six tasks per page. Neither uses automatic dependency tracking. The component APIs implement this specific layout. General layout and arbitrary component ordering are outside this experiment.

The build runs hidden scenarios in temporary directories. They exercise submission via the field and button, duplicate titles, deletion, completion, filtering, process restart, clearing completed tasks and paging. Clay checks stable logical IDs. LVGL checks retained object identity and zero uploads on an unchanged view.

## Benchmark

Run `./todo-comparison/compare.py`. Leave the two sequential idle windows untouched. The script seeds a temporary file with 1,000 tasks, samples process RSS and CPU at 3, 8 and 13 seconds, and runs three hidden trials per backend. Each trial times 21 synthetic press/release pairs on the first task and verifies the resulting JSON. Each pair includes two presentations, application updates, serialization and a synced, atomic file replacement. Presentation times include Raylib's EndDrawing or SDL's RenderPresent only. The two APIs may block at different places in their graphics pipelines.

The benchmark measures these complete builds on this machine. It does not measure physical input latency, 1,000 simultaneously visible rows or pure layout speed. RSS includes shared pages. Pixel counts describe a full Clay frame versus LVGL texture uploads on the final release, not GPU work.

## Sample run on Apple Silicon

| Metric | Raylib + Clay | LVGL + SDL2 |
| --- | ---: | ---: |
| Executable bytes | 683,464 | 1,945,304 |
| Median idle RSS | 94.3 MiB | 89.3 MiB |
| Median idle CPU | 0.0% | 0.0% |
| Toggle, median of trial medians | 1.276 ms | 16.679 ms |
| Presentation calls per toggle, median of trial medians | 0.583 ms | 14.917 ms |
| Pixels redrawn or uploaded on last release | 409,600 | 35,500 |

SDL2 spent most of the measured toggle in presentation despite requesting vsync off. The difference in wall time cannot be attributed to widget layout. Both executables include the test runner.
