#import "CardSlotViews.h"
#import <QuartzCore/QuartzCore.h>
#include <algorithm>
#include <cmath>
#include <vector>

namespace {
NSColor *color(unsigned rgb, CGFloat alpha=1.0) {
    return [NSColor colorWithSRGBRed:((rgb>>16)&255)/255.0
                             green:((rgb>>8)&255)/255.0
                              blue:(rgb&255)/255.0 alpha:alpha];
}
CGFloat clamped(CGFloat value) {
    return std::isfinite(value) ? std::clamp(value, CGFloat(0), CGFloat(1)) : 0;
}
NSInteger wrapped(NSInteger index) { return ((index % 5) + 5) % 5; }
NSString *symbolText(NSInteger index) {
    return @[@"🍒", @"🍋", @"🔔", @"★", @"7"][wrapped(index)];
}
NSString *symbolName(NSInteger index) {
    return @[@"Cireșe", @"Lămâie", @"Clopot", @"Stea", @"7"][wrapped(index)];
}
void centeredText(NSString *text, NSPoint center, NSFont *font, NSColor *ink) {
    NSDictionary *attributes=@{NSFontAttributeName:font, NSForegroundColorAttributeName:ink};
    const NSSize size=[text sizeWithAttributes:attributes];
    [text drawAtPoint:NSMakePoint(center.x-size.width/2,center.y-size.height/2)
       withAttributes:attributes];
}
NSString *rankText(NSInteger rank) {
    if (rank==1) return @"A";
    if (rank==11) return @"J";
    if (rank==12) return @"Q";
    if (rank==13) return @"K";
    return [NSString stringWithFormat:@"%ld",(long)rank];
}
NSString *suitText(NSInteger suit) { return @[@"♠", @"♥", @"♦", @"♣"][suit]; }
NSString *suitName(NSInteger suit) { return @[@"pică", @"inimă", @"caro", @"treflă"][suit]; }
void pip(NSString *suit, NSPoint position, CGFloat size, NSColor *ink, BOOL reversed) {
    [NSGraphicsContext saveGraphicsState];
    NSAffineTransform *t=[NSAffineTransform transform];
    [t translateXBy:position.x yBy:position.y];
    if (reversed) [t rotateByDegrees:180];
    [t concat];
    centeredText(suit,NSZeroPoint,[NSFont systemFontOfSize:size weight:NSFontWeightMedium],ink);
    [NSGraphicsContext restoreGraphicsState];
}
void courtHalf(NSInteger rank, NSString *suit, NSColor *ink, CGFloat scale) {
    NSBezierPath *robe=[NSBezierPath bezierPath];
    [robe moveToPoint:NSMakePoint(-11*scale,18*scale)];
    [robe lineToPoint:NSMakePoint(-8*scale,8*scale)];
    [robe curveToPoint:NSMakePoint(8*scale,8*scale) controlPoint1:NSMakePoint(-4*scale,4*scale) controlPoint2:NSMakePoint(4*scale,4*scale)];
    [robe lineToPoint:NSMakePoint(11*scale,18*scale)];[robe closePath];
    [ink setFill];[robe fill];
    NSBezierPath *face=[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(-4.4*scale,-3*scale,8.8*scale,10*scale) xRadius:3*scale yRadius:3*scale];
    [color(0xF3F3F3) setFill];[face fill];
    NSBezierPath *crown=[NSBezierPath bezierPath];
    [crown moveToPoint:NSMakePoint(-6*scale,-3*scale)];
    [crown lineToPoint:NSMakePoint(-7*scale,-10*scale)];
    [crown lineToPoint:NSMakePoint(-3*scale,-7*scale)];
    [crown lineToPoint:NSMakePoint(0,-12*scale)];
    [crown lineToPoint:NSMakePoint(3*scale,-7*scale)];
    [crown lineToPoint:NSMakePoint(7*scale,-10*scale)];
    [crown lineToPoint:NSMakePoint(6*scale,-3*scale)];[crown closePath];
    [color(0xC9A45C) setFill];[crown fill];
    if(rank==11) {
        NSBezierPath *cap=[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(-6*scale,-9*scale,12*scale,6*scale)];
        [ink setFill];[cap fill];
    }
    pip(suit,NSMakePoint(0,13*scale),rank==12?8*scale:9*scale,color(0xF3F3F3),NO);
}
}

