// VID's widgets. Layout, ownership and components live in layout.zig.
const std = @import("std");
const vid = @import("vid.zig");
const layout = @import("layout.zig");
const window = @import("window.zig");
const menus = @import("menu.zig");
const collections = @import("collection.zig");
pub const c = vid.c;
pub const rx = @import("signals.zig");
pub const signal = rx.signal;
pub const Signal = rx.Signal;
pub const collection = collections.collection;
pub const Paged = collections.Paged;
pub const state = vid.textState;
pub const State = vid.TextState;
pub const Text = vid.Text;

pub const Layout = layout.Layout;
pub const row = layout.row;
pub const column = layout.column;
pub const grid = layout.grid;
pub const end = layout.end;
pub const width = layout.width;
pub const grow = layout.grow;
pub const spacer = layout.spacer;
pub const add = layout.add;
pub const bind = layout.bind;
pub const dynamic = layout.dynamic;
pub const each = layout.each;
pub const react = layout.react;
pub const dupe = layout.dupe;
pub const message = layout.message;
pub const openWindow = window.open;
pub const closeWindow = window.close;
pub const wake = window.wake;
pub const menu = menus.menu;
pub const menuItem = menus.item;
pub const menuToggle = menus.toggle;
pub const menuLine = menus.line;
// This window's messages and errors, for apps that draw their own status bar.
pub fn notice() *State {
    return &layout.active.notice;
}

const Obj = layout.Obj;
const blue = 0x245bc1;
const ink = 0x1c3350;
const muted = 0x526987;
const red = 0x9b3c50;
const pale = 0xd8e3f5;
const outline = 0xb4c8e6;
const white = 0xffffff;
const caption_width = 140;
const line_height = 18;

// --- Values

pub fn read(s: *State) []const u8 {
    _ = s.get();
    return s.value.slice();
}
pub fn set(s: *State, value: []const u8) void {
    s.set(Text.from(value));
}
pub fn fmt(comptime format: []const u8, args: anytype) Text {
    var buf: [255]u8 = undefined;
    return Text.from(std.fmt.bufPrint(&buf, format, args) catch "Result too long");
}
pub fn number(s: *State) ?f64 {
    const n = std.fmt.parseFloat(f64, read(s)) catch return null;
    return if (std.math.isFinite(n)) n else null;
}
pub fn cString(s: *State) [*:0]const u8 {
    const n = read(s).len;
    return s.value.buf[0..n :0].ptr;
}

fn textColor(obj: Obj, rgb: u32) void {
    c.lv_obj_set_style_text_color(obj, c.lv_color_hex(rgb), 0);
}
fn subscribe(binding: anytype) void {
    binding.mount();
    layout.onDispose(binding, @TypeOf(binding.*).dispose);
}

// --- Text

