// Small retained forms on top of VID's shared field and binding primitives.
const std = @import("std");
const vid = @import("vid.zig");
pub const c = vid.c;
pub const rx = @import("signals.zig");
const collections = @import("collection.zig");
pub const collection = collections.collection;
pub const Paged = collections.Paged;
const Row = collections.Row;
pub const state = vid.textState;
pub const State = vid.TextState;
pub const Text = vid.Text;
const Obj = *c.lv_obj_t;
const blue = 0x245bc1;
const ink = 0x1c3350;
const muted = 0x526987;
const white = 0xffffff;
const left = 26;
const width = 588;
var y: i32 = 68;
var notice = state("");
var status: Obj = undefined;
var extraLinks: [32]*rx.Subscription = undefined;
var nLinks: usize = 0;
fn mount(binding: anytype) void {
    if (nLinks >= extraLinks.len) @panic("Too many component links");
    extraLinks[nLinks] = &binding.link;
    nLinks += 1;
    binding.mount();
}
var submit: ?*const fn () void = null;
var effects: [24]rx.Effect = undefined;
var nEffects: usize = 0;
var actions: [48]Action = undefined;
var nActions: usize = 0;
const Action = struct { obj: Obj, index: usize, run: *const fn (usize) void };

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
pub fn message(s: []const u8) void {
    set(&notice, s);
}
pub fn react(callback: *const fn () void) void {
    if (nEffects == effects.len) @panic("VID effect capacity");
    const effect = &effects[nEffects];
    nEffects += 1;
    effect.* = .{ .callback = callback };
    effect.start();
}
pub fn start(title: [:0]const u8) void {
    const h = vid.label(title, left, 20, width);
    c.lv_obj_set_style_text_font(h, &c.lv_font_montserrat_24, 0);
    c.lv_obj_set_height(h, 34);
    status = vid.label("", left, 525, width);
    c.lv_obj_set_style_text_color(status, c.lv_color_hex(muted), 0);
    vid.bindLabel(status, &notice);
}
pub fn finish() i32 {
    if (y > 525) @panic("Form exceeds window");
    c.lv_obj_set_y(status, y + 4);
    return y + 45;
}
pub fn stop() void {
    for (effects[0..nEffects]) |*e| e.dispose();
    for (extraLinks[0..nLinks]) |link| link.dispose();
    vid.unmount();
}
pub fn hint(s: [:0]const u8) void {
    const obj = vid.label(s, left, y, width);
    c.lv_obj_set_style_text_color(obj, c.lv_color_hex(muted), 0);
    y += 32;
}
pub fn field(title: [:0]const u8, s: *State) void {
    _ = vid.label(title, left, y + 6, 145);
    _ = vid.fieldAt(s, left + 150, y, width - 150, 255);
    y += 42;
}
pub fn result(title: [:0]const u8, s: *State) void {
    _ = vid.label(title, left, y + 6, 145);
    const obj = vid.label("", left + 150, y + 6, width - 150);
    c.lv_obj_set_style_text_color(obj, c.lv_color_hex(blue), 0);
    vid.bindLabel(obj, s);
    y += 38;
}
pub fn derived(title: [:0]const u8, comptime compute: fn () Text) void {
    const Adapter = struct {
        var value = state("");
        fn refresh() void {
            value.set(compute());
        }
    };
    result(title, &Adapter.value);
    react(Adapter.refresh);
}
pub fn panel(s: *State) void {
    const obj = vid.label("", left, y, width);
    vid.surface(obj, white);
    c.lv_obj_set_height(obj, 154);
    c.lv_obj_set_style_pad_all(obj, 14, 0);
    c.lv_obj_set_style_text_line_space(obj, 5, 0);
    vid.bindLabel(obj, s);
    y += 170;
}
fn clicked(e: ?*c.lv_event_t) callconv(.c) void {
    const a: *Action = @ptrCast(@alignCast(c.lv_event_get_user_data(e).?));
    a.run(a.index);
}
fn control(title: [:0]const u8, x: i32, w: i32, color: u32, i: usize, call: *const fn (usize) void) Obj {
    const obj = c.lv_button_create(c.lv_screen_active()).?;
    vid.place(obj, x, y, w, 30);
    vid.surface(obj, color);
    c.lv_obj_set_style_bg_color(obj, c.lv_color_hex(0x18385d), c.LV_STATE_PRESSED);
    c.lv_obj_set_style_text_color(obj, c.lv_color_hex(white), 0);
    const label = c.lv_label_create(obj).?;
    c.lv_label_set_text(label, title.ptr);
    c.lv_obj_center(label);
    if (nActions == actions.len) @panic("VID action capacity");
    const a = &actions[nActions];
    nActions += 1;
    a.* = .{ .obj = obj, .index = i, .run = call };
    _ = c.lv_obj_add_event_cb(obj, clicked, c.LV_EVENT_CLICKED, a);
    return obj;
}
fn invoke(comptime f: anytype) void {
    message("");
    const result_type = @typeInfo(@TypeOf(f)).@"fn".return_type.?;
    if (@typeInfo(result_type) == .error_union) f() catch |err| message(@errorName(err)) else f();
}
fn handler(comptime f: anytype) *const fn (usize) void {
    return struct {
        fn call(_: usize) void {
            invoke(f);
        }
    }.call;
}
pub fn buttons(comptime actions_map: anytype) void {
    const fields = std.meta.fields(@TypeOf(actions_map));
    const w = (width + 10) / fields.len - 10;
    inline for (fields, 0..) |f, i| {
        _ = control(f.name, left + i * (w + 10), w, if (i == 0) blue else muted, i, handler(@field(actions_map, f.name)));
    }
    y += 46;
}
// An entry owns the draft and clears it only after a successful submission.
pub fn entry(placeholder: [:0]const u8, caption: [:0]const u8, comptime accept: fn ([]const u8) anyerror!void) void {
    const Entry = struct {
        var draft = state("");
        fn send() !void {
            try accept(read(&draft));
            set(&draft, "");
        }
        fn run() void {
            invoke(send);
        }
    };
    const obj = vid.fieldAt(&Entry.draft, left, y, width - 122, 64);
    c.lv_textarea_set_placeholder_text(obj, placeholder.ptr);
    c.lv_obj_set_style_text_color(obj, c.lv_color_hex(muted), c.LV_PART_TEXTAREA_PLACEHOLDER);
    _ = control(caption, left + width - 110, 110, blue, 0, handler(Entry.send));
    submit = Entry.run;
    y += 44;
}

