const ui = @import("forms.zig");
const std = @import("std");
pub const title = "Clean clipboard text";
var original = ui.state("");
var cleaned = ui.state("");
pub fn view() void {
    ui.hint("Collapse whitespace in a short, single-line snippet.");
    ui.field("Source", &original);
    ui.buttons(.{ .Paste = paste, .@"Copy cleaned" = copy });
    ui.panel(&cleaned);
    ui.react(clean);
}
fn clean() void {
    var buf: [255]u8 = undefined;
    var out = std.io.fixedBufferStream(&buf);
    var words = std.mem.tokenizeAny(u8, ui.read(&original), " \t\r\n");
    while (words.next()) |word| {
        if (out.pos > 0) out.writer().writeByte(' ') catch unreachable;
        out.writer().writeAll(word) catch unreachable;
    }
    ui.set(&cleaned, out.getWritten());
}
fn paste() !void {
    const p = ui.c.SDL_GetClipboardText() orelse return error.ClipboardUnavailable;
    defer ui.c.SDL_free(p);
    const s = std.mem.span(p);
    if (s.len > 255) return error.TextTooLong;
    for (s) |*ch| {
        if (std.ascii.isWhitespace(ch.*)) ch.* = ' ';
        if (!std.ascii.isPrint(ch.*)) return error.PrintableAsciiOnly;
    }
    ui.set(&original, s);
}
fn copy() !void {
    if (ui.read(&cleaned).len == 0) return error.NothingToCopy;
    if (ui.c.SDL_SetClipboardText(&cleaned.value.buf) != 0) return error.CopyFailed;
    ui.message("Copied");
}