var wanted_color: ?u32 = null;
// Set the color of the next text only.
pub fn color(rgb: u32) void {
    wanted_color = rgb;
}
// Content is a string, a text state, or a function that computes text. The
// last two keep the label up to date.
fn label(content: anytype) Obj {
    const obj = c.lv_label_create(layout.parent()).?;
    if (wanted_color) |rgb| textColor(obj, rgb);
    wanted_color = null;
    const T = @TypeOf(content);
    if (T == *State) {
        const Bound = vid.Binding(Text);
        subscribe(layout.keep(Label{ .obj = obj, .binding = Bound{ .signal = content, .apply = Label.apply } }).link());
    } else if (comptime layout.callable(T)) {
        layout.react(layout.bind(layout.keep(Computed(T){ .obj = obj, .f = layout.hold(content) }), Computed(T).refresh));
    } else c.lv_label_set_text(obj, layout.dupe(content).ptr);
    return obj;
}
const Label = struct {
    obj: Obj,
    binding: vid.Binding(Text),
    fn link(self: *Label) *vid.Binding(Text) {
        return &self.binding;
    }
    fn apply(binding: *vid.Binding(Text), value: Text) void {
        const self: *Label = @fieldParentPtr("binding", binding);
        c.lv_label_set_text(self.obj, &value.buf);
    }
};
fn Computed(comptime F: type) type {
    return struct {
        obj: Obj,
        f: layout.Held(F),
        shown: Text = .{},
        fn refresh(self: *@This()) void {
            const next: Text = layout.call(self.f);
            if (std.meta.eql(self.shown, next)) return;
            self.shown = next;
            c.lv_label_set_text(self.obj, &self.shown.buf);
        }
    };
}
// Text given a width in a row stays on one line and ends in dots.
fn place(obj: Obj) void {
    const cell = layout.nextIsCell();
    _ = layout.attach(obj, .text);
    if (!cell) return;
    c.lv_obj_set_height(obj, line_height);
    c.lv_label_set_long_mode(obj, c.LV_LABEL_LONG_MODE_DOTS);
}
pub fn text(content: anytype) void {
    place(label(content));
}
// Text that takes the spare width of a row and wraps onto more lines.
pub fn paragraph(content: anytype) void {
    const obj = label(content);
    grow(1);
    _ = layout.attach(obj, .text);
}
pub fn hint(content: anytype) void {
    const obj = label(content);
    textColor(obj, muted);
    place(obj);
}
pub fn heading(content: anytype) void {
    const obj = label(content);
    c.lv_obj_set_style_text_font(obj, &c.lv_font_montserrat_24, 0);
    place(obj);
}
// A captioned line showing text that follows its source.
pub fn result(caption: []const u8, content: anytype) void {
    captioned(caption);
    defer end();
    const obj = label(content);
    textColor(obj, blue);
    grow(1);
    place(obj);
}
pub const derived = result;
pub fn panel(content: anytype) void {
    const obj = label(content);
    vid.surface(obj, white);
    c.lv_obj_set_style_pad_all(obj, 14, 0);
    c.lv_obj_set_style_text_line_space(obj, 5, 0);
    _ = layout.attach(obj, .text);
    c.lv_obj_set_height(obj, 154);
}
fn captioned(caption: []const u8) void {
    row(.{});
    width(caption_width);
    text(caption);
}
// A titled box around related elements. Close it with ui.end().
pub fn group(title: []const u8, opts: Layout) void {
    var framed = opts;
    if (framed.pad == 0) framed.pad = 14;
    framed.background = framed.background orelse white;
    column(framed);
    hint(title);
}

// --- Buttons

