# VID example apps

Twelve small native apps built with [VID forms](../vid-components/forms.zig). Each view runs once. After that, signals update only the widgets that read them.

![The twelve example windows](gallery.png)

| App | What it does | Integration | Build name |
| --- | --- | --- | --- |
| [My tasks](todo/README.md) | Add, complete, filter, page and delete tasks. Changes save automatically. | JSON file | `todo` |
| [Temperature](temperature/README.md) | Convert Celsius to Fahrenheit and Kelvin while you type. | None | `temperature` |
| [Split a bill](bill/README.md) | Work out each person’s share, including the tip. | None | `bill` |
| [Writing meter](words/README.md) | Count words and the characters left in a 140-character post. | None | `words` |
| [Color mixer](colors/README.md) | Mix red, green and blue and read the hex value. | None | `colors` |
| [Clean clipboard text](clipboard/README.md) | Collapse repeated spaces, tabs and line breaks in copied text. | SDL2 clipboard | `clipboard` |
| [Pocket note](notes/README.md) | Keep one short note in a plain text file. | Zig standard library | `notes` |
| [System snapshot](system/README.md) | Show the kernel, architecture, CPU count and installed memory. | macOS system calls | `system` |
| [Contact directory](contacts/README.md) | Save and look up email addresses by name. | SQLite | `contacts` |
| [Compression lab](compression/README.md) | Compare the size of some text before and after zlib compression. | zlib | `compression` |
| [HTTP preview](http/README.md) | Fetch a URL without freezing the window. | libcurl | `http` |
| [Stopwatch](stopwatch/README.md) | Time something to a tenth of a second. | None | `stopwatch` |

## Build and run

You need Apple Silicon macOS, Xcode Command Line Tools, Python 3 for the HTTP test, and SDL2 with its static library and `sdl2-config` (`brew install sdl2`). Run from the project root:

```sh
./examples/build.sh          # build and test all 12
./examples/build.sh colors   # or just one
.build/examples/colors/app
```

Tests use hidden windows and temporary data directories. Set `VID_EXAMPLE_DIR` to keep an app's data somewhere else. Press Escape to quit.

## Write an app

Create `examples/<name>/app.zig` with a title and a view:

```zig
const ui = @import("forms.zig");
pub const title = "Greeting";
var name = ui.state("Ada");

pub fn view() void {
    ui.field("Name", &name);
    ui.derived("Message", greeting);
    ui.buttons(.{ .Clear = clear });
}
fn greeting() ui.Text {
    return ui.fmt("Hello, {s}", .{ui.read(&name)});
}
fn clear() void {
    ui.set(&name, "");
}
```

Add a `probe.zig` with a `pub fn run() !void` test beside it and run `./examples/build.sh <name>`. If you add `native.c`, the build compiles it automatically. Add linker flags for other libraries to the `case` in [build.sh](build.sh).

| Component | Use |
| --- | --- |
| `field`, `slider` | Edit a signal. Changes made in code appear in the control. |
| `derived`, `result`, `panel`, `swatch` | Show a computed value, a text signal, longer text or a color. |
| `buttons` | Map captions to functions. Returned errors appear in the status line. |
| `entry` | Draft field with a submit button. Clears after success. |
| `choices` | Switch an enum signal, with a separate action button. |
| `collection`, `open`, `saveStatus` | A reactive list, loaded from and saved to the app's data directory. |
| `Paged`, `checklist`, `pager` | One page of matching items, with rows and Previous and Next buttons. |
| `react` | Run a function again when a signal it reads changes. |
| `init`, `deinit`, `tick`, `running` | Optional app functions for setup, cleanup and timed work. |

### Collections

Give the item type an `id: u64 = 0` field. The collection assigns IDs, copies strings and keeps insertion order.

```zig
const Task = struct { id: u64 = 0, title: []const u8, done: bool = false };
var tasks = ui.collection(Task, .{ .file = "todos.json" });
const open_tasks = ui.Paged(6, &tasks, isOpen);

fn isOpen(task: Task) bool {
    return !task.done;
}
```

Change items with `append`, `set`, `toggle`, `remove` and `removeWhere`. Read them with `items`, `get`, `len` and `countWhere` inside any reactive function and it reruns when the list changes. Signals read by the filter are tracked too, and changing one returns to the first page. Call `ui.open(&tasks)` in `init` and `tasks.close()` in `deinit`. Leave out `file` for a list that isn't saved.

Every change recounts the whole list and rewrites the whole file, so this suits lists up to about the default limit of 10,000 items. Strings returned by a read are valid until the next change. See the [todo app](todo/app.zig) for a complete example.

The form layout is a single fixed-width column with fixed component limits. Text input is one line of printable ASCII, up to 255 characters.

To save test screenshots, set `VID_SNAPSHOT_START` and `VID_SNAPSHOT_END` to BMP paths when running an app with `--test`.
