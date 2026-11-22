#import "CasinoStyle.h"
#include <algorithm>
#include <cmath>

namespace {
constexpr unsigned Background=0x08090B, Secondary=0x101216, Card=0x15181E, Elevated=0x1B1F27;
constexpr unsigned Gold=0xC9A45C, Crimson=0x8B1E2D, Text=0xF3F3F3, Muted=0x9297A1;
NSColor *Ink(unsigned rgb, CGFloat alpha=1) {
    return [NSColor colorWithSRGBRed:((rgb>>16)&255)/255.0
                             green:((rgb>>8)&255)/255.0
                              blue:(rgb&255)/255.0 alpha:alpha];
}
NSBezierPath *Round(NSRect rect, CGFloat radius=4) {
    return [NSBezierPath bezierPathWithRoundedRect:rect xRadius:radius yRadius:radius];
}
NSBezierPath *Circle(NSPoint center, CGFloat radius) {
    return [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(center.x-radius,center.y-radius,radius*2,radius*2)];
}
void Stroke(NSBezierPath *path, unsigned color, CGFloat alpha=1, CGFloat width=1) {
    [Ink(color,alpha) setStroke];path.lineWidth=width;[path stroke];
}
void Line(NSPoint from, NSPoint to, unsigned color, CGFloat alpha=1, CGFloat width=1) {
    NSBezierPath *path=[NSBezierPath bezierPath];[path moveToPoint:from];[path lineToPoint:to];Stroke(path,color,alpha,width);
}
void Centered(NSString *text, NSRect rect, NSFont *font, NSColor *color) {
    NSMutableParagraphStyle *paragraph=[[NSMutableParagraphStyle alloc] init];
    paragraph.alignment=NSTextAlignmentCenter;paragraph.lineBreakMode=NSLineBreakByTruncatingTail;
    NSDictionary *attributes=@{NSFontAttributeName:font,NSForegroundColorAttributeName:color,
                               NSParagraphStyleAttributeName:paragraph};
    NSSize size=[text sizeWithAttributes:attributes];rect.origin.y+=(rect.size.height-size.height)/2;rect.size.height=size.height;
    [text drawInRect:rect withAttributes:attributes];
}
void CopyText(NSString *text, NSRect rect, CGFloat size, NSFontWeight weight, NSColor *color, CGFloat tracking=0) {
    NSMutableParagraphStyle *paragraph=[[NSMutableParagraphStyle alloc] init];paragraph.lineBreakMode=NSLineBreakByTruncatingTail;
    [text drawInRect:rect withAttributes:@{NSFontAttributeName:[NSFont systemFontOfSize:size weight:weight],
        NSForegroundColorAttributeName:color,NSParagraphStyleAttributeName:paragraph,NSKernAttributeName:@(tracking)}];
}
NSPoint Polar(NSPoint center, CGFloat radius, CGFloat angle) {
    return NSMakePoint(center.x+std::sin(angle)*radius,center.y-std::cos(angle)*radius);
}
void WheelArtwork(NSRect area) {
    NSPoint center=NSMakePoint(NSMidX(area)+17,NSMidY(area)+10);
    CGFloat radius=std::min(area.size.width*0.32,area.size.height*0.68);
    [NSGraphicsContext saveGraphicsState];
    NSAffineTransform *perspective=[NSAffineTransform transform];
    [perspective translateXBy:center.x yBy:center.y];[perspective scaleXBy:1 yBy:0.72];[perspective translateXBy:-center.x yBy:-center.y];[perspective concat];
    [Ink(Background) setFill];[Circle(center,radius+12) fill];
    Stroke(Circle(center,radius+12),Text,0.09);Stroke(Circle(center,radius+5),Gold,0.45);
    constexpr CGFloat tau=6.283185307179586;
    for(int index=0;index<37;++index) {
        CGFloat a=index*tau/37,b=(index+1)*tau/37;
        NSBezierPath *sector=[NSBezierPath bezierPath];
        [sector moveToPoint:Polar(center,radius*0.63,a)];[sector lineToPoint:Polar(center,radius,a)];
        for(int j=1;j<=4;++j)[sector lineToPoint:Polar(center,radius,a+(b-a)*j/4)];
        [sector lineToPoint:Polar(center,radius*0.63,b)];
        for(int j=3;j>=0;--j)[sector lineToPoint:Polar(center,radius*0.63,a+(b-a)*j/4)];
        [sector closePath];[Ink(index%2?Crimson:Elevated,index%2?0.57:1) setFill];[sector fill];
        Stroke(sector,Gold,0.13,0.65);
        Line(Polar(center,radius*0.89,(a+b)/2),Polar(center,radius*0.94,(a+b)/2),Text,0.31,1);
    }
    [Ink(Secondary) setFill];[Circle(center,radius*0.59) fill];
    Stroke(Circle(center,radius*0.63),Gold,0.45);Stroke(Circle(center,radius*0.47),Text,0.07);
    for(int i=0;i<4;++i)Line(Polar(center,9,i*tau/4+0.4),Polar(center,radius*0.42,i*tau/4+0.4),Gold,0.45,2);
    [Ink(Gold,0.8) setFill];[Circle(center,7) fill];
    NSPoint ball=Polar(center,radius+2,-0.66);[Ink(Text,0.86) setFill];[Circle(ball,3) fill];
    [NSGraphicsContext restoreGraphicsState];
}
void DrawCard(NSPoint center, CGFloat width, CGFloat height, CGFloat angle, BOOL face) {
    [NSGraphicsContext saveGraphicsState];
    NSAffineTransform *turn=[NSAffineTransform transform];[turn translateXBy:center.x yBy:center.y];[turn rotateByDegrees:angle];[turn concat];
    NSRect rect=NSMakeRect(-width/2,-height/2,width,height);
    NSBezierPath *shape=Round(rect,4);[Ink(face?Elevated:Secondary) setFill];[shape fill];Stroke(shape,face?Gold:Text,face?0.62:0.18);
    if(face) {
        CopyText(@"A",NSMakeRect(-width/2+10,-height/2+8,26,24),21,NSFontWeightMedium,Ink(Text));
        CopyText(@"♠",NSMakeRect(-width/2+10,-height/2+31,20,18),14,NSFontWeightRegular,Ink(Gold));
        Centered(@"♠",NSInsetRect(rect,12,16),[NSFont systemFontOfSize:48 weight:NSFontWeightLight],Ink(Gold,0.75));
        CopyText(@"A",NSMakeRect(width/2-27,height/2-32,23,25),21,NSFontWeightMedium,Ink(Text,0.75));
    }else{
        NSBezierPath *inside=Round(NSInsetRect(rect,7,7),2);Stroke(inside,Text,0.09);
        [NSGraphicsContext saveGraphicsState];[inside addClip];
        for(CGFloat x=-width;x<width;x+=12){Line(NSMakePoint(x,-height/2),NSMakePoint(x+height,height/2),Gold,0.075);Line(NSMakePoint(x,height/2),NSMakePoint(x+height,-height/2),Gold,0.075);}
        [NSGraphicsContext restoreGraphicsState];
        Centered(@"◆",NSInsetRect(rect,15,18),[NSFont systemFontOfSize:24 weight:NSFontWeightLight],Ink(Crimson,0.7));
    }
    [NSGraphicsContext restoreGraphicsState];
}
void CardsArtwork(NSRect area) {
    CGFloat height=std::min(CGFloat(128),area.size.height*0.86),width=height*0.67;
    NSPoint center=NSMakePoint(NSMidX(area),NSMidY(area)+3);
    DrawCard(NSMakePoint(center.x-25,center.y-2),width,height,-18,NO);
    DrawCard(NSMakePoint(center.x+25,center.y+4),width,height,14,YES);
    Line(NSMakePoint(center.x-100,center.y+height*0.62),NSMakePoint(center.x+100,center.y+height*0.62),Text,0.055);
}
void SlotsArtwork(NSRect area) {
    CGFloat width=std::min(CGFloat(218),area.size.width-50),height=std::min(CGFloat(111),area.size.height-36);
    NSRect machine=NSMakeRect(NSMidX(area)-width/2,NSMidY(area)-height/2+5,width,height);
    NSBezierPath *casePath=Round(machine,5);[Ink(Background) setFill];[casePath fill];Stroke(casePath,Gold,0.4);
    NSRect marquee=NSMakeRect(machine.origin.x+10,machine.origin.y+8,width-20,14);
    CopyText(@"G O L D E N   S E V E N",marquee,7.5,NSFontWeightSemibold,Ink(Gold,0.8));
    CGFloat reelWidth=(width-34)/3,reelHeight=height-43;
    for(int i=0;i<3;++i){
        NSRect reel=NSMakeRect(machine.origin.x+10+i*(reelWidth+7),machine.origin.y+28,reelWidth,reelHeight);
        NSBezierPath *reelShape=Round(reel,2);[Ink(Elevated) setFill];[reelShape fill];Stroke(reelShape,Text,0.09);
        Centered(i==1?@"★":@"7",reel,[NSFont systemFontOfSize:36 weight:NSFontWeightBold],Ink(i==1?Gold:Crimson,0.88));
        Line(NSMakePoint(NSMinX(reel)+6,NSMinY(reel)+8),NSMakePoint(NSMaxX(reel)-6,NSMinY(reel)+8),Text,0.035);
        Line(NSMakePoint(NSMinX(reel)+6,NSMaxY(reel)-8),NSMakePoint(NSMaxX(reel)-6,NSMaxY(reel)-8),Text,0.035);
    }
    Line(NSMakePoint(NSMinX(machine)+8,NSMaxY(machine)+7),NSMakePoint(NSMaxX(machine)-8,NSMaxY(machine)+7),Text,0.09,2);
}
}