fn Button(comptime F: type) type {
    return struct {
        obj: Obj,
        action: layout.Held(F),
        fn clicked(e: ?*c.lv_event_t) callconv(.c) void {
            const self: *@This() = @ptrCast(@alignCast(c.lv_event_get_user_data(e).?));
            message("");
            layout.attempt(self.action);
        }
    };
}
fn control(caption: []const u8, fill: u32, action: anytype) Obj {
    const obj = c.lv_button_create(layout.parent()).?;
    vid.surface(obj, fill);
    c.lv_obj_set_style_bg_color(obj, c.lv_color_hex(0x18385d), c.LV_STATE_PRESSED);
    c.lv_obj_set_style_pad_hor(obj, 14, 0);
    textColor(obj, white);
    const title = c.lv_label_create(obj).?;
    c.lv_label_set_text(title, layout.dupe(caption).ptr);
    c.lv_obj_center(title);
    const button_ = layout.keep(Button(@TypeOf(action)){ .obj = obj, .action = layout.hold(action) });
    _ = c.lv_obj_add_event_cb(obj, Button(@TypeOf(action)).clicked, c.LV_EVENT_CLICKED, button_);
    _ = layout.attach(obj, .hug);
    c.lv_obj_set_height(obj, 30);
    return obj;
}
pub fn button(caption: []const u8, action: anytype) void {
    _ = control(caption, blue, action);
}
// A low-key button for secondary actions, such as column titles.
pub fn quiet(caption: []const u8, action: anytype) void {
    const obj = control(caption, pale, action);
    c.lv_obj_set_style_bg_color(obj, c.lv_color_hex(outline), c.LV_STATE_PRESSED);
    c.lv_obj_set_style_pad_hor(obj, 7, 0);
    textColor(obj, ink);
    c.lv_obj_align(c.lv_obj_get_child(obj, 0), c.LV_ALIGN_LEFT_MID, 0, 0);
}
// A row of equal buttons, such as .{ .Save = save, .Reload = load }.
pub fn buttons(actions: anytype) void {
    row(.{});
    defer end();
    inline for (std.meta.fields(@TypeOf(actions)), 0..) |f, i| {
        grow(1);
        _ = control(f.name, if (i == 0) blue else muted, @field(actions, f.name));
    }
}
// A sidebar entry: live text, highlighted while `selected` returns true.
pub fn option(content: anytype, selected: anytype, action: anytype) void {
    const Option = struct {
        obj: Obj,
        selected: layout.Held(@TypeOf(selected)),
        fn paint(self: *@This()) void {
            const on = layout.call(self.selected);
            c.lv_obj_set_style_bg_color(self.obj, c.lv_color_hex(blue), 0);
            c.lv_obj_set_style_bg_opa(self.obj, if (on) 255 else 0, 0);
            textColor(self.obj, if (on) white else ink);
        }
    };
    row(.{ .gap = 0 });
    defer end();
    grow(1);
    const obj = control("", blue, action);
    c.lv_obj_set_style_pad_hor(obj, 10, 0);
    c.lv_obj_set_style_bg_opa(obj, 255, c.LV_STATE_PRESSED);
    c.lv_obj_set_style_bg_color(obj, c.lv_color_hex(outline), c.LV_STATE_PRESSED);
    const own = c.lv_obj_get_child(obj, 0);
    c.lv_obj_delete(own);
    layout.within(obj);
    const title = label(content);
    end();
    c.lv_obj_align(title, c.LV_ALIGN_LEFT_MID, 0, 0);
    react(bind(layout.keep(Option{ .obj = obj, .selected = layout.hold(selected) }), Option.paint));
}
// A checkbox for a bool signal.
pub fn check(caption: []const u8, on: *Signal(bool)) void {
    const Box = struct {
        obj: Obj,
        on: *Signal(bool),
        fn paint(self: *@This()) void {
            const checked = self.on.get();
            c.lv_label_set_text(c.lv_obj_get_child(self.obj, 0), if (checked) "x" else "");
            c.lv_obj_set_style_bg_color(self.obj, c.lv_color_hex(if (checked) blue else pale), 0);
        }
        fn flip(signal_: *Signal(bool)) void {
            signal_.set(!signal_.peek());
        }
    };
    row(.{});
    defer end();
    width(30);
    const obj = control("", pale, bind(on, Box.flip));
    c.lv_obj_set_style_pad_hor(obj, 0, 0);
    grow(1);
    text(caption);
    react(bind(layout.keep(Box{ .obj = obj, .on = on }), Box.paint));
}
// Buttons that choose an enum value. The current one is highlighted.
fn Options(comptime E: type) type {
    const tags = std.meta.tags(E);
    return struct {
        const Self = @This();
        selected: *Signal(E),
        objs: [tags.len]Obj = undefined,

        pub fn view(self: *Self) void {
            inline for (tags, &self.objs) |tag, *obj| {
                grow(1);
                obj.* = control(@tagName(tag), muted, bind(self, struct {
                    fn pick(options: *Self) void {
                        options.selected.set(tag);
                    }
                }.pick));
            }
            react(bind(self, paint));
        }
        fn paint(self: *Self) void {
            const active = self.selected.get();
            for (tags, self.objs) |tag, obj| c.lv_obj_set_style_bg_color(obj, c.lv_color_hex(if (tag == active) blue else muted), 0);
        }
    };
}
fn Choice(comptime Ptr: type) type {
    return @FieldType(@typeInfo(Ptr).pointer.child, "value");
}
// An enum filter with a separate trailing action.
pub fn choices(selection: anytype, caption: []const u8, action: anytype) void {
    row(.{});
    defer end();
    add(Options(Choice(@TypeOf(selection))){ .selected = selection });
    width(150);
    _ = control(caption, muted, action);
}
// Switch between components by name: `panes` has one per value of the enum.
// Each is mounted when first opened and keeps its state afterwards.
pub fn tabs(selection: anytype, panes: anytype) void {
    const Tab = Choice(@TypeOf(selection));
    column(.{ .grow = 1, .gap = 14 });
    defer end();
    {
        row(.{ .gap = 4 });
        defer end();
        add(Options(Tab){ .selected = selection });
    }
    add(layout.Panes(Tab, @TypeOf(panes)){ .selected = selection, .contents = panes });
}

