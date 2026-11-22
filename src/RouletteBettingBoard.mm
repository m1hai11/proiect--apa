#import "RouletteBettingBoard.h"
#import <QuartzCore/QuartzCore.h>
#include <algorithm>
#include <array>
#include <cmath>

namespace {
NSColor *BoardColor(unsigned rgb, CGFloat alpha=1) {
    return [NSColor colorWithSRGBRed:((rgb>>16)&255)/255.0
                             green:((rgb>>8)&255)/255.0
                              blue:(rgb&255)/255.0 alpha:alpha];
}
BOOL IsRed(NSInteger number) {
    constexpr std::array<int,18> red={{1,3,5,7,9,12,14,16,18,19,21,23,25,27,30,32,34,36}};
    return std::find(red.begin(),red.end(),number)!=red.end();
}
void CenterText(NSString *text, NSRect rect, CGFloat size, NSColor *ink) {
    NSDictionary *attributes=@{NSFontAttributeName:[NSFont systemFontOfSize:size weight:NSFontWeightSemibold],
                                NSForegroundColorAttributeName:ink};
    NSSize extent=[text sizeWithAttributes:attributes];
    [text drawAtPoint:NSMakePoint(NSMidX(rect)-extent.width/2,NSMidY(rect)-extent.height/2)
       withAttributes:attributes];
}
}

@interface CasinoBetCell : NSButton
@property(nonatomic) NSInteger betKind;
@property(nonatomic) NSInteger betNumber;
@property(nonatomic) BOOL selectedBet;
@property(nonatomic) BOOL winningNumber;
@end

@implementation CasinoBetCell {
    NSTrackingArea *_hoverArea;
    BOOL _hover;
}
- (instancetype)initWithFrame:(NSRect)frame {
    if((self=[super initWithFrame:frame])) {
        self.bordered=NO;
        self.buttonType=NSButtonTypeMomentaryPushIn;
        self.focusRingType=NSFocusRingTypeExterior;
        self.font=[NSFont systemFontOfSize:12 weight:NSFontWeightSemibold];
    }
    return self;
}
- (BOOL)isFlipped { return YES; }
- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    if(_hoverArea)[self removeTrackingArea:_hoverArea];
    _hoverArea=[[NSTrackingArea alloc] initWithRect:NSZeroRect
        options:NSTrackingMouseEnteredAndExited|NSTrackingActiveInKeyWindow|NSTrackingInVisibleRect
        owner:self userInfo:nil];
    [self addTrackingArea:_hoverArea];
}
- (void)mouseEntered:(NSEvent*)event { (void)event;_hover=YES;self.needsDisplay=YES; }
- (void)mouseExited:(NSEvent*)event { (void)event;_hover=NO;self.needsDisplay=YES; }
- (void)setSelectedBet:(BOOL)value { _selectedBet=value;self.needsDisplay=YES; }
- (void)setWinningNumber:(BOOL)value { _winningNumber=value;self.needsDisplay=YES; }
- (void)setEnabled:(BOOL)value { [super setEnabled:value];self.needsDisplay=YES; }
- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    const CGFloat opacity=self.enabled?1:0.43;
    const BOOL red=_betKind==0||(_betKind==4&&IsRed(_betNumber));
    const BOOL green=_betKind==4&&_betNumber==0;
    const unsigned base=red?0x8B1E2D:green?0x1E3830:0x15181E;
    NSRect rect=NSInsetRect(self.bounds,1,1);
    if(self.cell.isHighlighted&&self.enabled)rect=NSInsetRect(rect,0.5,0.5);
    NSBezierPath *shape=[NSBezierPath bezierPathWithRoundedRect:rect xRadius:4 yRadius:4];
    NSColor *bottom=BoardColor(base,opacity);
    NSColor *top=[bottom blendedColorWithFraction:(_hover&&self.enabled)?0.12:0.025 ofColor:BoardColor(0xF3F3F3,opacity)];
    [[[NSGradient alloc] initWithStartingColor:top endingColor:bottom] drawInBezierPath:shape angle:90];
    const BOOL accent=_selectedBet||(_hover&&self.enabled);
    [BoardColor(accent?0xC9A45C:0x9297A1,accent?opacity:0.22*opacity) setStroke];
    shape.lineWidth=_selectedBet?1.4:(_hover&&self.enabled)?1.1:0.7;[shape stroke];
    if(_winningNumber) {
        NSBezierPath *winner=[NSBezierPath bezierPathWithRoundedRect:NSInsetRect(rect,3,3) xRadius:4 yRadius:4];
        [BoardColor(0xF3F3F3,0.8*opacity) setStroke];winner.lineWidth=1.1;[winner stroke];
    }
    NSRect titleRect=rect;
    if(_selectedBet&&(_betKind!=4||_betNumber!=0))titleRect.size.width-=22;
    CenterText(self.title,titleRect,_betKind==4?12.5:11.5,BoardColor(0xF3F3F3,opacity));
    if(self.window.firstResponder==self) {
        [BoardColor(0xF3F3F3) setStroke];shape.lineWidth=2;[shape stroke];
    }
}
@end

