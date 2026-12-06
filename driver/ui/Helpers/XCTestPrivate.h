#import <XCTest/XCTest.h>
#import <Foundation/Foundation.h>

/// Calls XCUICoordinate's private press+drag with numeric velocity.
void XCPressAndDrag(XCUICoordinate *start, XCUICoordinate *end,
                    double pressDuration, double velocity, double holdDuration);

XCUIApplication * _Nullable GetActiveApplication(void);

/// Cache screen capabilities, not the currently foreground window/display.
/// Screen connection notifications invalidate the inventory.
void XCPrepareDisplays(void);
BOOL XCHasMultipleDisplays(void);
XCUIScreen * _Nonnull XCPrimaryScreen(void);

/// Owned by one observation/gesture. Never cached across commands.
@interface XCDisplayContext : NSObject
@property (nonatomic, readonly, nonnull) id windowSnapshot;
@property (nonatomic, readonly, nonnull) NSNumber *displayID;
@property (nonatomic, readonly) CGRect windowFrame;
@end

/// Reuse the supplied snapshot. Otherwise request only App -> Window metadata;
/// multiple eligible windows require a full snapshot to preserve alert priority.
XCDisplayContext * _Nullable XCResolveDisplayContext(XCUIApplication * _Nonnull app, id _Nullable snapshot,
                                                    NSError * _Nullable * _Nullable error);
XCUIScreen * _Nullable XCDisplayScreen(XCDisplayContext * _Nonnull context, NSError * _Nullable * _Nullable error);
/// Native drag anchoring resolves the window at most once per context.
XCUIElement * _Nullable XCDisplayWindow(XCDisplayContext * _Nonnull context, NSError * _Nullable * _Nullable error);
/// Same snapshot coordinate conversion used by XCUICoordinate.screenPoint, without
/// resolving another live XCUIElement/window or requesting another snapshot.
BOOL XCDisplayScreenPoint(XCDisplayContext * _Nonnull context, CGPoint point, NSInteger orientation,
                          CGPoint * _Nonnull result, NSError * _Nullable * _Nullable error);
/// Find a nonempty, visible display-backed window in an application snapshot.
id _Nullable XCDisplayWindowSnapshot(id _Nonnull raw);

/// Temporarily bound XCTest's own application-idle waits, including implicit
/// waits inside native gestures. Restores the process setting even on exception.
BOOL XCWithApplicationStateTimeout(double timeout, void (NS_NOESCAPE ^ _Nonnull block)(void), NSError * _Nullable * _Nullable error);

/// Takes a raw snapshot of an XCUIElement via `snapshotWithError:`.
id _Nullable SnapshotOfElement(XCUIElement * _Nonnull element);

/// WDA-style synthesized text input using XCSynthesizedEventRecord +
/// XCPointerEventPath(initForTextInput). Returns NO and assigns `error`
/// when the event synthesizer reports a failure.
BOOL XCFBTypeText(NSString * _Nonnull text, NSUInteger typingSpeed, NSError * _Nullable * _Nullable error);

/// WDA-style synthesized tap/long press using XCSynthesizedEventRecord +
/// XCPointerEventPath(initForTouchAtPoint:offset:) + liftUpAtOffset:.
/// Points are XCTest screen points; the record uses the target App's orientation
/// and, on multi-screen devices, its window's display ID.
BOOL XCSynthesizeTapAtPoint(CGPoint point, XCUIApplication * _Nonnull app, NSNumber * _Nullable displayID,
                            NSError * _Nullable * _Nullable error);
BOOL XCSynthesizeLongPressAtPoint(CGPoint point, double duration, XCUIApplication * _Nonnull app,
                                  NSNumber * _Nullable displayID, NSError * _Nullable * _Nullable error);
/// Build a touch record without dispatching it.
id _Nullable XCMakeTouchEventRecord(CGPoint point, double holdDuration, NSString * _Nonnull name,
                                    NSInteger interfaceOrientation, NSNumber * _Nullable displayID,
                                    NSError * _Nullable * _Nullable error);

typedef struct {
    CGPoint point;
    double offset;
} XCTouchWaypoint;

