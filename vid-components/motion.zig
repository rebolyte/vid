// Time and movement. Animations run only while something is moving, so an idle
// window still sleeps.
const std = @import("std");
const vid = @import("vid.zig");
const layout = @import("layout.zig");
const rx = layout.rx;
const c = vid.c;

extern fn vid_animate(target: *anyopaque, step: *const fn (?*anyopaque, i32) callconv(.c) void, steps: i32, ms: u32) void;

// --- The clock

// Tests stand still and skip ahead, so they see the same frames every time.
var still = false;
var skipped: u32 = 0;
pub fn start(testing: bool) void {
    still = testing;
    c.lv_tick_set_cb(now);
}
// Milliseconds on the clock animations use.
pub fn now() callconv(.c) u32 {
    return (if (still) 0 else c.SDL_GetTicks()) +% skipped;
}
pub fn skip(ms: u32) void {
    skipped +%= ms;
    rx.beginBatch(); // Values that move together redraw together.
    defer rx.endBatch();
    c.lv_anim_refr_now();
}
pub fn moving() bool {
    return c.lv_anim_count_running() != 0;
}
// Jump to the end of everything that is moving.
pub fn finish() void {
    while (moving()) skip(1000);
}

// --- Easing

// Glide a number towards a target, which is a constant or a live function. It
// starts from the signal's current value, also when the target moves midway.
pub fn ease(shown: *rx.Signal(f32), target: anytype, ms: u32) void {
    const live = comptime layout.callable(@TypeOf(target));
    const Ease = struct {
        const Self = @This();
        const steps = 4096;
        shown: *rx.Signal(f32),
        target: if (live) layout.Held(@TypeOf(target)) else f32,
        ms: u32,
        from: f32 = 0,
        to: ?f32 = null,

        fn aim(self: *Self) void {
            const to: f32 = if (live) layout.call(self.target) else self.target;
            if (self.to == to) return;
            self.to = to;
            self.from = self.shown.peek();
            self.stop();
            if (self.from == to) return;
            vid_animate(self, step, steps, self.ms);
        }
        fn step(ptr: ?*anyopaque, at: i32) callconv(.c) void {
            const self: *Self = @ptrCast(@alignCast(ptr.?));
            const part = @as(f32, @floatFromInt(at)) / steps;
            self.shown.set(if (at == steps) self.to.? else self.from + (self.to.? - self.from) * part);
        }
        fn stop(self: *Self) void {
            _ = c.lv_anim_delete(self, step);
        }
    };
    const self = layout.keep(Ease{ .shown = shown, .target = if (live) layout.hold(target) else target, .ms = ms });
    layout.react(layout.bind(self, Ease.aim));
    layout.onDispose(self, Ease.stop);
}

// --- Moving and fading containers

pub const Pose = struct { x: f32 = 0, y: f32 = 0, opacity: f32 = 1 };
// Shift and fade the open container and everything in it, following a function
// that returns a Pose. At zero opacity it is gone, and can't be clicked.
pub fn pose(f: anytype) void {
    const Posed = struct {
        obj: layout.Obj,
        f: layout.Held(@TypeOf(f)),
        fn update(self: *@This()) void {
            const at: Pose = layout.call(self.f);
            const opacity: u8 = @intFromFloat(@round(std.math.clamp(at.opacity, 0, 1) * 255));
            layout.setHidden(self.obj, opacity == 0);
            const scale: f32 = @floatFromInt(vid.scale);
            const x: i32 = @intFromFloat(@round(at.x * scale));
            const y: i32 = @intFromFloat(@round(at.y * scale));
            if (c.lv_obj_get_style_translate_x(self.obj, 0) != x) c.lv_obj_set_style_translate_x(self.obj, x, 0);
            if (c.lv_obj_get_style_translate_y(self.obj, 0) != y) c.lv_obj_set_style_translate_y(self.obj, y, 0);
            if (c.lv_obj_get_style_opa(self.obj, 0) != opacity) c.lv_obj_set_style_opa(self.obj, opacity, 0);
        }
    };
    layout.react(layout.bind(layout.keep(Posed{ .obj = layout.parent(), .f = layout.hold(f) }), Posed.update));
}
