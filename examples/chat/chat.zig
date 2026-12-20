// The chat itself: who is here, what was said, and the messages peers exchange.
const std = @import("std");
const ui = @import("forms.zig");
const net = @import("net.zig");
const alloc = std.heap.c_allocator;

pub const Channel = struct { id: u64 = 0, name: []const u8, unread: u32 = 0 };
pub const Member = struct { id: u64 = 0, peer: []const u8, nick: []const u8, channels: []const u8 };
pub const Message = struct { id: u64 = 0, channel: u64, kind: Kind, time: i64, nick: []const u8, text: []const u8 };
pub const Kind = enum { say, me, notice };

pub var channels = ui.collection(Channel, .{ .max = 32 });
pub var members = ui.collection(Member, .{ .max = net.peers }); // Everyone else.
pub var messages = ui.collection(Message, .{});
pub var current = ui.signal(u64, 0);
pub var nick = ui.state("");
pub var online = ui.signal(bool, false);
pub var show_times = ui.signal(bool, true);
pub var show_nicks = ui.signal(bool, true);
pub var theme = ui.signal(ui.themes.Name, .Default);

// --- Wire format: one JSON object per message. A hello describes a peer
// completely and repeats every second, so a missed one doesn't matter.

const Packet = struct {
    kind: enum { hello, bye, say, me },
    peer: []const u8,
    nick: []const u8,
    since: i64 = 0,
    channels: []const []const u8 = &.{},
    channel: []const u8 = "",
    text: []const u8 = "",
};
const hello_every = 1000;
pub var forget_after: u64 = 5000; // Tests shorten this.
const listen_first = 1500; // Learn who is here before announcing a name.

var link: net.Link = undefined;
var peer_buf: [16]u8 = undefined;
var since: i64 = 0;
var started: u64 = 0;
var last_hello: u64 = 0;
var last_seen = std.AutoHashMap(u64, u64).init(alloc);

pub fn open() !void {
    load() catch |err| if (err != error.FileNotFound) std.debug.print("Using default settings: {s}\n", .{@errorName(err)});
    if (ui.read(&nick).len == 0) ui.set(&nick, defaultNick());
    if (channels.len() == 0) for ([_][]const u8{ "#general", "#random" }) |name| {
        _ = try channels.append(.{ .name = name });
    };
    current.set(channels.items()[0].id);
    _ = std.fmt.bufPrint(&peer_buf, "{x:0>16}", .{std.crypto.random.int(u64)}) catch unreachable;
    since = std.time.milliTimestamp();
    started = now();
    const base = if (std.posix.getenv("VID_CHAT_PORT")) |text| try std.fmt.parseInt(u16, text, 10) else 47700;
    try link.open(base, ui.wake);
}
pub fn close() void {
    send(.{ .kind = .bye, .peer = &peer_buf, .nick = ui.read(&nick) });
    link.close();
    channels.close();
    members.close();
    messages.close();
    last_seen.deinit();
}
fn now() u64 {
    return ui.c.SDL_GetTicks64();
}
fn send(packet: Packet) void {
    var buf: [net.max_size]u8 = undefined;
    var out = std.io.fixedBufferStream(&buf);
    std.json.stringify(packet, .{}, out.writer()) catch return;
    link.send(out.getWritten());
}
fn announce() void {
    if (!online.peek()) return;
    var names: [32][]const u8 = undefined;
    for (channels.items(), 0..) |channel, i| names[i] = channel.name;
    send(.{ .kind = .hello, .peer = &peer_buf, .nick = ui.read(&nick), .since = since, .channels = names[0..channels.len()] });
    last_hello = now();
}

