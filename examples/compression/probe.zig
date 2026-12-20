const ui = @import("forms.zig");
pub fn run() !void {
    ui.click(0);
    try ui.expect(2, "120 bytes");
    try ui.expect(3, "12 bytes");
}
