const std = @import("std");
const ui = @import("forms.zig");

pub const title = "My tasks";
const Task = struct { id: u64 = 0, title: []const u8, done: bool = false };
const Show = enum { All, Active, Done };

pub var tasks = ui.collection(Task, .{ .file = "todos.json" });
var show = ui.rx.signal(Show, .All);
pub const visible = ui.Paged(6, &tasks, matches);

pub fn view() void {
    ui.entry("  What needs doing?", "Add", add);
    ui.choices(&show, "Clear done", clearDone);
    ui.derived("Tasks", summary);
    ui.checklist(visible, .title, .done);
    ui.pager(visible);
    ui.saveStatus(&tasks);
}

fn matches(task: Task) bool {
    return switch (show.get()) {
        .All => true,
        .Active => !task.done,
        .Done => task.done,
    };
}
fn add(text: []const u8) !void {
    const name = std.mem.trim(u8, text, " ");
    if (name.len == 0) return;
    const id = try tasks.append(.{ .title = name });
    show.set(.All);
    visible.reveal(id);
}
fn clearDone() void {
    tasks.removeWhere(isDone);
}
fn isDone(task: Task) bool {
    return task.done;
}
fn summary() ui.Text {
    const total = tasks.len();
    return ui.fmt("{s}   /   {d} left of {d}   /   Page {d} of {d}", .{
        @tagName(show.get()), total - tasks.countWhere(isDone), total, visible.page.get() + 1, visible.pages.get(),
    });
}

pub fn init() !void {
    try ui.open(&tasks);
}
pub fn deinit() void {
    tasks.close();
}