// --- Inputs

const Input = struct {
    obj: Obj,
    binding: vid.Binding(Text),
    submit: ?*const fn (*Input) void = null,

    fn apply(binding: *vid.Binding(Text), value: Text) void {
        const self: *Input = @fieldParentPtr("binding", binding);
        if (std.mem.eql(u8, std.mem.span(c.lv_textarea_get_text(self.obj)), value.slice())) return;
        c.lv_textarea_set_text(self.obj, &value.buf);
    }
    fn from(e: ?*c.lv_event_t) *Input {
        return @ptrCast(@alignCast(c.lv_event_get_user_data(e).?));
    }
    fn pressed(e: ?*c.lv_event_t) callconv(.c) void {
        focus(from(e));
    }
    fn edited(e: ?*c.lv_event_t) callconv(.c) void {
        const self = from(e);
        self.binding.signal.set(Text.from(std.mem.span(c.lv_textarea_get_text(self.obj))));
    }
    fn dispose(self: *Input) void {
        self.binding.dispose();
        const focused = &layout.windowOf(self.obj).focused;
        if (focused.* == @as(*anyopaque, self)) focused.* = null;
    }
};
fn focusedIn(win: *layout.Window) ?*Input {
    return @ptrCast(@alignCast(win.focused));
}
fn focus(next: *Input) void {
    const win = layout.windowOf(next.obj);
    if (focusedIn(win)) |old| {
        if (old == next) return;
        highlight(old, false);
    }
    win.focused = next;
    highlight(next, true);
}
fn highlight(item: *Input, on: bool) void {
    c.lv_obj_set_style_bg_opa(item.obj, if (on) 255 else 0, c.LV_PART_CURSOR);
    c.lv_obj_set_style_border_color(item.obj, c.lv_color_hex(if (on) blue else outline), 0);
}
fn textField(s: *State, limit: u32) *Input {
    const obj = c.lv_textarea_create(layout.parent()).?;
    c.lv_textarea_set_one_line(obj, true);
    c.lv_textarea_set_max_length(obj, @min(255, limit));
    c.lv_textarea_set_text(obj, "");
    vid.surface(obj, white);
    c.lv_obj_set_style_pad_hor(obj, 6, 0);
    c.lv_obj_set_style_pad_ver(obj, 5, 0);
    c.lv_obj_set_style_border_width(obj, 1, 0);
    c.lv_obj_set_style_bg_color(obj, c.lv_color_hex(blue), c.LV_PART_CURSOR);
    c.lv_obj_set_style_width(obj, 2, c.LV_PART_CURSOR);
    if (!layout.attach(obj, .fill)) c.lv_obj_set_width(obj, 180);
    c.lv_obj_set_height(obj, 30);
    const self = layout.keep(Input{ .obj = obj, .binding = .{ .signal = s, .apply = Input.apply } });
    self.binding.mount();
    layout.onDispose(self, Input.dispose);
    c.lv_obj_set_user_data(obj, self);
    _ = c.lv_obj_add_event_cb(obj, Input.pressed, c.LV_EVENT_PRESSED, self);
    _ = c.lv_obj_add_event_cb(obj, Input.edited, c.LV_EVENT_VALUE_CHANGED, self);
    highlight(self, false);
    if (layout.windowOf(obj).focused == null) focus(self);
    return self;
}
pub fn input(s: *State) void {
    _ = textField(s, 255);
}
pub fn field(caption: []const u8, s: *State) void {
    captioned(caption);
    defer end();
    input(s);
}
// An entry owns the draft and clears it only after a successful submission.
pub fn entry(placeholder: []const u8, caption: []const u8, accept: anytype) void {
    const Entry = struct {
        const Self = @This();
        draft: State = state(""),
        accept: layout.Held(@TypeOf(accept)),
        fn send(self: *Self) anyerror!void {
            try self.accept(read(&self.draft));
            set(&self.draft, "");
        }
        fn enter(item: *Input) void {
            message("");
            // The button beside the input carries the same action.
            const next = c.lv_obj_get_sibling(item.obj, 1);
            _ = c.lv_obj_send_event(next, c.LV_EVENT_CLICKED, null);
        }
    };
    row(.{});
    defer end();
    const self = layout.keep(Entry{ .accept = layout.hold(accept) });
    const item = textField(&self.draft, 255);
    item.submit = Entry.enter;
    c.lv_textarea_set_placeholder_text(item.obj, layout.dupe(placeholder).ptr);
    c.lv_obj_set_style_text_color(item.obj, c.lv_color_hex(muted), c.LV_PART_TEXTAREA_PLACEHOLDER);
    width(110);
    button(caption, bind(self, Entry.send));
}

