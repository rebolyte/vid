# Windows and menus

```zig
const ui = @import("forms.zig");
pub const title = "Clock settings";
var seconds = ui.signal(bool, true);
pub const settings = openSettings;

pub fn menu() void {
    ui.menu("View");
    ui.menuToggle("Show seconds", "s", &seconds);
    ui.menuLine();
    ui.menuItem("Reset view", "R", reset);
}
pub fn view() void {
    ui.derived("Format", format);
    ui.button("Change", openSettings);
}
fn format() ui.Text {
    return ui.Text.from(if (seconds.get()) "12:34:56" else "12:34");
}
fn reset() void {
    seconds.set(true);
}
fn openSettings() !void {
    try ui.openWindow(.{ .title = "Settings", .width = 360 }, Settings{});
}
const Settings = struct {
    pub fn view(_: *Settings) void {
        ui.check("Show seconds", &seconds);
        ui.button("Done", ui.closeWindow);
    }
};
```

## Extra windows

`ui.openWindow(options, component)` shows a [component](components.md) in its own window. If a window with that type of component is already open, it comes forward instead.

| Option | Meaning | Default |
| --- | --- | --- |
| `title` | Window title and heading | Required |
| `width`, `height` | Starting size | 640, and fits the content |
| `minimum` | Narrowest width | 460, or `width` if smaller |
| `bare` | Leave out the heading, padding and status line | `false` |

`ui.closeWindow()` closes the window whose action is running. Escape and the close button also close an extra window. Its component is removed, so its state is lost. Keep settings in signals outside it.

Windows can read and change the same signals, and each updates when they change. Closing the main window quits the app.

Each window has its own focus and status line. An action's error appears in the window it came from.

## Menus

Declare `pub fn menu() void` in `app.zig`. It runs once, before `view`, and adds to the macOS menu bar.

| Call | Adds |
| --- | --- |
| `ui.menu("View")` | A menu for the items that follow. Standard menus such as View and Window are extended. |
| `ui.menuItem(caption, key, action)` | An item that runs an action. |
| `ui.menuToggle(caption, key, &signal)` | An item with a check mark that follows a `bool` signal. |
| `ui.menuLine()` | A separator. |

`key` is used with Command: `"j"` is Command-J and `"J"` is Shift-Command-J. Use `""` for no shortcut.

Set `pub const settings = openSettings` to add Settings to the app menu, with Command-comma. Quit, Hide and window items are there already.

## Filling the window

By default the main window has a heading, padding and a status line. Set `pub const bare = true` to use the whole window, as [Local Chat](../examples/chat/app.zig) does with side panels and its own status bar. Show `ui.notice()` somewhere, because that is where errors go:

```zig
ui.text(ui.notice());
```