@implementation CasinoActionButton {
    BOOL _hovered, _pressed;
    NSTrackingArea *_hoverArea;
}
- (instancetype)initWithFrame:(NSRect)frame {
    if ((self=[super initWithFrame:frame])) {
        self.bordered=NO;self.bezelStyle=NSBezelStyleRounded;
        self.font=[NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];self.focusRingType=NSFocusRingTypeExterior;
        [self setButtonType:NSButtonTypeMomentaryPushIn];
    }return self;
}
- (BOOL)isFlipped { return YES; }
- (void)setPrimary:(BOOL)value { _primary=value;self.needsDisplay=YES; }
- (void)setSelectedStyle:(BOOL)value { _selectedStyle=value;self.needsDisplay=YES; }
- (void)setEnabled:(BOOL)value { [super setEnabled:value];self.needsDisplay=YES; }
- (void)updateTrackingAreas {
    if (_hoverArea) [self removeTrackingArea:_hoverArea];
    _hoverArea=[[NSTrackingArea alloc] initWithRect:NSZeroRect options:NSTrackingMouseEnteredAndExited|NSTrackingActiveInKeyWindow|NSTrackingInVisibleRect owner:self userInfo:nil];
    [self addTrackingArea:_hoverArea];[super updateTrackingAreas];
}
- (void)mouseEntered:(NSEvent *)event { (void)event;_hovered=YES;self.needsDisplay=YES; }
- (void)mouseExited:(NSEvent *)event { (void)event;_hovered=NO;self.needsDisplay=YES; }
- (void)highlight:(BOOL)value { _pressed=value;[super highlight:value];self.needsDisplay=YES; }
- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;NSRect box=NSInsetRect(self.bounds,1,2);
    if(box.size.width<=0||box.size.height<=0)return;
    NSBezierPath *shape=Round(box,4);BOOL active=self.enabled,pressed=_pressed||[self.cell isHighlighted];
    unsigned fill=active&&_primary?Gold:(_selectedStyle||(_hovered&&active)?Elevated:Card);
    if(!active)fill=Secondary;
    [Ink(fill) setFill];[shape fill];
    if(active&&pressed){[Ink(Background,_primary?0.13:0.23) setFill];[shape fill];}
    else if(active&&_hovered&&_primary){[Ink(Text,0.07) setFill];[shape fill];}
    Stroke(shape,_primary?Gold:Text,active?(_primary?0.85:(_hovered?0.16:0.07)):0.04);
    if(_selectedStyle&&!_primary){[Ink(Gold,active?1:0.35) setFill];NSRectFill(NSMakeRect(NSMinX(box),NSMinY(box)+9,2,box.size.height-18));}
    NSRect titleBox=NSInsetRect(box,11,0);if(pressed&&active)titleBox.origin.y+=1;
    Centered(self.title,titleBox,self.font?self.font:[NSFont systemFontOfSize:13 weight:NSFontWeightSemibold],Ink(active?(_primary?Background:Text):Muted,active?1:0.45));
}
- (void)drawFocusRingMask { [Round(NSInsetRect(self.bounds,1,2),4) fill]; }
- (NSRect)focusRingMaskBounds { return self.bounds; }
@end

