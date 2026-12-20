const std = @import("std");
const alloc = std.heap.c_allocator;
pub const Task = struct { id: u64, title: []const u8, done: bool = false };
pub var tasks = std.ArrayList(Task).init(alloc);
pub var dirty = false;
var next: u64 = 1;
var dir: std.fs.Dir = undefined;
var lock: std.fs.File = undefined;
const file = "todos.json";

pub fn open() !void {
    const home = std.posix.getenv("HOME") orelse return error.NoHome;
    const path = try std.fs.path.join(alloc, &.{ home, "Library/Application Support/VID Todo" });
    defer alloc.free(path);
    try openAt(std.posix.getenv("VID_TODO_DIR") orelse path);
}
pub fn openAt(path: []const u8) !void {
    dir = try std.fs.cwd().makeOpenPath(path, .{});
    lock = try dir.createFile(".lock", .{ .truncate = false, .lock = .exclusive, .lock_nonblocking = true });
    const bytes = dir.readFileAlloc(alloc, file, 8 * 1024 * 1024) catch |err| switch (err) {
        error.FileNotFound => return,
        else => return err,
    };
    defer alloc.free(bytes);
    const parsed = try std.json.parseFromSlice([]Task, alloc, bytes, .{});
    defer parsed.deinit();
    for (parsed.value) |task| {
        if (task.id < next or task.id == std.math.maxInt(u64) or task.title.len > 64 or task.title.len == 0 or std.mem.indexOfScalar(u8, task.title, 0) != null) return error.InvalidTask;
        try tasks.append(.{ .id = task.id, .title = try alloc.dupe(u8, task.title), .done = task.done });
        next = task.id + 1;
    }
}
pub fn close() void {
    for (tasks.items) |task| alloc.free(task.title);
    tasks.deinit();
    lock.close();
    dir.close();
}
pub fn add(title: []const u8) !void {
    if (next == std.math.maxInt(u64) or tasks.items.len >= 10000) return error.Full;
    const copy = try alloc.dupe(u8, title);
    errdefer alloc.free(copy);
    try tasks.append(.{ .id = next, .title = copy });
    next += 1;
    dirty = true;
}
pub fn remove(index: usize) void {
    dirty = true;
    alloc.free(tasks.orderedRemove(index).title);
}
pub fn clearDone() void {
    var i = tasks.items.len;
    while (i > 0) {
        i -= 1;
        if (tasks.items[i].done) remove(i);
    }
}
pub fn save() !void {
    var tmp = try dir.atomicFile(file, .{ .mode = 0o600 });
    defer tmp.deinit();
    var buf = std.io.bufferedWriter(tmp.file.writer());
    try std.json.stringify(tasks.items, .{ .whitespace = .indent_2 }, buf.writer());
    try buf.flush();
    try tmp.file.sync();
    try tmp.finish();
    dirty = false;
}
