const ui = @import("forms.zig");
pub fn run() !void {
    ui.typeText("Call the dentist");
    ui.click(0);
    ui.click(2);
    try ui.expect(1, "");
    ui.click(1);
    try ui.expect(2, "Call the dentist");
}
