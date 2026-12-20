// A reactive list of records with stable IDs and optional JSON storage.
// Headless: depends only on signals. Collections must have a stable address.
const std = @import("std");
const builtin = @import("builtin");
const rx = @import("signals.zig");
const alloc = if (builtin.is_test) std.testing.allocator else std.heap.c_allocator;

pub const Options = struct {
    file: ?[]const u8 = null, // Saved after every batch of changes once opened.
    max: usize = 10_000,
};
pub fn collection(comptime T: type, options: Options) Collection(T) {
    return .{ .options = options };
}

// T needs an `id: u64 = 0` field, which the collection assigns. Strings are
// copied on the way in, so callers can pass temporary buffers.
pub fn Collection(comptime T: type) type {
    return struct {
        const Self = @This();
        pub const Item = T;
        const Field = std.meta.FieldEnum(T);
        const Storage = struct { dir: std.fs.Dir, lock: std.fs.File };

        options: Options,
        list: std.ArrayListUnmanaged(T) = .empty,
        revisions: std.ArrayListUnmanaged(usize) = .empty, // Version of each item's last change.
        version: rx.Signal(usize) = rx.signal(usize, 0),
        failed: rx.Signal(bool) = rx.signal(bool, false),
        next_id: u64 = 1,
        storage: ?Storage = null,
        saver: rx.Subscription = .{ .notify = onChange },

        // Reads. items, get, countWhere and len register a dependency.
        pub fn items(self: *Self) []const T {
            _ = self.version.get();
            return self.list.items;
        }
        pub fn len(self: *Self) usize {
            return self.items().len;
        }
        pub fn get(self: *Self, id: u64) ?T {
            _ = self.version.get();
            return self.list.items[self.indexOf(id) orelse return null];
        }
        pub fn countWhere(self: *Self, matches: *const fn (T) bool) usize {
            var n: usize = 0;
            for (self.items()) |item| n += @intFromBool(matches(item));
            return n;
        }

        // Writes. Missing IDs are ignored, and writes that change nothing notify nobody.
        pub fn append(self: *Self, item: T) !u64 {
            if (self.list.items.len >= self.options.max or self.next_id == std.math.maxInt(u64)) return error.Full;
            var copy = item;
            copy.id = self.next_id;
            try self.insert(copy);
            self.changed();
            return copy.id;
        }
        pub fn set(self: *Self, id: u64, comptime field: Field, value: @FieldType(T, @tagName(field))) !void {
            comptime if (field == .id) @compileError("The collection owns item IDs");
            const i = self.indexOf(id) orelse return;
            const slot = &@field(self.list.items[i], @tagName(field));
            if (@TypeOf(value) == []const u8) {
                if (std.mem.eql(u8, slot.*, value)) return;
                const copy = try alloc.dupe(u8, value);
                alloc.free(slot.*);
                slot.* = copy;
            } else {
                if (std.meta.eql(slot.*, value)) return;
                slot.* = value;
            }
            self.revisions.items[i] = self.version.peek() + 1;
            self.changed();
        }
        pub fn toggle(self: *Self, id: u64, comptime field: Field) void {
            const i = self.indexOf(id) orelse return;
            self.set(id, field, !@field(self.list.items[i], @tagName(field))) catch unreachable;
        }
        pub fn remove(self: *Self, id: u64) void {
            const i = self.indexOf(id) orelse return;
            release(self.list.orderedRemove(i));
            _ = self.revisions.orderedRemove(i);
            self.changed();
        }
        pub fn removeWhere(self: *Self, matches: *const fn (T) bool) void {
            var kept: usize = 0;
            for (self.list.items, self.revisions.items) |item, revision| {
                if (matches(item)) {
                    release(item);
                    continue;
                }
                self.list.items[kept] = item;
                self.revisions.items[kept] = revision;
                kept += 1;
            }
            if (kept == self.list.items.len) return;
            self.list.shrinkRetainingCapacity(kept);
            self.revisions.shrinkRetainingCapacity(kept);
            self.changed();
        }

        // Storage. A malformed file is an error, so it is never overwritten.
        pub fn open(self: *Self, path: []const u8) !void {
            const file = self.options.file orelse return error.NoFileName;
            var dir = try std.fs.cwd().makeOpenPath(path, .{});
            errdefer dir.close();
            var buf: [std.fs.max_name_bytes]u8 = undefined;
            const name = try std.fmt.bufPrint(&buf, "{s}.lock", .{file});
            const lock = try dir.createFile(name, .{ .truncate = false, .lock = .exclusive, .lock_nonblocking = true });
            errdefer lock.close();
            errdefer self.clear();
            try self.load(dir, file);
            self.storage = .{ .dir = dir, .lock = lock };
            self.version.subscribe(&self.saver);
        }
        pub fn close(self: *Self) void {
            self.saver.dispose();
            self.clear();
            if (self.storage) |*storage| {
                storage.lock.close();
                storage.dir.close();
            }
            self.storage = null;
        }
        pub fn retry(self: *Self) void {
            if (self.failed.peek()) onChange(&self.saver);
        }

        fn load(self: *Self, dir: std.fs.Dir, file: []const u8) !void {
            const bytes = dir.readFileAlloc(alloc, file, std.math.maxInt(u32)) catch |err| switch (err) {
                error.FileNotFound => return,
                else => return err,
            };
            defer alloc.free(bytes);
            const parsed = try std.json.parseFromSlice([]T, alloc, bytes, .{});
            defer parsed.deinit();
            for (parsed.value) |item| {
                if (item.id < self.next_id or item.id == std.math.maxInt(u64)) return error.InvalidId;
                try self.insert(item);
            }
        }
        fn onChange(link: *rx.Subscription) void {
            const self: *Self = @fieldParentPtr("saver", link);
            const result = self.save();
            self.failed.set(if (result) |_| false else |_| true);
        }
        fn save(self: *Self) !void {
            const storage = self.storage orelse return;
            var tmp = try storage.dir.atomicFile(self.options.file.?, .{ .mode = 0o600 });
            defer tmp.deinit();
            var out = std.io.bufferedWriter(tmp.file.writer());
            try std.json.stringify(self.list.items, .{ .whitespace = .indent_2 }, out.writer());
            try out.flush();
            try tmp.file.sync();
            try tmp.finish();
        }

        fn changed(self: *Self) void {
            self.version.set(self.version.peek() + 1);
        }
        fn insert(self: *Self, item: T) !void {
            try self.list.ensureUnusedCapacity(alloc, 1);
            try self.revisions.ensureUnusedCapacity(alloc, 1);
            self.list.appendAssumeCapacity(try own(item));
            self.revisions.appendAssumeCapacity(self.version.peek() + 1);
            self.next_id = item.id + 1;
        }
        fn clear(self: *Self) void {
            for (self.list.items) |item| release(item);
            self.list.clearAndFree(alloc);
            self.revisions.clearAndFree(alloc);
            self.next_id = 1;
        }
        // IDs only ever increase, so the list stays sorted by ID.
        fn indexOf(self: *const Self, id: u64) ?usize {
            return std.sort.binarySearch(T, self.list.items, id, struct {
                fn order(want: u64, item: T) std.math.Order {
                    return std.math.order(want, item.id);
                }
            }.order);
        }
        fn own(item: T) !T {
            var copy = item;
            var done: usize = 0;
            errdefer {
                var i: usize = 0;
                inline for (std.meta.fields(T)) |f| if (f.type == []const u8) {
                    if (i < done) alloc.free(@field(copy, f.name));
                    i += 1;
                };
            }
            inline for (std.meta.fields(T)) |f| if (f.type == []const u8) {
                @field(copy, f.name) = try alloc.dupe(u8, @field(item, f.name));
                done += 1;
            };
            return copy;
        }
        fn release(item: T) void {
            inline for (std.meta.fields(T)) |f| if (f.type == []const u8) alloc.free(@field(item, f.name));
        }
    };
}

