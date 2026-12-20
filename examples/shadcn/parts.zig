// The moving parts. Each eases a number towards a target, and draws or places
// itself from that number.
const std = @import("std");
const ui = @import("forms.zig");
const data = @import("data.zig");
const look = @import("look.zig");
const colors = ui.colors;

// Fade in the open container while it rises into place.
pub fn arrive(shown: *ui.Signal(f32), ms: u32) void {
    ui.ease(shown, 1, ms);
    ui.pose(ui.bind(shown, risen));
}
fn risen(shown: *ui.Signal(f32)) ui.Pose {
    return .{ .y = 12 * (1 - shown.get()), .opacity = shown.get() };
}

// A highlight that slides behind a list or row of choices to the current one.
pub const Highlight = struct {
    style: *const ui.Custom,
    selected: *const fn () f32, // Position in the list.
    step: struct { x: f32 = 0, y: f32 = 0 },
    width: i32,
    height: i32,
    at: ui.Signal(f32) = ui.signal(f32, 0),

    pub fn view(self: *Highlight) void {
        self.at.value = self.selected(); // Starts in place.
        ui.styled(self.style);
        ui.float(.top_left, 0, .{ .width = self.width, .height = self.height });
        defer ui.end();
        ui.ease(&self.at, self.selected, 220);
        ui.pose(ui.bind(self, place));
    }
    fn place(self: *Highlight) ui.Pose {
        return .{ .x = self.at.get() * self.step.x, .y = self.at.get() * self.step.y };
    }
};

pub const Switch = struct {
    caption: []const u8,
    on: *ui.Signal(bool),
    flip: ?*const fn () void = null, // Otherwise just changes the signal.
    slide: ui.Signal(f32) = ui.signal(f32, 0),

    pub fn view(self: *Switch) void {
        self.slide.value = self.target();
        ui.ease(&self.slide, ui.bind(self, target), 180);
        ui.paintButton(self.caption, self, .{ .width = 36, .height = 20 }, ui.bind(self, pressed));
    }
    fn target(self: *Switch) f32 {
        return if (self.on.get()) 1 else 0;
    }
    fn pressed(self: *Switch) void {
        if (self.flip) |flip| flip() else self.on.set(!self.on.peek());
    }
    pub fn paint(self: *Switch, draw: *ui.Draw) void {
        const slide = self.slide.get();
        draw.box(0, 0, 36, 20, .{ .background = colors.track, .radius = 10 });
        draw.box(0, 0, 36, 20, .{ .background = colors.accent, .background_opacity = @intFromFloat(255 * slide), .radius = 10 });
        draw.box(2 + @as(i32, @intFromFloat(@round(16 * slide))), 2, 16, 16, .{ .background = colors.window, .radius = 8, .shadow = .{ .opacity = 40, .blur = 3, .y = 1 } });
    }
};

pub const Avatar = struct {
    initials: [:0]const u8,
    pub fn view(self: *Avatar) void {
        ui.paint(self, .{ .width = 36, .height = 36 });
    }
    pub fn paint(self: *Avatar, draw: *ui.Draw) void {
        const face = ui.Look{ .font = look.semibold, .size = 12, .color = colors.muted };
        draw.box(0, 0, 36, 36, .{ .background = colors.soft, .radius = 18 });
        draw.text(@divTrunc(36 - draw.textWidth(self.initials, face), 2), 10, self.initials, face);
    }
};

