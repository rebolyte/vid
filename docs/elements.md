# Elements

Where an element takes **content**, pass a string for fixed text, a pointer to text state, or a [live function](reactivity.md#live-functions) returning `ui.Text`. Where it takes an **action**, pass a function or a [bound method](components.md#methods). Actions may return an error.

## Showing values

| Element | Shows |
| --- | --- |
| `ui.text(content)` | Plain text. |
| `ui.hint(content)` | Muted text. |
| `ui.heading(content)` | Large text. |
| `ui.paragraph(content)` | Text in a row that takes the spare width and wraps. |
| `ui.derived(caption, content)` | A caption with a value beside it. `ui.result` is the same element. |
| `ui.panel(content)` | Longer text on a white box 154 points tall. |
| `ui.swatch(function)` | A block of color. The function returns a `u32` such as `0x2080c0`. |

Call `ui.color(ui.colors.accent)` first to color the next text. It takes [theme colors](themes.md#colors) or `0xRRGGBB`.

## Editing values

| Element | Edits |
| --- | --- |
| `ui.field(caption, &state)` | Text, with a caption. |
| `ui.input(&state)` | Text, without a caption. |
| `ui.check(caption, &signal)` | A `bool` signal, with a checkbox. |
| `ui.slider(caption, &signal)` | A `u8` signal, from 0 to 255. |

Each works both ways: changing the signal in code updates the control.

`ui.entry(placeholder, caption, accept)` is an input with a submit button. Click the button or press Return to call `accept` with the text. The input clears unless `accept` returns an error. It holds up to 255 characters.

```zig
ui.entry("Add a city", "Add", add);

fn add(name: []const u8) !void {
    if (name.len == 0) return error.EnterACity;
    _ = try cities.append(.{ .name = name });
}
```

`accept` must return `!void`. Copy the text if you need it after the function returns. [Collections](collections.md) do this for you.

## Buttons

| Element | Makes |
| --- | --- |
| `ui.button(caption, action)` | One button. |
| `ui.danger(caption, action)` | A button for deleting or discarding. |
| `ui.quiet(caption, action)` | A pale button for secondary actions. |
| `ui.buttons(.{ .Save = save, .@"Save as" = saveAs })` | A row of equal buttons. The first is highlighted. |

`ui.option(content, selected, action)` makes a sidebar entry. It is highlighted while the live function `selected` returns true.

If an action returns an error, its name appears in the status line at the bottom of the window, so `error.NameInUse` reads "Name in use". `ui.message("Saved")` writes there too. The next click clears it.

## Choices

`ui.pick(&signal)` shows a button for each value of an enum, with the current one highlighted.

`ui.choices(&signal, caption, action)` does the same, followed by a separate action button.

```zig
const Show = enum { All, Active, Done };
var show = ui.signal(Show, .All);

ui.choices(&show, "Clear done", clearDone);
```

## Tabs

`ui.tabs(&signal, panes)` shows one [component](components.md) for each value of an enum, matched by name.

```zig
const ui = @import("forms.zig");
pub const title = "Settings";
const Tab = enum { Profile, About };
var tab = ui.signal(Tab, .Profile);
var name = ui.state("Ada");

pub fn view() void {
    ui.tabs(&tab, .{ .Profile = Profile{}, .About = About{} });
}
const Profile = struct {
    pub fn view(_: *Profile) void {
        ui.field("Name", &name);
        ui.button("About this app", show);
    }
    fn show() void {
        tab.set(.About);
    }
};
const About = struct {
    pub fn view(_: *About) void {
        ui.text("A tab can be opened from code too.");
    }
};
```

A pane is created when first opened. After that it is hidden and shown, so it keeps its state. A missing pane is a compile error.

## Lists

`checklist`, `pager` and `saveStatus` work with [collections](collections.md).

`ui.Pager` is a component you can use with your own data. Give it signals for the zero-based page and the number of pages:

```zig
ui.add(ui.Pager{ .page = &self.page, .pages = &self.pages });
```
