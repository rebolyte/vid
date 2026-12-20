# Motion

Animation in VID is a number that glides. `ui.ease` moves a signal towards a target, and anything that reads the signal follows.

```zig
const ui = @import("forms.zig");
pub const title = "Night light";
var on = ui.signal(bool, false);
var glow = ui.signal(f32, 0);

pub fn view() void {
    ui.ease(&glow, target, 300);
    ui.button("Switch", flip);
    ui.text(percent);
}
fn target() f32 {
    return if (on.get()) 100 else 0;
}
fn flip() void {
    on.set(!on.peek());
}
fn percent() ui.Text {
    return ui.fmt("{d:.0}%", .{glow.get()});
}
```

The target is a constant or a [live function](reactivity.md#live-functions). The glide starts from the signal's current value, slows down as it arrives, and takes the given number of milliseconds. If the target changes midway, it turns around from where it is.

To animate something when it appears, give it a signal that starts at 0 and the constant target 1.

Colors that change with hover, focus or selection don't need this. Set [`fade`](themes.md#properties) in the theme.

## Move and fade

`ui.pose` shifts and fades the open container, with everything in it:

```zig
ui.column(.{});
defer ui.end();
ui.ease(&shown, 1, 300);
ui.pose(risen);

fn risen() ui.Pose {
    return .{ .y = 12 * (1 - shown.get()), .opacity = shown.get() };
}
```

`x` and `y` are pixels from its normal place, and the layout around it stays put. At zero opacity the container is gone: it takes no space and can't be clicked. That lets the same function bring a dialog in and take it away.

## Float over other elements

`ui.float` opens a container that sits on top of its siblings, a number of pixels from an edge of the open container:

```zig
ui.float(.bottom_right, 20, .{ .width = 340, .style = .card });
defer ui.end();
ui.text("Saved.");
```

Places are `.center`, `.top`, `.bottom`, `.left`, `.right` and the four corners, such as `.top_left`. `.fill` covers the whole container and keeps clicks from what is below, as a dialog's backdrop should. Later siblings are drawn on top, so declare messages and dialogs last.

## Draw it yourself

A component with a `paint` method draws itself. It is drawn again when a signal it read changes, so easing that signal animates it.

```zig
const ui = @import("forms.zig");
pub const title = "Switches";
var wifi = ui.signal(bool, true);

pub fn view() void {
    ui.add(Switch{ .caption = "Wi-Fi", .on = &wifi });
}
const Switch = struct {
    caption: []const u8,
    on: *ui.Signal(bool),
    slide: ui.Signal(f32) = ui.signal(f32, 0),

    pub fn view(self: *Switch) void {
        ui.ease(&self.slide, ui.bind(self, target), 180);
        ui.paintButton(self.caption, self, .{ .width = 36, .height = 20 }, ui.bind(self, flip));
    }
    pub fn paint(self: *Switch, draw: *ui.Draw) void {
        const x: i32 = @intFromFloat(16 * self.slide.get());
        draw.box(0, 0, 36, 20, .{ .background = ui.colors.track, .radius = 10 });
        draw.box(2 + x, 2, 16, 16, .{ .background = ui.colors.accent, .radius = 8 });
    }
    fn target(self: *Switch) f32 {
        return if (self.on.get()) 1 else 0;
    }
    fn flip(self: *Switch) void {
        self.on.set(!self.on.peek());
    }
};
```

Use `ui.paint(self, .{ .height = 200 })` for something that isn't a button, such as a chart. Without a `width` it fills the space like an input. Painters use the same [drawing calls as themes](themes.md#paint-it-yourself). A painter must not set signals.

`draw.pointer` is the pointer's position while it is over the element, or null. A chart can use it to show the value under the pointer.

## Testing

Tests have their own clock, which only moves when told to:

```zig
try ui.press("Switch");
ui.wait(150); // Partway.
ui.wait(1000); // Arrived.
try ui.expect("100%");
```

`ui.wait` also runs the app's `tick`. Use `ui.now()` instead of the system clock for [timed work](native.md#work-that-takes-time) that tests should be able to skip.

`window.freeze("VID_SNAPSHOT_MIDWAY")` saves a screenshot partway through. Other screenshots let movement finish first.

## Cost

The app draws about 60 frames a second while something is moving, and only the parts that changed. When everything has arrived it sleeps again.

The [dashboard](../examples/shadcn/README.md) uses all of this.
