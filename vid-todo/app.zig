const ui = @import("vid.zig");
const db = @import("model.zig");
const std = @import("std");

var draft = ui.Field{};
var filter: enum { all, active, done } = .all;
var page: usize = 0;
const per_page = 6;

var message: []const u8 = "";

fn visible(task: db.Task) bool {
    return switch (filter) {
        .all => true,
        .active => !task.done,
        .done => task.done,
    };
}

pub fn view() void {
    var remaining: usize = 0;
    var matches: usize = 0;
    for (db.tasks.items) |task| {
        if (!task.done) remaining += 1;
        if (visible(task)) matches += 1;
    }
    const pages = @max(1, (matches + per_page - 1) / per_page);
    page = @min(page, pages - 1);

    ui.heading("My tasks", "{d} left  /  {d} total", .{ remaining, db.tasks.items.len });
    const submitted = ui.input(&draft, "  What needs doing?");
    if (ui.button("Add", .primary) or submitted) {
        const title = std.mem.trim(u8, draft.value(), " ");
        if (title.len != 0) {
            db.add(title) catch {
                message = "Could not add task";
                return;
            };
            draft.clear();
            filter = .all;
            page = (db.tasks.items.len - 1) / per_page;
            message = "";
        }
    }

    if (ui.tabs(&filter, &.{ "All", "Active", "Done" })) page = 0;
    if (ui.button("Clear done", .toolbar)) db.clearDone();

    var seen: usize = 0;
    for (db.tasks.items, 0..) |*task, i| {
        if (!visible(task.*)) continue;
        seen += 1;
        if (seen <= page * per_page) continue;
        if (seen > (page + 1) * per_page) break;
        ui.row(task.id);
        defer ui.end();
        if (ui.check(&task.done)) db.dirty = true;
        ui.text(task.title, task.done);
        if (ui.button("Delete", .danger)) {
            db.remove(i);

            return;
        }
    }
    if (matches == 0) ui.empty(if (db.tasks.items.len == 0) "Add your first task above" else "No matching tasks");
    if (ui.button("Previous", .back) and page > 0) page -= 1;
    ui.status("Page {d} of {d}", .{ page + 1, pages });
    if (ui.button("Next", .forward) and page + 1 < pages) page += 1;
    if (message.len > 0) _ = ui.button(message, .warning);
}

// Run after events, outside the view's reconciliation passes.
pub fn effect() void {
    if (!db.dirty) return;
    db.save() catch {
        message = "Unsaved - retry";
        return;
    };

    message = "";
}
