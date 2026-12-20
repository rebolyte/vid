// Adds to the menu bar that SDL creates. Choosing an item posts an SDL event.
#import <Cocoa/Cocoa.h>
#include <stdbool.h>

extern void vid_menu_chosen(int tag);

@interface VidMenuTarget : NSObject
- (void)choose:(NSMenuItem *)item;
@end
@implementation VidMenuTarget
- (void)choose:(NSMenuItem *)item { vid_menu_chosen((int)item.tag); }
@end

static VidMenuTarget *target;
static NSMenu *current;
static NSString *text(const char *s) { return [NSString stringWithUTF8String:s]; }

static void wire(NSMenuItem *item, int tag) {
    if (!target) target = [VidMenuTarget new];
    item.target = target;
    item.action = @selector(choose:);
    item.tag = tag;
}
static NSMenuItem *search(NSMenu *menu, NSString *title, int tag) {
    for (NSMenuItem *item in menu.itemArray) {
        if (item.target == target && target && (title ? [item.title isEqualToString:title] : item.tag == tag)) return item;
        NSMenuItem *found = item.submenu ? search(item.submenu, title, tag) : nil;
        if (found) return found;
    }
    return nil;
}
void vid_menu_begin(const char *title) {
    for (NSMenuItem *item in NSApp.mainMenu.itemArray)
        if ([item.submenu.title isEqualToString:text(title)]) { current = item.submenu; return; }
    current = [[NSMenu alloc] initWithTitle:text(title)];
    NSMenuItem *holder = [[NSMenuItem alloc] initWithTitle:text(title) action:nil keyEquivalent:@""];
    holder.submenu = current;
    // Keep the app menu first, then the app's own menus, then Window and Help.
    NSInteger at = [NSApp.mainMenu indexOfItemWithSubmenu:NSApp.windowsMenu];
    if ([text(title) isEqualToString:@"Help"]) at = -1;
    [NSApp.mainMenu insertItem:holder atIndex:at < 0 ? NSApp.mainMenu.numberOfItems : at];
}
void vid_menu_item(const char *title, const char *key, int tag) {
    wire([current addItemWithTitle:text(title) action:nil keyEquivalent:text(key)], tag);
}
void vid_menu_line(void) { [current addItem:[NSMenuItem separatorItem]]; }

static NSMenuItem *settingsItem(void) {
    for (NSMenuItem *item in NSApp.mainMenu.itemArray.firstObject.submenu.itemArray)
        if ([item.keyEquivalent isEqualToString:@","]) return item;
    return nil;
}
void vid_menu_settings(int tag) {
    NSMenuItem *item = settingsItem();
    item.title = @"Settings…";
    wire(item, tag);
}
// SDL includes a Settings item that does nothing unless an app uses it.
void vid_menu_remove_unused(void) {
    NSMenuItem *item = settingsItem();
    if (item && !item.action) [item.menu removeItem:item];
}
void vid_menu_check(int tag, bool on) {
    search(NSApp.mainMenu, nil, tag).state = on ? NSControlStateValueOn : NSControlStateValueOff;
}
bool vid_menu_checked(const char *title) {
    return search(NSApp.mainMenu, text(title), 0).state == NSControlStateValueOn;
}
bool vid_menu_perform(const char *title) {
    NSMenuItem *item = search(NSApp.mainMenu, text(title), 0);
    if (!item) return false;
    [item.menu performActionForItemAtIndex:[item.menu indexOfItem:item]];
    return true;
}

// --- Used by theme.zig

// Follow the theme with title bars and the menu bar's own panels.
void vid_dark_windows(bool dark) {
    NSApp.appearance = dark ? [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua] : nil;
}
// Returns BGRA pixels that the caller keeps, or NULL if this isn't an image.
unsigned char *vid_decode_image(const void *data, size_t len, int *width, int *height) {
    NSBitmapImageRep *rep = [NSBitmapImageRep imageRepWithData:[NSData dataWithBytes:data length:len]];
    if (!rep.CGImage) return NULL;
    size_t w = CGImageGetWidth(rep.CGImage), h = CGImageGetHeight(rep.CGImage);
    unsigned char *pixels = calloc(h, w * 4);
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef context = pixels ? CGBitmapContextCreate(pixels, w, h, 8, w * 4, space,
        (CGBitmapInfo)kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little) : NULL;
    CGColorSpaceRelease(space);
    if (!context) { free(pixels); return NULL; }
    CGContextDrawImage(context, CGRectMake(0, 0, w, h), rep.CGImage);
    CGContextRelease(context);
    // LVGL wants colors that haven't been multiplied by their opacity.
    for (size_t i = 0; i < w * h * 4; i += 4)
        for (int k = 0; k < 3 && pixels[i + 3]; k++) pixels[i + k] = (pixels[i + k] * 255 + pixels[i + 3] / 2) / pixels[i + 3];
    *width = (int)w;
    *height = (int)h;
    return pixels;
}
// Pixels per point on the sharpest screen.
int vid_screen_scale(void) {
    CGFloat scale = 1;
    for (NSScreen *screen in NSScreen.screens) scale = MAX(scale, screen.backingScaleFactor);
    return scale > 1 ? 2 : 1;
}
