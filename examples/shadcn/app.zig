// A sales dashboard in the style of shadcn/ui, with motion.
const std = @import("std");
const ui = @import("forms.zig");
const data = @import("data.zig");
const look = @import("look.zig");
const parts = @import("parts.zig");
const icon = look.icon;

pub const title = "Dashboard";
pub const bare = true;
pub const size = .{ .width = 1040, .height = 640 };
pub const minimum = 980;
pub const theme = look.light;

const Page = enum { Overview, Settings };
var page = ui.signal(Page, .Overview);
var dark = ui.signal(bool, false);
var asking = ui.signal(bool, false);

const Profile = struct { name: ui.Text, email: ui.Text };
var profile = ui.signal(Profile, .{ .name = ui.Text.from("Ada Lovelace"), .email = ui.Text.from("ada@example.com") });

pub fn view() void {
    {
        ui.row(.{ .grow = 1, .gap = 0, .place = .stretch });
        defer ui.end();
        sidebar();
        ui.column(.{ .grow = 1, .scroll = true, .pad = 28 });
        defer ui.end();
        ui.dynamic(content);
    }
    ui.add(parts.Dialog{
        .open = &asking,
        .question = "Delete all sales data?",
        .detail = "This clears the dashboard for everyone in your workspace. You can undo it for a few seconds.",
        .yes = "Delete",
        .action = clear,
    });
    parts.toast.view();
}
pub fn tick() void {
    parts.toast.tick();
}
pub fn running() bool {
    return parts.toast.waiting();
}
fn content() void {
    switch (page.get()) {
        .Overview => ui.add(Overview{}),
        .Settings => ui.add(Settings{}),
    }
}

// --- Sidebar

fn sidebar() void {
    ui.column(.{ .style = .side, .width = 224, .gap = 16 });
    defer ui.end();
    {
        ui.row(.{ .pad = 8 });
        defer ui.end();
        ui.styled(&look.title);
        ui.heading("Acme Inc");
    }
    {
        ui.column(.{ .gap = 4 });
        defer ui.end();
        ui.add(parts.Highlight{ .style = &look.pill, .selected = pageIndex, .step = .{ .y = 40 }, .width = 199, .height = 36 });
        ui.option(icon.overview ++ "   Overview", onOverview, openOverview);
        ui.option(icon.settings ++ "   Settings", onSettings, openSettings);
    }
    ui.column(.{ .grow = 1 });
    ui.end();
    {
        ui.row(.{ .pad = 8, .pack = .between });
        defer ui.end();
        ui.hint(icon.moon ++ "   Dark mode");
        ui.add(parts.Switch{ .caption = "Dark mode", .on = &dark, .flip = flipTheme });
    }
    ui.row(.{ .pad = 8 });
    defer ui.end();
    ui.add(parts.Avatar{ .initials = "AL" });
    ui.column(.{ .gap = 1 });
    defer ui.end();
    ui.styled(&name_style);
    ui.text(profileName);
    ui.hint(profileEmail);
}
const name_style = ui.style(.text, .{ .font = look.semibold });
fn pageIndex() f32 {
    return @floatFromInt(@intFromEnum(page.get()));
}
fn onOverview() bool {
    return page.get() == .Overview;
}
fn onSettings() bool {
    return page.get() == .Settings;
}
fn openOverview() void {
    page.set(.Overview);
}
fn openSettings() void {
    page.set(.Settings);
}
fn profileName() ui.Text {
    return profile.get().name;
}
fn profileEmail() ui.Text {
    return profile.get().email;
}
fn flipTheme() void {
    const next = !dark.peek();
    ui.useTheme(if (next) &look.dark else &look.light); // First, as it ends running animations.
    dark.set(next);
}

// --- Overview

