#import <Cocoa/Cocoa.h>

// Visualizare independentă de motor: rezultatul este primit, niciodată generat aici.
// Progresul este controlat de coordonatorul animațiilor din interfață.
@interface CasinoRouletteWheel : NSView
- (void)showNumber:(NSInteger)number;
- (void)beginSpinToNumber:(NSInteger)number;
- (void)setSpinProgress:(CGFloat)progress;
@end
