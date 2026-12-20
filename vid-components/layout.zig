// Ownership, flexible layout and components. Widgets live in forms.zig.
//
// A view runs once. Everything it creates belongs to a scope, which releases
// subscriptions, LVGL objects and memory together. `dynamic` regions own a
// nested scope that is replaced when a signal they read changes.
const std = @import("std");
const vid = @import("vid.zig");
pub const c = vid.c;
pub const rx = @import("signals.zig");
pub const Obj = *c.lv_obj_t;

// --- Ownership

const Cleanup = struct { target: *anyopaque, run: *const fn (*anyopaque) void, next: ?*Cleanup };
const Scope = struct {
    arena: std.heap.ArenaAllocator = .init(std.heap.c_allocator),
    cleanups: ?*Cleanup = null,

    fn dispose(self: *Scope, container: Obj) void {
        while (self.cleanups) |cleanup| {
            self.cleanups = cleanup.next;
            cleanup.run(cleanup.target);
        }
        c.lv_obj_clean(container); // Objects point into the arena, so they go first.
        _ = self.arena.reset(.free_all);
    }
};
var root_scope = Scope{};
var scope: *Scope = &root_scope;

// Keep a value at a stable address until the current scope is disposed.
pub fn keep(value: anytype) *@TypeOf(value) {
    const ptr = scope.arena.allocator().create(@TypeOf(value)) catch @panic("Out of memory");
    ptr.* = value;
    return ptr;
}
pub fn dupe(text: []const u8) [:0]const u8 {
    return scope.arena.allocator().dupeZ(u8, text) catch @panic("Out of memory");
}
// Call target.method() when the current scope is disposed, newest first.
pub fn onDispose(target: anytype, comptime method: anytype) void {
    const Target = @TypeOf(target);
    scope.cleanups = keep(Cleanup{
        .target = @ptrCast(target),
        .next = scope.cleanups,
        .run = struct {
            fn run(ptr: *anyopaque) void {
                method(@as(Target, @ptrCast(@alignCast(ptr))));
            }
        }.run,
    });
}

// --- Callbacks: a plain function, or a method bound to its component.

pub fn bind(self: anytype, comptime method: anytype) Bound(@TypeOf(self), method) {
    return .{ .self = self };
}
fn Bound(comptime Self: type, comptime method: anytype) type {
    return struct {
        self: Self,
        pub fn call(bound: @This()) Return(@TypeOf(method)) {
            return method(bound.self);
        }
    };
}
fn Return(comptime F: type) type {
    return @typeInfo(F).@"fn".return_type.?;
}
pub fn callable(comptime F: type) bool {
    return switch (@typeInfo(F)) {
        .@"fn" => true,
        .@"struct" => @hasDecl(F, "call"),
        else => false,
    };
}
// A storable form of either kind of callback.
pub fn Held(comptime F: type) type {
    return if (@typeInfo(F) == .@"fn") *const F else F;
}
pub fn hold(f: anytype) Held(@TypeOf(f)) {
    return if (@typeInfo(@TypeOf(f)) == .@"fn") &f else f;
}
fn Result(comptime H: type) type {
    return if (@typeInfo(H) == .pointer) Return(@typeInfo(H).pointer.child) else Return(@TypeOf(H.call));
}
pub fn call(held: anytype) Result(@TypeOf(held)) {
    return if (@typeInfo(@TypeOf(held)) == .pointer) held() else held.call();
}

// Errors from actions and reactions appear in the window's status line.
pub var notice = vid.textState("");
pub fn message(s: []const u8) void {
    notice.set(vid.Text.from(s));
}
pub fn attempt(held: anytype) void {
    if (@typeInfo(Result(@TypeOf(held))) == .error_union) {
        call(held) catch |err| message(@errorName(err));
    } else call(held);
}
// Run now, and again whenever a signal it read changes.
pub fn react(f: anytype) void {
    const Reaction = struct {
        f: Held(@TypeOf(f)),
        effect: rx.Effect = .{ .method = run },
        fn run(effect: *rx.Effect) void {
            const self: *@This() = @fieldParentPtr("effect", effect);
            attempt(self.f);
        }
    };
    const reaction = keep(Reaction{ .f = hold(f) });
    reaction.effect.start();
    onDispose(&reaction.effect, rx.Effect.dispose);
}

