const std = @import("std");
const ui = @import("forms.zig");
const db = @import("model.zig");
const tasks = @import("tasks.zig");
const Filter = enum { All, Active, Done };
pub var filter = ui.rx.signal(Filter, .All);
var page = ui.rx.signal(usize, 0);
pub var rows = [_]ui.Row{ui.rx.signal(ui.Item, .{})} ** 6;
pub var summary = ui.state("");
var indices: [rows.len]usize = undefined;
var pages: usize = 1;
pub const clearDone = tasks.clearDone;
pub const retry = tasks.retry;
pub const failed = &tasks.failed;

pub fn open() !void {
    const path = try ui.dataPath("");
    defer std.heap.c_allocator.free(path);
    try db.openAt(path);
    tasks.persistence.start();
    ui.react(saveStatus);
    ui.react(refresh);
}
pub fn close() void {
    tasks.persistence.dispose();
    db.close();
}
fn saveStatus() void {
    ui.message(if (tasks.failed.get()) "Unsaved changes. Retry before closing." else "");
}

pub fn select(mode: Filter) void {
    filter.set(mode);
    page.set(0);
}
pub fn next() void {
    page.set(@min(pages - 1, page.peek() + 1));
}
pub fn previous() void {
    page.set(page.peek() -| 1);
}
pub fn remove(i: usize) void {
    tasks.remove(indices[i]);
}
pub fn toggle(i: usize) void {
    tasks.toggle(indices[i]);
}
pub fn add(raw: []const u8) !void {
    const title = std.mem.trim(u8, raw, " ");
    if (title.len == 0) return;
    try tasks.add(title);
    filter.set(.All);
    page.set((tasks.items().len - 1) / rows.len);
}

// Only changed row values notify their bound widgets.
fn refresh() void {
    const items = tasks.items();
    const mode = filter.get();
    var left: usize = 0;
    for (items) |t| if (!t.done) {
        left += 1;
    };
    const count = switch (mode) {
        .All => items.len,
        .Active => left,
        .Done => items.len - left,
    };
    pages = @max(1, (count + rows.len - 1) / rows.len);
    const current = @min(pages - 1, page.get());
    page.set(current);
    summary.set(ui.fmt("{s}   /   {d} left of {d}   /   Page {d} of {d}", .{ @tagName(mode), left, items.len, current + 1, pages }));
    var skip = current * rows.len;
    var n: usize = 0;
    for (items, 0..) |t, i| {
        if (mode != .All and t.done != (mode == .Done)) continue;
        if (skip != 0) {
            skip -= 1;
            continue;
        }
        indices[n] = i;
        rows[n].set(.{ .title = ui.Text.from(t.title), .checked = t.done });
        n += 1;
        if (n == rows.len) break;
    }
    for (rows[n..]) |*row| row.set(.{});
}
