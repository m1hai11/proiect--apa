#import "RouletteWheel.h"
#include <algorithm>
#include <array>
#include <cmath>

namespace {
constexpr double Pi = 3.14159265358979323846;
constexpr double Turn = 2.0 * Pi;
// Ordinea buzunarelor unei rulete europene, în sens orar.
constexpr std::array<int, 37> Wheel = {{
    0,32,15,19,4,21,2,25,17,34,6,27,13,36,11,30,8,23,10,
    5,24,16,33,1,20,14,31,9,22,18,29,7,28,12,35,3,26
}};
NSColor *Color(unsigned rgb, CGFloat alpha = 1.0) {
    return [NSColor colorWithSRGBRed:((rgb >> 16) & 255) / 255.0
                             green:((rgb >> 8) & 255) / 255.0
                              blue:(rgb & 255) / 255.0 alpha:alpha];
}
bool Red(int number) {
    constexpr std::array<int, 18> red = {{1,3,5,7,9,12,14,16,18,19,21,23,25,27,30,32,34,36}};
    return std::find(red.begin(), red.end(), number) != red.end();
}
double PositiveAngle(double angle) {
    const double normalized = std::fmod(angle, Turn);
    return normalized < 0 ? normalized + Turn : normalized;
}
NSPoint WheelPoint(NSPoint center, CGFloat radius, double angle) {
    // Un view flipped: unghiul zero indică ora 12, unghiurile pozitive sunt orare.
    return NSMakePoint(center.x + radius * std::sin(angle),
                       center.y - radius * std::cos(angle));
}
NSBezierPath *Circle(NSPoint center, CGFloat radius) {
    return [NSBezierPath bezierPathWithOvalInRect:
        NSMakeRect(center.x - radius, center.y - radius, 2 * radius, 2 * radius)];
}
void Text(NSString *text, NSPoint center, CGFloat size, NSColor *color, NSFontWeight weight) {
    NSDictionary *attributes = @{
        NSFontAttributeName: [NSFont systemFontOfSize:size weight:weight],
        NSForegroundColorAttributeName: color
    };
    NSSize extent = [text sizeWithAttributes:attributes];
    [text drawAtPoint:NSMakePoint(center.x - extent.width / 2,
                                 center.y - extent.height / 2) withAttributes:attributes];
}
}