// --- Layout

pub const Layout = struct {
    gap: i32 = 10,
    pad: i32 = 0,
    width: ?i32 = null, // Pixels. Otherwise decided by the parent.
    height: ?i32 = null, // Pixels. Otherwise fits the content.
    grow: ?u8 = null, // Share of the parent's spare space.
    place: ?Place = null, // Across the flow. Columns stretch and rows center by default.
    pack: Pack = .start, // Along the flow.
    wrap: bool = false,
    scroll: bool = false,
    background: ?u32 = null,
};
pub const Place = enum { stretch, start, center, end };
pub const Pack = enum { start, center, end, between };
const Kind = enum { row, column, grid };
const Frame = struct {
    obj: Obj,
    kind: Kind,
    bounded: bool = true, // Width comes from outside, so children can share it.
    stretch: bool = true,
    columns: usize = 1,
    count: usize = 0,
};
// How a child is sized when nothing says otherwise.
pub const Natural = enum {
    fill, // Shares a row, fills a column: inputs and containers.
    text, // Hugs its text in a row, wraps to the width of a column.
    hug, // As small as its content: buttons.
};
var frames: [48]Frame = undefined;
var depth: usize = 0;
var wanted: struct { width: ?i32 = null, grow: ?u8 = null } = .{};

pub fn row(opts: Layout) void {
    _ = open(.row, 1, opts);
}
pub fn column(opts: Layout) void {
    _ = open(.column, 1, opts);
}
// Children fill equal columns, left to right and then onto the next line.
pub fn grid(columns: usize, opts: Layout) void {
    _ = open(.grid, columns, opts);
}
pub fn end() void {
    if (depth == 0) @panic("ui.end() without an open row, column, grid or group");
    const frame = frames[depth - 1];
    if (frame.kind == .grid) {
        const alloc = scope.arena.allocator();
        const cols = alloc.alloc(i32, frame.columns + 1) catch @panic("Out of memory");
        const lines = alloc.alloc(i32, (frame.count + frame.columns - 1) / frame.columns + 1) catch @panic("Out of memory");
        const last = c.LV_GRID_TEMPLATE_LAST;
        @memset(cols, if (frame.bounded) c.lv_grid_fr(1) else c.LV_GRID_CONTENT);
        @memset(lines, c.LV_GRID_CONTENT);
        cols[cols.len - 1] = last;
        lines[lines.len - 1] = last;
        c.lv_obj_set_grid_dsc_array(frame.obj, cols.ptr, lines.ptr);
    }
    depth -= 1;
}
// Size the next element only, like VID's `at` and `pad`.
pub fn width(pixels: i32) void {
    wanted.width = pixels;
}
pub fn grow(share: u8) void {
    wanted.grow = share;
}
// Push later children to the far end of a row or column.
pub fn spacer() void {
    const obj = box();
    grow(1);
    _ = attach(obj, .hug);
    c.lv_obj_set_height(obj, 1);
}

