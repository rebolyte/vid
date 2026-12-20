const std = @import("std");
const app = @import("app.zig");
const ui = @import("vid.zig");
const db = @import("model.zig");
export fn main() c_int {
    run() catch |err| {
        std.debug.print("VID Todo: {s}\n", .{@errorName(err)});
        return 1;
    };
    return 0;
}
fn run() !void {
    if (std.posix.getenv("VID_TODO_TEST") != null and std.posix.getenv("VID_TODO_DIR") == null) return error.TestDirectoryRequired;
    try db.open();
    defer db.close();
    try ui.run(app, scenario);
}
fn scenario(name: []const u8) !void {
    if (std.mem.eql(u8, name, "create")) {
        ui.typeText("   ", true);
        try ui.expect(0, "count", "0 left  /  0 total");
        ui.typeText("Read notes", true);
        ui.typeText("Read notes", false);
        try ui.click(0, "Add");
        const second = try ui.widget(2, "task");
        try ui.click(1, "Delete");
        if (second != try ui.widget(2, "task")) return error.ReplacedRow;
        try ui.click(2, "check");
        try ui.expect(0, "count", "0 left  /  1 total");
        try ui.click(0, "Active");
        try ui.expect(0, "empty", "No matching tasks");
        try ui.click(0, "Done");
        try ui.expect(2, "task", "Read notes");
    } else {
        try ui.expect(0, "count", "0 left  /  1 total");
        try ui.expect(2, "task", "Read notes");
        try ui.click(0, "Clear done");
        try ui.expect(0, "count", "0 left  /  0 total");
        for (0..7) |_| ui.typeText("Next task", true);
        try ui.expect(0, "page", "Page 2 of 2");
        try ui.click(0, "Previous");
        try ui.expect(0, "page", "Page 1 of 2");
        try ui.click(0, "Next");
        try ui.click(9, "Delete");
        try ui.expect(0, "page", "Page 1 of 1");
    }
    std.debug.print("{s} passed\n", .{name});
}
