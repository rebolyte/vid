# Components

A component is a struct with a `view` method. Fields without defaults are its props. Signals are its state.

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

## Compared with React and Vue

| React or Vue | Here |
| --- | --- |
| Component | Struct with `view` |
| Props | Fields |
| `useState`, `ref` | A signal field |
| `computed` | A method that reads signals |
| `useEffect`, `watchEffect` | `ui.react(ui.bind(self, method))` |
| Conditional or list rendering | `ui.dynamic(ui.bind(self, method))` |
| Children, slots | A function that opens a container |
| Unmount cleanup | `deinit` |

The main difference is that `view` runs once per instance, as in Solid. Read changing values in methods, not in `view` itself.

## Instances

`ui.add(Counter{ ... })` keeps its own copy, so each instance has separate state. Pass a pointer to share state you keep elsewhere:

```zig
var shared = Counter{ .name = "Shared" };
ui.add(&shared);
```

Don't add the same pointer twice if its `view` stores details of what it built.

## Methods

`ui.bind(self, method)` pairs a method with its component. It works wherever a plain function does.

## Working with a parent

- **Give a child a value to edit** by passing a signal pointer. `ui.Pager` takes `page: *ui.Signal(usize)`.
- **Let a child call its parent** by passing the parent's pointer as a prop.

Whatever a child points to must outlive it. A parent always outlives the components added in its view.

## Wrapping content

Write a function that opens a container. The caller adds content and closes it:

```zig
fn card(name: []const u8) void {
    ui.column(.{ .pad = 16, .background = 0xffffff });
    ui.heading(name);
}

card("Total");
defer ui.end();
ui.text(total);
```

## Text props

Text must last as long as the component. String literals always do. Use `ui.dupe(text)` to copy anything temporary, such as a database column. Text passed directly to an element is copied for you.

## Lifetime

Everything a component creates is released when the window closes, or when a surrounding `ui.dynamic` region rebuilds. Declare `pub fn deinit(self: *Self) void` to release other resources, such as files.

`view` may return `!void`. If it fails, the error's name appears where the component would be, and the rest of the window still works.

The [database viewer](../examples/database/README.md) is a full example: tabs containing tables, each with headings and a pager.