/// Build a 1..N finger synthesized touch event record without dispatching it.
/// `waypoints` concatenates all paths sequentially; `pathLengths[i]` is the
/// waypoint count for finger `i` (>= 1), and `liftOffsets[i]` is its lift-up
/// offset (>= the last waypoint offset of path `i`).
id _Nullable XCMakeMultiTouchEventRecord(const XCTouchWaypoint * _Nonnull waypoints,
                                         const NSUInteger * _Nonnull pathLengths,
                                         const double * _Nonnull liftOffsets,
                                         NSUInteger pathCount,
                                         NSString * _Nonnull name,
                                         NSInteger interfaceOrientation,
                                         NSNumber * _Nullable displayID,
                                         NSError * _Nullable * _Nullable error);

/// Synthesize 1..N concurrent finger paths in XCTest screen coordinates.
BOOL XCSynthesizeMultiTouchPaths(const XCTouchWaypoint * _Nonnull waypoints,
                                 const NSUInteger * _Nonnull pathLengths,
                                 const double * _Nonnull liftOffsets,
                                 NSUInteger pathCount,
                                 NSString * _Nonnull name,
                                 XCUIApplication * _Nonnull app,
                                 NSNumber * _Nullable displayID,
                                 NSError * _Nullable * _Nullable error);

/// Captures a screenshot through XCTest daemon `_XCT_requestScreenshot`
/// using JPEG encoding with the provided compression quality.
NSData * _Nullable XCRequestScreenshotJPEG(double compressionQuality, XCUIScreen * _Nonnull screen,
                                           NSError * _Nullable * _Nullable error);

/// Matches WDA's defaultTypingFrequency:
/// NSUserDefaults["com.apple.xctest.iOSMaximumTypingFrequency"] or 60.
NSUInteger XCDefaultTypingFrequency(void);

/// Identity compare of two snapshot-like objects via XCTest private
/// `_matchesElement:` selector. Returns NO if the selector is not available.
/// Doc §5.4.
BOOL SnapshotMatchesElement(id _Nonnull a, id _Nonnull b);

// MARK: - SafeSnapshot

/// ObjC wrapper around raw XCElementSnapshot.
/// NSString properties are [copy]'d to avoid dangling references after autorelease pool drain.
/// Caches raw snapshot on app.lastSnapshot (XCUIElement built-in retain property).
/// Reference: WDA XCUIElement+FBUtilities.m:58 — self.lastSnapshot = snapshot
@interface SafeSnapshot : NSObject

+ (instancetype _Nullable)snapshotOfApp:(XCUIApplication * _Nonnull)app;
- (instancetype _Nonnull)initWithRaw:(id _Nonnull)raw
                            appFrame:(CGRect)appFrame;

@property (nonatomic, readonly, nonnull) id raw;
@property (nonatomic, readonly, nullable) XCDisplayContext *displayContext;
@property (nonatomic, readonly, nullable) NSString *label;
@property (nonatomic, readonly, nullable) NSString *identifier;
@property (nonatomic, readonly, nullable) NSString *baseDisplayLabel;
@property (nonatomic, readonly, nullable) NSString *displayLabel;
@property (nonatomic, readonly, nullable) NSString *value;
@property (nonatomic, readonly, nullable) NSString *placeholderValue;
@property (nonatomic, readonly) NSUInteger elementType;
@property (nonatomic, readonly) CGRect appFrame;
@property (nonatomic, readonly) CGRect frame;
@property (nonatomic, readonly) CGRect visibleFrame;
@property (nonatomic, readonly) BOOL isVisible;
@property (nonatomic, readonly) BOOL isEnabled;
@property (nonatomic, readonly) BOOL isSelected;
@property (nonatomic, readonly) BOOL hasFocus;
@property (nonatomic, readonly) BOOL hasKeyboardFocus;
@property (nonatomic, readonly, nonnull) NSArray<SafeSnapshot *> *children;
/// Parent snapshot lazily wrapped from raw `parent`. Returns nil for the root.
/// Tree children borrow their parent wrapper; retain the root while navigating.
@property (nonatomic, readonly, nullable) SafeSnapshot *parent;
/// Flat list of every descendant (excluding self). Rooted traversal.
@property (nonatomic, readonly, nonnull) NSArray<SafeSnapshot *> *allDescendants;

- (void)setAutoLabelIfDisplayLabelNil:(NSString * _Nonnull)label;
- (void)setDisplayLabelAliasIfNeeded:(NSString * _Nonnull)label;

@end
