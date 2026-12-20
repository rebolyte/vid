const ui = @import("forms.zig");
const vid = @import("vid.zig");
pub fn run() !void {
    ui.typeText("Ada O'Neil");
    vid.nextInput(false);
    ui.typeText("ada@example.com");
    ui.click(1);
    try ui.expect(0, "Saved");
    ui.typeText("x");
    ui.click(0);
    try ui.expect(2, "ada@example.com");
}
