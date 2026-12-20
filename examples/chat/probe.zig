// test.py runs two copies of this at once, as "first" and "second".
const std = @import("std");
const ui = @import("forms.zig");
const window = @import("window.zig");
const chat = @import("chat.zig");
const net = @import("net.zig");

fn step() void {
    _ = window.pump();
    chat.tick();
    ui.c.SDL_Delay(10);
}
fn wait(text: []const u8) !void {
    for (0..1500) |_| {
        if (ui.shows(text)) return;
        step();
    }
    try ui.expect(text);
}
fn say(text: []const u8) void {
    ui.typeText(text);
    ui.submit();
}
pub fn run() !void {
    const role = std.posix.getenv("VID_CHAT_ROLE") orelse return error.NoRole;
    for (0..500) |_| if (!chat.online.peek()) step();
    if (std.mem.eql(u8, role, "first")) try first() else try second();
}
fn first() !void {
    try wait("Online as sam with 1 other");
    try wait("sam_ joined"); // Same saved name, so the later arrival changed.
    try ui.expect("2 people");
    say("hello from first");
    try wait("hello from second");
    try wait("* zoe waves");
    try ui.expect("sam_ is now zoe");
    say("/join zig");
    try wait("zoe joined"); // Already there, but new to this channel's list.
    try wait("#general (1)");
    try ui.press("#general (1)");
    if (ui.shows("#general (1)")) return error.UnreadNotCleared;
    try wait("that was unread");
    say("goodbye zoe");
    try wait("zoe left");
    try ui.expect("1 person");
    try strangers();
}
// A peer that sends nonsense, then vanishes without saying goodbye.
fn strangers() !void {
    var link: net.Link = undefined;
    try link.open(47800, quiet);
    defer link.close();
    const hello = "{\"kind\":\"hello\",\"peer\":\"00000000deadbeef\",\"nick\":\"ghost\",\"since\":1,\"channels\":[\"#general\"]}";
    for (0..500) |_| {
        for ([_][]const u8{
            "",
            "not json",
            "{\"kind\":\"say\"}",
            "{\"kind\":\"hello\",\"peer\":\"0123456789abcdef\",\"nick\":\"two words\",\"channels\":[]}",
            "{\"kind\":\"hello\",\"peer\":\"0123456789abcdef\",\"nick\":\"mallory\",\"channels\":[\"#Bad Name\"]}",
            "{\"kind\":\"say\",\"peer\":\"0123456789abcdef\",\"nick\":\"mallory\",\"channel\":\"#general\",\"text\":\"line\\nbreak\"}",
            hello,
        }) |bytes| link.send(bytes);
        if (ui.shows("ghost is here")) break;
        step();
    }
    try ui.expect("2 people");
    if (ui.shows("mallory") or ui.shows("two words")) return error.AcceptedNonsense;
    chat.forget_after = 1000;
    try wait("ghost left");
    try ui.expect("1 person");
}
fn quiet() void {}
fn second() !void {
    try wait("sam is here");
    try ui.expect("Online as sam_ with 1 other");
    try wait("hello from first");
    say("hello from second");
    if (ui.shows("hello from second") == false) return error.OwnMessageMissing;

    // Settings opens in its own window from the app menu.
    try ui.choose("Settings…");
    try ui.expect("Username");
    try window.snapshot("VID_SNAPSHOT_SETTINGS");
    try ui.choose("Settings…");
    if (window.newest.?.older.?.older != null) return error.OpenedTwice;
    for (0..4) |_| ui.c.lv_textarea_delete_char(ui.editor().?);
    ui.typeText("SAM");
    try ui.press("Save");
    try ui.expect("Username in use"); // Stays open and explains why.
    for (0..3) |_| ui.c.lv_textarea_delete_char(ui.editor().?);
    ui.typeText("zoe");
    try ui.press("REBOL 2");
    if (try ui.colorOf("Send") != 0x245bc1) return error.ThemeBeforeSave;
    try ui.press("Save");
    if (try ui.colorOf("Send") != 0x4278c0) return error.ThemeNotSaved;
    if (ui.shows("Username")) return error.SettingsStillOpen;
    try ui.expect("zoe");
    say("/me waves");

    // The title bar's close button.
    try ui.choose("Settings…");
    var event = std.mem.zeroes(ui.c.SDL_Event);
    event.type = ui.c.SDL_WINDOWEVENT;
    event.window.event = ui.c.SDL_WINDOWEVENT_CLOSE;
    event.window.windowID = ui.c.SDL_GetWindowID(window.newest.?.window);
    _ = ui.c.SDL_PushEvent(&event);
    if (!window.pump()) return error.QuitInstead;
    if (ui.shows("Username")) return error.SettingsStillOpen;

    try ui.choose("People");
    if (ui.shows("2 people") or ui.isChecked("People")) return error.PeopleStillShown;
    try ui.choose("People");
    try ui.expect("2 people");

    try ui.choose("Join Channel…");
    ui.typeText("bad name!");
    ui.submit();
    try ui.expect("Use letters numbers or dashes");
    for (0..9) |_| ui.c.lv_textarea_delete_char(ui.editor().?);
    ui.typeText("Zig");
    ui.submit();
    try ui.expect("#zig");
    if (ui.shows("Join a channel")) return error.JoinStillOpen;
    try ui.choose("Previous Channel");
    try ui.choose("Previous Channel");
    say("that was unread");
    try wait("goodbye zoe");
    say("/nope");
    try ui.expect("Unknown command try help");
    for (0..5) |_| ui.c.lv_textarea_delete_char(ui.editor().?);

    // Long conversations stay at the newest message unless scrolled up.
    for (0..40) |_| say("The quick brown fox jumps over the lazy dog while the kettle boils and the rain falls on the roof.");
    step();
    window.presentAll();
}
