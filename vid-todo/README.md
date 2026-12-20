# VID Todo

On Apple Silicon macOS with Xcode Command Line Tools, run from the project root.

```sh
./vid-todo/build.sh
.build/vid-todo/todo
```

The build reuses the LVGL counter's pinned library build and tests against a temporary directory. No Perry installation is needed.

Type directly into the single-line field. Use Enter or Add, click a square to toggle completion, and select All, Active or Done. Adding a task returns to All and reveals the newest page. Delete and Clear done take effect immediately. The prototype accepts up to 64 printable ASCII characters. Arrow keys, Backspace, Delete and Command-V are supported. Paste skips unsupported characters. There is no IME or task title editing after submission.

Tasks are saved in `~/Library/Application Support/VID Todo/todos.json`. Set `VID_TODO_DIR` to use another directory. A lock prevents concurrent writers. A malformed file stops startup. The store writes a temporary file and renames it after syncing. If saving fails, retry before closing or unsaved changes will be lost.

## How updates work

- [app.zig](app.zig) holds draft, filter and page state. The view derives totals and visible rows from the current model. Field, tab and checkbox helpers bind directly to Zig values.
- [vid.zig](vid.zig) adapts the retained LVGL counter. Keys pair the task ID with a widget name. Rows that remain visible keep their widgets as siblings change. Widgets leaving the page are freed. The six-row layout and single editor are specific to this demo.
- Input events trigger the view. Button actions run once, then the save effect and a second view pass update earlier labels. The window waits between events. This is an event-driven refresh with explicit persistence tracking. It does not track arbitrary data dependencies or background writes.
- [model.zig](model.zig) owns the ordered tasks and file operations. Draft text and filter selection are session-only.
- [main.zig](main.zig) runs the app and hidden scenarios. Tests simulate LVGL pointer events and text insertion, check stable row identity, verify zero pixel uploads on an unchanged view, and reopen the saved data in a second process.
