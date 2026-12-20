const ui = @import("forms.zig");
const app = @import("app.zig");
pub fn run() !void {
    try ui.expect("24 customers");
    try ui.expect("60 orders");
    try ui.pressNth("Open", 1); // A card inside one tab opens another.
    try ui.expect("House blend");
    if (ui.shows("24 customers")) return error.OldTabVisible;

    try ui.press("name"); // Sorting rebuilds the rows.
    try ui.expect("name (sorted)");
    try ui.expect("Colombia Huila");
    try ui.press("Next");
    try ui.expect("Page 2 of 2");
    try ui.expect("Pour-over cone");

    try ui.press("Customers"); // Separate instances keep separate state.
    try ui.expect("Page 1 of 3");
    try ui.expect("id (sorted)");
    try ui.expect("Ada Moreno");
    try ui.press("Products");
    try ui.expect("Page 2 of 2");
    try ui.expect("name (sorted)");

    for (0..50) |_| { // Rebuild repeatedly to exercise disposal.
        try ui.press("id");
        try ui.press("name");
    }
    try ui.press("Customers");
    for (0..5) |_| try ui.press("Next");
    try ui.expect("Page 3 of 3");
    try ui.expect("Yuki Sato");
}
