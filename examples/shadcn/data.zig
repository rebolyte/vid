// Sample sales figures for the dashboard.
const std = @import("std");
const ui = @import("forms.zig");

pub const Range = enum { Day, Quarter, Year };
pub var range = ui.signal(Range, .Year);
pub var cleared = ui.signal(bool, false);

const Period = struct {
    revenue: [12]f32,
    labels: [12][:0]const u8,
    top: f32, // Of the chart's axis.
    orders: f32,
    customers: f32,
    active: f32,
    growth: [3][]const u8,
    before: []const u8,
};
const periods = std.EnumArray(Range, Period).init(.{
    .Day = .{
        .revenue = .{ 120, 80, 60, 340, 910, 1480, 1720, 1390, 1610, 1950, 1240, 520 },
        .labels = .{ "12a", "2a", "4a", "6a", "8a", "10a", "12p", "2p", "4p", "6p", "8p", "10p" },
        .top = 2000,
        .orders = 148,
        .customers = 31,
        .active = 573,
        .growth = .{ "+4.2%", "+2.8%", "+9.1%" },
        .before = "from Friday",
    },
    .Quarter = .{
        .revenue = .{ 8200, 9100, 8700, 10400, 11900, 11200, 12800, 12100, 14300, 13600, 15200, 16900 },
        .labels = .{ "W1", "W2", "W3", "W4", "W5", "W6", "W7", "W8", "W9", "W10", "W11", "W12" },
        .top = 20000,
        .orders = 1874,
        .customers = 402,
        .active = 573,
        .growth = .{ "+12.5%", "+8.4%", "+15.3%" },
        .before = "from Q3",
    },
    .Year = .{
        .revenue = .{ 24100, 21800, 29600, 33200, 31500, 38700, 36200, 42900, 40100, 47300, 52800, 49400 },
        .labels = .{ "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" },
        .top = 60000,
        .orders = 6931,
        .customers = 1528,
        .active = 573,
        .growth = .{ "+20.1%", "+17.6%", "+24.0%" },
        .before = "from 2025",
    },
});
pub fn period() *const Period {
    return periods.getPtrConst(range.get());
}
fn kept(value: f32) f32 {
    return if (cleared.get()) 0 else value;
}
pub fn bucket(n: usize) f32 {
    return kept(period().revenue[n]);
}
pub fn revenue() f32 {
    var sum: f32 = 0;
    for (period().revenue) |value| sum += value;
    return kept(sum);
}
pub fn orders() f32 {
    return kept(period().orders);
}
pub fn customers() f32 {
    return kept(period().customers);
}
pub fn active() f32 {
    return kept(period().active);
}

pub const Sale = struct { name: [:0]const u8, email: [:0]const u8, initials: [:0]const u8, amount: [:0]const u8 };
pub const sales = [_]Sale{
    .{ .name = "Olivia Martin", .email = "olivia@example.com", .initials = "OM", .amount = "+$1,999" },
    .{ .name = "Jackson Lee", .email = "jackson@example.com", .initials = "JL", .amount = "+$39" },
    .{ .name = "Isabella Nguyen", .email = "bella@example.com", .initials = "IN", .amount = "+$299" },
    .{ .name = "William Kim", .email = "will@example.com", .initials = "WK", .amount = "+$99" },
    .{ .name = "Sofia Davis", .email = "sofia@example.com", .initials = "SD", .amount = "+$450" },
};

// 45231 as "45,231".
pub fn grouped(value: f32, buf: []u8) [:0]const u8 {
    var digits: [16]u8 = undefined;
    const plain = std.fmt.bufPrint(&digits, "{d}", .{@as(u32, @intFromFloat(@round(@max(0, value))))}) catch unreachable;
    var n: usize = 0;
    for (plain, 0..) |digit, i| {
        if (i != 0 and (plain.len - i) % 3 == 0) {
            buf[n] = ',';
            n += 1;
        }
        buf[n] = digit;
        n += 1;
    }
    buf[n] = 0;
    return buf[0..n :0];
}
