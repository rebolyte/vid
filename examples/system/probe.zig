const std = @import("std");
const app = @import("app.zig");
pub fn run() !void {
    try @import("forms.zig").press("Refresh");
    if (!std.mem.containsAtLeast(u8, app.report.peek().slice(), 1, "Darwin")) return error.HostInfo;
}