// Called on the event loop after the network thread wakes it.
pub fn tick() void {
    ui.rx.beginBatch();
    defer ui.rx.endBatch();
    while (link.next()) |bytes| {
        defer alloc.free(bytes);
        const parsed = std.json.parseFromSlice(Packet, alloc, bytes, .{ .ignore_unknown_fields = true }) catch continue;
        defer parsed.deinit();
        receive(parsed.value) catch {}; // Ignore anything malformed.
    }
    if (!online.peek() and now() - started >= listen_first) {
        online.set(true);
        announce();
    }
    if (now() - last_hello >= hello_every) announce();
    var i = members.len();
    while (i > 0) {
        i -= 1;
        const member = members.items()[i];
        if (now() - (last_seen.get(member.id) orelse 0) > forget_after) leave(member);
    }
}
fn receive(packet: Packet) !void {
    if (packet.peer.len != 16 or !validNick(packet.nick) or std.mem.eql(u8, packet.peer, &peer_buf)) return error.Invalid;
    switch (packet.kind) {
        .hello => try greet(packet),
        .bye => if (find(packet.peer)) |member| leave(member),
        .say, .me => {
            if (!validText(packet.text)) return error.Invalid;
            const channel = channelNamed(packet.channel) orelse return;
            try post(channel.id, if (packet.kind == .me) .me else .say, packet.nick, packet.text);
            if (channel.id != current.peek()) try channels.set(channel.id, .unread, channel.unread + 1);
        },
    }
}
fn greet(packet: Packet) !void {
    if (packet.channels.len > 32) return error.Invalid;
    var buf: [32 * 24]u8 = undefined;
    var out = std.io.fixedBufferStream(&buf);
    try out.writer().writeByte(' ');
    for (packet.channels) |name| {
        if (!validChannel(name)) return error.Invalid;
        try out.writer().print("{s} ", .{name});
    }
    const joined = out.getWritten();
    const known = find(packet.peer);
    const id = if (known) |member| member.id else try members.append(.{ .peer = packet.peer, .nick = packet.nick, .channels = joined });
    try last_seen.put(id, now());
    // Compare with what we knew, and tell the channels we share.
    for (channels.items()) |channel| {
        const before = if (known) |member| isIn(member.channels, channel.name) else false;
        const after = isIn(joined, channel.name);
        const renamed = if (known) |member| !std.mem.eql(u8, member.nick, packet.nick) else false;
        if (before and after and renamed) try notice(channel.id, "{s} is now {s}", .{ known.?.nick, packet.nick });
        if (after and !before) try notice(channel.id, "{s} {s}", .{ packet.nick, if (known == null and packet.since < since) "is here" else "joined" });
        if (before and !after) try notice(channel.id, "{s} left", .{packet.nick});
    }
    try members.set(id, .nick, packet.nick);
    try members.set(id, .channels, joined);
    if (known == null) announce(); // They may not know about us yet.
    // Whoever arrived later gives up a shared name.
    const earlier = packet.since < since or (packet.since == since and std.mem.lessThan(u8, packet.peer, &peer_buf));
    if (earlier and std.ascii.eqlIgnoreCase(packet.nick, ui.read(&nick))) {
        const mine = ui.read(&nick);
        const renamed = ui.fmt("{s}_", .{mine[0..@min(mine.len, 19)]});
        // At the length limit, adding to the end would change nothing.
        nick.set(if (std.mem.eql(u8, renamed.slice(), mine)) ui.fmt("guest-{d}", .{link.port}) else renamed);
        try notice(current.peek(), "{s} was taken, so you are {s}", .{ packet.nick, ui.read(&nick) });
        announce();
    }
}
fn leave(member: Member) void {
    for (channels.items()) |channel| if (isIn(member.channels, channel.name)) notice(channel.id, "{s} left", .{member.nick}) catch {};
    _ = last_seen.remove(member.id);
    members.remove(member.id);
}
fn find(peer: []const u8) ?Member {
    for (members.items()) |member| if (std.mem.eql(u8, member.peer, peer)) return member;
    return null;
}
pub fn isIn(list: []const u8, name: []const u8) bool {
    var names = std.mem.tokenizeScalar(u8, list, ' ');
    while (names.next()) |other| if (std.mem.eql(u8, other, name)) return true;
    return false;
}

fn post(channel: u64, kind: Kind, from: []const u8, text: []const u8) !void {
    if (messages.len() >= 1000) messages.remove(messages.items()[0].id);
    _ = try messages.append(.{ .channel = channel, .kind = kind, .time = std.time.timestamp(), .nick = from, .text = text });
}
fn notice(channel: u64, comptime format: []const u8, args: anytype) !void {
    if (channel != 0) try post(channel, .notice, "", ui.fmt(format, args).slice());
}

// --- What the user can do