// Display an enum as a segmented choice, with a separate trailing action.
pub fn choices(selection: anytype, caption: [:0]const u8, comptime action: anytype) void {
    const tags = comptime std.meta.tags(@TypeOf(selection.peek()));
    const group = struct {
        var options: [tags.len]Obj = undefined;
        var selected: @TypeOf(selection) = undefined;
        fn paint() void {
            const active = selected.get();
            for (tags, options) |tag, obj| vid.surface(obj, if (active == tag) blue else muted);
        }
        fn pick(i: usize) void {
            selected.set(tags[i]);
        }
    };
    group.selected = selection;
    const w = (width - 150) / tags.len - 8;
    inline for (tags, 0..) |tag, i| group.options[i] = control(@tagName(tag), left + i * (w + 8), w, muted, i, group.pick);
    _ = control(caption, left + width - 150, 150, muted, 0, handler(action));
    react(group.paint);
    y += 46;
}
pub fn retryOn(failed: *rx.Signal(bool), comptime retry: anytype) void {
    const Retry = struct {
        var obj: Obj = undefined;
        var link: vid.Binding(bool) = undefined;
        fn apply(_: *vid.Binding(bool), visible: bool) void {
            if (visible) c.lv_obj_remove_flag(obj, c.LV_OBJ_FLAG_HIDDEN) else c.lv_obj_add_flag(obj, c.LV_OBJ_FLAG_HIDDEN);
        }
    };
    Retry.obj = control("Retry save", left + width - 120, 120, 0x9b3c50, 0, handler(retry));
    Retry.link = .{ .signal = failed, .apply = Retry.apply };
    mount(&Retry.link);
}
pub fn enter() void {
    if (submit) |run| run() else vid.nextInput(false);
}
pub fn click(index: usize) void {
    _ = c.lv_obj_send_event(actions[index].obj, c.LV_EVENT_CLICKED, null);
}
pub fn typeText(s: []const u8) void {
    rx.beginBatch();
    defer rx.endBatch();
    for (s) |ch| if (ch >= 32 and ch < 127) {
        c.lv_textarea_add_char(vid.editor(), ch);
    };
}
pub fn expect(index: usize, want: []const u8) !void {
    const got = vid.valueAt(index);
    if (!std.mem.eql(u8, got, want)) {
        std.debug.print("Expected '{s}', got '{s}'\n", .{ want, got });
        return error.WrongValue;
    }
}
const Slider = struct {
    obj: Obj,
    binding: vid.Binding(u8),
    fn apply(binding: *vid.Binding(u8), value: u8) void {
        const self: *Slider = @fieldParentPtr("binding", binding);
        c.lv_slider_set_value(self.obj, value, false);
    }
};
var sliders: [8]Slider = undefined;
var nSliders: usize = 0;
pub fn sliderValue(index: usize) i32 {
    return c.lv_slider_get_value(sliders[index].obj);
}
// Two-way: dragging writes the signal, and writing the signal moves the knob.
pub fn slider(title: [:0]const u8, channel: *rx.Signal(u8)) void {
    _ = vid.label(title, left, y, 120);
    const obj = c.lv_slider_create(c.lv_screen_active()).?;
    vid.place(obj, left + 150, y + 4, width - 168, 10);
    vid.surface(obj, 0xdbe4f2);
    c.lv_obj_set_style_bg_opa(obj, 255, c.LV_PART_INDICATOR);
    c.lv_obj_set_style_bg_color(obj, c.lv_color_hex(blue), c.LV_PART_INDICATOR);
    c.lv_obj_set_style_bg_color(obj, c.lv_color_hex(ink), c.LV_PART_KNOB);
    c.lv_obj_set_style_bg_opa(obj, 255, c.LV_PART_KNOB);
    c.lv_obj_set_style_pad_all(obj, 5, c.LV_PART_KNOB);
    c.lv_slider_set_range(obj, 0, 255);
    if (nSliders == sliders.len) @panic("VID slider capacity");
    const widget = &sliders[nSliders];
    nSliders += 1;
    widget.* = .{ .obj = obj, .binding = .{ .signal = channel, .apply = Slider.apply } };
    mount(&widget.binding);
    _ = c.lv_obj_add_event_cb(obj, struct {
        fn move(e: ?*c.lv_event_t) callconv(.c) void {
            const s: *rx.Signal(u8) = @ptrCast(@alignCast(c.lv_event_get_user_data(e).?));
            s.set(@intCast(c.lv_slider_get_value(@ptrCast(@alignCast(c.lv_event_get_target(e))))));
        }
    }.move, c.LV_EVENT_VALUE_CHANGED, channel);
    y += 46;
}
pub fn swatch(comptime color: fn () u32) void {
    const Box = struct {
        var obj: Obj = undefined;
        fn paint() void {
            vid.surface(obj, color());
        }
    };
    Box.obj = c.lv_obj_create(c.lv_screen_active()).?;
    vid.place(Box.obj, left, y, width, 120);
    react(Box.paint);
    y += 138;
}