const Slider = struct {
    obj: Obj,
    binding: vid.Binding(u8),
    fn apply(binding: *vid.Binding(u8), value: u8) void {
        const self: *Slider = @fieldParentPtr("binding", binding);
        c.lv_slider_set_value(self.obj, value, false);
    }
    fn moved(e: ?*c.lv_event_t) callconv(.c) void {
        const self: *Slider = @ptrCast(@alignCast(c.lv_event_get_user_data(e).?));
        self.binding.signal.set(@intCast(c.lv_slider_get_value(self.obj)));
    }
};
// Two-way: dragging writes the signal, and writing the signal moves the knob.
pub fn slider(caption: []const u8, channel: *Signal(u8)) void {
    captioned(caption);
    defer end();
    const obj = c.lv_slider_create(layout.parent()).?;
    vid.surface(obj, 0xdbe4f2);
    c.lv_obj_set_style_bg_opa(obj, 255, c.LV_PART_INDICATOR);
    c.lv_obj_set_style_bg_color(obj, c.lv_color_hex(blue), c.LV_PART_INDICATOR);
    c.lv_obj_set_style_radius(obj, 5, c.LV_PART_INDICATOR);
    c.lv_obj_set_style_bg_color(obj, c.lv_color_hex(ink), c.LV_PART_KNOB);
    c.lv_obj_set_style_bg_opa(obj, 255, c.LV_PART_KNOB);
    c.lv_obj_set_style_pad_all(obj, 5, c.LV_PART_KNOB);
    c.lv_obj_set_style_margin_right(obj, 10, 0); // Room for the knob at the end.
    c.lv_slider_set_range(obj, 0, 255);
    _ = layout.attach(obj, .fill);
    c.lv_obj_set_height(obj, 10);
    const self = layout.keep(Slider{ .obj = obj, .binding = .{ .signal = channel, .apply = Slider.apply } });
    subscribe(&self.binding);
    _ = c.lv_obj_add_event_cb(obj, Slider.moved, c.LV_EVENT_VALUE_CHANGED, self);
}
// A block of color that follows a function returning 0xRRGGBB.
pub fn swatch(paint_: anytype) void {
    const Swatch = struct {
        obj: Obj,
        color: layout.Held(@TypeOf(paint_)),
        fn paint(self: *@This()) void {
            vid.surface(self.obj, layout.call(self.color));
        }
    };
    const obj = layout.box();
    _ = layout.attach(obj, .fill);
    c.lv_obj_set_height(obj, 120);
    react(bind(layout.keep(Swatch{ .obj = obj, .color = layout.hold(paint_) }), Swatch.paint));
}

// --- Collections