// Which item a visible slot shows, and when that item last changed. Zero is empty.
pub const Row = struct { id: u64 = 0, revision: usize = 0 };

// One page of the items that match. Signals read by `matches` are tracked.
// Only slots whose item changed notify, and changing the filter returns to page one.
pub fn Paged(comptime size: usize, comptime list: anytype, comptime matches: anytype) type {
    return struct {
        pub const source = list;
        pub var rows = [_]rx.Signal(Row){rx.signal(Row, .{})} ** size;
        pub var page = rx.signal(usize, 0);
        pub var pages = rx.signal(usize, 1);
        var seen: ?struct { version: usize, page: usize } = null;

        pub fn next() void {
            page.set(@min(pages.peek() - 1, page.peek() + 1));
        }
        pub fn previous() void {
            page.set(page.peek() -| 1);
        }
        // Go to the page showing an item. Does nothing if the filter hides it.
        pub fn reveal(id: u64) void {
            var before: usize = 0;
            for (list.items()) |item| {
                if (!matches(item)) continue;
                if (item.id == id) return page.set(before / size);
                before += 1;
            }
        }
        // Run inside an effect.
        pub fn refresh() void {
            const items = list.items();
            const version = list.version.peek();
            var count: usize = 0;
            for (items) |item| count += @intFromBool(matches(item));
            const total = @max(1, (count + size - 1) / size);
            var current = @min(total - 1, page.peek());
            // Neither the items nor the page moved, so the filter did.
            if (seen) |s| if (s.version == version and s.page == page.peek()) {
                current = 0;
            };
            pages.set(total);
            page.set(current);
            _ = page.get(); // Track after clamping to avoid running twice.
            seen = .{ .version = version, .page = current };

            var skip = current * size;
            var n: usize = 0;
            for (items, list.revisions.items) |item, revision| {
                if (n == size) break;
                if (!matches(item)) continue;
                if (skip != 0) {
                    skip -= 1;
                    continue;
                }
                rows[n].set(.{ .id = item.id, .revision = revision });
                n += 1;
            }
            for (rows[n..]) |*row| row.set(.{});
        }
    };
}

