const std = @import("std");
const ui = @import("forms.zig");
const data = @import("data.zig");
const app = @import("app.zig");
const window = @import("window.zig");

pub fn run() !void {
    // The window has settled, so the numbers have finished counting.
    try ui.expect("$447,600");
    try ui.expect("+20.1% from 2025");

    // Part of the way through, everything is between its old and new value.
    try ui.press("Quarter");
    try ui.expect("$447,600");
    ui.wait(120);
    if (ui.shows("$447,600") or ui.shows("$144,400")) return error.NotMoving;
    try window.freeze("VID_SNAPSHOT_A");
    ui.wait(1000);
    try ui.expect("$144,400");
    try ui.expect("1,874");

    // Changing direction midway still arrives.
    try ui.press("Day");
    ui.wait(100);
    try window.freeze("VID_SNAPSHOT_J");
    try ui.press("Year");
    ui.wait(1000);
    try ui.expect("$447,600");

    // The dialog covers the window, then leaves it usable.
    try ui.press("\u{e154}   Settings");
    ui.wait(60);
    try window.freeze("VID_SNAPSHOT_B");
    ui.wait(1000);
    try ui.expect("Weekly report");
    if (ui.shows("Overview")) return error.PageStayed;
    try window.freeze("VID_SNAPSHOT_C");
    try ui.press("Weekly report");
    ui.wait(80);
    try window.freeze("VID_SNAPSHOT_D");
    ui.wait(500);
    ui.typeText(" King");
    try ui.press("Save changes");
    try ui.expect("Ada Lovelace King");
    ui.wait(300);
    try ui.expect("Changes saved");
    ui.wait(4000); // The message leaves by itself.
    ui.wait(300);
    if (ui.shows("Changes saved")) return error.MessageStayed;

    try ui.press("\u{e18e}  Delete sales data");
    ui.wait(60);
    try window.freeze("VID_SNAPSHOT_E");
    ui.wait(500);
    try window.freeze("VID_SNAPSHOT_F");
    if (ui.press("Save changes")) |_| return error.NotCovered else |err| if (err != error.ButtonUnreachable) return err;
    try ui.press("Cancel");
    ui.wait(500);
    if (ui.shows("Delete all sales data?")) return error.DialogStayed;

    // Deleting empties the dashboard, and Undo brings it back.
    try ui.press("\u{e18e}  Delete sales data");
    ui.wait(500);
    try ui.press("Delete");
    ui.wait(1000);
    try ui.expect("$0");
    try ui.expect("No sales yet");
    try window.freeze("VID_SNAPSHOT_G");
    try ui.press("Undo");
    ui.wait(1000);
    try ui.expect("$447,600");
    try ui.expect("Olivia Martin");

    // The theme changes at once. The switch still slides.
    try ui.press("Dark mode");
    ui.wait(1000);
    window.newest.?.point_at(.{ .x = 560, .y = 480 }, false);
    try window.freeze("VID_SNAPSHOT_H");
    try ui.press("\u{e154}   Settings");
    ui.wait(1000);
    try window.freeze("VID_SNAPSHOT_I");
    try ui.press("\u{e1c1}   Overview");
    ui.wait(1000);

    // Put back whatever the clipboard held.
    const c = ui.c;
    const before = c.SDL_GetClipboardText();
    defer c.SDL_free(before);
    defer _ = c.SDL_SetClipboardText(before);
    try ui.press("\u{e09e}  Copy CSV");
    const copied = c.SDL_GetClipboardText();
    defer c.SDL_free(copied);
    if (std.mem.indexOf(u8, std.mem.span(copied), "Dec,49400\n") == null) return error.NotCopied;
    ui.wait(5000);
    ui.wait(500);
}