@implementation CasinoChipButton {
    BOOL _hovered, _pressed;
    NSTrackingArea *_hoverArea;
}
- (instancetype)initWithFrame:(NSRect)frame {
    if((self=[super initWithFrame:frame])){self.bordered=NO;self.focusRingType=NSFocusRingTypeExterior;[self setButtonType:NSButtonTypeMomentaryPushIn];self.denomination=10;}return self;
}
- (BOOL)isFlipped { return YES; }
- (void)setDenomination:(NSInteger)value {_denomination=value;self.title=[NSString stringWithFormat:@"%ld",(long)value];[self setAccessibilityLabel:[NSString stringWithFormat:@"Jeton de %ld credite",(long)value]];self.needsDisplay=YES;}
- (void)setSelectedStyle:(BOOL)value {_selectedStyle=value;[self setAccessibilityValue:value?@"Selectat":@"Neselectat"];self.needsDisplay=YES;}
- (void)setEnabled:(BOOL)value {[super setEnabled:value];self.needsDisplay=YES;}
- (void)updateTrackingAreas {
    if(_hoverArea)[self removeTrackingArea:_hoverArea];
    _hoverArea=[[NSTrackingArea alloc] initWithRect:NSZeroRect options:NSTrackingMouseEnteredAndExited|NSTrackingActiveInKeyWindow|NSTrackingInVisibleRect owner:self userInfo:nil];
    [self addTrackingArea:_hoverArea];[super updateTrackingAreas];
}
- (void)mouseEntered:(NSEvent*)event {(void)event;_hovered=YES;self.needsDisplay=YES;}
- (void)mouseExited:(NSEvent*)event {(void)event;_hovered=NO;self.needsDisplay=YES;}
- (void)highlight:(BOOL)value {_pressed=value;[super highlight:value];self.needsDisplay=YES;}
- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;CGFloat diameter=std::min(self.bounds.size.width,self.bounds.size.height)-8;if(diameter<=0)return;
    CGFloat radius=diameter/2;BOOL pressed=_pressed||[self.cell isHighlighted];
    NSPoint center=NSMakePoint(NSMidX(self.bounds),NSMidY(self.bounds)+(pressed&&self.enabled?1:0));
    NSRect circle=NSMakeRect(center.x-radius,center.y-radius,diameter,diameter);
    unsigned tone=_denomination<=1?Muted:_denomination<=5?Crimson:_denomination<=10?0x506580:_denomination<=25?0x526F65:Gold;
    CGFloat opacity=self.enabled?1:0.32;
    NSBezierPath *outer=Circle(center,radius);[Ink(_selectedStyle?Elevated:Card) setFill];[outer fill];Stroke(outer,tone,opacity*0.58);
    [NSGraphicsContext saveGraphicsState];[outer addClip];
    for(int i=0;i<8;++i){
        [NSGraphicsContext saveGraphicsState];NSAffineTransform *turn=[NSAffineTransform transform];[turn translateXBy:center.x yBy:center.y];[turn rotateByDegrees:i*45];[turn concat];
        [Ink(tone,opacity*0.7) setFill];NSRectFill(NSMakeRect(-radius*0.09,-radius-1,radius*0.18,radius*0.22));[NSGraphicsContext restoreGraphicsState];
    }[NSGraphicsContext restoreGraphicsState];
    Stroke(Circle(center,radius*0.7),tone,opacity*0.25,0.65);
    if(_selectedStyle||(_hovered&&self.enabled))Stroke(Circle(center,radius+2),_selectedStyle?Gold:Text,opacity*(_selectedStyle?0.9:0.25),_selectedStyle?1.4:0.8);
    CGFloat size=_denomination>=1000?9.5:(_denomination>=100?11:12.5);
    Centered(self.title,circle,[NSFont monospacedDigitSystemFontOfSize:size weight:NSFontWeightSemibold],Ink(Text,opacity));
}
- (void)drawFocusRingMask {CGFloat d=std::min(self.bounds.size.width,self.bounds.size.height)-4;[Circle(NSMakePoint(NSMidX(self.bounds),NSMidY(self.bounds)),d/2) fill];}
- (NSRect)focusRingMaskBounds {return self.bounds;}
@end