// A number that counts up or down to its value.
pub const Stat = struct {
    title: [:0]const u8,
    icon: [:0]const u8,
    value: *const fn () f32,
    unit: []const u8 = "",
    growth: ?usize = null,
    shown: ui.Signal(f32) = ui.signal(f32, 0),

    pub fn view(self: *Stat) void {
        ui.column(.{ .style = .card, .gap = 6 });
        defer ui.end();
        ui.ease(&self.shown, self.value, 700);
        {
            ui.row(.{ .pack = .between });
            defer ui.end();
            ui.hint(self.title);
            ui.hint(self.icon);
        }
        ui.styled(&look.big);
        ui.heading(ui.bind(self, amount));
        ui.hint(ui.bind(self, note));
    }
    fn amount(self: *Stat) ui.Text {
        var buf: [24]u8 = undefined;
        return ui.fmt("{s}{s}", .{ self.unit, data.grouped(self.shown.get(), &buf) });
    }
    fn note(self: *Stat) ui.Text {
        if (data.cleared.get()) return ui.fmt("No data", .{});
        const n = self.growth orelse return ui.fmt("Right now", .{});
        return ui.fmt("{s} {s}", .{ data.period().growth[n], data.period().before });
    }
};

// Bars that grow from the axis, then glide between periods.
pub const Chart = struct {
    const Bar = struct {
        n: usize = 0,
        height: ui.Signal(f32) = ui.signal(f32, 0), // A share of the axis.
        fn target(self: *Bar) f32 {
            return data.bucket(self.n) / data.period().top;
        }
    };
    bars: [12]Bar = .{Bar{}} ** 12,

    pub fn view(self: *Chart) void {
        // Later bars take a little longer, so they move as a wave.
        for (&self.bars, 0..) |*bar, n| {
            bar.n = n;
            ui.ease(&bar.height, ui.bind(bar, Bar.target), @intCast(350 + 40 * n));
        }
        ui.paint(self, .{ .height = 276 });
    }
    pub fn paint(self: *Chart, draw: *ui.Draw) void {
        const small = ui.Look{ .size = 12, .color = colors.muted };
        const period = data.period();
        const left = 40;
        const top = 8;
        const base = draw.height - 26;
        const tall: f32 = @floatFromInt(base - top);
        var buf: [32]u8 = undefined;
        for (0..5) |i| {
            const part = @as(f32, @floatFromInt(i)) / 4;
            const y = base - @as(i32, @intFromFloat(tall * part));
            draw.fill(left, y, draw.width - left, 1, colors.line);
            const words = std.fmt.bufPrintZ(&buf, "${d}{s}", .{ period.top * part / 1000, if (i != 0) "k" else "" }) catch unreachable;
            draw.text(left - 8 - draw.textWidth(words, small), y - 8, words, small);
        }
        const slot = @divTrunc(draw.width - left, 12);
        const wide = @min(28, slot - 8);
        const over: ?usize = if (draw.pointer) |at| if (at.x < left) null else @min(11, @as(usize, @intCast(@divTrunc(at.x - left, slot)))) else null;
        for (&self.bars, period.labels, 0..) |*bar, label, n| {
            const x = left + slot * @as(i32, @intCast(n));
            const h: i32 = @intFromFloat(@round(bar.height.get() * tall));
            if (over == n) draw.box(x, top, slot, base - top, .{ .background = colors.soft, .radius = 4 });
            const in = x + @divTrunc(slot - wide, 2);
            draw.box(in, base - h, wide, h, .{ .background = colors.accent, .radius = 4 });
            draw.fill(in, base - @min(h, 4), wide, @min(h, 4), colors.accent); // Square feet.
            draw.text(x + @divTrunc(slot - draw.textWidth(label, small), 2), base + 8, label, small);
        }
        if (over) |n| self.tip(draw, n, left + slot * @as(i32, @intCast(n)) + @divTrunc(slot, 2));
    }
    fn tip(_: *Chart, draw: *ui.Draw, n: usize, middle: i32) void {
        var buf: [32]u8 = undefined;
        var digits: [24]u8 = undefined;
        const words = std.fmt.bufPrintZ(&buf, "${s}", .{data.grouped(data.bucket(n), &digits)}) catch unreachable;
        const name = ui.Look{ .size = 12, .color = colors.muted };
        const bold = ui.Look{ .font = look.semibold, .size = 14, .color = colors.ink };
        const wide = 24 + @max(draw.textWidth(words, bold), draw.textWidth(data.period().labels[n], name));
        const x = std.math.clamp(middle - @divTrunc(wide, 2), 0, draw.width - wide);
        draw.box(x, 12, wide, 52, .{ .background = colors.surface, .radius = 6, .border = .{ .color = colors.line }, .shadow = .{ .opacity = 40, .blur = 10, .y = 3 } });
        draw.text(x + 12, 19, data.period().labels[n], name);
        draw.text(x + 12, 36, words, bold);
    }
};

