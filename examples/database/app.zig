const ui = @import("forms.zig");
const db = @import("db.zig");
const Table = @import("table.zig").Table;

pub const title = "Coffee shop database";
pub const size = .{ .width = 760, .height = 620 };
pub const init = db.open;
pub const deinit = db.close;

const Tab = enum { Overview, Customers, Products, Orders };
pub var tab = ui.signal(Tab, .Overview);

pub fn view() void {
    ui.tabs(&tab, .{
        .Overview = Overview{},
        .Customers = Table{ .name = "customers" },
        .Products = Table{ .name = "products" },
        .Orders = Table{ .name = "orders" },
    });
}

const Overview = struct {
    pub fn view(_: *Overview) void {
        ui.hint("Sample data in an in-memory SQLite database. Open a table to browse it.");
        ui.grid(3, .{ .gap = 12 });
        defer ui.end();
        ui.add(Card{ .table = "customers", .about = "People with an account", .tab = .Customers });
        ui.add(Card{ .table = "products", .about = "Beans, brewers and gear", .tab = .Products });
        ui.add(Card{ .table = "orders", .about = "Purchases this year", .tab = .Orders });
    }
};

const Card = struct {
    table: []const u8,
    about: []const u8,
    tab: Tab,

    pub fn view(self: *Card) !void {
        const rows = try db.count(self.table);
        ui.group(self.about, .{});
        defer ui.end();
        ui.heading(ui.fmt("{d} {s}", .{ rows, self.table }).slice());
        ui.button("Open", ui.bind(self, open));
    }
    fn open(self: *Card) void {
        tab.set(self.tab);
    }
};
