// Brokerless messaging between apps on this Mac, using ZeroMQ publish/subscribe.
//
// Each peer publishes on the first free port in a small range and subscribes to
// all the others. ZeroMQ keeps retrying ports nobody is using, so peers can
// start in any order and no peer is special. Only the loopback interface is used.
const std = @import("std");
const alloc = std.heap.c_allocator;

extern fn zmq_ctx_new() ?*anyopaque;
extern fn zmq_ctx_shutdown(context: *anyopaque) c_int;
extern fn zmq_ctx_term(context: *anyopaque) c_int;
extern fn zmq_socket(context: *anyopaque, kind: c_int) ?*anyopaque;
extern fn zmq_setsockopt(socket: *anyopaque, option: c_int, value: *const anyopaque, size: usize) c_int;
extern fn zmq_bind(socket: *anyopaque, address: [*:0]const u8) c_int;
extern fn zmq_connect(socket: *anyopaque, address: [*:0]const u8) c_int;
extern fn zmq_send(socket: *anyopaque, data: [*]const u8, len: usize, flags: c_int) c_int;
extern fn zmq_recv(socket: *anyopaque, data: [*]u8, len: usize, flags: c_int) c_int;
extern fn zmq_close(socket: *anyopaque) c_int;
extern fn zmq_errno() c_int;
const publish = 1;
const subscribe = 2;
const option_subscribe = 6;
const option_linger = 17;
const option_reconnect = 18;
const option_max_size = 22;
const option_timeout = 27;
const dont_wait = 1;
const terminated = 156384712 + 53; // ETERM

pub const peers = 16;
pub const max_size = 4096;

pub const Link = struct {
    context: *anyopaque,
    out: *anyopaque,
    port: u16,
    wake: *const fn () void,
    thread: std.Thread,
    mutex: std.Thread.Mutex = .{},
    inbox: std.ArrayListUnmanaged([]u8) = .empty,

    // Call in place: the receiving thread keeps the address. `wake` is called
    // on that thread when messages arrive, and at least once a second.
    pub fn open(self: *Link, base: u16, wake: *const fn () void) !void {
        const context = zmq_ctx_new() orelse return error.NetworkUnavailable;
        errdefer _ = zmq_ctx_term(context);
        const out = zmq_socket(context, publish) orelse return error.NetworkUnavailable;
        errdefer _ = zmq_close(out);
        set(out, option_linger, 300); // Time for a goodbye to leave.
        var buf: [32]u8 = undefined;
        const port = for (0..peers) |i| {
            const port = base + @as(u16, @intCast(i));
            if (zmq_bind(out, address(&buf, port)) == 0) break port;
        } else return error.TooManyPeers;
        const in = zmq_socket(context, subscribe) orelse return error.NetworkUnavailable;
        errdefer _ = zmq_close(in);
        _ = zmq_setsockopt(in, option_subscribe, "", 0);
        const limit: i64 = max_size;
        _ = zmq_setsockopt(in, option_max_size, &limit, @sizeOf(i64));
        set(in, option_linger, 0);
        set(in, option_reconnect, 250);
        set(in, option_timeout, 1000);
        for (0..peers) |i| {
            const other = base + @as(u16, @intCast(i));
            if (other != port and zmq_connect(in, address(&buf, other)) != 0) return error.NetworkUnavailable;
        }
        self.* = .{ .context = context, .out = out, .port = port, .wake = wake, .thread = undefined };
        self.thread = try std.Thread.spawn(.{}, receive, .{ self, in });
    }
    pub fn close(self: *Link) void {
        _ = zmq_close(self.out);
        _ = zmq_ctx_shutdown(self.context);
        self.thread.join();
        _ = zmq_ctx_term(self.context);
        for (self.inbox.items) |bytes| alloc.free(bytes);
        self.inbox.deinit(alloc);
    }
    pub fn send(self: *Link, bytes: []const u8) void {
        // A publisher never blocks. Peers that aren't listening miss the message.
        _ = zmq_send(self.out, bytes.ptr, bytes.len, dont_wait);
    }
    // The oldest waiting message, owned by the caller.
    pub fn next(self: *Link) ?[]u8 {
        self.mutex.lock();
        defer self.mutex.unlock();
        return if (self.inbox.items.len == 0) null else self.inbox.orderedRemove(0);
    }
    fn receive(self: *Link, in: *anyopaque) void {
        defer _ = zmq_close(in);
        var buf: [max_size]u8 = undefined;
        while (true) {
            const n = zmq_recv(in, &buf, buf.len, 0);
            if (n < 0 and zmq_errno() == terminated) return;
            if (n > 0 and n <= buf.len) self.push(buf[0..@intCast(n)]);
            self.wake();
        }
    }
    fn push(self: *Link, bytes: []const u8) void {
        self.mutex.lock();
        defer self.mutex.unlock();
        if (self.inbox.items.len >= 1000) return; // The app has stalled.
        const copy = alloc.dupe(u8, bytes) catch return;
        self.inbox.append(alloc, copy) catch alloc.free(copy);
    }
};
fn set(socket: *anyopaque, option: c_int, value: c_int) void {
    _ = zmq_setsockopt(socket, option, &value, @sizeOf(c_int));
}
fn address(buf: *[32]u8, port: u16) [*:0]const u8 {
    return (std.fmt.bufPrintZ(buf, "tcp://127.0.0.1:{d}", .{port}) catch unreachable).ptr;
}