// A decorative chip lives above the buttons and never intercepts their input.
@interface CasinoPlacedChip : NSView
@property(nonatomic) NSInteger credits;
@end
@implementation CasinoPlacedChip
- (BOOL)isFlipped { return YES; }
- (NSView*)hitTest:(NSPoint)point { (void)point;return nil; }
- (BOOL)isAccessibilityElement { return NO; }
- (void)setCredits:(NSInteger)value { _credits=value;self.needsDisplay=YES; }
- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    NSRect rim=NSInsetRect(self.bounds,1.5,1.5);
    NSBezierPath *shadow=[NSBezierPath bezierPathWithOvalInRect:NSOffsetRect(rim,0,1)];
    [BoardColor(0x000000,0.55) setFill];[shadow fill];
    NSBezierPath *disc=[NSBezierPath bezierPathWithOvalInRect:rim];
    [[[NSGradient alloc] initWithStartingColor:BoardColor(0xE0C688) endingColor:BoardColor(0xA78545)] drawInBezierPath:disc angle:100];
    [BoardColor(0xF3F3F3,0.65) setStroke];disc.lineWidth=0.7;[disc stroke];
    const NSPoint center=NSMakePoint(NSMidX(rim),NSMidY(rim));
    const CGFloat radius=NSWidth(rim)/2;
    [BoardColor(0x29231A) setStroke];
    for(int i=0;i<8;++i){
        const CGFloat angle=i*M_PI/4;
        NSBezierPath *notch=[NSBezierPath bezierPath];
        [notch moveToPoint:NSMakePoint(center.x+std::cos(angle)*(radius-0.6),center.y+std::sin(angle)*(radius-0.6))];
        [notch lineToPoint:NSMakePoint(center.x+std::cos(angle)*(radius-3.4),center.y+std::sin(angle)*(radius-3.4))];
        notch.lineWidth=2.2;[notch stroke];
    }
    NSBezierPath *inner=[NSBezierPath bezierPathWithOvalInRect:NSInsetRect(rim,4,4)];
    [BoardColor(0x17191C) setFill];[inner fill];
    [BoardColor(0xE0C688,0.8) setStroke];inner.lineWidth=0.6;[inner stroke];
    NSString *amount=[NSString stringWithFormat:@"%ld",(long)_credits];
    CGFloat size=9;
    while(size>4.5&&[amount sizeWithAttributes:@{NSFontAttributeName:[NSFont systemFontOfSize:size weight:NSFontWeightSemibold]}].width>NSWidth(rim)-8)size-=0.5;
    CenterText(amount,rim,size,BoardColor(0xF3F3F3));
}
@end