// One row per slot of a Paged view. `title` and `done` name fields of the item.
pub fn checklist(comptime view: type, comptime title: anytype, comptime done: anytype) void {
    react(view.refresh);
    for (&view.rows) |*slot| add(Check(view, title, done){ .slot = slot });
}
fn Check(comptime list: type, comptime title: anytype, comptime done: anytype) type {
    return struct {
        const Self = @This();
        const Slot = collections.Row;
        slot: *Signal(Slot),
        line: Obj = undefined,
        box: Obj = undefined,
        title: Obj = undefined,
        binding: vid.Binding(Slot) = undefined,

        pub fn view(self: *Self) void {
            self.line = layout.open(.row, 1, .{ .height = 30 });
            defer end();
            width(30);
            self.box = control("", pale, bind(self, toggle));
            c.lv_obj_set_style_pad_hor(self.box, 0, 0);
            self.title = label("");
            grow(1);
            place(self.title);
            _ = control("Delete", red, bind(self, delete));
            self.binding = .{ .signal = self.slot, .apply = apply };
            subscribe(&self.binding);
        }
        fn apply(binding: *vid.Binding(Slot), slot: Slot) void {
            const self: *Self = @fieldParentPtr("binding", binding);
            const item = list.source.get(slot.id);
            // Hide the contents, not the row, so the page keeps its height.
            for (0..c.lv_obj_get_child_count(self.line)) |i| layout.setHidden(c.lv_obj_get_child(self.line, @intCast(i)).?, item == null);
            const shown = item orelse return;
            const checked = @field(shown, @tagName(done));
            c.lv_label_set_text(self.title, &Text.from(@field(shown, @tagName(title))).buf);
            c.lv_label_set_text(c.lv_obj_get_child(self.box, 0), if (checked) "x" else "");
            vid.surface(self.box, if (checked) blue else pale);
            textColor(self.title, if (checked) muted else ink);
        }
        fn toggle(self: *Self) void {
            list.source.toggle(self.slot.peek().id, done);
        }
        fn delete(self: *Self) void {
            list.source.remove(self.slot.peek().id);
        }
    };
}
// Previous and Next around the current page number.
pub const Pager = struct {
    page: *Signal(usize),
    pages: *Signal(usize),

    pub fn view(self: *Pager) void {
        row(.{ .pack = .between });
        defer end();
        width(110);
        button("Previous", bind(self, previous));
        text(bind(self, position));
        width(110);
        button("Next", bind(self, next));
    }
    fn position(self: *Pager) Text {
        return fmt("Page {d} of {d}", .{ self.page.get() + 1, self.pages.get() });
    }
    fn previous(self: *Pager) void {
        self.page.set(self.page.peek() -| 1);
    }
    fn next(self: *Pager) void {
        self.page.set(@min(self.pages.peek() - 1, self.page.peek() + 1));
    }
};
pub fn pager(comptime view: type) void {
    add(Pager{ .page = &view.page, .pages = &view.pages });
}
// Report failed saves and offer to try again.
pub fn saveStatus(list: anytype) void {
    add(SaveStatus(@TypeOf(list)){ .list = list });
}
fn SaveStatus(comptime List: type) type {
    return struct {
        const Self = @This();
        list: List,
        line: Obj = undefined,
        pub fn view(self: *Self) void {
            self.line = layout.open(.row, 1, .{ .height = 30 });
            defer end();
            grow(1);
            text("Unsaved changes. Retry before closing.");
            _ = control("Retry save", red, bind(self, retry));
            react(bind(self, update));
        }
        fn update(self: *Self) void {
            const failed = self.list.failed.get();
            for (0..2) |i| layout.setHidden(c.lv_obj_get_child(self.line, @intCast(i)).?, !failed);
        }
        fn retry(self: *Self) void {
            self.list.retry();
        }
    };
}

// --- Storage

