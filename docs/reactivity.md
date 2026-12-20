# Reactivity

A signal is a value that knows who read it. Read one inside a live function and that function runs again when the signal changes.

```zig
const ui = @import("forms.zig");
pub const title = "Counter";
var count = ui.signal(i32, 0);

pub fn view() void {
    ui.derived("Count", label);
    ui.button("Add one", increment);
}
fn label() ui.Text {
    return ui.fmt("{d}", .{count.get()});
}
fn increment() void {
    count.set(count.peek() + 1);
}
```

## Signals

| Call | What it does |
| --- | --- |
| `ui.signal(T, initial)` | Creates a signal holding any value that can be compared. Its type is `ui.Signal(T)`. |
| `count.get()` | Reads the value and subscribes the running function. |
| `count.peek()` | Reads the value without subscribing. |
| `count.set(value)` | Changes the value. Setting an equal value does nothing. |

Elements hold pointers to signals, so a signal must stay at one address. Use a top-level variable or a [component](components.md) field.

## Text

Text state is a signal holding up to 255 bytes. Inputs use it.

| Call | What it does |
| --- | --- |
| `ui.state("Ada")` | Creates text state. Its type is `ui.State`. |
| `ui.read(&name)` | Returns the text and subscribes. |
| `ui.set(&name, "Grace")` | Replaces the text. |
| `ui.number(&price)` | Parses a finite decimal, or returns `null`. Subscribes. |
| `ui.fmt("{d} left", .{n})` | Formats a `ui.Text` value for a live function to return. |

The text from `ui.read` is valid until the state changes.

## Live functions

Any function given to `text`, `hint`, `heading`, `derived`, `panel`, `swatch`, `react` or `dynamic` is live. So is a [bound method](components.md#methods). Dependencies are found again on each run, so a branch that isn't taken doesn't cause updates.

Functions given to buttons are actions. They run on a click and subscribe to nothing.

`view` is not live. A value read directly in it never updates:

```zig
ui.text(ui.read(&name)); // Shows the starting value forever.
ui.text(&name); // Follows the state.
ui.text(greeting); // Follows everything greeting reads.
```

## Side effects

`ui.react(f)` runs a function now and again after each change. Use it to push a value somewhere, such as into another state.

```zig
ui.react(clean);

fn clean() void {
    ui.set(&trimmed, std.mem.trim(u8, ui.read(&source), " "));
}
```

Prefer a live function when you only need to show a result.

## Expensive values

`ui.rx.computed` caches a result until something it read changes. It takes a plain function and is read with `get()`.

```zig
var total = ui.rx.computed(usize, countWords);
```

## Changing structure

Live text changes what an element says. `ui.dynamic` changes which elements exist. It removes everything the function declared and builds it again when a signal it read changes.

```zig
const std = @import("std");
const ui = @import("forms.zig");
pub const title = "Guest list";
var guests = ui.signal(usize, 2);

pub fn view() void {
    ui.button("Add guest", invite);
    ui.dynamic(places);
}
fn places() void {
    for (0..guests.get()) |i| ui.text(ui.fmt("Guest {d}", .{i + 1}).slice());
}
fn invite() void {
    guests.set(guests.peek() + 1);
}
```

State created inside the region starts over on each rebuild, and an input there loses focus. Keep lasting state outside it.

## When updates happen

Changes made while handling one click, key press or paste are grouped, and live functions run once afterwards. Code called from `tick` updates after each `set`. Group several changes yourself with:

```zig
ui.rx.beginBatch();
defer ui.rx.endBatch();
```

## Rules

- Change signals with `set`. VID can't see direct edits to `count.value`.
- Use signals from the main thread only.
- One live function can read up to 16 different signals directly. A `computed` counts as one.
- A live function that keeps changing a signal it reads stops the app with "Effect cycle".