@implementation CasinoReelView {
    NSInteger _symbol, _target;
    CGFloat _position, _startPosition, _endPosition;
    BOOL _spinning;
    BOOL _winning;
}
- (instancetype)initWithFrame:(NSRect)frame {
    if ((self=[super initWithFrame:frame])) {
        self.wantsLayer=YES;
        self.layerContentsRedrawPolicy=NSViewLayerContentsRedrawOnSetNeedsDisplay;
        _symbol=-1;
        [self setAccessibilityElement:YES];
        [self setAccessibilityRole:NSAccessibilityImageRole];
        [self setAccessibilityLabel:@"Rolă fără rezultat"];
    }
    return self;
}
- (BOOL)isFlipped { return YES; }
- (BOOL)isOpaque { return NO; }
- (BOOL)winning { return _winning; }
- (void)setWinning:(BOOL)winning {
    _winning=winning;
    self.needsDisplay=YES;
}
- (void)showSymbol:(NSInteger)symbol {
    _symbol=(symbol>=0 && symbol<5)?symbol:-1;
    _position=_symbol>=0?_symbol:0;
    _spinning=NO;
    _winning=NO;
    [self setAccessibilityLabel:_symbol<0?@"Rolă fără rezultat":symbolName(_symbol)];
    self.needsDisplay=YES;
}
- (void)beginSpinToSymbol:(NSInteger)symbol {
    _target=std::clamp(symbol,NSInteger(0),NSInteger(4));
    _startPosition=_position;
    // Five full visual cycles followed by the exact selected symbol. This motion
    // is deterministic and does not consume the game engine's random sequence.
    const CGFloat nextCycle=std::ceil(_startPosition/5.0)*5.0;
    _endPosition=nextCycle+25+_target;
    _spinning=YES;
    _winning=NO;
    [self setAccessibilityLabel:@"Rolă în mișcare"];
    self.needsDisplay=YES;
}
- (void)setSpinProgress:(CGFloat)progress {
    if (!_spinning) return;
    const CGFloat p=clamped(progress);
    const CGFloat eased=1-std::pow(1-p,3);
    _position=_startPosition+(_endPosition-_startPosition)*eased;
    if (p>=1) {
        _position=_target;
        _symbol=_target;
        _spinning=NO;
        [self setAccessibilityLabel:symbolName(_symbol)];
    }
    self.needsDisplay=YES;
}
- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    const NSRect bounds=self.bounds;
    if (bounds.size.width<=0 || bounds.size.height<=0) return;
    const CGFloat rim=3;
    NSBezierPath *frame=[NSBezierPath bezierPathWithRoundedRect:NSInsetRect(bounds,0.7,0.7) xRadius:6 yRadius:6];
    NSGradient *metal=[[NSGradient alloc] initWithColors:@[color(0x1B1F27),color(0x101216),color(0x15181E),color(0x101216)]];
    [metal drawInBezierPath:frame angle:65];
    [color(_winning?0xC9A45C:0x9297A1,_winning?0.9:0.32) setStroke];frame.lineWidth=_winning?1.5:0.8;[frame stroke];
    const NSRect window=NSInsetRect(bounds,rim,rim);
    NSBezierPath *viewport=[NSBezierPath bezierPathWithRoundedRect:window xRadius:4 yRadius:4];
    [NSGraphicsContext saveGraphicsState];[viewport addClip];
    NSGradient *paper=[[NSGradient alloc] initWithColors:@[color(0x08090B),color(0x15181E),color(0x1B1F27),color(0x08090B)]];
    [paper drawInRect:window angle:90];
    const NSPoint center=NSMakePoint(NSMidX(bounds),NSMidY(bounds));
    const CGFloat pitch=bounds.size.height*0.92;
    const CGFloat fontSize=std::min(bounds.size.width*0.45,bounds.size.height*0.49);
    if (!_spinning) {
        NSColor *ink=color(_symbol==3?0xC9A45C:0xF3F3F3);
        centeredText(_symbol<0?@"♠":symbolText(_symbol),center,
                     [NSFont systemFontOfSize:fontSize weight:NSFontWeightHeavy],ink);
    } else {
        const NSInteger base=static_cast<NSInteger>(std::floor(_position));
        for (NSInteger i=base-2;i<=base+2;++i) {
            NSColor *ink=color(wrapped(i)==3?0xC9A45C:0xF3F3F3);
            centeredText(symbolText(i),NSMakePoint(center.x,center.y+(i-_position)*pitch),
                         [NSFont systemFontOfSize:fontSize weight:NSFontWeightHeavy],ink);
        }
    }
    NSGradient *top=[[NSGradient alloc] initWithStartingColor:color(0x08090B,0.7) endingColor:color(0x08090B,0)];
    [top drawInRect:NSMakeRect(window.origin.x,window.origin.y,window.size.width,31) angle:90];
    NSGradient *bottom=[[NSGradient alloc] initWithStartingColor:color(0x08090B,0) endingColor:color(0x08090B,0.7)];
    [bottom drawInRect:NSMakeRect(window.origin.x,NSMaxY(window)-31,window.size.width,31) angle:90];
    // The subtle payline is fixed; symbols pass behind it during a spin.
    [color(_winning?0xC9A45C:0x9297A1,_winning?0.25:0.07) setFill];
    NSRectFill(NSMakeRect(window.origin.x,NSMidY(window)-0.5,window.size.width,1));
    [NSGraphicsContext restoreGraphicsState];
    [color(0x08090B,0.8) setStroke];viewport.lineWidth=1;[viewport stroke];
    for(NSInteger side=0;side<2;++side) {
        CGFloat x=side?NSMaxX(bounds)-rim:rim;
        NSBezierPath *pointer=[NSBezierPath bezierPath];
        [pointer moveToPoint:NSMakePoint(x,center.y-4)];
        [pointer lineToPoint:NSMakePoint(x+(side?-5:5),center.y)];
        [pointer lineToPoint:NSMakePoint(x,center.y+4)];[pointer closePath];
        [color(_winning?0xC9A45C:0x9297A1) setFill];[pointer fill];
    }
    if(_winning && !_spinning) {
        NSBezierPath *glow=[NSBezierPath bezierPathWithRoundedRect:NSInsetRect(bounds,2,2) xRadius:5 yRadius:5];
        [color(0xC9A45C,0.65) setStroke];glow.lineWidth=0.8;[glow stroke];
    }
}
@end

