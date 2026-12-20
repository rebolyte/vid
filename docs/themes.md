# Themes

A theme decides how everything looks: colors, fonts, spacing, borders, what happens under the pointer, and even the shapes themselves. An app that doesn't mention themes gets the default.

## Use a theme

Set `theme` in `app.zig`:

```zig
const ui = @import("forms.zig");
pub const title = "Orders";
pub const theme = ui.themes.rebol;
var name = ui.state("Ada");

pub fn view() void {
    ui.field("Name", &name);
    ui.buttons(.{ .Save = save, .Cancel = cancel });
}
fn save() void {
    ui.message("Saved");
}
fn cancel() void {}
```

`ui.themes` has `dark`, `terminal`, `bloomberg`, `windows95` and `rebol`. The [theme gallery](../examples/themes/README.md) shows them all.

To try any app in a built-in theme without changing it:

```sh
VID_THEME=REBOL .build/examples/todo/app
```

## Switch while running

`ui.useTheme(&ui.themes.dark)` restyles every open window. Typed text, choices and scroll positions stay as they are. `ui.currentTheme()` returns the theme in use, and functions that read it update when it changes.

To offer a choice, `ui.themes.Name` is an enum of the built-in themes:

```zig
var chosen = ui.signal(ui.themes.Name, .Default);

pub fn view() void {
    ui.react(follow);
    ui.pick(&chosen);
}
fn follow() void {
    ui.useTheme(ui.themes.named(chosen.get()));
}
```

## Write a theme

Style elements by name. Anything you leave out comes from the default, so start with colors and add detail where you want it.

```zig
const ui = @import("forms.zig");
pub const title = "Night shift";

pub const theme = ui.Theme{
    .dark = true, // Dark title bars.
    .colors = .{ .window = 0x1b1420, .surface = 0x2a1f33, .ink = 0xf3e9ff, .muted = 0xb09cc4, .accent = 0xff7a59 },
    .window = .{ .font = ui.fonts.arial, .size = 15 },
    .button = .{
        .radius = 15,
        .shadow = .{ .blur = 12, .y = 4 },
        .fade = 150,
        .hover = .{ .background = 0xff9a80 },
        .pressed = .{ .background = 0xd9583a },
    },
};
var name = ui.state("");

pub fn view() void {
    ui.group("Who is on tonight?", .{});
    defer ui.end();
    ui.field("Name", &name);
    ui.button("Start", start);
}
fn start() void {}
```

Set `.base = &ui.themes.dark` to build on another theme instead of the default.

### Elements

