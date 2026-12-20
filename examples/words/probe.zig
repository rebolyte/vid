const ui = @import("forms.zig");
pub fn run() !void {
    ui.typeText("one  two");
    try ui.expect(2, "2");
    try ui.expect(3, "132 characters left");
    ui.click(0);
    try ui.expect(2, "0");
}