// Each example owns its data. Tests override the directory before launch.
pub fn dataPath(comptime file: []const u8) ![:0]u8 {
    const alloc = std.heap.c_allocator;
    const home = std.posix.getenv("HOME") orelse return error.NoHome;
    const base = try std.fs.path.join(alloc, &.{ home, "Library/Application Support/VID Examples", @import("app.zig").title });
    defer alloc.free(base);
    const dir = std.posix.getenv("VID_EXAMPLE_DIR") orelse base;
    try std.fs.cwd().makePath(dir);
    return std.fs.path.joinZ(alloc, &.{ dir, file });
}
// Load a collection from this app's data directory and save its changes there.
pub fn open(list: anytype) !void {
    const path = try dataPath("");
    defer std.heap.c_allocator.free(path);
    try list.open(path);
}

// --- Keyboard, used by window.zig

pub fn theme(screen: Obj) void {
    c.lv_obj_set_style_bg_color(screen, c.lv_color_hex(0xf5f7fc), 0);
    c.lv_obj_set_style_bg_opa(screen, 255, 0);
    c.lv_obj_set_style_text_font(screen, &c.lv_font_montserrat_14, 0);
    textColor(screen, ink);
}
pub fn editor() ?Obj {
    const item = focusedIn(layout.active) orelse return null;
    // A hidden input, such as one in another tab, must not receive keys.
    return if (c.lv_obj_is_visible(item.obj)) item.obj else null;
}
pub fn enter() void {
    const item = focusedIn(layout.active) orelse return;
    if (item.submit) |run| run(item) else nextInput(false);
}
pub fn nextInput(reverse: bool) void {
    const Order = struct {
        first: ?*Input = null,
        last: ?*Input = null,
        before: ?*Input = null,
        after: ?*Input = null,
        passed: bool = false,
        fn visit(self: *@This(), obj: Obj) bool {
            if (!isA(obj, &c.lv_textarea_class)) return false;
            const item: *Input = @ptrCast(@alignCast(c.lv_obj_get_user_data(obj).?));
            if (self.first == null) self.first = item;
            if (item == focusedIn(layout.active)) self.passed = true else if (!self.passed) self.before = item else if (self.after == null) self.after = item;
            self.last = item;
            return false;
        }
    };
    var order = Order{};
    _ = walk(layout.active.screen, &order);
    const next = if (!order.passed) order.first else if (reverse) order.before orelse order.last else order.after orelse order.first;
    const item = next orelse return;
    focus(item);
    c.lv_obj_scroll_to_view_recursive(item.obj, false);
}
fn isA(obj: Obj, class: *const c.lv_obj_class_t) bool {
    return c.lv_obj_check_type(obj, class);
}
// Visit visible objects in layout order until one is accepted.
fn walk(obj: Obj, visitor: anytype) ?Obj {
    if (c.lv_obj_has_flag(obj, c.LV_OBJ_FLAG_HIDDEN)) return null;
    if (visitor.visit(obj)) return obj;
    if (isA(obj, &c.lv_textarea_class) or isA(obj, &c.lv_slider_class)) return null;
    for (0..c.lv_obj_get_child_count(obj)) |i| if (walk(c.lv_obj_get_child(obj, @intCast(i)).?, visitor)) |found| return found;
    return null;
}

// --- Tests drive the interface by what it shows

