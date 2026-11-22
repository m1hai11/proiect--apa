#import <Cocoa/Cocoa.h>

// Presentation-only slot handle. Click or drag down and release to send the
// ordinary NSButton action once; the controller owns the actual game/spin.
@interface CasinoSlotLever : NSButton
@property(nonatomic) BOOL spinning;
// 0 = upright, 1 = fully pulled. Driven by the controller's animation clock.
- (void)setPullProgress:(CGFloat)progress;
@end