pub fn parent() Obj {
    return if (depth == 0) c.lv_screen_active().? else frames[depth - 1].obj;
}
pub fn box() Obj {
    const obj = c.lv_obj_create(parent()).?;
    c.lv_obj_remove_flag(obj, c.LV_OBJ_FLAG_SCROLLABLE);
    return obj;
}
// Place a child in the open container. Returns whether its width is definite.
pub fn attach(obj: Obj, natural: Natural) bool {
    const want = wanted;
    wanted = .{};
    if (depth == 0) return true;
    const frame = &frames[depth - 1];
    defer frame.count += 1;
    if (frame.kind == .grid) {
        const across: i32 = @intCast(frame.count % frame.columns);
        const down: i32 = @intCast(frame.count / frame.columns);
        // Never stretch down: LVGL keeps a stretched cell at its tallest measured height.
        c.lv_obj_set_grid_cell(obj, if (natural == .hug) c.LV_GRID_ALIGN_START else c.LV_GRID_ALIGN_STRETCH, across, 1, if (natural == .fill) c.LV_GRID_ALIGN_START else c.LV_GRID_ALIGN_CENTER, down, 1);
        return frame.bounded;
    }
    c.lv_obj_set_width(obj, want.width orelse c.LV_SIZE_CONTENT);
    if (frame.kind == .row) {
        const share = want.grow orelse @intFromBool(natural == .fill and frame.bounded and want.width == null);
        if (share != 0) c.lv_obj_set_flex_grow(obj, share);
        if (frame.stretch) c.lv_obj_set_height(obj, c.lv_pct(100));
        return share != 0 or want.width != null;
    }
    if (want.grow) |share| c.lv_obj_set_flex_grow(obj, share);
    const fills = natural != .hug and frame.bounded and frame.stretch;
    if (want.width == null and fills) c.lv_obj_set_width(obj, c.lv_pct(100));
    return want.width != null or fills;
}
pub fn open(kind: Kind, columns: usize, opts: Layout) Obj {
    const obj = box();
    c.lv_obj_set_height(obj, opts.height orelse c.LV_SIZE_CONTENT);
    if (opts.width) |w| width(w);
    if (opts.grow) |share| grow(share);
    const bounded = attach(obj, .fill);
    if (opts.height) |h| c.lv_obj_set_height(obj, h);
    style(obj, kind, opts);
    push(.{ .obj = obj, .kind = kind, .columns = @max(1, columns), .bounded = bounded, .stretch = switch (kind) {
        .row => opts.place == .stretch,
        else => (opts.place orelse .stretch) == .stretch,
    } });
    return obj;
}
fn push(frame: Frame) void {
    if (depth == frames.len) @panic("Layout nested too deeply");
    frames[depth] = frame;
    depth += 1;
}
fn style(obj: Obj, kind: Kind, opts: Layout) void {
    c.lv_obj_set_style_pad_all(obj, opts.pad, 0);
    c.lv_obj_set_style_pad_row(obj, opts.gap, 0);
    c.lv_obj_set_style_pad_column(obj, opts.gap, 0);
    if (opts.background) |color| vid.surface(obj, color);
    if (opts.scroll) scrollable(obj);
    if (kind == .grid) return;
    const flow: c_uint = if (kind == .row) c.LV_FLEX_FLOW_ROW else c.LV_FLEX_FLOW_COLUMN;
    c.lv_obj_set_flex_flow(obj, flow | if (opts.wrap) @as(c_uint, c.LV_FLEX_WRAP) else 0);
    const cross: c_uint = switch (opts.place orelse if (kind == .row) Place.center else Place.stretch) {
        .stretch, .start => c.LV_FLEX_ALIGN_START,
        .center => c.LV_FLEX_ALIGN_CENTER,
        .end => c.LV_FLEX_ALIGN_END,
    };
    const main: c_uint = switch (opts.pack) {
        .start => c.LV_FLEX_ALIGN_START,
        .center => c.LV_FLEX_ALIGN_CENTER,
        .end => c.LV_FLEX_ALIGN_END,
        .between => c.LV_FLEX_ALIGN_SPACE_BETWEEN,
    };
    c.lv_obj_set_flex_align(obj, main, cross, if (opts.wrap) c.LV_FLEX_ALIGN_START else cross);
}
fn scrollable(obj: Obj) void {
    c.lv_obj_add_flag(obj, c.LV_OBJ_FLAG_SCROLLABLE);
    c.lv_obj_remove_flag(obj, c.LV_OBJ_FLAG_SCROLL_ELASTIC | c.LV_OBJ_FLAG_SCROLL_MOMENTUM);
    c.lv_obj_set_scroll_dir(obj, c.LV_DIR_VER);
    c.lv_obj_set_style_width(obj, 6, c.LV_PART_SCROLLBAR);
    c.lv_obj_set_style_radius(obj, 3, c.LV_PART_SCROLLBAR);
    c.lv_obj_set_style_bg_opa(obj, 120, c.LV_PART_SCROLLBAR);
    c.lv_obj_set_style_bg_color(obj, c.lv_color_hex(0x526987), c.LV_PART_SCROLLBAR);
}

// --- Components

