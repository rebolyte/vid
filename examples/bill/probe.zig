const ui = @import("forms.zig");
pub fn run() !void {
    try ui.expect(4, "$24.00");
    ui.set(&@import("app.zig").people, "0");
    try ui.expect(4, "Check amounts and party size");
}
