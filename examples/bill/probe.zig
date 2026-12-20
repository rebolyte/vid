const ui = @import("forms.zig");
pub fn run() !void {
    try ui.expect("$24.00");
    ui.set(&@import("app.zig").people, "0");
    try ui.expect("Check amounts and party size");
}