// A message that slides in at the bottom right, and leaves by itself.
pub const toast = struct {
    var wanted = ui.signal(bool, false);
    var shown = ui.signal(f32, 0);
    var title = ui.state("");
    var detail = ui.state("");
    var undoable = ui.signal(bool, false);
    var undo: ?*const fn () void = null;
    var until: u32 = 0;

    pub fn show(words: []const u8, more: []const u8, undo_: ?*const fn () void) void {
        ui.set(&title, words);
        ui.set(&detail, more);
        undo = undo_;
        undoable.set(undo_ != null);
        until = ui.now() +% 4000;
        wanted.set(true);
    }
    pub fn tick() void {
        if (wanted.peek() and ui.now() -% until < 1 << 31) wanted.set(false);
    }
    pub fn waiting() bool {
        return wanted.peek();
    }
    pub fn view() void {
        ui.styled(&look.raised);
        ui.float(.bottom_right, 20, .{ .width = 340, .pad = 16 });
        defer ui.end();
        ui.ease(&shown, target, 260);
        ui.pose(place);
        ui.row(.{ .gap = 12 });
        defer ui.end();
        ui.text(look.icon.check);
        {
            ui.column(.{ .gap = 2 });
            defer ui.end();
            ui.styled(&look.title);
            ui.heading(&title);
            ui.hint(&detail);
        }
        ui.row(.{ .width = 76, .visible = &undoable });
        defer ui.end();
        ui.styled(&look.outline);
        ui.button("Undo", undoPressed);
    }
    fn target() f32 {
        return if (wanted.get()) 1 else 0;
    }
    fn place() ui.Pose {
        return .{ .y = 24 * (1 - shown.get()), .opacity = shown.get() };
    }
    fn undoPressed() void {
        wanted.set(false);
        if (undo) |run| run();
    }
};

// A question over a dimmed window.
pub const Dialog = struct {
    open: *ui.Signal(bool),
    question: [:0]const u8,
    detail: [:0]const u8,
    yes: [:0]const u8,
    action: *const fn () void,
    shown: ui.Signal(f32) = ui.signal(f32, 0),

    pub fn view(self: *Dialog) void {
        ui.styled(&look.scrim);
        ui.float(.fill, 0, .{ .pack = .center, .place = .center });
        defer ui.end();
        ui.ease(&self.shown, ui.bind(self, target), 180);
        ui.pose(ui.bind(self, dim));
        ui.styled(&look.raised);
        ui.column(.{ .width = 420, .pad = 24 });
        defer ui.end();
        ui.pose(ui.bind(self, rise));
        ui.styled(&look.title);
        ui.heading(self.question);
        ui.hint(self.detail);
        ui.row(.{ .height = 8 });
        ui.end();
        ui.row(.{ .pack = .end });
        defer ui.end();
        ui.styled(&look.outline);
        ui.button("Cancel", ui.bind(self, close));
        ui.danger(self.yes, ui.bind(self, accept));
    }
    fn target(self: *Dialog) f32 {
        return if (self.open.get()) 1 else 0;
    }
    fn dim(self: *Dialog) ui.Pose {
        return .{ .opacity = self.shown.get() };
    }
    fn rise(self: *Dialog) ui.Pose {
        return .{ .y = 16 * (1 - self.shown.get()) };
    }
    fn close(self: *Dialog) void {
        self.open.set(false);
    }
    fn accept(self: *Dialog) void {
        self.open.set(false);
        self.action();
    }
};
