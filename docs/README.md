# VID

VID is a small Zig library for native desktop apps, inspired by the Visual Interface Dialect in REBOL and [Red](https://github.com/red/docs). You describe what is on screen and how values relate. VID keeps the two in step.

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

That is a complete app. `greeting` reads `name`, so the message follows the field as you type. Nothing else is redrawn.

## Build your first app

You need Apple Silicon macOS, Xcode Command Line Tools, and SDL2 with its static library (`brew install sdl2`). The first build downloads Zig and LVGL into `.build/`.

1. Save the code above as `examples/greeting/app.zig`. Use lowercase letters only for the folder name.
2. Add a test beside it, `examples/greeting/probe.zig`:

   ```zig
   const ui = @import("forms.zig");
   pub fn run() !void {
       try ui.expect("Hello, Ada");
       try ui.press("Clear");
       try ui.expect("Hello, ");
   }
   ```

3. From the project root, build, test and launch it:

   ```sh
   ./examples/build.sh greeting
   .build/examples/greeting/app
   ```

To include the app when building everything, add its name to `apps` in [examples/build.sh](../examples/build.sh).

## Three ideas to know

- **A view runs once.** It sets up the window. It is not called again on every change.
- **Functions stay live.** When you give an element a function, it runs again whenever a signal it read changes.
- **Everything is plain Zig.** State is a variable, a component is a struct, and C libraries can be called directly.

## App declarations

VID looks for these in `app.zig`:

| Name | Required | Purpose |
| --- | --- | --- |
| `title` | Yes | Window title, heading and data folder name. |
| `view` | Yes | `fn () void` that declares the interface. |
| `init`, `deinit` | No | `fn () !void` before the view, and `fn () void` after it closes. |
| `menu`, `settings` | No | [Menu bar items](windows.md#menus), and the action for Settings in the app menu. |
| `theme` | No | A [theme](themes.md), such as `ui.themes.dark`. |
| `bare` | No | `true` to [fill the window](windows.md#filling-the-window) without a heading or status line. |
| `minimum` | No | Narrowest window width. 460 by default. |
| `size` | No | Starting size, such as `.{ .width = 760, .height = 620 }`. Otherwise the window fits its content. |
| `tick`, `running` | No | [Timed work](native.md#work-that-takes-time). `running` is optional. |

## Guides

| Page | Covers |
| --- | --- |
| [Reactivity](reactivity.md) | State, derived values, reactions and changing structure. |
| [Layout](layout.md) | Rows, columns, grids, sizing and scrolling. |
| [Elements](elements.md) | Every built-in element. |
| [Components](components.md) | Reusable pieces with props and state. |
| [Themes](themes.md) | Built-in themes, writing your own, and custom painting. |
| [Motion](motion.md) | Animation, dialogs, messages and elements that draw themselves. |
| [Windows and menus](windows.md) | Extra windows, the menu bar and filling the window. |
| [Collections](collections.md) | Lists with IDs, filtering, paging and saving. |
| [C libraries and files](native.md) | Calling C, storing data, background work and custom elements. |
| [Testing and internals](internals.md) | Test helpers, source map and update cycle. |

The [example apps](../examples/README.md) show all of this in use.

## Current limits

VID is a prototype, and its API will change.

- **Platform:** Apple Silicon macOS only.
- **Text input:** one line of printable ASCII, up to 255 characters. You can paste, but not select or copy.
- **Keyboard:** Tab moves between inputs. Buttons, tabs and sliders need a pointer.
- **Accessibility:** controls are drawn by VID, so screen readers can't see them.
- **Screens:** windows draw for the sharpest screen connected when the app starts. If you plug in a Retina screen later, restart the app to make it sharp there.
