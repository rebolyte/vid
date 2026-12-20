const ui = @import("forms.zig");
pub fn run() !void {
    try ui.press("Repeating");
    try ui.expect("120 bytes");
    try ui.expect("12 bytes");
}
