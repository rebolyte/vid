const ui = @import("forms.zig");
pub fn run() !void {
    ui.set(&@import("app.zig").degrees, "0");
    try ui.expect("32.00 F");
    try ui.expect("273.15 K");
}