fn textOf(obj: Obj) ?[]const u8 {
    if (isA(obj, &c.lv_label_class)) return std.mem.span(c.lv_label_get_text(obj));
    if (isA(obj, &c.lv_textarea_class)) return std.mem.span(c.lv_textarea_get_text(obj));
    return null;
}
const Match = struct {
    want: []const u8,
    class: ?*const c.lv_obj_class_t = null,
    skip: usize = 0,
    fn visit(self: *Match, obj: Obj) bool {
        if (self.class) |class| if (!isA(obj, class)) return false;
        const shown = textOf(if (self.class != null) c.lv_obj_get_child(obj, 0).? else obj) orelse return false;
        if (!std.mem.eql(u8, shown, self.want)) return false;
        if (self.skip == 0) return true;
        self.skip -= 1;
        return false;
    }
};
// Look through every open window, newest first.
fn find(visitor: anytype) ?Obj {
    var view = window.newest;
    while (view) |v| : (view = v.older) if (walk(v.ui.screen, visitor)) |obj| return obj;
    return null;
}
pub fn shows(want: []const u8) bool {
    var match = Match{ .want = want };
    return find(&match) != null;
}
pub fn expect(want: []const u8) !void {
    if (shows(want)) return;
    std.debug.print("Nothing shows '{s}'. Visible text:\n", .{want});
    var dump = struct {
        fn visit(_: *@This(), obj: Obj) bool {
            if (textOf(obj)) |shown| std.debug.print("  '{s}'\n", .{shown});
            return false;
        }
    }{};
    _ = find(&dump);
    return error.TextNotShown;
}
pub fn press(caption: []const u8) !void {
    try pressNth(caption, 0);
}
// Click a button, after checking that a pointer could reach it.
pub fn pressNth(caption: []const u8, n: usize) !void {
    var match = Match{ .want = caption, .class = &c.lv_button_class, .skip = n };
    const obj = find(&match) orelse {
        std.debug.print("No button '{s}'\n", .{caption});
        return error.NoButton;
    };
    layout.windowOf(obj).settle();
    c.lv_obj_scroll_to_view_recursive(obj, false);
    var area: c.lv_area_t = undefined;
    c.lv_obj_get_coords(obj, &area);
    var center = c.lv_point_t{ .x = @divTrunc(area.x1 + area.x2, 2), .y = @divTrunc(area.y1 + area.y2, 2) };
    if (c.lv_indev_search_obj(c.lv_obj_get_screen(obj), &center) != obj) {
        std.debug.print("'{s}' at {d},{d} to {d},{d} can't be clicked\n", .{ caption, area.x1, area.y1, area.x2, area.y2 });
        return error.ButtonUnreachable;
    }
    layout.active = layout.windowOf(obj);
    {
        rx.beginBatch();
        defer rx.endBatch();
        _ = c.lv_obj_send_event(obj, c.LV_EVENT_CLICKED, null);
    }
    _ = window.sweep();
}
pub fn typeText(s: []const u8) void {
    rx.beginBatch();
    defer rx.endBatch();
    for (s) |ch| if (ch >= 32 and ch < 127) c.lv_textarea_add_char(editor().?, ch);
}
pub fn submit() void {
    {
        rx.beginBatch();
        defer rx.endBatch();
        enter();
    }
    _ = window.sweep();
}
// Choose a menu item by its caption, as a click in the menu bar would.
pub fn choose(caption: [:0]const u8) !void {
    if (!menus.perform(caption)) return error.NoMenuItem;
    _ = window.pump();
}
pub const isChecked = menus.isChecked;
pub fn sliderValue(n: usize) i32 {
    var seek = struct {
        skip: usize,
        fn visit(self: *@This(), obj: Obj) bool {
            if (!isA(obj, &c.lv_slider_class)) return false;
            defer self.skip -|= 1;
            return self.skip == 0;
        }
    }{ .skip = n };
    return c.lv_slider_get_value(find(&seek).?);
}
// Every visible object must lie within its parent's width.
pub fn checkFit() !void {
    var bounds = struct {
        fn visit(_: *@This(), obj: Obj) bool {
            const parent = c.lv_obj_get_parent(obj) orelse return false;
            var inner: c.lv_area_t = undefined;
            var outer: c.lv_area_t = undefined;
            c.lv_obj_get_coords(obj, &inner);
            c.lv_obj_get_coords(parent, &outer);
            if (inner.x1 >= outer.x1 and inner.x2 <= outer.x2) return false;
            std.debug.print("'{s}' spans {d}-{d} in {d}-{d}\n", .{ textOf(obj) orelse "container", inner.x1, inner.x2, outer.x1, outer.x2 });
            return true;
        }
    }{};
    var view = window.newest;
    while (view) |v| : (view = v.older) v.ui.settle();
    if (find(&bounds) != null) return error.Overflow;
}
