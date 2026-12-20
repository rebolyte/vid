const std = @import("std");
const ui = @import("forms.zig");
pub const title = "Pocket note";
var note = ui.state("");
var path: [:0]u8 = undefined;

pub fn init() !void {
    path = try ui.dataPath("note.txt");
    load() catch |err| if (err != error.FileNotFound) return err;
}
pub fn deinit() void {
    std.heap.c_allocator.free(path);
}

pub fn view() void {
    ui.hint("Keep one short note on this Mac. Save replaces the previous note.");
    ui.field("Note", &note);
    ui.buttons(.{ .Save = save, .Reload = load, .@"Clear editor" = clear });
    ui.panel(&note);
}
fn save() !void {
    var file = try std.fs.cwd().atomicFile(path, .{ .mode = 0o600 });
    defer file.deinit();
    try file.file.writeAll(ui.read(&note));
    try file.file.sync();
    try file.finish();
    ui.message("Saved to note.txt");
}
fn load() !void {
    const bytes = try std.fs.cwd().readFileAlloc(std.heap.c_allocator, path, 255);
    defer std.heap.c_allocator.free(bytes);
    for (bytes) |ch| if (!std.ascii.isPrint(ch)) return error.PrintableAsciiOnly;
    ui.set(&note, bytes);
}
fn clear() void {
    ui.set(&note, "");
}
