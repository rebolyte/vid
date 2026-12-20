// Ownership, flexible layout and components. Widgets live in forms.zig.
//
// A view runs once. Everything it creates belongs to a scope, which releases
// subscriptions, LVGL objects and memory together. `dynamic` regions own a
// nested scope that is replaced when a signal they read changes.
const std = @import("std");
const vid = @import("vid.zig");
const themes = @import("theme.zig");
pub const c = vid.c;
pub const rx = @import("signals.zig");
pub const Obj = *c.lv_obj_t;
const px = vid.px;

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
var scope: *Scope = undefined;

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
        .pointer => |to| @typeInfo(to.child) == .@"fn",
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
pub fn message(s: []const u8) void {
    active.notice.set(vid.Text.from(s));
}
// "NickInUse" reads as "Nick in use".
fn describe(err: anyerror) vid.Text {
    var out = vid.Text{};
    var n: usize = 0;
    for (@errorName(err), 0..) |ch, i| {
        if (n + 2 >= out.buf.len) break;
        if (i != 0 and std.ascii.isUpper(ch)) {
            out.buf[n] = ' ';
            n += 1;
        }
        out.buf[n] = if (i == 0) ch else std.ascii.toLower(ch);
        n += 1;
    }
    return out;
}
pub fn attempt(held: anytype) void {
    if (@typeInfo(Result(@TypeOf(held))) == .error_union) {
        call(held) catch |err| message(describe(err).slice());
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
    gap: ?i32 = null, // Otherwise decided by the theme.
    pad: ?i32 = null,
    width: ?i32 = null, // Points. Otherwise decided by the parent.
    height: ?i32 = null, // Points. Otherwise fits the content.
    grow: ?u8 = null, // Share of the parent's spare space.
    place: ?Place = null, // Across the flow. Columns stretch and rows center by default.
    pack: Pack = .start, // Along the flow.
    wrap: bool = false,
    scroll: bool = false,
    style: ?themes.Element = null, // A themed container, such as .side or .card.
    background: ?themes.Color = null,
    radius: ?i32 = null,
    follow: bool = false, // Scroll, staying at the bottom as content is added.
    visible: ?*rx.Signal(bool) = null, // Takes no space while false.
    spill: bool = false, // Let shadows and focus rings of children show outside it.
};
pub const Place = enum { stretch, start, center, end };
pub const Pack = enum { start, center, end, between };
const Kind = enum { row, column, grid };
const Frame = struct {
    obj: Obj,
    kind: Kind,
    skin: ?*themes.Skin = null, // Otherwise the parent's.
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
pub fn width(points: i32) void {
    wanted.width = px(points);
}
pub fn grow(share: u8) void {
    wanted.grow = share;
}
// Open an existing object as a container, for elements that hold others.
pub fn within(obj: Obj) void {
    push(.{ .obj = obj, .kind = .column, .bounded = false, .stretch = false });
}
// Push later children to the far end of a row or column.
pub fn spacer() void {
    const obj = box();
    grow(1);
    _ = attach(obj, .hug);
    c.lv_obj_set_height(obj, 1);
}

// A container that floats over its siblings, `inset` points from the edge of
// the open container. `fill` covers it, and keeps clicks from what is below.
pub const Spot = enum { fill, center, top, bottom, left, right, top_left, top_right, bottom_left, bottom_right };
pub fn float(spot: Spot, inset: i32, opts: Layout) void {
    const obj = open(.column, 1, opts);
    c.lv_obj_add_flag(obj, c.LV_OBJ_FLAG_FLOATING);
    const x: i32 = switch (spot) {
        .left, .top_left, .bottom_left => inset,
        .right, .top_right, .bottom_right => -inset,
        else => 0,
    };
    const y: i32 = switch (spot) {
        .top, .top_left, .top_right => inset,
        .bottom, .bottom_left, .bottom_right => -inset,
        else => 0,
    };
    c.lv_obj_align(obj, switch (spot) {
        .fill, .center => c.LV_ALIGN_CENTER,
        .top => c.LV_ALIGN_TOP_MID,
        .bottom => c.LV_ALIGN_BOTTOM_MID,
        .left => c.LV_ALIGN_LEFT_MID,
        .right => c.LV_ALIGN_RIGHT_MID,
        .top_left => c.LV_ALIGN_TOP_LEFT,
        .top_right => c.LV_ALIGN_TOP_RIGHT,
        .bottom_left => c.LV_ALIGN_BOTTOM_LEFT,
        .bottom_right => c.LV_ALIGN_BOTTOM_RIGHT,
    }, px(x), px(y));
    if (spot == .fill) c.lv_obj_set_size(obj, c.lv_pct(100), c.lv_pct(100));
}

// Use another theme inside this container. It looks like a small window.
pub fn themed(theme: *const themes.Theme, opts: Layout) void {
    const outer = &frames[depth - 1];
    const before = outer.skin;
    outer.skin = themes.skinFor(theme);
    defer outer.skin = before;
    var own = opts;
    own.style = own.style orelse .window;
    _ = open(.column, 1, own);
}

pub fn skin() *themes.Skin {
    return frames[depth - 1].skin.?;
}
pub fn parent() Obj {
    return frames[depth - 1].obj;
}
pub fn box() Obj {
    const obj = c.lv_obj_create(parent()).?;
    c.lv_obj_remove_flag(obj, c.LV_OBJ_FLAG_SCROLLABLE);
    return obj;
}
// Whether the next child is a row cell whose width doesn't depend on its content.
pub fn nextIsCell() bool {
    return frames[depth - 1].kind == .row and (wanted.width != null or wanted.grow != null);
}
// Place a child in the open container. Returns whether its width is definite.
pub fn attach(obj: Obj, natural: Natural) bool {
    const want = wanted;
    wanted = .{};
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
    c.lv_obj_set_height(obj, if (opts.height) |h| px(h) else c.LV_SIZE_CONTENT);
    if (opts.width) |w| width(w);
    if (opts.grow) |share| grow(share);
    const bounded = attach(obj, .fill);
    if (opts.height) |h| c.lv_obj_set_height(obj, px(h));
    arrange(obj, kind, opts);
    push(.{ .obj = obj, .kind = kind, .columns = @max(1, columns), .bounded = bounded, .stretch = switch (kind) {
        .row => opts.place == .stretch,
        else => (opts.place orelse .stretch) == .stretch,
    } });
    return obj;
}
fn push(frame: Frame) void {
    if (depth == frames.len) @panic("Layout nested too deeply");
    frames[depth] = frame;
    if (frame.skin == null) frames[depth].skin = frames[depth - 1].skin;
    depth += 1;
}
fn arrange(obj: Obj, kind: Kind, opts: Layout) void {
    const look = skin();
    const custom = themes.take(&.{ .window, .container, .group, .card, .page, .side, .bar });
    themes.hook(obj, look);
    themes.apply(obj, look, .container);
    if (opts.style orelse if (custom) |own| own.element else null) |element| if (element != .container) themes.apply(obj, look, element);
    if (custom) |own| themes.applyCustom(obj, look, own);
    if (opts.pad) |pad| c.lv_obj_set_style_pad_all(obj, px(pad), 0);
    if (opts.gap) |gap| c.lv_obj_set_style_pad_gap(obj, px(gap), 0);
    if (opts.background) |color| themes.background(obj, look, color);
    if (opts.radius) |radius| c.lv_obj_set_style_radius(obj, px(radius), 0);
    if (opts.scroll or opts.follow) scrollable(obj);
    if (opts.spill) themes.allowOverhang(obj);
    if (opts.follow) follow(obj);
    if (opts.visible) |signal| {
        const Visibility = struct {
            obj: Obj,
            signal: *rx.Signal(bool),
            fn update(self: *@This()) void {
                setHidden(self.obj, !self.signal.get());
            }
        };
        react(bind(keep(Visibility{ .obj = obj, .signal = signal }), Visibility.update));
    }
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
    themes.apply(obj, skin(), .scrollbar);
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
            themes.hook(label, skin());
            themes.apply(label, skin(), .text);
            c.lv_label_set_text(label, &describe(err).buf);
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
            const chosen = @tagName(self.selected.get());
            inline for (names, 0..) |name, i| {
                const visible = std.mem.eql(u8, name, chosen);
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

// One component per matching item of a collection, matched by ID. Only items
// that were added, removed or changed are rebuilt, along with any whose `row`
// read a signal that changed.
pub fn each(comptime list: anytype, comptime matches: anytype, comptime row_: anytype) void {
    const Item = @TypeOf(list.*).Item;
    const Entry = struct {
        id: u64,
        revision: usize,
        frame: Frame,
        scope: Scope = .{},
        effect: rx.Effect = .{ .method = run },

        fn run(effect: *rx.Effect) void {
            const self: *@This() = @fieldParentPtr("effect", effect);
            self.scope.dispose(self.frame.obj);
            const observer = rx.untrack();
            const item: ?Item = list.get(self.id);
            rx.retrack(observer);
            const place = enter(&self.scope, self.frame);
            defer leave(place);
            row_(item orelse return);
            if (depth != place.depth + 1) @panic("A row must end every container it opens");
        }
        fn destroy(self: *@This()) void {
            self.effect.dispose();
            self.scope.dispose(self.frame.obj);
            c.lv_obj_delete(self.frame.obj);
            std.heap.c_allocator.destroy(self);
        }
    };
    const List = struct {
        const Self = @This();
        frame: Frame,
        entries: std.ArrayListUnmanaged(*Entry) = .empty,
        version: usize = 0,
        effect: rx.Effect = .{ .method = run },

        // Both sequences are in ID order, so one pass finds the differences.
        fn run(effect: *rx.Effect) void {
            const self: *Self = @fieldParentPtr("effect", effect);
            const alloc = std.heap.c_allocator;
            if (self.entries.items.len != 0 and self.version == list.version.peek()) pin(self.frame.obj); // The filter changed.
            var next: std.ArrayListUnmanaged(*Entry) = .empty;
            var old: usize = 0;
            for (list.items(), 0..) |item, i| {
                if (!matches(item)) continue;
                const revision = list.revisions.items[i];
                while (old < self.entries.items.len and self.entries.items[old].id < item.id) : (old += 1) self.entries.items[old].destroy();
                if (old < self.entries.items.len and self.entries.items[old].id == item.id) {
                    const entry = self.entries.items[old];
                    old += 1;
                    next.append(alloc, entry) catch @panic("Out of memory");
                    if (entry.revision == revision) continue;
                    entry.revision = revision;
                    entry.effect.run();
                    continue;
                }
                const place = enter(scope, self.frame);
                defer leave(place);
                _ = open(.column, 1, .{});
                const entry = alloc.create(Entry) catch @panic("Out of memory");
                entry.* = .{ .id = item.id, .revision = revision, .frame = frames[depth - 1] };
                end();
                c.lv_obj_move_to_index(entry.frame.obj, @intCast(next.items.len));
                entry.effect.start();
                next.append(alloc, entry) catch @panic("Out of memory");
            }
            for (self.entries.items[old..]) |entry| entry.destroy();
            self.entries.deinit(alloc);
            self.entries = next;
            self.version = list.version.peek();
        }
        // Rows are spaced like the container they are in, in every theme.
        fn space(self: *Self) void {
            _ = themes.currentTheme();
            c.lv_obj_set_style_pad_row(self.frame.obj, c.lv_obj_get_style_pad_row(c.lv_obj_get_parent(self.frame.obj), 0), 0);
        }
        fn dispose(self: *Self) void {
            self.effect.dispose();
            for (self.entries.items) |entry| entry.destroy();
            self.entries.deinit(std.heap.c_allocator);
        }
    };
    _ = open(.column, 1, .{});
    const self = keep(List{ .frame = frames[depth - 1] });
    end();
    react(bind(self, List.space));
    self.effect.start();
    onDispose(self, List.dispose);
}

// A scrolling area that stays at the bottom as content grows, unless the
// reader has scrolled up.
const Follower = struct {
    obj: Obj,
    pinned: bool = true,
    next: ?*Follower,

    fn scrolled(e: ?*c.lv_event_t) callconv(.c) void {
        const self: *Follower = @ptrCast(@alignCast(c.lv_event_get_user_data(e).?));
        self.pinned = c.lv_obj_get_scroll_bottom(self.obj) <= px(4);
    }
    fn dispose(self: *Follower) void {
        var link = &followers;
        while (link.*) |node| : (link = &node.next) if (node == self) {
            link.* = self.next;
            return;
        };
    }
};
var followers: ?*Follower = null;
fn follow(obj: Obj) void {
    const self = keep(Follower{ .obj = obj, .next = followers });
    followers = self;
    onDispose(self, Follower.dispose);
    _ = c.lv_obj_add_event_cb(obj, Follower.scrolled, c.LV_EVENT_SCROLL, self);
}
fn pin(inside: Obj) void {
    var obj: ?Obj = inside;
    while (obj) |o| : (obj = c.lv_obj_get_parent(o)) {
        var cursor = followers;
        while (cursor) |follower| : (cursor = follower.next) if (follower.obj == o) {
            follower.pinned = true;
        };
    }
}

// --- Windows

// The interface state of one window. window.zig owns the system side.
pub const Window = struct {
    scope: Scope = .{},
    screen: Obj = undefined,
    root: Obj = undefined,
    notice: vid.TextState = vid.textState(""),
    focused: ?*anyopaque = null,
    closing: bool = false,

    // Build in this window, then return to whatever was being built.
    pub fn begin(self: *Window, screen: Obj, opts: Layout) Saved {
        const saved = Saved{ .scope = scope, .depth = depth };
        scope = &self.scope;
        self.screen = screen;
        c.lv_obj_set_user_data(screen, self);
        push(.{ .obj = screen, .kind = .column, .skin = themes.main });
        self.root = open(.column, 1, opts);
        c.lv_obj_set_width(self.root, c.lv_pct(100));
        return saved;
    }
    // Returns the height in points that fits the content, then fills the window.
    pub fn finish(self: *Window, saved: Saved) i32 {
        end();
        if (depth != saved.depth + 1) @panic("A view must end every row, column, grid and group it opens");
        leave(saved);
        c.lv_obj_update_layout(self.root);
        const fitted = c.lv_obj_get_height(self.root);
        c.lv_obj_set_height(self.root, c.lv_pct(100));
        return @divTrunc(fitted + vid.scale - 1, vid.scale);
    }
    pub fn dispose(self: *Window) void {
        self.scope.dispose(self.screen);
    }
    // Lay out pending changes, then keep followed areas at their end.
    pub fn settle(self: *Window) void {
        c.lv_obj_update_layout(self.screen);
        var cursor = followers;
        while (cursor) |follower| : (cursor = follower.next) {
            if (!follower.pinned or c.lv_obj_get_screen(follower.obj) != self.screen) continue;
            const below = c.lv_obj_get_scroll_bottom(follower.obj);
            if (below > 0) c.lv_obj_scroll_by(follower.obj, 0, -below, false);
            follower.pinned = true;
        }
    }
};
// The window being built or handling an event.
pub var active: *Window = undefined;
pub fn windowOf(obj: Obj) *Window {
    return @ptrCast(@alignCast(c.lv_obj_get_user_data(c.lv_obj_get_screen(obj)).?));
}