@implementation CasinoRouletteBettingBoard {
    NSMutableArray<CasinoBetCell*> *_numbers;
    NSMutableArray<CasinoBetCell*> *_outside;
    NSInteger _winningNumber;
    CasinoPlacedChip *_placedChip;
    NSTimer *_chipTimer;
    BOOL _hasChipPosition;
}
- (instancetype)initWithFrame:(NSRect)frame {
    if((self=[super initWithFrame:frame])) {
        _selectedKind=0;_selectedNumber=7;_winningNumber=-1;_wagerCredits=10;
        _numbers=[NSMutableArray array];_outside=[NSMutableArray array];
        for(NSInteger number=0;number<=36;++number) {
            CasinoBetCell *cell=[[CasinoBetCell alloc] initWithFrame:NSZeroRect];
            cell.title=[NSString stringWithFormat:@"%ld",(long)number];
            cell.betKind=4;cell.betNumber=number;cell.target=self;cell.action=@selector(chooseBet:);
            cell.toolTip=[NSString stringWithFormat:@"Numărul %ld · plată totală 36×",(long)number];
            [_numbers addObject:cell];[self addSubview:cell];
        }
        NSArray<NSString*> *titles=@[@"◆ ROȘU",@"◆ NEGRU",@"PAR",@"IMPAR"];
        for(NSInteger kind=0;kind<4;++kind) {
            CasinoBetCell *cell=[[CasinoBetCell alloc] initWithFrame:NSZeroRect];
            cell.title=titles[kind];cell.betKind=kind;cell.target=self;cell.action=@selector(chooseBet:);
            cell.toolTip=@"Plată totală 2×. Zero pierde acest pariu.";
            [_outside addObject:cell];[self addSubview:cell];
        }
        _placedChip=[[CasinoPlacedChip alloc] initWithFrame:NSMakeRect(0,0,25,25)];
        _placedChip.credits=_wagerCredits;[self addSubview:_placedChip];
        [self selectBetKind:0 number:7];[self positionCells];
        [self setAccessibilityLabel:@"Masa de pariuri. Alege un singur număr, o culoare sau paritatea."];
    }
    return self;
}
- (BOOL)isFlipped { return YES; }
- (void)dealloc { [_chipTimer invalidate]; }
- (void)viewDidMoveToWindow {
    [super viewDidMoveToWindow];
    if(!self.window){[_chipTimer invalidate];_chipTimer=nil;}
}
- (void)setFrameSize:(NSSize)newSize { [super setFrameSize:newSize];[self positionCells]; }
- (void)positionCells {
    if(!_numbers)return;
    const CGFloat w=self.bounds.size.width,h=self.bounds.size.height;
    const CGFloat lower=32,gap=6,gridHeight=std::max(CGFloat(0),h-lower-gap);
    const CGFloat zeroWidth=34,cellWidth=(w-zeroWidth-3)/12;
    _numbers[0].frame=NSMakeRect(0,0,zeroWidth,gridHeight);
    for(NSInteger number=1;number<=36;++number) {
        const NSInteger column=(number-1)/3,row=2-(number-1)%3;
        _numbers[number].frame=NSMakeRect(zeroWidth+3+column*cellWidth,row*gridHeight/3,cellWidth,gridHeight/3);
    }
    for(NSInteger kind=0;kind<4;++kind)
        _outside[kind].frame=NSMakeRect(kind*(w+4)/4,gridHeight+gap,(w-12)/4,lower);
    [self positionChipAnimated:NO];
}
- (void)selectBetKind:(NSInteger)kind number:(NSInteger)number {
    const NSInteger previousKind=_selectedKind,previousNumber=_selectedNumber;
    _selectedKind=std::clamp(kind,NSInteger(0),NSInteger(4));
    // -1 keeps an invalid manually typed number visibly unselected.
    _selectedNumber=number>=0&&number<=36?number:-1;
    [self updateCells];
    if(previousKind!=_selectedKind||previousNumber!=_selectedNumber||!_hasChipPosition)
        [self positionChipAnimated:_hasChipPosition];
}
- (void)setWagerCredits:(NSInteger)value {
    value=std::max(NSInteger(0),value);
    if(value==_wagerCredits)return;
    _wagerCredits=value;_placedChip.credits=_wagerCredits;
    [self updateCells];[self positionChipAnimated:NO];
}
- (void)positionChipAnimated:(BOOL)animated {
    if(!_placedChip)return;
    CasinoBetCell *selected=_selectedKind==4?(_selectedNumber>=0?_numbers[_selectedNumber]:nil):_outside[_selectedKind];
    if(!selected||_wagerCredits<=0){_placedChip.hidden=YES;_hasChipPosition=NO;[_chipTimer invalidate];_chipTimer=nil;return;}
    _placedChip.hidden=NO;
    NSPoint target=NSMakePoint(NSMaxX(selected.frame)-26,NSMaxY(selected.frame)-26);
    if(_selectedKind==4&&_selectedNumber==0)target.x=NSMidX(selected.frame)-12.5;
    const NSPoint start=_placedChip.frame.origin;
    [_chipTimer invalidate];_chipTimer=nil;
    if(!animated||!_hasChipPosition||!self.window||NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion){
        [_placedChip setFrameOrigin:target];_hasChipPosition=YES;return;
    }
    const double started=CACurrentMediaTime();
    __weak CasinoRouletteBettingBoard *weakSelf=self;
    _chipTimer=[NSTimer timerWithTimeInterval:1.0/60 repeats:YES block:^(NSTimer *timer){
        CasinoRouletteBettingBoard *owner=weakSelf;
        if(!owner||!owner.window){[timer invalidate];return;}
        const double t=std::min(1.0,(CACurrentMediaTime()-started)/0.25);
        const double ease=1-std::pow(1-t,3);
        [owner->_placedChip setFrameOrigin:NSMakePoint(start.x+(target.x-start.x)*ease,start.y+(target.y-start.y)*ease-8*std::sin(M_PI*t))];
        if(t>=1){[timer invalidate];owner->_chipTimer=nil;}
    }];
    [NSRunLoop.mainRunLoop addTimer:_chipTimer forMode:NSRunLoopCommonModes];
}
- (void)showWinningNumber:(NSInteger)number {
    _winningNumber=number>=0&&number<=36?number:-1;
    [self updateCells];
}
- (void)updateCells {
    for(CasinoBetCell *cell in _numbers) {
        cell.selectedBet=_selectedKind==4&&cell.betNumber==_selectedNumber;
        cell.winningNumber=cell.betNumber==_winningNumber;
        [cell setAccessibilityLabel:[NSString stringWithFormat:@"Pariu numărul %ld%@%@",(long)cell.betNumber,
            cell.selectedBet?[NSString stringWithFormat:@", selectat, miză %ld credite",(long)_wagerCredits]:@"",cell.winningNumber?@", ultimul rezultat":@""]];
    }
    NSArray<NSString*> *names=@[@"roșu",@"negru",@"par",@"impar"];
    for(CasinoBetCell *cell in _outside) {
        cell.selectedBet=_selectedKind==cell.betKind;
        [cell setAccessibilityLabel:[NSString stringWithFormat:@"Pariu %@%@",names[cell.betKind],cell.selectedBet?[NSString stringWithFormat:@", selectat, miză %ld credite",(long)_wagerCredits]:@""]];
    }
}
- (void)chooseBet:(CasinoBetCell*)sender {
    if(!sender.enabled)return;
    [self selectBetKind:sender.betKind number:sender.betKind==4?sender.betNumber:_selectedNumber];
    if(self.action)[NSApp sendAction:self.action to:self.target from:self];
}
@end
