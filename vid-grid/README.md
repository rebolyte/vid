# Signal grid

Run from the project root on Apple Silicon macOS with Xcode Command Line Tools and SDL2 including its static library and `sdl2-config`.

```sh
./vid-grid/build.sh
.build/vid-grid/grid
```

The build runs the signal tests and a single grid benchmark. Repeat just the benchmark with `.build/vid-grid/grid --bench`. Click an input or press Tab or Shift-Tab to change rows. Reset clears just that row. All 20 inputs accept up to 32 printable ASCII characters. The nine read-only copies retain the full value but clip long text to the visible width.

[app.zig](app.zig) declares the rows. [The component library](../vid-components/vid.zig) owns the widget bindings and actions. [main.zig](main.zig) configures layout, headers, SDL input, presentation and the test. The view mounts once. The same 200 widgets and 20 buttons stay mounted across modes.

| Key | Update mode | What happens after input |
| --- | --- | --- |
| F1 | Full screen | Check all bindings, then force LVGL to redraw the window |
| F2 | Check all | Check all bindings and allow LVGL to redraw only invalidated regions |
| F3 | Direct subscriptions (default) | Notify only bindings attached to the changed signal and redraw invalidated regions |

The F2 control separates binding evaluation cost from rasterization. These are three configurations of LVGL with SDL2, not a comparison with Clay. Mode switches preserve values.

## Sample on Apple Silicon

Each mode types five characters in each of 20 rows. The test checks every field after each character, clicks every Reset and separately verifies that clearing one populated row leaves another intact. Timers cover the 100 character edits per mode. Focus changes, validation, reset, SDL presentation and display pacing are excluded.

| Mode | Bindings checked | Average pixels uploaded | Median input + binding work | Median through texture upload | p95 through upload |
| --- | ---: | ---: | ---: | ---: | ---: |
| Full screen | 200 | 816,240 | 7.54 µs | 759 µs | 833 µs |
| Check all | 200 | 31,842 | 7.88 µs | 109 µs | 128 µs |
| Subscribed | 10 | 31,842 | 4.88 µs | 96 µs | 120 µs |

Every mode made nine copy writes. LVGL already holds the edited input when the binding runs. Rendering a smaller region accounted for most of the measured difference. The timing is a short local sample, not a measure of physical key-to-display latency.

## Binding lifecycle

`Binding(T)` connects a plain `Signal(T)` to a widget setter. The component subscribes on mount, skips equal text, and disposes the link before storage reuse. [signals.zig](../reactive/signals.zig) queues only direct subscribers to each changed signal and coalesces repeated writes within a batch. Computed effects retain the existing version-checking path.

This prototype uses stable widget slots (320 text fields, 64 inputs and 64 buttons maximum) and a fixed layout. The older keyed todo experiment remains separate. Dynamic component reconciliation and binding arbitrary computed expressions are outside this grid test.