const Task = struct { id: u64 = 0, title: []const u8, done: bool = false };
fn isDone(t: Task) bool {
    return t.done;
}

test "items own their strings, keep their IDs and notify only real changes" {
    var tasks = collection(Task, .{ .max = 3 });
    defer tasks.close();
    var buf = "Read".*;
    const a = try tasks.append(.{ .title = &buf });
    buf[0] = 'X';
    const b = try tasks.append(.{ .title = "Read" });
    const c = try tasks.append(.{ .title = "Walk" });
    try std.testing.expectError(error.Full, tasks.append(.{ .title = "Extra" }));
    try std.testing.expectEqualStrings("Read", tasks.get(a).?.title);

    tasks.remove(a);
    tasks.toggle(b, .done);
    try tasks.set(c, .title, "Run");
    try std.testing.expect(tasks.get(a) == null and tasks.get(b).?.done);
    try std.testing.expectEqualStrings("Run", tasks.get(c).?.title);

    const version = tasks.version.peek();
    try tasks.set(c, .title, "Run");
    try tasks.set(b, .done, true);
    tasks.toggle(a, .done);
    tasks.remove(a);
    try std.testing.expectEqual(version, tasks.version.peek());
    tasks.removeWhere(isDone);
    tasks.removeWhere(isDone);
    try std.testing.expectEqual(version + 1, tasks.version.peek());
    try std.testing.expect(tasks.len() == 1 and try tasks.append(.{ .title = "New" }) > c);
}

