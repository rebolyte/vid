const ui = @import("forms.zig");
const std = @import("std");
pub const title = "HTTP preview";
pub var url = ui.state("https://example.com/");
var response = ui.state("");
pub var loading = false;
extern fn http_open(url: [*:0]const u8) c_int;
extern fn http_poll() c_int;
extern fn http_preview() [*:0]const u8;
extern fn http_close() void;
pub const deinit = http_close;

pub fn view() void {
    ui.hint("GET a URL and preview the first 220 bytes as plain text.");
    ui.field("URL", &url);
    ui.buttons(.{ .Fetch = fetch, .Cancel = cancel });
    ui.panel(&response);
}
fn fetch() !void {
    loading = http_open(ui.cString(&url)) != 0;
    if (!loading) return error.RequestFailed;
    ui.set(&response, "Loading...");
}
fn cancel() void {
    if (!loading) return;
    http_close();
    loading = false;
    ui.set(&response, "Cancelled");
}
pub fn tick() void {
    if (!loading) return;
    const status = http_poll();
    if (status == 0) return;
    defer http_close();
    loading = false;
    if (status < 0) return ui.set(&response, "Request failed or exceeded 1 MiB");
    response.set(ui.fmt("HTTP {d}\n{s}", .{ status, std.mem.span(http_preview()) }));
}
pub fn running() bool {
    return loading;
}
