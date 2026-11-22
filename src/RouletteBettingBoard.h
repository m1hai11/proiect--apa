#import <Cocoa/Cocoa.h>

// A single-bet layout. Selection is presentation state only: the controller
// decides when a round is played and supplies the winning number afterwards.
@interface CasinoRouletteBettingBoard : NSView
@property(nonatomic, weak) id target;
@property(nonatomic) SEL action;
@property(nonatomic, readonly) NSInteger selectedKind;
@property(nonatomic, readonly) NSInteger selectedNumber;
// Whole virtual credits, supplied by the controller. Zero hides an invalid stake.
@property(nonatomic) NSInteger wagerCredits;
- (void)selectBetKind:(NSInteger)kind number:(NSInteger)number;
- (void)showWinningNumber:(NSInteger)number;
@end
