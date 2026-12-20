const ui = @import("forms.zig");
pub fn run() !void {
    ui.typeText("one  two");
    try ui.expect("2");
    try ui.expect("132 characters left");
    try ui.press("Clear");
    try ui.expect("0");
}