@implementation CasinoFeltView
- (BOOL)isFlipped {return YES;}
- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;NSRect box=NSInsetRect(self.bounds,0.5,0.5);if(box.size.width<=0||box.size.height<=0)return;
    NSBezierPath *surface=Round(box,5);[Ink(Secondary) setFill];[surface fill];
    [NSGraphicsContext saveGraphicsState];[surface addClip];
    // A quiet architectural grid replaces ornamental felt and wooden rails.
    for(CGFloat x=-box.size.height;x<box.size.width;x+=72)
        Line(NSMakePoint(x,0),NSMakePoint(x+box.size.height,box.size.height),Text,0.018,0.6);
    for(CGFloat y=48;y<box.size.height;y+=48)Line(NSMakePoint(0,y),NSMakePoint(box.size.width,y),Text,0.012,0.6);
    [NSGraphicsContext restoreGraphicsState];Stroke(surface,Text,0.07);
}
@end

@implementation CasinoResultView
- (instancetype)initWithFrame:(NSRect)frame {
    if((self=[super initWithFrame:frame])){_headline=@"Pregătit de joc";_detail=@"Alege jetoanele și plasează pariul.";[self setAccessibilityElement:YES];[self setAccessibilityRole:NSAccessibilityGroupRole];[self updateAccessibleResult];}return self;
}
- (BOOL)isFlipped {return YES;}
- (void)updateAccessibleResult {[self setAccessibilityLabel:[NSString stringWithFormat:@"%@. %@",_headline?_headline:@"",_detail?_detail:@""]];}
- (void)setHeadline:(NSString*)value {_headline=value?[value copy]:@"";[self updateAccessibleResult];self.needsDisplay=YES;}
- (void)setDetail:(NSString*)value {_detail=value?[value copy]:@"";[self updateAccessibleResult];self.needsDisplay=YES;}
- (void)setOutcome:(NSInteger)value {_outcome=value;self.needsDisplay=YES;}
- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;NSRect box=NSInsetRect(self.bounds,0.5,0.5);if(box.size.width<=0||box.size.height<=0)return;
    NSBezierPath *shape=Round(box,4);[Ink(Card) setFill];[shape fill];Stroke(shape,Text,0.07);
    unsigned accent=_outcome>0?Gold:_outcome<0?Crimson:Muted;
    [Ink(accent,_outcome==0?0.25:0.8) setFill];NSRectFill(NSMakeRect(0.5,14,2,std::max(CGFloat(0),box.size.height-28)));
    CGFloat x=16,w=std::max(CGFloat(0),box.size.width-32);
    CopyText(_headline,NSMakeRect(x,12,w,21),14,NSFontWeightSemibold,Ink(_outcome>0?Gold:Text));
    CopyText(_detail,NSMakeRect(x,35,w,std::max(CGFloat(14),box.size.height-40)),11.5,NSFontWeightRegular,Ink(Muted));
}
@end

