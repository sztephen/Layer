#include <CoreGraphics/CoreGraphics.h>

// This Core Graphics array holds raw window IDs, not NSObject pointers.
// Keep it opaque in Swift, and only ask for metadata when the list changes.
static inline CFArrayRef _Nullable LayerCopyWindows(void) CF_RETURNS_RETAINED {
    return CGWindowListCreate(kCGWindowListOptionOnScreenOnly | kCGWindowListExcludeDesktopElements,
                              kCGNullWindowID);
}
