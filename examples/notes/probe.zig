const ui = @import("forms.zig");
pub fn run() !void {
    ui.typeText("Call the dentist");
    try ui.press("Save");
    try ui.press("Clear editor");
    if (ui.shows("Call the dentist")) return error.NotCleared;
    try ui.press("Reload");
    try ui.expect("Call the dentist");
}
