//
//  QualityPanel.h
//
//  Right-hand panel in the main window with the lossy/quality settings,
//  bound to the same user defaults as the Preferences window, so the
//  most-used settings are available without opening Preferences.
//

@import Cocoa;

@interface QualityPanel : NSObject

// Adds the panel to the right of the window's existing content and a
// Window menu item to show/hide it. `prefsTarget` receives showPrefs:.
+ (void)installInWindow:(NSWindow *)window prefsTarget:(id)prefsTarget;

@end
