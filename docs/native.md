# C libraries and files

## Calling C

Declare a function and call it. This uses zlib with no wrapper:

```zig
const ui = @import("forms.zig");
pub const title = "Checksum";
var input = ui.state("hello");
extern fn crc32(seed: c_ulong, bytes: [*]const u8, len: c_uint) c_ulong;

pub fn view() void {
    ui.field("Text", &input);
    ui.derived("CRC-32", checksum);
}
fn checksum() ui.Text {
    const text = ui.read(&input);
    return ui.fmt("{x:0>8}", .{crc32(0, text.ptr, @intCast(text.len))});
}
```

Tell the linker about the library in the `case` in [examples/build.sh](../examples/build.sh):

```sh
compression) link+=(-lz) ;;
```

If a C API relies on macros or callbacks, write a small `native.c` beside `app.zig`. The build compiles it automatically. `ui.cString(&state)` gives C a null-terminated string.

| Example | Library | Approach |
| --- | --- | --- |
| [Compression lab](../examples/compression/app.zig) | zlib | Declared in Zig |
| [Database viewer](../examples/database/db.zig) | SQLite | Declared in Zig |
| [HTTP preview](../examples/http/native.c) | libcurl | `native.c` |
| [Local Chat](../examples/chat/net.zig) | ZeroMQ | Declared in Zig, built from source |
| [System snapshot](../examples/system/native.c) | macOS | `native.c` |

SDL2 and LVGL are already available as `ui.c`, as in `ui.c.SDL_GetClipboardText()`.

## Files

`ui.dataPath("note.txt")` returns a path in the app's data folder, `~/Library/Application Support/VID Examples/<title>/`, and creates the folder if needed. Free the result with `std.heap.c_allocator`. Use Zig's standard library to read and write. [Pocket note](../examples/notes/app.zig) shows a safe save.

Set `VID_EXAMPLE_DIR` to use a different folder. Changing an app's `title` also changes its folder.

## Work that takes time

Actions run on the main thread, so a slow one freezes the window. Start the work in an action, then check on it from `tick`:

```zig
const ui = @import("forms.zig");
pub const title = "Egg timer";
var ends: ?u64 = null;
var left = ui.signal(u64, 0);

pub fn view() void {
    ui.derived("Seconds left", remaining);
    ui.button("Start", start);
}
fn remaining() ui.Text {
    return ui.fmt("{d}", .{left.get()});
}
fn start() void {
    ends = ui.c.SDL_GetTicks64() + 180_000;
}
pub fn tick() void {
    const now = ui.c.SDL_GetTicks64();
    left.set(((ends orelse return) -| now + 999) / 1000);
    if (left.peek() == 0) ends = null;
}
pub fn running() bool {
    return ends != null;
}
```

`tick` runs after each event. While `running` returns true it also runs at least every 50 ms. Otherwise the app sleeps until the next event. [HTTP preview](../examples/http/app.zig) polls a download this way.

If work happens on another thread, leave out `running` and call `ui.wake()` from that thread when something is ready. VID then runs `tick` on the main thread. `ui.wake()` is the only VID call that is safe on another thread, so pass data through a locked queue. [Local Chat](../examples/chat/net.zig) does this, and sleeps between messages.

## Custom elements

For something you can draw with boxes, lines and text, use [`ui.paint`](motion.md#draw-it-yourself) instead.

Wrap any LVGL widget using the building blocks in [layout.zig](../vid-components/layout.zig):

```zig
const ui = @import("forms.zig");
const layout = @import("layout.zig");
pub const title = "Progress";
var percent = ui.signal(i32, 40);

pub fn view() void {
    progress(&percent);
    ui.button("Add 10%", more);
}
fn more() void {
    percent.set(@min(100, percent.peek() + 10));
}

fn progress(value: *ui.Signal(i32)) void {
    const Bar = struct {
        obj: layout.Obj,
        value: *ui.Signal(i32),
        fn update(self: *@This()) void {
            ui.c.lv_bar_set_value(self.obj, self.value.get(), false);
        }
    };
    const obj = ui.c.lv_bar_create(layout.parent()).?;
    ui.c.lv_obj_set_style_bg_opa(obj, 255, 0);
    ui.c.lv_obj_set_style_bg_color(obj, ui.c.lv_color_hex(0xd8e3f5), 0);
    ui.c.lv_obj_set_style_bg_opa(obj, 255, ui.c.LV_PART_INDICATOR);
    ui.c.lv_obj_set_style_bg_color(obj, ui.c.lv_color_hex(0x245bc1), ui.c.LV_PART_INDICATOR);
    _ = layout.attach(obj, .fill);
    ui.c.lv_obj_set_height(obj, ui.px(12));
    const bar = layout.keep(Bar{ .obj = obj, .value = value });
    ui.react(ui.bind(bar, Bar.update));
}
```

| Call | Purpose |
| --- | --- |
| `layout.parent()` | The open container. Create the widget in it. |
| `layout.attach(obj, natural)` | Sizes and places the widget. `natural` is `.fill`, `.text` or `.hug`, for [inputs, text or buttons](layout.md#sizes). Set the height afterwards. |
| `layout.keep(value)` | Stores a value until the element is removed, and returns a pointer. |
| `layout.onDispose(ptr, method)` | Calls `method` when the element is removed. |

Elements have no default theme, so set the colors you need. LVGL measures in pixels, so wrap sizes in `ui.px`.
