#import <Cocoa/Cocoa.h>

// Presentation only: the controller supplies the result and the animation clock.
// These views never generate outcomes, change balances, or schedule timers.
@interface CasinoReelView : NSView
// The controller enables this only for reels in a settled profitable result.
@property(nonatomic) BOOL winning;
- (void)showSymbol:(NSInteger)symbol;
- (void)beginSpinToSymbol:(NSInteger)symbol;
- (void)setSpinProgress:(CGFloat)progress;
@end

@interface CasinoCardView : NSView
- (void)showRank:(NSInteger)rank suit:(NSInteger)suit faceDown:(BOOL)faceDown;
// 0 = card back, 0.5 = edge-on, 1 = card face.
- (void)setRevealProgress:(CGFloat)progress;
@end