// One row per slot of a Paged view. `title` and `done` name fields of the item.
pub fn checklist(comptime view: type, comptime title: anytype, comptime done: anytype) void {
    const Widget = struct {
        box: Obj,
        title: Obj,
        remove: Obj,
        binding: vid.Binding(Row),
        var widgets: [view.rows.len]@This() = undefined;

        fn apply(binding: *vid.Binding(Row), row: Row) void {
            const self: *@This() = @fieldParentPtr("binding", binding);
            const item = view.source.get(row.id);
            for ([_]Obj{ self.box, self.title, self.remove }) |obj| {
                if (item == null) c.lv_obj_add_flag(obj, c.LV_OBJ_FLAG_HIDDEN) else c.lv_obj_remove_flag(obj, c.LV_OBJ_FLAG_HIDDEN);
            }
            const shown = item orelse return;
            const checked = @field(shown, @tagName(done));
            c.lv_label_set_text(self.title, &Text.from(@field(shown, @tagName(title))).buf);
            c.lv_label_set_text(c.lv_obj_get_child(self.box, 0), if (checked) "x" else "");
            vid.surface(self.box, if (checked) blue else 0xd8e3f5);
            c.lv_obj_set_style_text_color(self.title, c.lv_color_hex(if (checked) muted else ink), 0);
        }
        fn toggle(i: usize) void {
            view.source.toggle(view.rows[i].peek().id, done);
        }
        fn delete(i: usize) void {
            view.source.remove(view.rows[i].peek().id);
        }
    };
    react(view.refresh);
    for (&view.rows, &Widget.widgets, 0..) |*row, *widget, i| {
        widget.* = .{
            .box = control("", left, 30, blue, i, Widget.toggle),
            .title = vid.label("", left + 42, y + 6, width - 145),
            .remove = control("Delete", left + width - 85, 85, 0x9b3c50, i, Widget.delete),
            .binding = .{ .signal = row, .apply = Widget.apply },
        };
        c.lv_obj_set_height(widget.title, 34);
        mount(&widget.binding);
        y += 42;
    }
}
pub fn pager(comptime view: type) void {
    buttons(.{ .Previous = view.previous, .Next = view.next });
}

// Report failed saves and offer to try again.
pub fn saveStatus(comptime list: anytype) void {
    const Status = struct {
        fn report() void {
            message(if (list.failed.get()) "Unsaved changes. Retry before closing." else "");
        }
        fn retry() void {
            list.retry();
        }
    };
    retryOn(&list.failed, Status.retry);
    react(Status.report);
}
// Load a collection from this app's data directory and save its changes there.
pub fn open(list: anytype) !void {
    const path = try dataPath("");
    defer std.heap.c_allocator.free(path);
    try list.open(path);
}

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

pub fn cString(s: *State) [*:0]const u8 {
    const n = read(s).len;
    return s.value.buf[0..n :0].ptr;
}
