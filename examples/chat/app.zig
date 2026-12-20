const std = @import("std");
const ui = @import("forms.zig");
const chat = @import("chat.zig");
const dialogs = @import("dialogs.zig");
const time = @cImport(@cInclude("time.h"));

pub const title = "Local Chat";
pub const size = .{ .width = 920, .height = 600 };
pub const minimum = 680;
pub const bare = true; // Fill the window, without VID's heading and status line.
pub const init = chat.open;
pub const deinit = chat.close;
pub const tick = chat.tick;
pub const settings = dialogs.openSettings;

pub fn menu() void {
    ui.menu("Channel");
    ui.menuItem("Join Channel…", "j", dialogs.openJoin);
    ui.menuItem("Leave Channel", "L", chat.part);
    ui.menuLine();
    ui.menuItem("Previous Channel", "[", chat.previous);
    ui.menuItem("Next Channel", "]", chat.next);
    ui.menuLine();
    ui.menuItem("Clear Messages", "k", chat.clear);
    ui.menu("View");
    ui.menuToggle("People", "u", &chat.show_nicks);
    ui.menuToggle("Timestamps", "t", &chat.show_times);
    ui.menu("Help");
    ui.menuItem("Chat Commands", "", chat.help);
}

pub fn view() void {
    {
        ui.row(.{ .grow = 1, .gap = 0, .place = .stretch });
        defer ui.end();
        channelList();
        conversation();
        peopleList();
    }
    statusBar();
}

const side = 0xe6edf7;
fn channelList() void {
    ui.column(.{ .width = 170, .pad = 12, .background = side, .radius = 0 });
    defer ui.end();
    ui.hint("Channels");
    {
        ui.column(.{ .grow = 1, .gap = 2, .scroll = true });
        defer ui.end();
        ui.each(&chat.channels, always, channelRow);
    }
    ui.quiet("Join channel", dialogs.openJoin);
}
fn always(_: chat.Channel) bool {
    return true;
}
fn channelRow(channel: chat.Channel) void {
    ui.add(ChannelRow{ .channel = channel.id, .unread = channel.unread, .name = ui.dupe(channel.name) });
}
const ChannelRow = struct {
    channel: u64,
    unread: u32,
    name: []const u8,
    pub fn view(self: *ChannelRow) void {
        const label = if (self.unread == 0) self.name else ui.dupe(ui.fmt("{s} ({d})", .{ self.name, self.unread }).slice());
        ui.option(label, ui.bind(self, selected), ui.bind(self, open));
    }
    fn selected(self: *ChannelRow) bool {
        return chat.current.get() == self.channel;
    }
    fn open(self: *ChannelRow) void {
        chat.select(self.channel);
    }
};

fn conversation() void {
    ui.column(.{ .pad = 14, .background = 0xffffff, .radius = 0 });
    defer ui.end();
    ui.heading(channelName);
    {
        ui.column(.{ .grow = 1, .gap = 6, .follow = true });
        defer ui.end();
        ui.each(&chat.messages, isHere, messageRow);
    }
    ui.entry("  Message, or /help", "Send", chat.submit);
}
fn channelName() ui.Text {
    const channel = chat.channels.get(chat.current.get()) orelse return ui.Text.from("No channel");
    return ui.Text.from(channel.name);
}
fn isHere(message: chat.Message) bool {
    return message.channel == chat.current.get();
}
fn messageRow(message: chat.Message) void {
    ui.row(.{ .gap = 8, .place = .start });
    defer ui.end();
    if (chat.show_times.get()) {
        ui.width(44);
        ui.hint(clock(message.time).slice());
    }
    switch (message.kind) {
        .say => {
            ui.width(104);
            ui.color(nickColor(message.nick));
            ui.text(message.nick);
            ui.paragraph(message.text);
        },
        .me => {
            ui.color(nickColor(message.nick));
            ui.paragraph(ui.fmt("* {s} {s}", .{ message.nick, message.text }).slice());
        },
        .notice => {
            ui.color(0x526987);
            ui.paragraph(message.text);
        },
    }
}
fn clock(at: i64) ui.Text {
    var when: time.struct_tm = undefined;
    _ = time.localtime_r(&@as(time.time_t, at), &when);
    return ui.fmt("{d:0>2}:{d:0>2}", .{ @as(u32, @intCast(when.tm_hour)), @as(u32, @intCast(when.tm_min)) });
}
fn nickColor(nick: []const u8) u32 {
    const palette = [_]u32{ 0x245bc1, 0x9b3c50, 0x1f7a5c, 0x8a5a12, 0x6b3fa0, 0x0f6f86 };
    return palette[std.hash.Wyhash.hash(0, nick) % palette.len];
}

fn peopleList() void {
    ui.column(.{ .width = 160, .pad = 12, .background = side, .radius = 0, .visible = &chat.show_nicks });
    defer ui.end();
    ui.hint(peopleCount);
    ui.column(.{ .grow = 1, .scroll = true });
    defer ui.end();
    ui.dynamic(people);
}
const Nicks = struct {
    buf: [17][]const u8 = undefined,
    len: usize = 0,
    fn add(self: *Nicks, nick: []const u8) void {
        self.buf[self.len] = nick;
        self.len += 1;
    }
    // Everyone in the current channel, sorted. Reads signals, so callers update.
    fn here() Nicks {
        var self = Nicks{};
        const channel = chat.channels.get(chat.current.get()) orelse return self;
        self.add(ui.read(&chat.nick));
        for (chat.members.items()) |member| if (chat.isIn(member.channels, channel.name)) self.add(member.nick);
        std.mem.sort([]const u8, self.buf[0..self.len], {}, struct {
            fn before(_: void, a: []const u8, b: []const u8) bool {
                return std.ascii.lessThanIgnoreCase(a, b);
            }
        }.before);
        return self;
    }
};
fn peopleCount() ui.Text {
    const n = Nicks.here().len;
    return ui.fmt("{d} {s}", .{ n, if (n == 1) "person" else "people" });
}
fn people() void {
    const nicks = Nicks.here();
    for (nicks.buf[0..nicks.len]) |nick| {
        ui.color(nickColor(nick));
        ui.text(nick);
    }
}

fn statusBar() void {
    ui.row(.{ .pad = 9, .background = 0xd3deee, .radius = 0 });
    defer ui.end();
    ui.text(status);
    ui.spacer();
    ui.text(ui.notice());
}
fn status() ui.Text {
    if (!chat.online.get()) return ui.Text.from("Looking for other people...");
    const others = chat.members.len();
    const name = ui.read(&chat.nick);
    if (others == 0) return ui.fmt("Online as {s}.  Nobody else is here.", .{name});
    return ui.fmt("Online as {s} with {d} other{s}", .{ name, others, if (others == 1) "" else "s" });
}