@implementation CasinoCardView {
    NSInteger _rank, _suit;
    CGFloat _reveal;
}
- (instancetype)initWithFrame:(NSRect)frame {
    if ((self=[super initWithFrame:frame])) {
        self.wantsLayer=YES;
        self.layerContentsRedrawPolicy=NSViewLayerContentsRedrawOnSetNeedsDisplay;
        self.layer.shadowColor=color(0x000000).CGColor;
        self.layer.shadowOpacity=0.28;
        self.layer.shadowRadius=3;
        self.layer.shadowOffset=NSMakeSize(0,-2);
        _rank=1; _suit=0; _reveal=0;
        [self setAccessibilityElement:YES];
        [self setAccessibilityRole:NSAccessibilityImageRole];
        [self setAccessibilityLabel:@"Carte ascunsă"];
    }
    return self;
}
- (BOOL)isFlipped { return YES; }
- (BOOL)isOpaque { return NO; }
- (void)showRank:(NSInteger)rank suit:(NSInteger)suit faceDown:(BOOL)faceDown {
    _rank=std::clamp(rank,NSInteger(1),NSInteger(13));
    _suit=std::clamp(suit,NSInteger(0),NSInteger(3));
    [self setRevealProgress:faceDown?0:1];
}
- (void)setRevealProgress:(CGFloat)progress {
    _reveal=clamped(progress);
    [self setAccessibilityLabel:_reveal<1?@"Carte ascunsă":
         [NSString stringWithFormat:@"%@ de %@",rankText(_rank),suitName(_suit)]];
    self.needsDisplay=YES;
}
- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    NSRect bounds=self.bounds;
    if (bounds.size.width<=0 || bounds.size.height<=0) return;
    [NSGraphicsContext saveGraphicsState];
    // The apparent card width passes through zero at half-turn, so neither side
    // appears mirrored. The outer frame stays fixed for the controller's deal path.
    const CGFloat widthScale=std::max(CGFloat(0.015),CGFloat(std::fabs(std::cos(_reveal*M_PI))));
    NSAffineTransform *transform=[NSAffineTransform transform];
    [transform translateXBy:NSMidX(bounds) yBy:0];
    [transform scaleXBy:widthScale yBy:1];
    [transform translateXBy:-NSMidX(bounds) yBy:0];
    [transform concat];
    NSRect cardRect=NSInsetRect(bounds,0.7,0.7);
    const CGFloat scale=std::min(bounds.size.width/62.0,bounds.size.height/86.0);
    NSBezierPath *card=[NSBezierPath bezierPathWithRoundedRect:cardRect xRadius:4*scale yRadius:4*scale];
    const BOOL face=_reveal>=0.5;
    NSGradient *surface=[[NSGradient alloc] initWithStartingColor:color(face?0xF3F3F3:0x15181E)
                                                   endingColor:color(face?0xE6E6E6:0x08090B)];
    [surface drawInBezierPath:card angle:90];
    [color(face?0xF3F3F3:0xC9A45C,face?1:0.42) setStroke];card.lineWidth=1;[card stroke];
    [NSGraphicsContext saveGraphicsState];[card addClip];
    if (!face) {
        NSRect inset=NSInsetRect(cardRect,4.5*scale,4.5*scale);
        NSBezierPath *inside=[NSBezierPath bezierPathWithRoundedRect:inset xRadius:4*scale yRadius:4*scale];
        [color(0xC9A45C,0.45) setStroke];inside.lineWidth=0.8;[inside stroke];
        [inside addClip];
        [color(0xC9A45C,0.12) setStroke];
        const CGFloat tile=9*scale;
        for(CGFloat y=NSMinY(inset)-tile;y<NSMaxY(inset)+tile;y+=tile) {
            for(CGFloat x=NSMinX(inset)-tile;x<NSMaxX(inset)+tile;x+=tile) {
                NSBezierPath *diamond=[NSBezierPath bezierPath];
                [diamond moveToPoint:NSMakePoint(x,y-tile/2)];
                [diamond lineToPoint:NSMakePoint(x+tile/2,y)];
                [diamond lineToPoint:NSMakePoint(x,y+tile/2)];
                [diamond lineToPoint:NSMakePoint(x-tile/2,y)];[diamond closePath];
                diamond.lineWidth=0.55;[diamond stroke];
            }
        }
        NSRect emblem=NSMakeRect(NSMidX(bounds)-16*scale,NSMidY(bounds)-18*scale,32*scale,36*scale);
        NSBezierPath *medallion=[NSBezierPath bezierPathWithRoundedRect:emblem xRadius:4*scale yRadius:4*scale];
        [color(0x101216) setFill];[medallion fill];
        [color(0xC9A45C,0.45) setStroke];medallion.lineWidth=0.8*scale;[medallion stroke];
        centeredText(@"♠",NSMakePoint(NSMidX(bounds),NSMidY(bounds)-1*scale),
                     [NSFont systemFontOfSize:26*scale weight:NSFontWeightSemibold],color(0xC9A45C));
    } else {
        NSColor *ink=color((_suit==1||_suit==2)?0x8B1E2D:0x101216);
        NSString *rank=rankText(_rank),*suit=suitText(_suit);
        NSFont *small=[NSFont systemFontOfSize:11*scale weight:NSFontWeightBold];
        centeredText(rank,NSMakePoint(8.5*scale,11*scale),small,ink);
        centeredText(suit,NSMakePoint(8.5*scale,22*scale),
                     [NSFont systemFontOfSize:10*scale weight:NSFontWeightSemibold],ink);
        const CGFloat cx=NSMidX(bounds), cy=NSMidY(bounds);
        if(_rank==1) {
            pip(suit,NSMakePoint(cx,cy),31*scale,ink,NO);
        } else if(_rank<=10) {
            std::vector<NSPoint> positions;
            if(_rank<=3) {
                positions={NSMakePoint(cx,20*scale),NSMakePoint(cx,66*scale)};
                if(_rank==3)positions.push_back(NSMakePoint(cx,cy));
            } else {
                std::vector<CGFloat> ys={20,66};
                if(_rank>=6 && _rank<=8)ys={20,43,66};
                if(_rank>=9)ys={20,35,51,66};
                for(CGFloat y:ys)for(CGFloat x:{22.0,40.0})positions.push_back(NSMakePoint(x*scale,y*scale));
                if(_rank==5 || _rank==9)positions.push_back(NSMakePoint(cx,cy));
                if(_rank==7)positions.push_back(NSMakePoint(cx,31.5*scale));
                if(_rank==8) {
                    positions.push_back(NSMakePoint(cx,31.5*scale));
                    positions.push_back(NSMakePoint(cx,54.5*scale));
                }
                if(_rank==10) {
                    positions.push_back(NSMakePoint(cx,27.5*scale));
                    positions.push_back(NSMakePoint(cx,58.5*scale));
                }
            }
            for(NSPoint point:positions)pip(suit,point,12*scale,ink,point.y>cy+scale);
        } else {
            NSRect illustration=NSMakeRect(17*scale,9*scale,28*scale,68*scale);
            NSBezierPath *border=[NSBezierPath bezierPathWithRoundedRect:illustration xRadius:2*scale yRadius:2*scale];
            [color(0x9297A1,0.12) setFill];[border fill];
            [color(0xC9A45C) setStroke];border.lineWidth=0.65;[border stroke];
            [NSGraphicsContext saveGraphicsState];[border addClip];
            for(int half=0;half<2;++half) {
                [NSGraphicsContext saveGraphicsState];
                NSAffineTransform *t=[NSAffineTransform transform];
                [t translateXBy:cx yBy:cy];
                if(half)[t rotateByDegrees:180];
                [t translateXBy:0 yBy:-18*scale];[t concat];
                courtHalf(_rank,suit,ink,scale);
                [NSGraphicsContext restoreGraphicsState];
            }
            [NSGraphicsContext restoreGraphicsState];
        }
        [NSGraphicsContext saveGraphicsState];
        NSAffineTransform *reverse=[NSAffineTransform transform];
        [reverse translateXBy:bounds.size.width yBy:bounds.size.height];
        [reverse rotateByDegrees:180];[reverse concat];
        centeredText(rank,NSMakePoint(8.5*scale,11*scale),small,ink);
        centeredText(suit,NSMakePoint(8.5*scale,22*scale),
                     [NSFont systemFontOfSize:10*scale weight:NSFontWeightSemibold],ink);
        [NSGraphicsContext restoreGraphicsState];
    }
    [NSGraphicsContext restoreGraphicsState];
    [NSGraphicsContext restoreGraphicsState];
}
@end