| Elements | Notes |
| --- | --- |
| `window` | Its text color, font and size apply everywhere unless an element sets its own. |
| `container` | Every row, column and grid. Sets the usual `gap`. |
| `group`, `card`, `page`, `side`, `bar` | Filled containers. All but `group` are chosen with the [`style` option](layout.md#options). |
| `text`, `label`, `hint`, `heading`, `value`, `group_title`, `panel` | `label` is a caption beside an input. `value` is the result beside one. |
| `button`, `secondary`, `danger`, `quiet`, `tab` | `secondary` is every button after the first in `ui.buttons`. `tab` is also used by `choices` and `pick`. |
| `option`, `check`, `mark`, `done` | `mark` is the x in a checkbox. `done` is the text of a checked item in a checklist. |
| `input`, `placeholder`, `cursor` | |
| `slider`, `progress`, `knob` | `progress` is the filled part. |
| `swatch`, `scrollbar` | |

Some elements build on others, so you only describe a look once. `secondary`, `danger`, `quiet` and `tab` start as `button`. `group`, `card`, `page`, `side` and `bar` start as `container`. `label`, `hint`, `heading`, `value` and `group_title` start as `text`.

### Colors

Write a color as `0xRRGGBB`, or use a name such as `ui.colors.accent`. Names come from the theme in use, so prefer them in views and styles:

`window`, `surface`, `side`, `bar`, `ink`, `muted`, `accent`, `on_accent`, `deep`, `soft`, `line`, `danger`, `track`

`ui.tint(n)` is one of six text colors for telling things apart, such as people in a chat.

### Properties

| Property | Meaning |
| --- | --- |
| `background`, `gradient`, `gradient_across` | Fill, and a second color to blend to, downward or across. |
| `background_opacity` | 0 to 255. |
| `image` | A PNG or JPEG, tiled unless `.tile = false`: `.{ .data = @embedFile("paper.png") }`. |
| `border` | `.{ .width = 1, .color = 0x333333, .sides = .bottom }`. `sides` is optional. |
| `bevel` | A raised edge: `.{ .top = 0xffffff, .bottom = 0x808080 }`. Swap the colors to sink it. |
| `outline`, `shadow`, `radius` | A ring outside the edge, a soft shadow and rounded corners. |
| `color`, `font`, `size`, `text_align`, `text_opacity`, `text_shadow`, `letter_space`, `line_space`, `underline` | Text. |
| `pad_x`, `pad_y`, `gap`, `height`, `min_width`, `width` | Space and size. `width` is for checkboxes, cursors and scrollbars. |
| `fade` | Milliseconds to blend colors when the state changes. |
| `draw` | [Paint it yourself](#paint-it-yourself). |

To remove something a theme beneath added, set it to nothing: `.border = .{ .width = 0 }`.

Buttons, options, checkboxes, inputs and sliders also take `hover`, `pressed`, `focused` and `checked`. Each is a set of the same properties that applies only in that state. `focused` is for inputs. `checked` covers the current tab or option and a ticked checkbox.

### Fonts

Use one of `ui.fonts`, a TrueType file, or a font built into the app:

```zig
.heading = .{ .font = .{ .data = @embedFile("Inter.ttf") }, .size = 28 },
```

`ui.fonts` has `andale_mono`, `arial`, `arial_bold`, `comic`, `comic_bold`, `courier`, `microsoft`, `monaco` and `tahoma_bold`, which come with macOS. The default, `montserrat`, is built in and only comes in 14, 16 and 24 pixels. If a file can't be opened, Montserrat is used and a message is printed.

A `fallback` supplies characters a font doesn't have. With an icon font there, icons can go in any text or caption, and they win over private-use characters in the text font: `ui.Font{ .data = text, .fallback = &icons }`. If the icons sit too high, `.lower = 0.1` on their font moves them down by a tenth of their size.

## Add your own styles

`ui.style` names a variation on an element, like `style` in VID. `ui.styled` uses it for the next element of that kind.

```zig
const pill = ui.style(.button, .{ .radius = 100, .background = ui.colors.ink });
const small_pill = ui.style(&pill, .{ .height = 22, .size = 12 });

ui.styled(&small_pill);
ui.button("Edit", edit);
```

Declare styles at the top level of a file. Styles that use `ui.colors` follow theme changes. For containers, use `ui.style(.card, ...)` and call `ui.styled` before `ui.column`.

## Theme part of a window

```zig
ui.themed(&ui.themes.terminal, .{ .pad = 14 });
defer ui.end();
ui.text("Connected.");
```

This opens a column that keeps its own theme when the rest of the window changes.

## Paint it yourself

Set `draw` to replace how an element is drawn. It keeps working as before: clicks, typing and dragging don't change.

```zig
const ui = @import("forms.zig");
pub const title = "Tickets";
pub const theme = ui.Theme{ .button = .{ .draw = ticket, .height = 36 } };

fn ticket(d: *ui.Draw) void {
    const color: ui.Color = if (d.pressed) ui.colors.deep else ui.colors.accent;
    d.box(0, 0, d.width, d.height, .{ .background = color, .radius = 4 });
    const middle = @divTrunc(d.height, 2);
    // Notches in the window's color.
    d.box(-6, middle - 6, 12, 12, .{ .background = ui.colors.window, .radius = 6 });
    d.box(d.width - 6, middle - 6, 12, 12, .{ .background = ui.colors.window, .radius = 6 });
}
pub fn view() void {
    ui.button("Admit one", admit);
}
fn admit() void {}
```

| Use | To |
| --- | --- |
| `d.width`, `d.height` | Find the size. Positions start at the element's top left. |
| `d.hovered`, `d.pressed`, `d.focused`, `d.checked`, `d.value` | Follow its state. `value` is a slider's position, from 0 to 1. |
| `d.fill(x, y, w, h, color)` | Fill a rectangle. |
| `d.box(x, y, w, h, look)` | Draw a rectangle with a background, gradient, image, border, bevel, shadow or radius. |
| `d.line(x1, y1, x2, y2, color, width)`, `d.triangle(points, color)` | Draw shapes. |
| `d.text(x, y, words, look)` | Write one line. |
| `d.textWidth(words, look)` | Measure it first, to center it. |
| `d.caption()` | Read the text of the label being painted. |
| `d.original()` | Draw the built-in look first. An input needs this to show its placeholder. |

To draw one element rather than restyle all of a kind, see [Motion](motion.md#draw-it-yourself).

Button captions and typed text are drawn on top afterwards. To hide the x in a checkbox you paint, set `.mark = .{ .text_opacity = 0 }`.

[themes.zig](../vid-components/themes.zig) and the gallery's [hand-drawn theme](../examples/themes/sketch.zig) are good starting points.

## What themes can't change

- **The system's parts:** the title bar and menu bar stay native. `dark` switches them to dark.
- **Arrangement:** that belongs to the view.
- **Curves:** painters have no curved paths.