test "pages follow the filter, the items and revealed rows" {
    const Demo = struct {
        var tasks = collection(Task, .{});
        var show_done = rx.signal(bool, false);
        const view = Paged(2, &tasks, matches);
        var runs: usize = 0;
        var hits = [_]usize{0} ** 2;
        fn matches(t: Task) bool {
            return !show_done.get() or t.done;
        }
        fn refresh() void {
            runs += 1;
            view.refresh();
        }
        fn Sink(comptime i: usize) type {
            return struct {
                var sub = rx.Subscription{ .notify = notify };
                fn notify(_: *rx.Subscription) void {
                    hits[i] += 1;
                }
            };
        }
        fn expect(page: usize, pages: usize, ids: [2]u64) !void {
            try std.testing.expectEqual(page, view.page.peek());
            try std.testing.expectEqual(pages, view.pages.peek());
            for (ids, &view.rows) |id, *row| try std.testing.expectEqual(id, row.peek().id);
        }
    };
    const tasks = &Demo.tasks;
    const view = Demo.view;
    defer tasks.close();
    var effect = rx.Effect{ .callback = Demo.refresh };
    effect.start();
    defer effect.dispose();
    for (0..5) |_| _ = try tasks.append(.{ .title = "Same" });
    inline for (0..2) |i| view.rows[i].subscribe(&Demo.Sink(i).sub);
    defer inline for (0..2) |i| Demo.Sink(i).sub.dispose();

    try Demo.expect(0, 3, .{ 1, 2 });
    tasks.toggle(2, .done);
    try std.testing.expectEqual([2]usize{ 0, 1 }, Demo.hits); // Just the changed row.
    tasks.toggle(5, .done);
    try std.testing.expectEqual([2]usize{ 0, 1 }, Demo.hits); // Item on another page.

    view.reveal(5);
    try Demo.expect(2, 3, .{ 5, 0 });
    view.next();
    try Demo.expect(2, 3, .{ 5, 0 });
    Demo.runs = 0;
    tasks.remove(5); // The last page disappears.
    try Demo.expect(1, 2, .{ 3, 4 });
    try std.testing.expectEqual(1, Demo.runs);
    tasks.toggle(3, .done);
    tasks.toggle(4, .done);
    Demo.show_done.set(true);
    try Demo.expect(0, 2, .{ 2, 3 });
    view.next();
    Demo.show_done.set(false); // Page 2 exists either way, so this is the reset.
    try Demo.expect(0, 2, .{ 1, 2 });

    rx.beginBatch(); // Adding while filtered, as the todo app does.
    const id = try tasks.append(.{ .title = "New" });
    view.reveal(id);
    rx.endBatch();
    try Demo.expect(2, 3, .{ id, 0 });
}

test "saves once per batch, reloads, retries and rejects bad files" {
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    const path = try tmp.dir.realpathAlloc(alloc, ".");
    defer alloc.free(path);
    const file = "list.json";
    var first = collection(Task, .{ .file = file });
    try first.open(path);
    try std.testing.expectError(error.FileNotFound, tmp.dir.access(file, .{})); // Opening writes nothing.
    var second = collection(Task, .{ .file = file });
    try std.testing.expectError(error.WouldBlock, second.open(path));

    rx.beginBatch();
    const a = try first.append(.{ .title = "A \"quoted\" title" });
    const b = try first.append(.{ .title = "Gone" });
    first.toggle(a, .done);
    first.remove(b);
    try std.testing.expectError(error.FileNotFound, tmp.dir.access(file, .{}));
    rx.endBatch();
    try tmp.dir.access(file, .{});

    try first.storage.?.dir.chmod(0o500);
    first.toggle(a, .done);
    try std.testing.expect(first.failed.peek());
    first.retry();
    try std.testing.expect(first.failed.peek());
    try first.storage.?.dir.chmod(0o700);
    first.retry();
    try std.testing.expect(!first.failed.peek());
    first.toggle(a, .done);
    first.close();

    try second.open(path);
    try std.testing.expect(second.len() == 1 and second.get(a).?.done);
    try std.testing.expectEqualStrings("A \"quoted\" title", second.get(a).?.title);
    second.close();

    for ([_][]const u8{ "{", "[{\"id\":2,\"title\":\"x\"},{\"id\":1,\"title\":\"y\"}]" }) |bad| {
        try tmp.dir.writeFile(.{ .sub_path = file, .data = bad });
        if (second.open(path)) |_| return error.AcceptedBadFile else |_| {}
        const kept = try tmp.dir.readFileAlloc(alloc, file, 1024);
        defer alloc.free(kept);
        try std.testing.expectEqualStrings(bad, kept);
        try std.testing.expectEqual(0, second.len());
    }
}
