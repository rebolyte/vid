# Layout

Elements stack in a column until you open something else. Containers nest, and each is closed with `ui.end()`. Put `defer ui.end()` right after opening one.

```zig
const ui = @import("forms.zig");
pub const title = "Search";
var query = ui.state("");

pub fn view() void {
    {
        ui.row(.{ .gap = 8 });
        defer ui.end();
        ui.width(80); // Applies to the next element only.
        ui.text("Search");
        ui.input(&query); // Fills the rest of the row.
        ui.button("Clear", clear);
    }
    ui.grid(3, .{});
    defer ui.end();
    for ([_][]const u8{ "Books", "Music", "Films" }) |name| {
        ui.group(name, .{});
        defer ui.end();
        ui.text(&query);
    }
}
fn clear() void {
    ui.set(&query, "");
}
```

## Containers

| Container | Arranges its children |
| --- | --- |
| `ui.row(opts)` | Left to right, centered vertically. |
| `ui.column(opts)` | Top to bottom, filling the width. |
| `ui.grid(n, opts)` | In `n` equal columns, left to right and then onto the next line. |
| `ui.group(title, opts)` | In a column in a titled box. |

`ui.tabs` is a container for [components](elements.md#tabs).

## Sizes

| Element | In a row | In a column |
| --- | --- | --- |
| Inputs, sliders and containers | Share the spare width | Fill the width |
| Text | Fits its content | Fills the width and wraps |
| Buttons | Fit their caption | Fit their caption |

Change the next element with:

- `ui.width(120)` for a fixed width in points.
- `ui.grow(2)` for a share of the spare space: width in a row, height in a column. An element with `grow(2)` gets twice as much as one with `grow(1)`.

`ui.spacer()` takes up spare space, which pushes later elements to the far end. Text given a width or share of a row stays on one line and ends in dots. Use `ui.paragraph` to wrap instead.

Grids ignore `width` and `grow`, because columns set the size.

## Options

All are optional, as in `.{ .gap = 8, .pad = 12 }`.

| Option | Meaning | Default |
| --- | --- | --- |
| `gap` | Space between children | From the theme, usually 10 |
| `pad` | Space inside the edges | From the theme. None without a `style` |
| `width`, `height` | Fixed size in points, which are two pixels each on Retina screens | Set by the parent and content |
| `grow` | Share of the parent's spare space | Rows share equally |
| `place` | Position across the flow: `.stretch`, `.start`, `.center`, `.end` | `.center` in rows, `.stretch` in columns |
| `pack` | Position along the flow: `.start`, `.center`, `.end`, `.between` | `.start` |
| `wrap` | Continue on a new line when full | `false` |
| `scroll` | Scroll vertically when content is too tall | `false` |
| `follow` | Scroll, and stay at the bottom as content is added unless the reader scrolls up | `false` |
| `visible` | A `bool` signal. The container takes no space while it is false | Always shown |
| `style` | A themed look: `.card`, `.page`, `.side` or `.bar` | None |
| `background` | A [theme color](themes.md#colors) or `0xRRGGBB` | None |
| `radius` | Rounding of the corners | From the theme |
| `spill` | Let shadows and focus rings of children show up to 14 points outside it | `false` |

`place` and `pack` apply to rows and columns, not grids. To put something on top of other elements, use [`ui.float`](motion.md#float-over-other-elements).

## Scrolling

The window scrolls when its content is too tall. To scroll one part and keep the rest in view, let it grow:

```zig
{
    ui.column(.{ .grow = 1, .scroll = true });
    defer ui.end();
    ui.dynamic(rows);
}
ui.pager(visible); // Stays at the bottom.
```

A growing area clips content that doesn't fit, so set `scroll` if it might overflow.

## Coming from Red

| Red VID | Here |
| --- | --- |
| `across`, `below` | `ui.row(.{})`, `ui.column(.{})` |
| `return` | Close the row and open another |
| `space 8x8` | `.gap = 8` |
| `panel 3 [...]` | `ui.grid(3, .{})` |
| `group-box "Title" [...]` | `ui.group("Title", .{})` |
| `tab-panel ["One" [...] "Two" [...]]` | `ui.tabs(&tab, .{ .One = ..., .Two = ... })` |
| `field 200` | `ui.width(200)` before the element |
| `style` | [`ui.style`](themes.md#add-your-own-styles), a function or a [component](components.md) |
| `at` | Not supported |
