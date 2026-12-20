const std = @import("std");
const ui = @import("forms.zig");
const app = @import("app.zig");
const window = @import("window.zig");

pub fn run() !void {
    // Switching keeps typed text, choices and focus.
    ui.typeText(" King");
    try ui.press("Garden");
    inline for (.{ "Dark", "Terminal", "Bloomberg", "Windows 95", "REBOL", "Sketch", "Default" }) |name| {
        try ui.press(name);
        try ui.expect("Ada Lovelace King");
        try window.snapshot("VID_SNAPSHOT_" ++ name);
        try ui.checkFit();
    }
    try same(try ui.colorOf("Garden"), 0x245bc1);

    // Looks follow the pointer, including ones that fade.
    try ui.press("Dark");
    try same(try ui.colorOf("Save"), 0x7c6cf2);
    try ui.hover("Save", false);
    window.presentAll();
    try same(try ui.colorOf("Save"), 0x9385ff);
    try ui.hover("Save", true);
    window.presentAll();
    try same(try ui.colorOf("Save"), 0x5b4bd0);
    try ui.hover("Cancel", false);
    window.presentAll();
    try same(try ui.colorOf("Save"), 0x7c6cf2);

    // An app's own style takes its colors from the theme, and part of a window
    // keeps its own theme.
    try same(try ui.colorOf("Own style"), 0x20232b);
    const part = try ui.colorOf("Press me");
    try ui.press("REBOL");
    try same(try ui.colorOf("Own style"), 0x8e806e);
    try same(try ui.colorOf("Press me"), part);

    // Editing a theme in a variable and using it again applies the change.
    const Live = struct {
        var theme = ui.Theme{ .colors = .{ .accent = 0x112233 } };
    };
    ui.useTheme(&Live.theme);
    try same(try ui.colorOf("Save"), 0x112233);
    Live.theme.colors.accent = 0x445566;
    ui.useTheme(&Live.theme);
    try same(try ui.colorOf("Save"), 0x445566);
    try ui.press("Default");
    try same(try ui.colorOf("Save"), 0x245bc1);

    ui.nextInput(false); // To the note.
    ui.typeText("Looks good");
    ui.submit();
    try ui.expect("Looks good");
    try ui.press("Delete");
    try ui.expect("Nothing to delete");
}
fn same(got: u32, want: u32) !void {
    if (got == want) return;
    std.debug.print("Color {x:0>6}, not {x:0>6}\n", .{ got, want });
    return error.WrongColor;
}
