const ui = @import("forms.zig");
pub fn run() !void {
    ui.typeText("  a   short   line  ");
    try ui.expect(2, "a short line");
}