@implementation CasinoWinCelebration {
    NSString *_amount;
    NSTimer *_celebrationTimer;
    NSTimeInterval _startedAt;
    CGFloat _elapsed;
    BOOL _reducedMotion;
}
- (instancetype)initWithFrame:(NSRect)frame {
    if((self=[super initWithFrame:frame])) {
        self.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;
        [self setAccessibilityElement:NO];
    }
    return self;
}
- (BOOL)isFlipped { return YES; }
- (BOOL)isOpaque { return NO; }
- (NSView *)hitTest:(NSPoint)point { (void)point;return nil; }
- (void)dealloc { [_celebrationTimer invalidate]; }
- (void)viewWillMoveToWindow:(NSWindow *)newWindow {
    if(!newWindow){[_celebrationTimer invalidate];_celebrationTimer=nil;}
    [super viewWillMoveToWindow:newWindow];
}
- (void)startWithAmount:(NSString *)amount {
    [_celebrationTimer invalidate];
    _amount=[amount copy];_elapsed=0;
    _reducedMotion=NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion;
    _startedAt=NSProcessInfo.processInfo.systemUptime;
    self.needsDisplay=YES;
    __weak CasinoWinCelebration *weakSelf=self;
    _celebrationTimer=[NSTimer timerWithTimeInterval:1.0/60.0 repeats:YES block:^(NSTimer *timer){
        CasinoWinCelebration *view=weakSelf;
        if(!view){[timer invalidate];return;}
        view->_elapsed=NSProcessInfo.processInfo.systemUptime-view->_startedAt;
        CGFloat duration=view->_reducedMotion?1.15:1.85;
        if(view->_elapsed>=duration){
            [timer invalidate];view->_celebrationTimer=nil;[view removeFromSuperview];
        }else view.needsDisplay=YES;
    }];
    [[NSRunLoop mainRunLoop] addTimer:_celebrationTimer forMode:NSRunLoopCommonModes];
}
- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;if(!_amount.length||self.bounds.size.width<80)return;
    CGFloat duration=_reducedMotion?1.15:1.85;
    CGFloat fadeIn=std::clamp(_elapsed/0.12,CGFloat(0),CGFloat(1));
    CGFloat fadeOut=std::clamp((duration-_elapsed)/0.35,CGFloat(0),CGFloat(1));
    CGFloat alpha=fadeIn*fadeOut;
    NSPoint center=NSMakePoint(NSMidX(self.bounds),NSMidY(self.bounds));
    CGFloat width=std::min(CGFloat(308),self.bounds.size.width-36);
    // These fixed particle trajectories are decorative; they never consume the
    // generator that determines cards, symbols, or roulette results.
    if(!_reducedMotion){
        for(int i=0;i<20;++i){
            CGFloat t=std::max(CGFloat(0),_elapsed-(i%4)*0.025);
            CGFloat vx=std::sin(i*2.3999632297)*(112+(i%3)*24);
            CGFloat vy=-140-(i%5)*21;
            NSPoint coin=NSMakePoint(center.x+vx*t,center.y+vy*t+130*t*t);
            CGFloat radius=4.5+(i%3)*1.5;
            CGFloat flip=0.35+0.65*std::fabs(std::cos(t*7+i));
            [NSGraphicsContext saveGraphicsState];
            NSAffineTransform *transform=[NSAffineTransform transform];
            [transform translateXBy:coin.x yBy:coin.y];
            [transform rotateByDegrees:(i%2?1:-1)*t*70];
            [transform scaleXBy:flip yBy:1];[transform concat];
            NSPoint origin=NSZeroPoint;
            [Ink(Gold,alpha*0.9) setFill];[Circle(origin,radius) fill];
            Stroke(Circle(origin,radius-1.5),Background,alpha*0.6,0.7);
            Line(NSMakePoint(-1,-radius+2),NSMakePoint(-1,radius-2),Text,alpha*0.46,0.8);
            [NSGraphicsContext restoreGraphicsState];
        }
    }
    CGFloat rise=_reducedMotion?0:9*(1-std::min(CGFloat(1),_elapsed/0.24));
    NSRect badge=NSMakeRect(center.x-width/2,center.y-49+rise,width,98);
    NSBezierPath *shape=Round(badge,5);
    NSShadow *shadow=[[NSShadow alloc] init];shadow.shadowColor=Ink(Background,alpha*0.8);
    shadow.shadowBlurRadius=18;shadow.shadowOffset=NSMakeSize(0,-4);
    [NSGraphicsContext saveGraphicsState];[shadow set];
    [Ink(Background,alpha*0.96) setFill];[shape fill];
    [NSGraphicsContext restoreGraphicsState];
    Stroke(shape,Gold,alpha*0.7);
    Line(NSMakePoint(NSMinX(badge)+18,NSMinY(badge)+1),NSMakePoint(NSMaxX(badge)-18,NSMinY(badge)+1),Gold,alpha,1.5);
    Centered(@"CÂȘTIG",NSMakeRect(NSMinX(badge)+12,NSMinY(badge)+12,width-24,20),
             [NSFont systemFontOfSize:11 weight:NSFontWeightBold],Ink(Gold,alpha));
    Centered([NSString stringWithFormat:@"+%@ cr.",_amount],NSMakeRect(NSMinX(badge)+10,NSMinY(badge)+34,width-20,40),
             [NSFont monospacedDigitSystemFontOfSize:29 weight:NSFontWeightBold],Ink(Text,alpha));
    Centered(@"REZULTAT NET",NSMakeRect(NSMinX(badge)+12,NSMinY(badge)+77,width-24,13),
             [NSFont systemFontOfSize:8 weight:NSFontWeightMedium],Ink(Muted,alpha));
}
@end

