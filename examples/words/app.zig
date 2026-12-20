const std = @import("std");
const ui = @import("forms.zig");
pub const title = "Writing meter";
var line = ui.state("");
pub fn view() void {
    ui.field("Short post", &line);
    ui.buttons(.{ .Clear = clear });
    ui.derived("Word count", words);
    ui.derived("140 limit", budget);
}
fn words() ui.Text {
    var tokens = std.mem.tokenizeScalar(u8, ui.read(&line), ' ');
    var count: usize = 0;
    while (tokens.next() != null) count += 1;
    return ui.fmt("{d}", .{count});
}
fn budget() ui.Text {
    const n = ui.read(&line).len;
    if (n > 140) return ui.fmt("{d} characters over", .{n - 140});
    return ui.fmt("{d} characters left", .{140 - n});
}
fn clear() void {
    ui.set(&line, "");
}