const Overview = struct {
    shown: ui.Signal(f32) = ui.signal(f32, 0),

    pub fn view(self: *Overview) void {
        ui.column(.{ .gap = 20, .spill = true });
        defer ui.end();
        parts.arrive(&self.shown, 300);
        {
            ui.row(.{ .spill = true });
            defer ui.end();
            ui.heading("Overview");
            ui.spacer();
            periodPicker();
            ui.button(icon.copy ++ "  Copy CSV", copy);
        }
        {
            ui.grid(4, .{ .gap = 16, .spill = true });
            defer ui.end();
            ui.add(parts.Stat{ .title = "Revenue", .icon = icon.dollar, .value = data.revenue, .unit = "$", .growth = 0 });
            ui.add(parts.Stat{ .title = "Orders", .icon = icon.cart, .value = data.orders, .growth = 1 });
            ui.add(parts.Stat{ .title = "Customers", .icon = icon.users, .value = data.customers, .growth = 2 });
            ui.add(parts.Stat{ .title = "Active", .icon = icon.activity, .value = data.active });
        }
        ui.row(.{ .gap = 16, .place = .start, .spill = true });
        defer ui.end();
        {
            ui.column(.{ .style = .card, .grow = 1 });
            defer ui.end();
            cardTitle("Revenue", "Hover a bar for its value.");
            ui.add(parts.Chart{});
        }
        ui.column(.{ .style = .card, .width = 292 });
        defer ui.end();
        cardTitle("Recent sales", "The latest five orders.");
        ui.dynamic(sales);
    }
};
fn cardTitle(words: [:0]const u8, detail: [:0]const u8) void {
    ui.column(.{ .gap = 4 });
    defer ui.end();
    ui.styled(&look.title);
    ui.heading(words);
    ui.hint(detail);
}
fn periodPicker() void {
    ui.styled(&look.segments);
    ui.row(.{ .width = 264, .gap = 0, .spill = true });
    defer ui.end();
    ui.add(parts.Highlight{ .style = &look.segment, .selected = rangeIndex, .step = .{ .x = 88 }, .width = 80, .height = 28 });
    ui.pick(&data.range);
}
fn rangeIndex() f32 {
    return @floatFromInt(@intFromEnum(data.range.get()));
}
fn sales() void {
    if (data.cleared.get()) {
        ui.column(.{ .height = 276, .pack = .center, .place = .center });
        defer ui.end();
        ui.hint(icon.inbox);
        ui.hint("No sales yet");
        return;
    }
    ui.column(.{ .gap = 24, .height = 276 });
    defer ui.end();
    for (data.sales, 0..) |sale, n| ui.add(SaleRow{ .sale = sale, .n = n });
}
const SaleRow = struct {
    sale: data.Sale,
    n: usize,
    shown: ui.Signal(f32) = ui.signal(f32, 0),
    pub fn view(self: *SaleRow) void {
        ui.row(.{ .gap = 12 });
        defer ui.end();
        parts.arrive(&self.shown, @intCast(250 + 120 * self.n));
        ui.add(parts.Avatar{ .initials = self.sale.initials });
        {
            ui.column(.{ .gap = 1 });
            defer ui.end();
            ui.styled(&name_style);
            ui.text(self.sale.name);
            ui.hint(self.sale.email);
        }
        ui.styled(&name_style);
        ui.text(self.sale.amount);
    }
};
fn copy() !void {
    var buf: [1024]u8 = undefined;
    var out = std.io.fixedBufferStream(&buf);
    try out.writer().writeAll("period,revenue\n");
    for (data.period().labels, 0..) |label, n| try out.writer().print("{s},{d}\n", .{ label, data.bucket(n) });
    try out.writer().writeByte(0);
    if (ui.c.SDL_SetClipboardText(&buf) != 0) return error.ClipboardUnavailable;
    parts.toast.show("Copied", "12 rows are on the clipboard.", null);
}
fn clear() void {
    data.cleared.set(true);
    page.set(.Overview);
    parts.toast.show("Sales data deleted", "The dashboard is empty.", restore);
}
fn restore() void {
    data.cleared.set(false);
}

// --- Settings

var orders_on = ui.signal(bool, true);
var reports_on = ui.signal(bool, false);
var threshold = ui.signal(u8, 102);

const Settings = struct {
    shown: ui.Signal(f32) = ui.signal(f32, 0),
    name: ui.State = ui.state(""),
    email: ui.State = ui.state(""),

    pub fn view(self: *Settings) void {
        self.name.value = profile.peek().name;
        self.email.value = profile.peek().email;
        ui.column(.{ .gap = 20, .spill = true });
        defer ui.end();
        parts.arrive(&self.shown, 300);
        ui.heading("Settings");
        {
            ui.column(.{ .style = .card });
            defer ui.end();
            cardTitle("Profile", "Shown in the sidebar.");
            ui.row(.{ .gap = 16, .spill = true });
            defer ui.end();
            labelled("Name", &self.name);
            labelled("Email", &self.email);
        }
        {
            ui.column(.{ .style = .card });
            defer ui.end();
            cardTitle("Notifications", "Choose what you hear about.");
            toggle("New orders", "A message for every order.", &orders_on);
            toggle("Weekly report", "A summary on Monday morning.", &reports_on);
            ui.row(.{ .gap = 16, .spill = true });
            defer ui.end();
            ui.slider("Large order alert", &threshold);
            ui.styled(&right);
            ui.width(50);
            ui.text(thresholdText);
        }
        ui.row(.{ .spill = true });
        defer ui.end();
        ui.button("Save changes", ui.bind(self, save));
        ui.spacer();
        ui.danger(icon.trash ++ "  Delete sales data", ask);
    }
    fn save(self: *Settings) !void {
        if (ui.read(&self.name).len == 0) return parts.toast.show("Not saved", "Enter a name first.", null);
        profile.set(.{ .name = self.name.peek(), .email = self.email.peek() });
        parts.toast.show("Changes saved", "Your profile is up to date.", null);
    }
};
fn labelled(caption: [:0]const u8, value: *ui.State) void {
    ui.column(.{ .gap = 8, .spill = true });
    defer ui.end();
    ui.styled(&name_style);
    ui.text(caption);
    ui.input(value);
}
fn toggle(caption: [:0]const u8, detail: [:0]const u8, on: *ui.Signal(bool)) void {
    ui.row(.{});
    defer ui.end();
    {
        ui.column(.{ .gap = 2 });
        defer ui.end();
        ui.styled(&name_style);
        ui.text(caption);
        ui.hint(detail);
    }
    ui.add(parts.Switch{ .caption = caption, .on = on });
}
const right = ui.style(.text, .{ .text_align = .right });
fn thresholdText() ui.Text {
    var buf: [24]u8 = undefined;
    return ui.fmt("${s}", .{data.grouped(@as(f32, @floatFromInt(threshold.get())) * 10, &buf)});
}
fn ask() void {
    asking.set(true);
}