@implementation CasinoGameTile {
    NSTrackingArea *_hoverArea;
    BOOL _hovered;
}
- (instancetype)initWithFrame:(NSRect)frame {
    if((self=[super initWithFrame:frame])){
        self.bordered=NO;self.focusRingType=NSFocusRingTypeExterior;[self setButtonType:NSButtonTypeMomentaryPushIn];
        _subtitle=@"";_badge=@"";
        [self setAccessibilityRole:NSAccessibilityButtonRole];
    }return self;
}
- (BOOL)isFlipped {return YES;}
- (void)setTitle:(NSString*)value {[super setTitle:value];[self setAccessibilityLabel:value];self.needsDisplay=YES;}
- (void)setGameIndex:(NSInteger)value {_gameIndex=std::clamp(value,NSInteger(0),NSInteger(2));self.needsDisplay=YES;}
- (void)setSubtitle:(NSString*)value {_subtitle=value?[value copy]:@"";[self setAccessibilityHelp:_subtitle];self.needsDisplay=YES;}
- (void)setBadge:(NSString*)value {_badge=value?[value copy]:@"";self.needsDisplay=YES;}
- (void)setEnabled:(BOOL)value {[super setEnabled:value];self.needsDisplay=YES;}
- (void)updateTrackingAreas {
    if(_hoverArea)[self removeTrackingArea:_hoverArea];
    _hoverArea=[[NSTrackingArea alloc] initWithRect:NSZeroRect options:NSTrackingMouseEnteredAndExited|NSTrackingActiveInKeyWindow|NSTrackingInVisibleRect owner:self userInfo:nil];
    [self addTrackingArea:_hoverArea];[super updateTrackingAreas];
}
- (void)mouseEntered:(NSEvent*)event {(void)event;_hovered=YES;self.needsDisplay=YES;}
- (void)mouseExited:(NSEvent*)event {(void)event;_hovered=NO;self.needsDisplay=YES;}
- (void)highlight:(BOOL)value {[super highlight:value];self.needsDisplay=YES;}
- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;NSRect box=NSInsetRect(self.bounds,0.5,0.5);if(box.size.width<=0||box.size.height<=0)return;
    NSBezierPath *shape=Round(box,5);[Ink(Card) setFill];[shape fill];
    BOOL hover=_hovered&&self.enabled,pressed=[self.cell isHighlighted]&&self.enabled;
    CGFloat footer=82,artHeight=std::max(CGFloat(0),box.size.height-footer);
    NSRect art=NSMakeRect(1,1,box.size.width-1,artHeight);
    [NSGraphicsContext saveGraphicsState];[shape addClip];
    [Ink(Background) setFill];NSRectFill(art);
    // The thumbnails are illustrations: no score, outcome or availability is invented.
    for(CGFloat x=-artHeight;x<box.size.width;x+=55)Line(NSMakePoint(x,0),NSMakePoint(x+artHeight,artHeight),Text,0.025,0.6);
    [NSGraphicsContext saveGraphicsState];NSBezierPath *clip=[NSBezierPath bezierPathWithRect:art];[clip addClip];
    NSAffineTransform *scale=[NSAffineTransform transform];CGFloat enlargement=hover&&!pressed?1.02:1;
    [scale translateXBy:NSMidX(art) yBy:NSMidY(art)];[scale scaleBy:enlargement];[scale translateXBy:-NSMidX(art) yBy:-NSMidY(art)];[scale concat];
    switch(_gameIndex){case 0:WheelArtwork(art);break;case 1:CardsArtwork(art);break;default:SlotsArtwork(art);break;}
    [NSGraphicsContext restoreGraphicsState];
    NSGradient *overlay=[[NSGradient alloc] initWithStartingColor:Ink(Background,0) endingColor:Ink(Background,0.75)];
    [overlay drawInRect:NSMakeRect(0,artHeight-34,box.size.width,35) angle:90];
    if(_badge.length){
        NSDictionary *attrs=@{NSFontAttributeName:[NSFont systemFontOfSize:8 weight:NSFontWeightSemibold],NSKernAttributeName:@1.1};
        CGFloat width=std::min(box.size.width-32,[_badge sizeWithAttributes:attrs].width+14);
        NSRect badge=NSMakeRect(14,14,width,20);[Ink(Secondary,0.94) setFill];[Round(badge,2) fill];Stroke(Round(badge,2),Text,0.09);
        CopyText(_badge,NSMakeRect(21,18,width-14,13),8,NSFontWeightSemibold,Ink(Gold),1.1);
    }
    Line(NSMakePoint(0,artHeight),NSMakePoint(box.size.width,artHeight),Text,0.07);
    CopyText(self.title,NSMakeRect(19,artHeight+14,box.size.width-72,29),23,NSFontWeightSemibold,Ink(Text),-0.45);
    CopyText(_subtitle,NSMakeRect(20,artHeight+49,box.size.width-42,20),11,NSFontWeightRegular,Ink(Muted));
    NSRect arrow=NSMakeRect(box.size.width-46,artHeight+17,28,28);
    [Ink(hover?Gold:Elevated) setFill];[Round(arrow,3) fill];
    Centered(@"↗",arrow,[NSFont systemFontOfSize:18 weight:NSFontWeightMedium],Ink(hover?Background:Gold));
    if(pressed){[Ink(Background,0.15) setFill];[shape fill];}
    if(!self.enabled){[Ink(Background,0.55) setFill];[shape fill];}
    [NSGraphicsContext restoreGraphicsState];
    Stroke(shape,hover?Gold:Text,hover?0.55:0.07);
}
- (void)drawFocusRingMask {[Round(NSInsetRect(self.bounds,0.5,0.5),5) fill];}
- (NSRect)focusRingMaskBounds {return self.bounds;}
@end

