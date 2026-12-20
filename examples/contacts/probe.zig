const ui = @import("forms.zig");
pub fn run() !void {
    ui.typeText("Ada O'Neil");
    ui.nextInput(false);
    ui.typeText("ada@example.com");
    try ui.press("Save");
    try ui.expect("Saved");
    ui.typeText("x");
    try ui.expect("ada@example.comx");
    try ui.press("Find");
    try ui.expect("ada@example.com");
}