pub fn channelNamed(name: []const u8) ?Channel {
    for (channels.items()) |channel| if (std.mem.eql(u8, channel.name, name)) return channel;
    return null;
}
pub fn select(id: u64) void {
    current.set(id);
    channels.set(id, .unread, 0) catch {};
}
pub fn join(raw: []const u8) !void {
    const trimmed = std.mem.trim(u8, raw, " #");
    var buf: [24]u8 = undefined;
    const typed = std.fmt.bufPrint(&buf, "#{s}", .{trimmed}) catch return error.ChannelNameTooLong;
    const name = std.ascii.lowerString(&buf, typed);
    if (!validChannel(name)) return error.UseLettersNumbersOrDashes;
    if (channelNamed(name)) |channel| return select(channel.id);
    select(try channels.append(.{ .name = name }));
    announce();
    try save();
}
pub fn part() !void {
    const id = current.peek();
    if (id == 0) return error.NoChannelSelected;
    step(if (channels.items()[0].id == id) 1 else -1);
    channels.remove(id);
    messages.removeWhere(struct {
        fn gone(message: Message) bool {
            return channels.get(message.channel) == null;
        }
    }.gone);
    if (channels.get(current.peek()) == null) current.set(0);
    announce();
    try save();
}
fn step(by: isize) void {
    const list = channels.items();
    for (list, 0..) |channel, i| if (channel.id == current.peek()) {
        const len: isize = @intCast(list.len);
        return select(list[@intCast(@mod(@as(isize, @intCast(i)) + by, len))].id);
    };
}
pub fn next() void {
    step(1);
}
pub fn previous() void {
    step(-1);
}
pub fn clear() void {
    messages.removeWhere(struct {
        fn here(message: Message) bool {
            return message.channel == current.peek();
        }
    }.here);
}
pub fn rename(raw: []const u8) !void {
    const name = std.mem.trim(u8, raw, " ");
    if (!validNick(name)) return error.UseUpToTwentyLettersNumbersOrDashes;
    const old = nick.peek();
    if (std.mem.eql(u8, old.slice(), name)) return;
    for (members.items()) |member| if (std.ascii.eqlIgnoreCase(member.nick, name)) return error.UsernameInUse;
    ui.set(&nick, name);
    for (channels.items()) |channel| try notice(channel.id, "{s} is now {s}", .{ old.slice(), name });
    announce();
    try save();
}
// A line typed into the message box.
pub fn submit(raw: []const u8) !void {
    const line = std.mem.trim(u8, raw, " ");
    if (line.len == 0) return;
    if (line[0] != '/') return say(.say, line);
    const space = std.mem.indexOfScalar(u8, line, ' ') orelse line.len;
    const command = std.meta.stringToEnum(enum { join, part, nick, me, clear, help }, line[1..space]) orelse return error.UnknownCommandTryHelp;
    const rest = std.mem.trim(u8, line[space..], " ");
    switch (command) {
        .join => try join(rest),
        .part => try part(),
        .nick => try rename(rest),
        .me => try say(.me, rest),
        .clear => clear(),
        .help => try help(),
    }
}
pub fn help() !void {
    for ([_][]const u8{
        "/join #channel     Join or switch to a channel",
        "/part     Leave this channel",
        "/nick name     Change your username",
        "/me waves     Describe what you are doing",
        "/clear     Remove messages from your screen",
    }) |line| try notice(current.peek(), "{s}", .{line});
}
fn say(kind: Kind, text: []const u8) !void {
    const channel = channels.get(current.peek()) orelse return error.JoinAChannelFirst;
    if (!online.peek()) return error.StillConnecting;
    if (!validText(text)) return error.NothingToSend;
    send(.{ .kind = if (kind == .me) .me else .say, .peer = &peer_buf, .nick = ui.read(&nick), .channel = channel.name, .text = text });
    try post(channel.id, kind, ui.read(&nick), text);
}

fn validNick(name: []const u8) bool {
    if (name.len == 0 or name.len > 20) return false;
    for (name) |ch| if (!std.ascii.isAlphanumeric(ch) and ch != '-' and ch != '_') return false;
    return true;
}
fn validChannel(name: []const u8) bool {
    if (name.len < 2 or name.len > 21 or name[0] != '#') return false;
    for (name[1..]) |ch| if (!std.ascii.isLower(ch) and !std.ascii.isDigit(ch) and ch != '-' and ch != '_') return false;
    return true;
}
fn validText(text: []const u8) bool {
    if (text.len == 0 or text.len > 255) return false;
    for (text) |ch| if (!std.ascii.isPrint(ch)) return false;
    return true;
}
fn defaultNick() []const u8 {
    const user = std.posix.getenv("USER") orelse return "guest";
    return if (validNick(user)) user else "guest";
}

// --- Settings, shared by every copy of the app. The last one saved wins.

const Settings = struct { nick: []const u8, show_times: bool, show_nicks: bool, theme: ui.themes.Name = .Default, channels: []const []const u8 };
fn load() !void {
    const path = try ui.dataPath("settings.json");
    defer alloc.free(path);
    const bytes = try std.fs.cwd().readFileAlloc(alloc, path, 64 * 1024);
    defer alloc.free(bytes);
    const parsed = try std.json.parseFromSlice(Settings, alloc, bytes, .{ .ignore_unknown_fields = true });
    defer parsed.deinit();
    const saved = parsed.value;
    if (!validNick(saved.nick)) return error.InvalidSettings;
    ui.set(&nick, saved.nick);
    show_times.set(saved.show_times);
    show_nicks.set(saved.show_nicks);
    theme.set(saved.theme);
    for (saved.channels) |name| if (validChannel(name) and channelNamed(name) == null) {
        _ = try channels.append(.{ .name = name });
    };
}
pub fn save() !void {
    const path = try ui.dataPath("settings.json");
    defer alloc.free(path);
    var names: [32][]const u8 = undefined;
    for (channels.items(), 0..) |channel, i| names[i] = channel.name;
    var file = try std.fs.cwd().atomicFile(path, .{ .mode = 0o600 });
    defer file.deinit();
    try std.json.stringify(Settings{
        .nick = ui.read(&nick),
        .show_times = show_times.peek(),
        .show_nicks = show_nicks.peek(),
        .theme = theme.peek(),
        .channels = names[0..channels.len()],
    }, .{ .whitespace = .indent_2 }, file.file.writer());
    try file.finish();
}