@implementation CasinoHeroArtwork
- (BOOL)isFlipped {return YES;}
- (BOOL)isOpaque {return NO;}
- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    NSRect box=self.bounds;if(box.size.width<=0||box.size.height<=0)return;
    [NSGraphicsContext saveGraphicsState];[[NSBezierPath bezierPathWithRect:box] addClip];
    NSAffineTransform *scale=[NSAffineTransform transform];[scale scaleXBy:box.size.width/350 yBy:box.size.height/210];[scale concat];
    // Cropped, oversized geometry gives the banner a physical table silhouette.
    Stroke(Circle(NSMakePoint(260,108),133),Text,0.035);
    Stroke(Circle(NSMakePoint(260,108),157),Text,0.025);
    WheelArtwork(NSMakeRect(153,11,238,188));
    DrawCard(NSMakePoint(125,107),76,116,-15,NO);
    DrawCard(NSMakePoint(170,117),78,119,12,YES);
    for(int stack=0;stack<2;++stack){
        CGFloat x=58+stack*31,y=170+stack*8;
        for(int level=0;level<4;++level){
            NSRect chip=NSMakeRect(x,y-level*4,43,18);
            NSBezierPath *disc=[NSBezierPath bezierPathWithOvalInRect:chip];[Ink(level==3?Elevated:Secondary) setFill];[disc fill];
            Stroke(disc,stack?Gold:Crimson,level==3?0.65:0.4,0.7);
            if(level==3){NSBezierPath *inner=[NSBezierPath bezierPathWithOvalInRect:NSInsetRect(chip,6,3)];Stroke(inner,Gold,0.25,0.65);}
        }
    }
    NSGradient *shade=[[NSGradient alloc] initWithStartingColor:Ink(Background,0.0) endingColor:Ink(Background,0.7)];
    [shade drawInRect:NSMakeRect(0,172,350,38) angle:90];
    [NSGraphicsContext restoreGraphicsState];
}
@end
