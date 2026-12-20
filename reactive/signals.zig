// Adapted from @preact/signals-core (see LICENSE.preact). Single-threaded.
// Sources and observers must have stable addresses while tracked.
const std = @import("std");

var current: ?*Tracker = null;
var depth: usize = 0;
var flushing = false;
var head: ?*Effect = null;
var revision: usize = 0;

const Source = struct {
    version: usize = 0,
    refresh: ?*const fn (*Source) void = null,

    fn read(self: *Source) void {
        if (current) |target| target.track(self);
    }
};

const Dependency = struct { source: *Source, version: usize };
const Tracker = struct {
    deps: [16]Dependency = undefined,
    len: usize = 0,

    fn track(self: *Tracker, source: *Source) void {
        for (self.deps[0..self.len]) |dep| if (dep.source == source) return;
        if (self.len == self.deps.len) @panic("Too many direct signal dependencies");
        self.deps[self.len] = .{ .source = source, .version = source.version };
        self.len += 1;
    }

    fn stale(self: *Tracker) bool {
        for (self.deps[0..self.len]) |dep| {
            if (dep.source.refresh) |refresh| refresh(dep.source);
            if (dep.source.version != dep.version) return true;
        }
        return false;
    }

    fn evaluate(self: *Tracker, comptime T: type, callback: *const fn () T) T {
        const previous = current;
        current = self;
        defer current = previous;
        self.len = 0; // Rebuild reads so inactive branches stop triggering the observer.
        return callback();
    }
};

// Direct bindings have a stable address and one source. They queue once per
// batch, independently of the pull-based effects used for computed values.
var pending: ?*Subscription = null;
pub const Subscription = struct {
    notify: *const fn (*Subscription) void,
    owner: ?*?*Subscription = null,
    next: ?*Subscription = null,
    queued: bool = false,
    next_pending: ?*Subscription = null,

    fn enqueue(self: *Subscription) void {
        if (self.queued) return;
        self.queued = true;
        self.next_pending = pending;
        pending = self;
    }

    pub fn dispose(self: *Subscription) void {
        var link = self.owner orelse return;
        while (link.*) |node| {
            if (node == self) {
                link.* = node.next;
                break;
            }
            link = &node.next;
        }
        self.owner = null;
        if (self.queued) {
            link = &pending;
            while (link.*) |node| {
                if (node == self) {
                    link.* = node.next_pending;
                    break;
                }
                link = &node.next_pending;
            }
            self.queued = false;
        }
    }
};

pub fn Signal(comptime T: type) type {
    return struct {
        source: Source = .{},
        value: T,
        subscribers: ?*Subscription = null,

        pub fn subscribe(self: *Self, sub: *Subscription) void {
            sub.dispose();
            sub.next = self.subscribers;
            sub.owner = &self.subscribers;
            self.subscribers = sub;
        }
        const Self = @This();
        pub fn get(self: *Self) T {
            self.source.read();
            return self.value;
        }
        pub fn peek(self: *const Self) T {
            return self.value;
        }
        pub fn set(self: *Self, value: T) void {
            if (std.meta.eql(self.value, value)) return;
            self.value = value;
            self.source.version += 1;
            revision += 1;
            var cursor = self.subscribers;
            while (cursor) |sub| {
                sub.enqueue();
                cursor = sub.next;
            }
            flush();
        }
    };
}

pub fn signal(comptime T: type, initial: T) Signal(T) {
    return .{ .value = initial };
}

