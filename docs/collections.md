# Collections

A collection is a reactive list of records. It assigns IDs, copies strings, and can save itself to a file.

```zig
const ui = @import("forms.zig");
pub const title = "Groceries";
const Item = struct { id: u64 = 0, name: []const u8, bought: bool = false };
const Show = enum { All, Needed };

var items = ui.collection(Item, .{ .file = "groceries.json" });
var show = ui.signal(Show, .All);
const visible = ui.Paged(5, &items, matches);

pub fn init() !void {
    try ui.open(&items);
}
pub fn deinit() void {
    items.close();
}
pub fn view() void {
    ui.entry("  Add an item", "Add", add);
    ui.choices(&show, "Clear bought", clear);
    ui.checklist(visible, .name, .bought);
    ui.pager(visible);
    ui.saveStatus(&items);
}
fn matches(item: Item) bool {
    return show.get() == .All or !item.bought;
}
fn add(name: []const u8) !void {
    visible.reveal(try items.append(.{ .name = name }));
}
fn clear() void {
    items.removeWhere(isBought);
}
fn isBought(item: Item) bool {
    return item.bought;
}
```

The record needs an `id: u64 = 0` field. The collection fills it in. IDs stay the same when other items are removed.

## Reading

Called inside a live function, each of these subscribes it to the list.

| Call | Returns |
| --- | --- |
| `items.items()` | All records, in the order added. |
| `items.get(id)` | One record, or `null`. |
| `items.len()` | How many there are. |
| `items.countWhere(f)` | How many match. |

Strings in a returned record are valid until the next change.

## Changing

| Call | What it does |
| --- | --- |
| `try items.append(record)` | Adds a record and returns its ID. |
| `try items.set(id, .name, "Oats")` | Changes one field. |
| `items.toggle(id, .bought)` | Flips a `bool` field. |
| `items.remove(id)` | Removes one record. |
| `items.removeWhere(f)` | Removes every match. |

Unknown IDs are ignored. Changes that make no difference update nothing.

## Pages and filters

`ui.Paged(size, &items, matches)` shows one page of the matching records. It tracks the list and any signals `matches` reads. Changing the filter returns to the first page.

| Member | Use |
| --- | --- |
| `visible.next()`, `visible.previous()` | Turn the page. |
| `visible.reveal(id)` | Go to the page holding a record. Does nothing if the filter hides it. |
| `visible.page`, `visible.pages` | Signals for the zero-based page and the number of pages. |

`ui.checklist(visible, .name, .bought)` draws the page as rows with a checkbox and a Delete button. The two names are the text and `bool` fields to use. Only rows whose record changed are updated. `ui.pager(visible)` adds Previous and Next.

## Your own rows

`ui.each(&items, matches, row)` calls `row` for each matching record, and keeps the result until that record changes. Adding one record builds one row.

```zig
ui.each(&items, matches, itemRow);

fn itemRow(item: Item) void {
    ui.row(.{});
    defer ui.end();
    ui.text(item.name);
}
```

A row is also rebuilt when a signal it reads changes. To give rows actions or state, add a [component](components.md) holding the record's ID, and `ui.dupe` any text it keeps.

Inside a container with `.follow = true`, this makes a log that stays at the newest entry. [Local Chat](../examples/chat/app.zig) shows messages this way. Use `ui.Paged` for long lists, because `each` creates every matching row.

## Saving

Set `.file` and call `ui.open(&items)` in `init`. The file goes in the app's [data folder](native.md#files). The collection saves after each group of changes, replacing the file in one step so that a crash can't leave half of it.

- If a save fails, `ui.saveStatus(&items)` shows a warning and a Retry button.
- If the file can't be read, opening returns an error and the file is left alone.
- Only one running copy of an app can open a file.

Leave out `.file` and `ui.open` for a list that isn't saved. Records can hold anything Zig's JSON library supports, but only fields of type `[]const u8` are copied. Don't use other pointers or slices.

## Limits

Each change rescans the list and rewrites the whole file. The default limit is 10,000 records. Set `.max` to change it. There is no sorting or reordering.
