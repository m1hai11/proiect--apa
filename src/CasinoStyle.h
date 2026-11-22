#import <Cocoa/Cocoa.h>

// Reusable presentation views. These controls never change game state themselves.
@interface CasinoActionButton : NSButton
@property(nonatomic) BOOL primary;
@property(nonatomic) BOOL selectedStyle;
@end

@interface CasinoChipButton : NSButton
@property(nonatomic) NSInteger denomination;
@property(nonatomic) BOOL selectedStyle;
@end

@interface CasinoFeltView : NSView
@end

@interface CasinoResultView : NSView
@property(nonatomic, copy) NSString *headline;
@property(nonatomic, copy) NSString *detail;
// -1 = loss, 0 = neutral / returned stake, 1 = net profit.
@property(nonatomic) NSInteger outcome;
@end

// Native launcher button with decorative game artwork, never a simulated result.
@interface CasinoGameTile : NSButton
@property(nonatomic) NSInteger gameIndex; // 0 roulette, 1 blackjack, 2 slots
@property(nonatomic, copy) NSString *subtitle;
@property(nonatomic, copy) NSString *badge;
@end

@interface CasinoHeroArtwork : NSView
@end

// Short-lived, click-through feedback for an already settled net win. The
// controller supplies a positive formatted credit amount; no game state lives here.
@interface CasinoWinCelebration : NSView
- (void)startWithAmount:(NSString *)amount;
@end
