#import "CasinoSlotLever.h"
#include <algorithm>
#include <cmath>

namespace {
NSColor *LeverInk(unsigned rgb, CGFloat alpha=1) {
    return [NSColor colorWithSRGBRed:((rgb>>16)&255)/255.0
                             green:((rgb>>8)&255)/255.0
                              blue:(rgb&255)/255.0 alpha:alpha];
}
CGFloat ClampPull(CGFloat value) {
    return std::isfinite(value)?std::clamp(value,CGFloat(0),CGFloat(1)):0;
}
void LeverStroke(NSBezierPath *shape, NSColor *ink, CGFloat width=1) {
    [ink setStroke];shape.lineWidth=width;[shape stroke];
}
}

@implementation CasinoSlotLever {
    CGFloat _pull;
    BOOL _hovered, _tracking, _pressed;
    NSTrackingArea *_hoverArea;
}
- (instancetype)initWithFrame:(NSRect)frame {
    if((self=[super initWithFrame:frame])) {
        self.bordered=NO;
        self.title=@"";
        self.focusRingType=NSFocusRingTypeExterior;
        [self setButtonType:NSButtonTypeMomentaryPushIn];
        [self setAccessibilityLabel:@"Maneta sloturilor"];
        [self setAccessibilityHelp:@"Trage în jos sau apasă pentru a roti rolele, folosind miza selectată."];
        [self setAccessibilityValue:@"Pregătită"];
        self.toolTip=@"Trage maneta în jos sau apasă pentru a roti rolele.";
    }
    return self;
}
- (BOOL)isFlipped { return YES; }
- (BOOL)isOpaque { return NO; }
- (BOOL)acceptsFirstResponder { return self.enabled; }
- (void)setEnabled:(BOOL)enabled {
    [super setEnabled:enabled];
    if(!enabled){_hovered=NO;_pressed=NO;}
    self.needsDisplay=YES;
}
- (void)setSpinning:(BOOL)spinning {
    _spinning=spinning;
    [self setAccessibilityValue:spinning?@"Rolele se rotesc":@"Pregătită"];
    if(!spinning && !_tracking)_pull=0;
    self.needsDisplay=YES;
}
- (void)setPullProgress:(CGFloat)progress {
    // Direct dragging remains under the user's control. Automatic animation
    // stays still when the system preference requests reduced motion.
    _pull=NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion?0:ClampPull(progress);
    self.needsDisplay=YES;
}
- (void)updateTrackingAreas {
    if(_hoverArea)[self removeTrackingArea:_hoverArea];
    _hoverArea=[[NSTrackingArea alloc] initWithRect:NSZeroRect
        options:NSTrackingMouseEnteredAndExited|NSTrackingActiveInKeyWindow|NSTrackingInVisibleRect
        owner:self userInfo:nil];
    [self addTrackingArea:_hoverArea];
    [super updateTrackingAreas];
}
- (void)mouseEntered:(NSEvent*)event {(void)event;_hovered=YES;self.needsDisplay=YES;}
- (void)mouseExited:(NSEvent*)event {(void)event;_hovered=NO;self.needsDisplay=YES;}
- (void)highlight:(BOOL)highlight {
    _pressed=highlight;[super highlight:highlight];self.needsDisplay=YES;
}
- (void)mouseDown:(NSEvent*)event {
    if(!self.enabled || _spinning)return;
    NSWindow *window=self.window;
    if(!window)return;
    [window makeFirstResponder:self];
    NSPoint start=[self convertPoint:event.locationInWindow fromView:nil];
    _tracking=YES;_pressed=YES;_pull=0.08;self.needsDisplay=YES;
    BOOL activate=NO;
    while(_tracking) {
        NSEvent *next=[window nextEventMatchingMask:NSEventMaskLeftMouseDragged|NSEventMaskLeftMouseUp
             untilDate:[NSDate distantFuture] inMode:NSEventTrackingRunLoopMode dequeue:YES];
        if(!next)break;
        NSPoint point=[self convertPoint:next.locationInWindow fromView:nil];
        if(next.type==NSEventTypeLeftMouseUp) {
            activate=self.enabled && !_spinning && NSMouseInRect(point,self.bounds,self.isFlipped);
            break;
        }
        _pull=ClampPull((point.y-start.y)/std::max(CGFloat(1),self.bounds.size.height*0.55));
        self.needsDisplay=YES;
    }
    _tracking=NO;_pressed=NO;_pull=0;self.needsDisplay=YES;
    // A single dispatch after release; dragging does not generate extra bets.
    if(activate)[self sendAction:self.action to:self.target];
}
- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    const CGFloat w=self.bounds.size.width,h=self.bounds.size.height;
    if(w<8 || h<16)return;
    const CGFloat scale=std::min(w/60,h/150);
    const CGFloat cx=w/2,pivot=h*0.79;
    const CGFloat ballY=h*0.16+_pull*h*0.47;
    const CGFloat radius=14*scale;
    const BOOL active=self.enabled&&!_spinning;
    const CGFloat opacity=active||_spinning?1:0.38;
    [NSGraphicsContext saveGraphicsState];
    NSBezierPath *base=[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(cx-21*scale,pivot-15*scale,42*scale,38*scale) xRadius:5*scale yRadius:5*scale];
    NSGradient *baseMetal=[[NSGradient alloc] initWithColors:@[LeverInk(0x1B1F27,opacity),LeverInk(0x08090B,opacity),LeverInk(0x15181E,opacity)]];
    [baseMetal drawInBezierPath:base angle:0];
    LeverStroke(base,LeverInk(0x9297A1,0.3*opacity));
    NSBezierPath *socket=[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(cx-6*scale,pivot-11*scale,12*scale,27*scale) xRadius:5*scale yRadius:5*scale];
    [LeverInk(0x08090B,opacity) setFill];[socket fill];
    LeverStroke(socket,LeverInk(0xC9A45C,0.32*opacity));
    NSRect rodRect=NSMakeRect(cx-4*scale,ballY,8*scale,std::max(CGFloat(1),pivot-ballY));
    NSBezierPath *rod=[NSBezierPath bezierPathWithRoundedRect:rodRect xRadius:3*scale yRadius:3*scale];
    NSGradient *chrome=[[NSGradient alloc] initWithColors:@[LeverInk(0x383D46,opacity),LeverInk(0xC0C3C8,opacity),LeverInk(0x535963,opacity),LeverInk(0x1B1F27,opacity)]];
    [chrome drawInBezierPath:rod angle:0];
    NSBezierPath *ball=[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(cx-radius,ballY-radius,radius*2,radius*2)];
    if(_hovered&&active) {
        NSBezierPath *halo=[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(cx-radius-3*scale,ballY-radius-3*scale,(radius+3*scale)*2,(radius+3*scale)*2)];
        LeverStroke(halo,LeverInk(0xC9A45C,0.38),1);
    }
    NSGradient *crimson=[[NSGradient alloc] initWithColors:@[LeverInk(_pressed?0x8B1E2D:0xB34550,opacity),LeverInk(0x8B1E2D,opacity),LeverInk(0x3A0C14,opacity)]];
    [crimson drawInBezierPath:ball angle:75];
    LeverStroke(ball,LeverInk(0xC9A45C,(_hovered&&active?0.9:0.55)*opacity),1);
    NSBezierPath *shine=[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(cx-radius*0.54,ballY-radius*0.65,radius*0.78,radius*0.37)];
    [LeverInk(0xF3F3F3,0.22*opacity) setFill];[shine fill];
    NSBezierPath *light=[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(cx-2.5*scale,pivot+12*scale,5*scale,5*scale)];
    [LeverInk(_spinning?0xC9A45C:0x9297A1,(_spinning?0.9:0.4)*opacity) setFill];[light fill];
    [NSGraphicsContext restoreGraphicsState];
}
- (void)drawFocusRingMask {
    [[NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds,2,2) xRadius:5 yRadius:5] fill];
}
- (NSRect)focusRingMaskBounds {return self.bounds;}
@end