pub fn Computed(comptime T: type) type {
    return struct {
        source: Source = .{ .refresh = refresh },
        tracker: Tracker = .{},
        callback: *const fn () T,
        value: T = undefined,
        checked: ?usize = null,
        running: bool = false,
        const Self = @This();
        fn refresh(source: *Source) void {
            const self: *Self = @fieldParentPtr("source", source);
            if (self.running) @panic("Computed cycle");
            if (self.checked == revision) return;
            self.running = true;
            defer self.running = false;
            if (self.checked == null or self.tracker.stale()) {
                const next = self.tracker.evaluate(T, self.callback);
                if (self.checked == null or !std.meta.eql(self.value, next)) {
                    self.value = next;
                    self.source.version += 1;
                }
            }
            self.checked = revision;
        }
        pub fn get(self: *Self) T {
            refresh(&self.source);
            self.source.read();
            return self.value;
        }
    };
}
pub fn computed(comptime T: type, callback: *const fn () T) Computed(T) {
    return .{ .callback = callback };
}

pub const Effect = struct {
    tracker: Tracker = .{},
    callback: *const fn () void,
    next: ?*Effect = null,
    active: bool = false,
    pub fn start(self: *Effect) void {
        if (self.active) return;
        self.active = true;
        self.next = head;
        head = self;
        beginBatch();
        defer endBatch();
        self.tracker.evaluate(void, self.callback);
    }
    pub fn dispose(self: *Effect) void {
        var link = &head;
        while (link.*) |node| {
            if (node == self) {
                link.* = node.next;
                self.active = false;
                return;
            }
            link = &node.next;
        }
    }
};

pub fn beginBatch() void {
    depth += 1;
}
pub fn endBatch() void {
    depth -= 1;
    flush();
}

// Pull computed effects first, then deliver direct subscriptions in waves.
fn flush() void {
    if (depth != 0 or flushing) return;
    flushing = true;
    defer flushing = false;
    var cycles: usize = 0;
    while (cycles < 100) {
        const before = revision;
        var cursor = head;
        while (cursor) |effect| {
            cursor = effect.next;
            if (effect.active and effect.tracker.stale()) effect.tracker.evaluate(void, effect.callback);
        }
        while (pending) |sub| {
            pending = sub.next_pending;
            sub.queued = false;
            sub.notify(sub);
            if (revision != before) break;
        }
        if (before == revision) return;
        cycles += 1;
    }
    @panic("Effect cycle");
}

test "lazy, dynamic reads, equal results, batching and disposal" {
    const Demo = struct {
        var left = signal(u32, 1);
        var right = signal(u32, 10);
        var use_left = signal(bool, true);
        var calls: usize = 0;
        var saves: usize = 0;
        var parity = computed(u32, derive);
        fn derive() u32 {
            calls += 1;
            return (if (use_left.get()) left.get() else right.get()) % 2;
        }
        fn observe() void {
            _ = parity.get();
            _ = right.peek();
            saves += 1;
        }
    };
    var observer = Effect{ .callback = Demo.observe };
    try std.testing.expect(Demo.calls == 0);
    observer.start();
    Demo.right.set(12);
    try std.testing.expect(Demo.calls == 1);
    Demo.left.set(3);
    try std.testing.expect(Demo.calls == 2 and Demo.saves == 1);
    beginBatch();
    Demo.left.set(4);
    Demo.use_left.set(false);
    endBatch();
    Demo.left.set(7);
    try std.testing.expect(Demo.calls == 3 and Demo.saves == 2);
    observer.dispose();
    Demo.right.set(13);
    try std.testing.expect(Demo.saves == 2);
}

test "direct bindings coalesce, detach while queued and change sources" {
    const Sink = struct {
        sub: Subscription = .{ .notify = notify },
        hits: usize = 0,
        fn notify(sub: *Subscription) void {
            const self: *@This() = @fieldParentPtr("sub", sub);
            self.hits += 1;
        }
    };
    var a = signal(u8, 0);
    var b = signal(u8, 0);
    var sink = Sink{};
    a.subscribe(&sink.sub);
    beginBatch();
    a.set(1);
    a.set(2);
    endBatch();
    try std.testing.expectEqual(1, sink.hits);
    beginBatch();
    a.set(3);
    b.subscribe(&sink.sub);
    endBatch();
    a.set(4);
    b.set(1);
    b.set(1);
    try std.testing.expectEqual(2, sink.hits);
    sink.sub.dispose();
}