// Mount a component: any struct with `pub fn view(self: *Self) void` (or !void).
// Fields are its props and state. Passing a value gives this instance its own
// copy. Passing a pointer shares state the caller keeps.
pub fn add(component: anytype) void {
    const T = @TypeOf(component);
    const self = if (@typeInfo(T) == .pointer) component else keep(component);
    const Self = @typeInfo(@TypeOf(self)).pointer.child;
    if (@hasDecl(Self, "deinit")) onDispose(self, Self.deinit);
    // A view runs once, so its reads must not make a surrounding region rebuild it.
    const observer = rx.untrack();
    defer rx.retrack(observer);
    build(bind(self, Self.view));
}
// Run code that declares widgets, showing its error in place if it fails.
fn build(held: anytype) void {
    const before = depth;
    if (@typeInfo(Result(@TypeOf(held))) == .error_union) {
        call(held) catch |err| {
            const label = c.lv_label_create(parent()).?;
            c.lv_label_set_text(label, @errorName(err).ptr);
            _ = attach(label, .text);
        };
    } else call(held);
    if (depth != before) @panic("A view must end every row, column, grid and group it opens");
}

// A part of the interface that is built again when a signal it reads changes.
pub fn dynamic(content: anytype) void {
    const Region = struct {
        f: Held(@TypeOf(content)),
        frame: Frame,
        scope: Scope = .{},
        effect: rx.Effect = .{ .method = run },

        fn run(effect: *rx.Effect) void {
            const self: *@This() = @fieldParentPtr("effect", effect);
            self.scope.dispose(self.frame.obj);
            const place = enter(&self.scope, self.frame);
            defer leave(place);
            build(self.f);
        }
        fn dispose(self: *@This()) void {
            self.effect.dispose();
            self.scope.dispose(self.frame.obj);
        }
    };
    _ = open(.column, 1, .{});
    const region = keep(Region{ .f = hold(content), .frame = frames[depth - 1] });
    end();
    region.effect.start();
    onDispose(region, Region.dispose);
}

// One pane per enum value, matched by name. A pane is mounted when first
// shown, then hidden and shown again so it keeps its state.
pub fn Panes(comptime Tab: type, comptime Contents: type) type {
    const names = std.meta.fieldNames(Tab);
    return struct {
        const Self = @This();
        selected: *rx.Signal(Tab),
        contents: Contents,
        frames: [names.len]Frame = undefined,
        mounted: [names.len]bool = .{false} ** names.len,
        owner: *Scope = undefined,
        effect: rx.Effect = .{ .method = show },

        pub fn view(self: *Self) void {
            self.owner = scope;
            for (&self.frames) |*frame| {
                _ = open(.column, 1, .{ .grow = 1, .scroll = true });
                frame.* = frames[depth - 1];
                end();
            }
            self.effect.start();
        }
        pub fn deinit(self: *Self) void {
            self.effect.dispose();
        }
        fn show(effect: *rx.Effect) void {
            const self: *Self = @fieldParentPtr("effect", effect);
            const active = @tagName(self.selected.get());
            inline for (names, 0..) |name, i| {
                const visible = std.mem.eql(u8, name, active);
                setHidden(self.frames[i].obj, !visible);
                if (visible and !self.mounted[i]) {
                    self.mounted[i] = true;
                    const place = enter(self.owner, self.frames[i]);
                    defer leave(place);
                    add(@field(self.contents, name));
                }
            }
        }
    };
}
pub fn setHidden(obj: Obj, hidden: bool) void {
    if (hidden) c.lv_obj_add_flag(obj, c.LV_OBJ_FLAG_HIDDEN) else c.lv_obj_remove_flag(obj, c.LV_OBJ_FLAG_HIDDEN);
}

// Build inside an existing container, possibly long after its view finished.
const Saved = struct { scope: *Scope, depth: usize };
fn enter(next: *Scope, frame: Frame) Saved {
    defer scope = next;
    push(frame);
    return .{ .scope = scope, .depth = depth - 1 };
}
fn leave(place: Saved) void {
    scope = place.scope;
    depth = place.depth;
}

// --- Window

var window: Obj = undefined;
pub fn start() void {
    window = open(.column, 1, .{ .gap = 12, .pad = 24, .scroll = true });
    c.lv_obj_set_width(window, c.lv_pct(100));
}
// Returns the height that fits the content, then fills the window.
pub fn finish() i32 {
    end();
    if (depth != 0) @panic("A view must end every row, column, grid and group it opens");
    c.lv_obj_update_layout(window);
    const fitted = c.lv_obj_get_height(window);
    c.lv_obj_set_height(window, c.lv_pct(100));
    return fitted;
}
pub fn stop() void {
    root_scope.dispose(c.lv_screen_active().?);
}
