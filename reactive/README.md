# Zig signals experiment

Both backends compile the same [reactive view](app.zig) and use the original JSON store. On Apple Silicon macOS, use Xcode Command Line Tools, Python 3 and SDL2 with its static library and `sdl2-config`.

```sh
./reactive/build.sh
.build/vid-todo-reactive-clay/todo &
.build/vid-todo-reactive-lvgl/todo
```

Pass `clay` or `lvgl` to the build script for just one backend. The apps use separate folders under `~/Library/Application Support/` named `VID Todo reactive-clay` and `VID Todo reactive-lvgl`. The rendering and persistence tests use temporary folders.

## Design

[signals.zig](signals.zig) adapts behavior from Preact Signals [core](https://github.com/preactjs/signals/blob/75a56dac47bf6a3f5d849e1e69f4dbfd0df68f3a/packages/core/src/index.ts) under the [MIT license](LICENSE.preact). The local reference was `/Users/jamesirwin/proj/preact-signals`. It is not a build dependency.

- A tracked `get()` records a source and version. A `peek()` is untracked. Equal writes are ignored.
- Computed values are lazy. Each evaluation replaces its dependency list with the reads from that run. Downstream observers skip work when a derived result stays equal.
- Effects subscribe on first execution and can be disposed. Nested batches defer effects until the outermost batch ends. The prototype checks active effects for stale dependencies instead of maintaining Preact's linked subscriber graph.
- [tasks.zig](tasks.zig) wraps mutations in one collection version signal. The save effect reads that version and skips the initial write. The view reads cached counts and page indices. Filtering, paging and editing the draft do not save the file.

This is a single-threaded prototype. Keep tracked sources at stable addresses, use pure computed callbacks and dispose effects before their storage goes away. There is a limit of 16 direct dependencies per observer. Batch rollback, per-task signals, automatic widget subscriptions and background wakeups are out of scope. Both event loops still invoke the view. The draft is still a backend-managed text field.

## Compare

```sh
./todo-comparison/build.sh
./reactive/build.sh
./reactive/compare.py
```

Three interleaved trials per executable start with the same 1,000 saved rows and six visible. Each trial simulates 24 single-character edits and 21 toggles. The runner checks the final JSON. It also asserts one initial count scan, zero extra scans or saves during typing, then exactly one scan and save per toggle in the reactive versions.

| Apple Silicon sample | Bytes | 24 edits (ms) | Toggle (ms) |
| --- | ---: | ---: | ---: |
| Clay baseline | 683,704 | 15.22 | 1.208 |
| Clay signals | 701,128 | 16.13 | 1.253 |
| LVGL baseline | 1,945,544 | 199.75 | 16.638 |
| LVGL signals | 1,946,536 | 199.65 | 16.656 |

These are medians of trial totals for edits and trial medians for toggles. Times include presentation and toggles also include atomic storage. SDL presentation dominated the LVGL toggle time. The sample shows no clear overall speedup. The last release still drew a full 640 × 640 Clay frame or uploaded 35,500 LVGL pixels with either state model.
