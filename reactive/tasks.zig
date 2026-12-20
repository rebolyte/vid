// A single reactive collection. Keep raw storage and JSON identical to the baseline.
const db = @import("model.zig");
const rx = @import("signals.zig");
const std = @import("std");
pub const Task = db.Task;
var version = rx.signal(usize, 0);
pub var failed = rx.signal(bool, false);
pub var save_ns: i128 = 0;
pub var writes: usize = 0;
pub var persistence = rx.Effect{ .callback = save };

pub fn items() []const Task {
    _ = version.get();
    return db.tasks.items;
}
fn changed() void {
    version.set(version.peek() + 1);
}
pub fn add(title: []const u8) !void {
    try db.add(title);
    changed();
}
pub fn remove(index: usize) void {
    db.remove(index);
    changed();
}
pub fn toggle(index: usize) void {
    const task = &db.tasks.items[index];
    task.done = !task.done;
    changed();
}
pub fn clearDone() void {
    const count = db.tasks.items.len;
    db.clearDone();
    if (count != db.tasks.items.len) changed();
}
fn save() void {
    if (version.get() == 0) return; // Subscribe on startup without rewriting the file.
    const start = std.time.nanoTimestamp();
    defer save_ns += std.time.nanoTimestamp() - start;
    writes += 1;
    db.save() catch {
        failed.set(true);
        return;
    };
    failed.set(false);
}
pub fn retry() void {
    if (failed.peek()) changed();
}
