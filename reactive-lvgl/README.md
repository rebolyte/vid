# Fine-grained LVGL subscriptions

This experiment reuses the [reactive view](../reactive/app.zig), signals, storage and [SDL2 backend](../vid-todo-lvgl/vid.zig). The [entry module](app.zig) adds [widget subscriptions](subscriptions.zig). Run from the repository root on Apple Silicon macOS with Xcode Command Line Tools, Python 3 and SDL2 including its static library and `sdl2-config`.

```sh
./reactive-lvgl/build.sh
.build/vid-todo-subscribed-lvgl/todo
```

The app saves to `~/Library/Application Support/VID Todo subscribed-lvgl/todos.json`. The existing reactive LVGL app uses its own directory. The build and benchmark use temporary data.

## Which updates skip the view?

- **Draft editing** stays inside the LVGL text area. Its existing change handler updates the bound Zig buffer. No signal is necessary for this path.
- **Completion in All** updates the model directly. One effect updates the count. Each visible row has a computed completion value and an effect for the checkbox and title color. All six selectors can recheck the shared collection version, but only the changed row's effect runs. The remaining count still scans the list once.
- **Structural changes** use the original view. Adding, deleting, paging, switching filters and toggling under Active or Done can change the visible rows. The backend detaches effects before these operations and binds the resulting page after reconciliation. A save failure also returns to the view to show the retry control.

These bindings are specific to this demo's six visible slots. Structural edits must go through the view. There is no general-purpose subscription API for arbitrary widget trees or background data sources.

## Repeat the comparison

```sh
./reactive/build.sh lvgl
./reactive-lvgl/build.sh
./reactive/compare.py --subscriptions
```

Each of three interleaved trials starts with 1,000 saved tasks and six visible rows. Each trial types 24 characters, toggles the first checkbox 21 times, and verifies the JSON. The tests also check the LVGL checkbox and title color, a direct model toggle outside the click handler, filtered removal, paging, duplicate titles and restart.

| Sample measurement | Reactive LVGL | With subscriptions |
| --- | ---: | ---: |
| Executable bytes, including test code | 1,947,336 | 1,949,240 |
| Full view calls during 24 edits | 24 | 0 |
| Full view calls during 21 toggles | 42 | 0 |
| Node declarations visited across both phases | 2,310 | 0 |
| Widgets receiving color or caption writes across 21 toggles | 63 | 63 |
| Update time across 24 edits | 257 µs | 2 µs |
| Update time across 21 toggles, excluding save | 1,229 µs | 403 µs |
| End-to-end time for 24 edits | 199.68 ms | 199.71 ms |
| Median end-to-end toggle | 16.68 ms | 16.57 ms |
| Texture pixels uploaded on final release | 35,500 | 35,500 |

Times are medians of the three trial results. Update time measures the Zig backend update function, excluding LVGL input processing, rendering and presentation. Toggle updates subtract time inside the persistence effect. The short timings vary across runs. Visits count calls to the widget declaration helper, not every lookup. Writes count distinct nodes per update that needed color or caption changes, excluding LVGL's internal text editing and pressed states. The baseline already avoids redundant LVGL writes. The savings are in view evaluation, with no clear end-to-end speedup in this workload.
