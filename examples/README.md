# VID example apps

Thirteen small native apps built with [VID forms](../vid-components/forms.zig). Each view runs once. After that, signals update only the widgets that read them.

![The thirteen example windows](gallery.png)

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
| [Coffee shop database](database/README.md) | Browse three tables in tabs, built from nested components. | SQLite | `database` |

## Build and run

You need Apple Silicon macOS, Xcode Command Line Tools, Python 3 for the HTTP test, and SDL2 with its static library and `sdl2-config` (`brew install sdl2`). Run from the project root:

```sh
./examples/build.sh          # build and test all 13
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

| Element | Use |
| --- | --- |
| `text`, `hint`, `heading` | Show a string, a text state or a function's result. |
| `field`, `input`, `slider` | Edit a signal. Changes made in code appear in the control. `input` has no caption. |
| `derived`, `panel`, `swatch` | A captioned value, a larger text area or a color. |
| `button`, `quiet`, `buttons` | Run a function. Returned errors appear in the status line. `buttons` makes an equal row. |
| `entry` | Draft field with a submit button. Clears after success. |
| `choices`, `tabs` | Switch an enum signal, with a trailing action or with a component per value. |
| `collection`, `open`, `saveStatus` | A reactive list, loaded from and saved to the app's data directory. |
| `Paged`, `checklist`, `pager` | One page of matching items, with rows and Previous and Next buttons. |
| `react` | Run a function again when a signal it reads changes. |
| `init`, `deinit`, `tick`, `running`, `size` | Optional app declarations for setup, cleanup, timed work and window size. |

### Rows, columns and grids

Elements stack in a column unless you open something else. Containers nest, and `defer ui.end()` closes each one.

```zig
ui.row(.{ .gap = 8 });
defer ui.end();
ui.width(80); // Applies to the next element only.
ui.text("Search");
ui.input(&query); // Fills the rest of the row.
ui.button("Go", search);
```

| Red VID | Here |
| --- | --- |
| `across`, `below` | `ui.row(.{})`, `ui.column(.{})` |
| `panel 3 [...]` | `ui.grid(3, .{})`: equal columns, filled left to right |
| `group-box "Title" [...]` | `ui.group("Title", .{})` |
| `tab-panel ["One" [...] "Two" [...]]` | `ui.tabs(&tab, .{ .One = ..., .Two = ... })` |
| `field 200` | `ui.width(200)` before the element |

In a row, inputs and containers share the spare width while text and buttons fit their content. In a column, everything but buttons fills the width. Use `ui.grow(n)` before an element to give it a share of the spare space, and `ui.spacer()` to push later elements to the far end.

Options are `gap`, `pad`, `width`, `height`, `grow`, `wrap`, `scroll`, `background`, `place` (across the flow: `.stretch`, `.start`, `.center`, `.end`) and `pack` (along it: `.start`, `.center`, `.end`, `.between`). Windows can be resized, and a window that is too short scrolls.

### Components

A component is a struct with a `view` method. Fields without defaults are its props, and signals are its state.

```zig
const ui = @import("forms.zig");
pub const title = "Counters";

pub fn view() void {
    ui.add(Counter{ .name = "Apples" });
    ui.add(Counter{ .name = "Pears", .count = ui.signal(i32, 5) });
}

const Counter = struct {
    name: []const u8,
    count: ui.Signal(i32) = ui.signal(i32, 0),

    pub fn view(self: *Counter) void {
        ui.row(.{});
        defer ui.end();
        ui.grow(1);
        ui.text(ui.bind(self, label));
        ui.button("Add one", ui.bind(self, increment));
    }
    fn label(self: *Counter) ui.Text {
        return ui.fmt("{s}: {d}", .{ self.name, self.count.get() });
    }
    fn increment(self: *Counter) void {
        self.count.set(self.count.peek() + 1);
    }
};
```

- **Instances:** `ui.add` keeps a copy, so each instance has its own state. Pass a pointer instead to share state you keep.
- **Methods:** `ui.bind(self, method)` works anywhere a plain function does.
- **Updates:** `view` runs once. Functions you pass to elements run again when a signal they read changes, so read changing values there.
- **Changing structure:** `ui.dynamic(ui.bind(self, rows))` removes and rebuilds everything `rows` declares when a signal it reads changes. State inside it starts over, so keep anything that should last in the parent.
- **Talking to a parent:** pass a signal or the parent's pointer as a prop. Children must not outlive what they point to.
- **Wrapping content:** write a function that opens a container, and have the caller add content and call `ui.end()`, as `ui.group` does.
- **Cleanup:** an optional `deinit` method runs when the component is removed.
- **Errors:** `view` can return an error. Its name appears where the component would be.

Inside `tabs`, each component is created when its tab is first opened, then kept.

The [database viewer](database/README.md) puts these together.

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

Text input is one line of printable ASCII, up to 255 characters.

To save test screenshots, set `VID_SNAPSHOT_START`, `VID_SNAPSHOT_END` and `VID_SNAPSHOT_WIDE` to BMP paths when running an app with `--test`.
