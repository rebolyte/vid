const std = @import("std");
const ui = @import("vid.zig");
const rx = @import("signals.zig");
const tasks = @import("tasks.zig");

const Filter = enum { all, active, done };
pub const per_page = 6;
var draft = ui.Field{};
pub var filter = rx.signal(Filter, .all);
var page = rx.signal(usize, 0);
pub var remaining = rx.computed(usize, countRemaining);
pub var visible = rx.computed(Page, selectPage);
var addFailed = false;

pub var scans: usize = 0;
pub fn init() void {
    tasks.persistence.start();
}
pub fn deinit() void {
    tasks.persistence.dispose();
}

fn countRemaining() usize {
    scans += 1;
    var count: usize = 0;
    for (tasks.items()) |task| if (!task.done) {
        count += 1;
    };
    return count;
}

const Page = struct {
    index: usize = 0,
    pages: usize = 1,
    rows: [per_page]usize = .{0} ** per_page,
    len: usize = 0,
};
fn selectPage() Page {
    const list = tasks.items();
    const mode = filter.get();
    const matches = switch (mode) {
        .all => list.len,
        .active => remaining.get(),
        .done => list.len - remaining.get(),
    };
    var result = Page{ .pages = @max(1, (matches + per_page - 1) / per_page) };
    result.index = @min(page.get(), result.pages - 1);
    var skip = result.index * per_page;
    for (list, 0..) |task, i| {
        if (mode != .all and task.done != (mode == .done)) continue;
        if (skip > 0) {
            skip -= 1;
            continue;
        }
        result.rows[result.len] = i;
        result.len += 1;
        if (result.len == per_page) break;
    }
    return result;
}

pub fn view() void {
    rx.beginBatch();
    defer rx.endBatch();

    ui.heading("My tasks", "{d} left  /  {d} total", .{ remaining.get(), tasks.items().len });
    const submitted = ui.input(&draft, "  What needs doing?");
    if (ui.button("Add", .primary) or submitted) {
        const title = std.mem.trim(u8, draft.value(), " ");
        if (title.len != 0) {
            tasks.add(title) catch {
                addFailed = true;
                return;
            };
            addFailed = false;
            draft.clear();
            filter.set(.all);
            page.set((tasks.items().len - 1) / per_page);
        }
    }

    var selected = filter.get();
    if (ui.tabs(&selected, &.{ "All", "Active", "Done" })) {
        filter.set(selected);
        page.set(0);
    }
    if (ui.button("Clear done", .toolbar)) tasks.clearDone();

    const shown = visible.get();
    page.set(shown.index);
    for (shown.rows[0..shown.len]) |i| {
        const task = tasks.items()[i];
        ui.row(task.id);
        defer ui.end();
        var done = task.done;
        if (ui.check(&done)) tasks.toggle(i);
        ui.text(task.title, done);
        if (ui.button("Delete", .danger)) {
            tasks.remove(i);
            return;
        }
    }
    if (shown.len == 0) ui.empty(if (tasks.items().len == 0) "Add your first task above" else "No matching tasks");
    if (ui.button("Previous", .back) and shown.index > 0) page.set(shown.index - 1);
    ui.status("Page {d} of {d}", .{ shown.index + 1, shown.pages });
    if (ui.button("Next", .forward) and shown.index + 1 < shown.pages) page.set(shown.index + 1);
    if (tasks.failed.get()) {
        if (ui.button("Unsaved - retry", .warning)) tasks.retry();
    } else if (addFailed) _ = ui.button("Could not add task", .warning);
}
pub fn writeCount() usize {
    return tasks.writes;
}
pub fn saveTime() i128 {
    return tasks.save_ns;
}
