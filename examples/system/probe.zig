const std = @import("std");
pub fn run() !void {
    @import("forms.zig").click(0);
    if (!std.mem.containsAtLeast(u8, @import("vid.zig").valueAt(1), 1, "Darwin")) return error.HostInfo;
}