@implementation CasinoRouletteWheel {
    NSInteger _number;
    BOOL _spinning;
    double _rotation, _rotationStart, _rotationDistance;
    double _ballAngle, _ballStart, _ballDistance;
    CGFloat _progress;
}
- (instancetype)initWithFrame:(NSRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _number = -1;
        _progress = 1;
        self.wantsLayer = YES;
        self.layerContentsRedrawPolicy = NSViewLayerContentsRedrawOnSetNeedsDisplay;
        [self setAccessibilityElement:YES];
        [self setAccessibilityRole:NSAccessibilityImageRole];
        [self setAccessibilityLabel:@"Roata ruletei europene. Nicio rundă jucată."];
    }
    return self;
}
- (BOOL)isFlipped { return YES; }
- (BOOL)isOpaque { return NO; }
- (void)showNumber:(NSInteger)number {
    _number = number >= 0 && number <= 36 ? number : -1;
    _spinning = NO;
    _progress = 1;
    _ballAngle = 0;
    _rotation = 0;
    if (_number >= 0) {
        auto it = std::find(Wheel.begin(), Wheel.end(), static_cast<int>(_number));
        _rotation = PositiveAngle(-std::distance(Wheel.begin(), it) * Turn / Wheel.size());
    }
    [self setAccessibilityLabel:_number < 0 ? @"Roata ruletei europene. Nicio rundă jucată." :
        [NSString stringWithFormat:@"Roata ruletei. Rezultat: %ld.", (long)_number]];
    self.needsDisplay = YES;
}
- (void)beginSpinToNumber:(NSInteger)number {
    if (number < 0 || number > 36) return;
    _number = number;
    _spinning = YES;
    _progress = 0;
    _rotationStart = PositiveAngle(_rotation);
    auto it = std::find(Wheel.begin(), Wheel.end(), static_cast<int>(number));
    const double target = -std::distance(Wheel.begin(), it) * Turn / Wheel.size();
    // Patru ture complete, apoi exact buzunarul rezultatului sub indicator.
    _rotationDistance = 4 * Turn + PositiveAngle(target - _rotationStart);
    _ballStart = PositiveAngle(_ballAngle);
    _ballDistance = -(5 * Turn + _ballStart);
    [self setAccessibilityLabel:@"Roata și bila se rotesc. Rezultatul va fi afișat la oprire."];
    self.needsDisplay = YES;
}
- (void)setSpinProgress:(CGFloat)progress {
    if (!_spinning || !std::isfinite(progress)) return;
    _progress = std::clamp(progress, CGFloat(0), CGFloat(1));
    const double t = _progress;
    const double ease = 1 - std::pow(1 - t, 3);
    _rotation = _rotationStart + _rotationDistance * ease;
    _ballAngle = _ballStart + _ballDistance * (1 - std::pow(1 - t, 2.5));
    if (_progress >= 1) {
        _rotation = PositiveAngle(_rotation);
        _ballAngle = 0;
        _spinning = NO;
        [self setAccessibilityLabel:[NSString stringWithFormat:
            @"Roata ruletei. Rezultat: %ld.", (long)_number]];
    }
    self.needsDisplay = YES;
}
- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    const CGFloat s = std::min(self.bounds.size.width, self.bounds.size.height);
    if (s <= 0) return;
    const NSPoint center = NSMakePoint(NSMidX(self.bounds), NSMidY(self.bounds));
    const CGFloat radius = s * 0.478;

    // Brushed charcoal rails and restrained brass accents give depth without
    // changing the wheel geometry or consuming any game randomness.
    [Color(0x08090B,0.40) setFill];
    [Circle(NSMakePoint(center.x,center.y+s*0.006),radius+s*0.005) fill];
    NSBezierPath *surround=Circle(center,radius);
    [[[NSGradient alloc] initWithStartingColor:Color(0x1B1F27)
                                  endingColor:Color(0x101216)] drawInBezierPath:surround angle:60];
    NSBezierPath *outerRail=Circle(center,radius-s*0.003);
    [Color(0x9297A1) setStroke];outerRail.lineWidth=s*0.004;[outerRail stroke];
    for(int i=0;i<4;++i) {
        NSBezierPath *rail=Circle(center,s*(0.452+i*0.004));
        [Color(i%2?0x9297A1:0x08090B,0.30) setStroke];rail.lineWidth=s*0.0017;[rail stroke];
    }
    for(int i=0;i<12;++i) {
        NSPoint rivet=WheelPoint(center,s*0.466,i*Turn/12);
        [Color(0x9297A1) setFill];[Circle(rivet,s*0.0033) fill];
    }
    [Color(0x08090B) setFill];[Circle(center,s*0.449) fill];
    NSBezierPath *rim = Circle(center, s * 0.449);
    rim.lineWidth = s * 0.003; [Color(0xC9A45C,0.6) setStroke]; [rim stroke];
    NSBezierPath *track = Circle(center, s * 0.442);
    track.lineWidth = s * 0.003; [Color(0x9297A1) setStroke]; [track stroke];

    const CGFloat outer = s * 0.421, inner = s * 0.275;
    const double step = Turn / Wheel.size();
    for (std::size_t i = 0; i < Wheel.size(); ++i) {
        const double angle = _rotation + i * step;
        const double start = angle - step / 2, end = angle + step / 2;
        NSBezierPath *sector = [NSBezierPath bezierPath];
        [sector moveToPoint:WheelPoint(center, inner, start)];
        [sector lineToPoint:WheelPoint(center, outer, start)];
        for (int j = 1; j <= 8; ++j)
            [sector lineToPoint:WheelPoint(center, outer, start + (end - start) * j / 8)];
        [sector lineToPoint:WheelPoint(center, inner, end)];
        for (int j = 7; j >= 0; --j)
            [sector lineToPoint:WheelPoint(center, inner, start + (end - start) * j / 8)];
        [sector closePath];
        [Color(Wheel[i] == 0 ? 0x1E3830 : Red(Wheel[i]) ? 0x8B1E2D : 0x101216) setFill];
        [sector fill];
        sector.lineWidth = std::max(CGFloat(0.45), s * 0.0017);
        [Color(0x9297A1, 0.32) setStroke]; [sector stroke];
        // Numerele rămân orizontale și lizibile în toate pozițiile roții.
        Text([NSString stringWithFormat:@"%d", Wheel[i]], WheelPoint(center, s * 0.379, angle),
             s * 0.029, Color(0xF3F3F3), NSFontWeightSemibold);
    }

    NSBezierPath *innerRim = Circle(center, inner);
    innerRim.lineWidth = s * 0.003; [Color(0xC9A45C,0.55) setStroke]; [innerRim stroke];
    NSBezierPath *dish=Circle(center,s*0.270);
    [[[NSGradient alloc] initWithStartingColor:Color(0x15181E)
                                  endingColor:Color(0x101216)] drawInBezierPath:dish angle:90];
    for(int i=0;i<12;++i) {
        NSBezierPath *spoke=[NSBezierPath bezierPath];
        [spoke moveToPoint:WheelPoint(center,s*0.245,_rotation+i*Turn/12)];
        [spoke lineToPoint:WheelPoint(center,s*0.267,_rotation+i*Turn/12)];
        [Color(0x9297A1,0.6) setStroke];spoke.lineWidth=s*0.002;[spoke stroke];
    }
    NSBezierPath *hubRing = Circle(center, s * 0.233);
    hubRing.lineWidth = s * 0.0025; [Color(0x9297A1) setStroke]; [hubRing stroke];
    NSBezierPath *hubInner = Circle(center, s * 0.219);
    hubInner.lineWidth=s*0.0015;[Color(0x9297A1,0.35) setStroke];[hubInner stroke];

    if (_spinning) {
        Text(@"•", NSMakePoint(center.x, center.y - s * 0.018), s * 0.19,
             Color(0xC9A45C), NSFontWeightRegular);
        Text(@"ROTIRE", NSMakePoint(center.x, center.y + s * 0.107), s * 0.032,
             Color(0x9297A1), NSFontWeightSemibold);
    } else {
        Text(_number < 0 ? @"?" : [NSString stringWithFormat:@"%ld", (long)_number],
             NSMakePoint(center.x, center.y - s * 0.018), s * 0.16,
             Color(0xF3F3F3), NSFontWeightBold);
        NSString *color = _number < 0 ? @"EUROPEANĂ" : _number == 0 ? @"ZERO" : Red((int)_number) ? @"ROȘU" : @"NEGRU";
        Text(color, NSMakePoint(center.x, center.y + s * 0.107), s * 0.031,
             Color(0x9297A1), NSFontWeightSemibold);
    }

    if (_number >= 0) {
        CGFloat drop = _spinning ? std::clamp((_progress - 0.68) / 0.32, 0.0, 1.0) : 1;
        drop = drop * drop * (3 - 2 * drop);
        CGFloat ballRadius = s * (0.442 - 0.121 * drop);
        if (_spinning && _progress > 0.68)
            ballRadius += s * 0.010 * std::sin(_progress * 58) * (1 - _progress);
        NSPoint ball = WheelPoint(center, ballRadius, _ballAngle);
        [Color(0x000000, 0.30) setFill];
        [Circle(NSMakePoint(ball.x + s * 0.005, ball.y + s * 0.006), s * 0.019) fill];
        [Color(0xF3F3F3) setFill]; [Circle(ball, s * 0.017) fill];
        [Color(0xF3F3F3) setFill];
        [Circle(NSMakePoint(ball.x - s * 0.004, ball.y - s * 0.004), s * 0.007) fill];
    }

    // Indicator fix: buzunarul câștigător și bila se opresc sub vârful lui.
    NSBezierPath *pointer = [NSBezierPath bezierPath];
    [pointer moveToPoint:NSMakePoint(center.x - s * 0.022, center.y - s * 0.485)];
    [pointer lineToPoint:NSMakePoint(center.x + s * 0.022, center.y - s * 0.485)];
    [pointer lineToPoint:NSMakePoint(center.x, center.y - s * 0.437)];
    [pointer closePath]; [Color(0xC9A45C) setFill]; [pointer fill];
}
@end
