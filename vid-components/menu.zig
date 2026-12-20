// The macOS menu bar. Declare menus in the app's `menu` function, which runs
// once. Actions run on the event loop like any button's.
const layout = @import("layout.zig");
const vid = @import("vid.zig");
const rx = @import("signals.zig");

extern fn vid_menu_begin(title: [*:0]const u8) void;
extern fn vid_menu_item(title: [*:0]const u8, key: [*:0]const u8, tag: c_int) void;
extern fn vid_menu_line() void;
extern fn vid_menu_settings(tag: c_int) void;
extern fn vid_menu_check(tag: c_int, on: bool) void;
extern fn vid_menu_checked(title: [*:0]const u8) bool;
extern fn vid_menu_perform(title: [*:0]const u8) bool;
extern fn vid_menu_remove_unused() void;
pub const perform = vid_menu_perform;
pub const isChecked = vid_menu_checked;
pub const finish = vid_menu_remove_unused;

const Action = struct { target: *anyopaque, run: *const fn (*anyopaque) void };
var actions: [64]Action = undefined;
var count: usize = 0;

// Later items go in this menu. A name that exists, such as Window, is extended.
pub fn menu(title: [:0]const u8) void {
    vid_menu_begin(title);
}
// `key` is used with Command. A capital letter adds Shift, and "" means none.
pub fn item(title: [:0]const u8, key: [:0]const u8, action: anytype) void {
    vid_menu_item(title, key, register(action));
}
// An item with a check mark that follows a bool signal, and flips it.
pub fn toggle(title: [:0]const u8, key: [:0]const u8, on: *rx.Signal(bool)) void {
    const Toggle = struct {
        on: *rx.Signal(bool),
        tag: c_int = 0,
        fn flip(self: *@This()) void {
            self.on.set(!self.on.peek());
        }
        fn mark(self: *@This()) void {
            vid_menu_check(self.tag, self.on.get());
        }
    };
    const self = layout.keep(Toggle{ .on = on });
    self.tag = register(layout.bind(self, Toggle.flip));
    vid_menu_item(title, key, self.tag);
    layout.react(layout.bind(self, Toggle.mark));
}
pub fn line() void {
    vid_menu_line();
}
// Wire up Settings in the application menu, where macOS users look for it.
pub fn settings(action: anytype) void {
    vid_menu_settings(register(action));
}

fn register(action: anytype) c_int {
    const Held = struct {
        f: layout.Held(@TypeOf(action)),
        fn run(target: *anyopaque) void {
            const self: *@This() = @ptrCast(@alignCast(target));
            layout.message("");
            layout.attempt(self.f);
        }
    };
    if (count == actions.len) @panic("Too many menu items");
    actions[count] = .{ .target = layout.keep(Held{ .f = layout.hold(action) }), .run = Held.run };
    count += 1;
    return @intCast(count); // Zero is AppKit's default tag.
}
pub fn run(tag: i32) void {
    if (tag < 1 or tag > count) return;
    const action = actions[@intCast(tag - 1)];
    action.run(action.target);
}
