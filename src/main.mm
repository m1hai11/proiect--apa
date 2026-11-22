#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#import "RouletteWheel.h"
#import "CardSlotViews.h"
#import "CasinoStyle.h"
#import "RouletteBettingBoard.h"
#import "CasinoSlotLever.h"
#include "casino.hpp"
#include "benchmarks.hpp"
#include <memory>
#include <sstream>
#include <iomanip>
#include <filesystem>
#include <algorithm>
#include <stdexcept>
#include <cmath>

static NSString *S(const std::string& s) { NSString *value=[NSString stringWithUTF8String:s.c_str()]; return value ? value : @""; }
static NSColor *C(unsigned rgb) { return [NSColor colorWithSRGBRed:((rgb>>16)&255)/255.0 green:((rgb>>8)&255)/255.0 blue:(rgb&255)/255.0 alpha:1]; }
static NSString *money(casino::Money v) { return [NSString stringWithFormat:@"%.2f", v/100.0]; }
@interface Canvas : NSView @end
@implementation Canvas
- (BOOL)isFlipped { return YES; }
@end
static Canvas *panel(NSView *parent, NSRect frame, unsigned color, CGFloat radius=5) {
    Canvas *v=[[Canvas alloc] initWithFrame:frame]; v.wantsLayer=YES;
    v.layer.backgroundColor=C(color).CGColor; v.layer.cornerRadius=radius; v.layer.borderWidth=radius?1:0; v.layer.borderColor=[NSColor colorWithWhite:1 alpha:0.07].CGColor; [parent addSubview:v]; return v;
}
static NSTextField *label(NSView *p, NSString *text, NSRect f, CGFloat size=14, unsigned color=0xF3F3F3, NSFontWeight weight=NSFontWeightRegular) {
    NSTextField *v=[NSTextField wrappingLabelWithString:text]; v.frame=f;
    v.font=[NSFont systemFontOfSize:size weight:weight]; v.textColor=C(color); v.maximumNumberOfLines=0; [p addSubview:v]; return v;
}
static NSButton *button(NSView *p, NSString *text, NSRect f, id target, SEL action, BOOL primary=NO) {
    CasinoActionButton *b=[[CasinoActionButton alloc] initWithFrame:f];
    b.title=text; b.target=target; b.action=action; b.primary=primary;
    b.font=[NSFont systemFontOfSize:14 weight:NSFontWeightSemibold];
    [p addSubview:b]; return b;
}
static NSTextField *input(NSView *p, NSString *text, NSRect f) {
    NSTextField *v=[[NSTextField alloc] initWithFrame:f]; v.stringValue=text; v.font=[NSFont systemFontOfSize:16];
    v.bezelStyle=NSTextFieldSquareBezel; v.backgroundColor=C(0x101216);v.textColor=C(0xF3F3F3); [p addSubview:v]; return v;
}
static NSTextView *textArea(NSView *p, NSString *text, NSRect f) {
    NSScrollView *sc=[[NSScrollView alloc] initWithFrame:f]; sc.hasVerticalScroller=YES; sc.autohidesScrollers=YES;
    NSTextView *t=[[NSTextView alloc] initWithFrame:NSMakeRect(0,0,f.size.width,f.size.height)];
    t.editable=NO; t.selectable=YES; t.backgroundColor=C(0x101216); t.textColor=C(0xB8BCC4);
    t.font=[NSFont monospacedSystemFontOfSize:12 weight:NSFontWeightRegular]; t.textContainerInset=NSMakeSize(16,16);
    t.autoresizingMask=NSViewWidthSizable; t.verticallyResizable=YES; t.horizontallyResizable=NO;
    t.textContainer.widthTracksTextView=YES; t.string=text; sc.documentView=t; [p addSubview:sc]; return t;
}

// The recent-number controls only select a bet; clicking never starts a round.
@interface RecentNumberButton : CasinoActionButton @end
@implementation RecentNumberButton
- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    NSRect rect=NSInsetRect(self.bounds,2,3);
    unsigned tone=self.tag==0?0x315D50:casino::isRed((int)self.tag)?0x8B1E2D:0x292E38;
    [C(tone) setFill];[[NSBezierPath bezierPathWithRoundedRect:rect xRadius:3 yRadius:3] fill];
    NSDictionary *attributes=@{NSFontAttributeName:[NSFont monospacedDigitSystemFontOfSize:13 weight:NSFontWeightBold],NSForegroundColorAttributeName:C(0xF3F3F3)};
    NSSize size=[self.title sizeWithAttributes:attributes];
    [self.title drawAtPoint:NSMakePoint(NSMidX(rect)-size.width/2,NSMidY(rect)-size.height/2) withAttributes:attributes];
    if(self.highlighted || self.selectedStyle){[C(0xC9A45C) setStroke];NSBezierPath *outline=[NSBezierPath bezierPathWithRoundedRect:rect xRadius:3 yRadius:3];outline.lineWidth=2;[outline stroke];}
}
@end

static int rouletteNumber(const casino::Round& round) {
    const std::string marker="; rezultat: ";const auto position=round.details.find(marker);
    if(position==std::string::npos)return -1;
    std::istringstream input(round.details.substr(position+marker.size()));int number=-1;input>>number;
    return input && number>=0 && number<=36?number:-1;
}

@interface CasinoApp : NSObject <NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate, NSWindowDelegate, NSTextFieldDelegate> {
    std::unique_ptr<casino::Casino> _casino;
    std::vector<casino::bench::Result> _bench;
    std::vector<casino::Round> _rows;
    NSWindow *_window;
    Canvas *_main, *_page;
    NSTextField *_balance, *_rounds, *_profit, *_status, *_stake, *_number, *_search;
    NSPopUpButton *_profiles, *_betType, *_historyFilter, *_searchMethod;
    NSMutableArray<NSButton*> *_nav;
    NSTableView *_table;
    NSString *_root, *_statePath, *_wagerText, *_numberText;
    NSInteger _selectedPage, _rouletteKind, _searchAlgorithm;
    BOOL _benchRunning, _loadFailed, _animating;
    NSTimer *_animationTimer;
    NSButton *_addProfileButton;
    CasinoRouletteWheel *_wheel;
    NSArray<CasinoReelView*> *_reels;
    NSMutableArray<CasinoCardView*> *_playerCards, *_dealerCards;
    NSTextField *_dealerCaption, *_playerCaption, *_handMessage;
    NSMutableArray<CasinoChipButton*> *_chips;
    NSButton *_halfStake, *_doubleStake, *_soundButton;
    CasinoRouletteBettingBoard *_bettingBoard;
    CasinoResultView *_result;
    BOOL _soundEnabled;
    Canvas *_side;
    NSScrollView *_pageScroll;
    NSTextField *_sectionLabel, *_sectionNote, *_brand, *_brandNote, *_sideNote;
    NSMutableArray<Canvas*> *_metricPanels;
    NSView *_gameSurface, *_gameControls;
    NSInteger _lobbyFilter;
    CGFloat _lastLayoutWidth;
    Canvas *_tableExtras;
    NSTextField *_betPreview, *_turnCue;
    NSMutableArray<NSTextField*> *_slotPayoutLabels;
    CasinoSlotLever *_slotLever;
    NSProgressIndicator *_roundProgress;
    CasinoWinCelebration *_celebration;
    NSTimer *_counterTimer;
    id _keyboardMonitor;
    casino::Money _displayedBalance, _displayedNet;
    size_t _presentedRoundCount;
}
@end

@implementation CasinoApp
- (void)applicationDidFinishLaunching:(NSNotification *)n {
    (void)n;
    _casino=std::make_unique<casino::Casino>(); _wagerText=@"10"; _numberText=@"7";
    _root=[NSBundle.mainBundle.bundlePath stringByDeletingLastPathComponent];
    _statePath=[_root stringByAppendingPathComponent:@"data/casino.state"];
    if([NSFileManager.defaultManager fileExistsAtPath:_statePath]) {
        try { _casino->load(_statePath.UTF8String); }
        catch(const std::exception& e) { _loadFailed=YES; [self alert:@"Datele salvate nu au putut fi încărcate" detail:[NSString stringWithFormat:@"%@\nFișierul existent a fost păstrat: %@",S(e.what()),_statePath]]; [NSApp terminate:nil]; return; }
    }
    [NSApp setAppearance:[NSAppearance appearanceNamed:NSAppearanceNameDarkAqua]];
    NSRect visible=NSScreen.mainScreen.visibleFrame;
    CGFloat initialWidth=std::min(CGFloat(1300),visible.size.width-24);
    CGFloat initialHeight=std::min(CGFloat(880),visible.size.height-60);
    _window=[[NSWindow alloc] initWithContentRect:NSMakeRect(0,0,initialWidth,initialHeight) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskMiniaturizable|NSWindowStyleMaskResizable backing:NSBackingStoreBuffered defer:NO];
    _window.minSize=NSMakeSize(940,700);
    _window.title=@"CasinoLab • Casino virtual";_window.delegate=self;_window.releasedWhenClosed=NO;
    _window.backgroundColor=C(0x08090B);[_window center];
    Canvas *root=[[Canvas alloc] initWithFrame:NSMakeRect(0,0,initialWidth,initialHeight)];
    root.wantsLayer=YES;root.layer.backgroundColor=C(0x08090B).CGColor;_window.contentView=root;
    _side=panel(root,NSMakeRect(0,0,196,initialHeight),0x101216,0);
    label(_side,@"C",NSMakeRect(24,22,36,42),31,0xC9A45C,NSFontWeightBlack);
    _brand=label(_side,@"CASINO / LAB",NSMakeRect(26,74,160,23),16,0xF3F3F3,NSFontWeightBold);
    _brandNote=label(_side,@"PRIVATE PLAY. VIRTUAL CREDITS.",NSMakeRect(26,101,160,31),9,0x9297A1,NSFontWeightMedium);
    NSArray *titles=@[@"Lobby",@"Ruletă",@"Blackjack",@"Sloturi",@"Istoric",@"Statistici",@"Algoritmi"];
    const NSInteger pages[]={6,0,1,2,3,4,5};
    _nav=[NSMutableArray array];
    for(NSInteger i=0;i<7;++i){
        NSButton *b=button(_side,titles[i],NSMakeRect(16,158+i*49+(i>3?24:0),164,42),self,@selector(navigate:));
        b.tag=pages[i];b.toolTip=titles[i];[b setAccessibilityLabel:titles[i]];[_nav addObject:b];
    }
    _sideNote=label(_side,@"SIMULATOR EDUCAȚIONAL\n\nCredite exclusiv virtuale.\nProgres salvat pe calculator.",NSMakeRect(24,initialHeight-125,150,94),10,0x9297A1);
    _main=panel(root,NSMakeRect(196,0,initialWidth-196,initialHeight),0x08090B,0);
    _sectionLabel=label(_main,@"LOBBY",NSMakeRect(26,24,380,30),20,0xF3F3F3,NSFontWeightBold);
    _sectionNote=label(_main,@"CASINOLAB / PRIVATE EDITION",NSMakeRect(26,58,400,18),9,0x9297A1,NSFontWeightMedium);
    _soundButton=button(_main,@"Sunet: oprit",NSMakeRect(565,27,110,33),self,@selector(toggleSound:));
    _profiles=[[NSPopUpButton alloc] initWithFrame:NSMakeRect(690,27,162,33) pullsDown:NO];_profiles.target=self;_profiles.action=@selector(changeProfile:);[_main addSubview:_profiles];
    _addProfileButton=button(_main,@"+",NSMakeRect(860,27,40,33),self,@selector(addProfile:));[_addProfileButton setAccessibilityLabel:@"Profil nou"];
    NSArray *metricTitles=@[@"SOLD DISPONIBIL",@"RUNDE FINALIZATE",@"REZULTAT NET"];
    _metricPanels=[NSMutableArray array];
    for(int i=0;i<3;++i){
        Canvas *p=panel(_main,NSMakeRect(24+i*300,96,288,78),0x15181E,4);[_metricPanels addObject:p];
        label(p,metricTitles[i],NSMakeRect(18,12,260,17),9,0x9297A1,NSFontWeightSemibold);
        NSTextField *v=label(p,@"",NSMakeRect(18,34,260,33),25,0xF3F3F3,NSFontWeightMedium);
        v.font=[NSFont monospacedDigitSystemFontOfSize:25 weight:NSFontWeightMedium];
        if(i==0)_balance=v;else if(i==1)_rounds=v;else _profit=v;
    }
    _pageScroll=[[NSScrollView alloc] initWithFrame:NSMakeRect(24,200,906,520)];
    _pageScroll.hasVerticalScroller=YES;_pageScroll.autohidesScrollers=YES;_pageScroll.drawsBackground=NO;_pageScroll.scrollerStyle=NSScrollerStyleOverlay;
    _page=panel(nil,NSMakeRect(0,0,906,520),0x08090B,0);_pageScroll.documentView=_page;[_main addSubview:_pageScroll];
    _status=label(_main,@"Pregătit. Alege o masă din lobby.",NSMakeRect(26,initialHeight-32,900,22),11,0x9297A1);
    _roundProgress=[[NSProgressIndicator alloc] initWithFrame:NSMakeRect(0,0,150,6)];
    _roundProgress.indeterminate=NO;_roundProgress.minValue=0;_roundProgress.maxValue=1;
    _roundProgress.hidden=YES;[_roundProgress setAccessibilityLabel:@"Progresul animației rundei"];[_main addSubview:_roundProgress];
    _selectedPage=_casino->blackjackActive()?1:6;
    __weak CasinoApp *weakSelf=self;
    _keyboardMonitor=[NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskKeyDown handler:^NSEvent*(NSEvent *event){
        CasinoApp *owner=weakSelf;
        return owner && [owner handleGameKey:event]?nil:event;
    }];
    [self layoutShell];
    [self refresh]; [_window makeKeyAndOrderFront:nil]; [NSApp activateIgnoringOtherApps:YES];
}
- (void)layoutShell {
    CGFloat width=_window.contentView.bounds.size.width,height=_window.contentView.bounds.size.height;
    BOOL compact=width<1190;CGFloat rail=compact?76:196,mainWidth=width-rail;
    _side.frame=NSMakeRect(0,0,rail,height);_main.frame=NSMakeRect(rail,0,mainWidth,height);
    _brand.hidden=compact;_brandNote.hidden=compact;_sideNote.hidden=compact;
    _sideNote.frame=NSMakeRect(24,height-122,150,94);
    NSArray *names=@[@"Lobby",@"Ruletă",@"Blackjack",@"Sloturi",@"Istoric",@"Statistici",@"Algoritmi"];
    NSArray *icons=@[@"▦",@"◉",@"♠",@"7",@"◷",@"▥",@"⌘"];
    for(NSUInteger i=0;i<_nav.count;++i){_nav[i].frame=NSMakeRect(compact?12:16,158+i*49+(i>3?24:0),compact?52:164,42);_nav[i].title=compact?icons[i]:names[i];}
    _profiles.frame=NSMakeRect(mainWidth-218,27,158,33);_addProfileButton.frame=NSMakeRect(mainWidth-54,27,30,33);
    _soundButton.frame=NSMakeRect(mainWidth-342,27,112,33);
    _sectionLabel.frame=NSMakeRect(24,24,std::max(CGFloat(180),mainWidth-390),30);
    CGFloat metricWidth=(mainWidth-72)/3;
    for(NSUInteger i=0;i<_metricPanels.count;++i){
        _metricPanels[i].frame=NSMakeRect(24+i*(metricWidth+12),96,metricWidth,78);
        for(NSView *child in _metricPanels[i].subviews){NSRect f=child.frame;f.size.width=metricWidth-36;child.frame=f;}
    }
    _pageScroll.frame=NSMakeRect(24,198,mainWidth-48,std::max(CGFloat(380),height-246));
    NSRect pageFrame=_page.frame;pageFrame.size.width=_pageScroll.contentSize.width;_page.frame=pageFrame;
    _status.frame=NSMakeRect(24,height-31,mainWidth-48,22);
    _roundProgress.frame=NSMakeRect(mainWidth-180,height-22,156,6);
    if(_animating){NSRect f=_status.frame;f.size.width-=180;_status.frame=f;}
}
- (void)layoutPage {
    CGFloat w=_page.bounds.size.width,h=520;BOOL narrow=w<906;
    for(NSView *v in _page.subviews)if([v isKindOfClass:NSTextField.class] && ![(NSTextField*)v isEditable] && v.frame.origin.x==0 && v.frame.origin.y<70){NSRect f=v.frame;f.size.width=std::min(f.size.width,w);v.frame=f;}
    if(_selectedPage<3){
        CGFloat offset=std::max(CGFloat(0),(w-906)/2);
        _gameSurface.frame=NSMakeRect(narrow?(w-574)/2:offset,narrow?154:90,574,432);
        _gameControls.frame=NSMakeRect(narrow?(w-312)/2:offset+594,narrow?604:90,312,432);
        _result.frame=NSMakeRect(narrow?0:w-332,narrow?74:0,narrow?w:332,68);
        for(NSView *v in _page.subviews)if([v isKindOfClass:NSTextField.class] && v.frame.origin.y<70){NSRect f=v.frame;f.size.width=narrow?w:w-356;v.frame=f;}
        _tableExtras.frame=NSMakeRect(narrow?(w-574)/2:offset,narrow?1050:536,narrow?574:906,88);
        h=narrow?1156:644;
    }else if(_selectedPage==3){
        for(NSView *v in _page.subviews){
            NSRect f=v.frame;
            if([v isKindOfClass:NSButton.class] && ((NSButton*)v).action==@selector(exportHistory:))f=NSMakeRect(narrow?0:w-256,narrow?126:82,256,34);
            if([v isKindOfClass:NSScrollView.class])f=NSMakeRect(0,narrow?178:134,w,366);
            if([v isKindOfClass:NSTextField.class] && ![(NSTextField*)v isEditable] && f.origin.y<70)f.size.width=w;
            v.frame=f;
        }
        h=narrow?560:520;
    }else if(_selectedPage==5){h=540;}else if(_selectedPage==6){h=_page.frame.size.height;}
    _page.frame=NSMakeRect(0,0,w,std::max(h,_pageScroll.contentSize.height));
}
- (void)windowDidResize:(NSNotification*)notification {
    (void)notification;if(!_page)return;[self layoutShell];
    if(!_animating && (_selectedPage>=4) && std::fabs(_lastLayoutWidth-_page.bounds.size.width)>1){[self refresh];}
    else [self layoutPage];
    _lastLayoutWidth=_page.bounds.size.width;
}
- (void)filterLobby:(NSButton*)sender {
    _lobbyFilter=sender.tag;[self refresh];
}
- (void)lobbyPage {
    CGFloat w=_page.bounds.size.width;
    BOOL compact=w<900;
    CGFloat heroHeight=compact?222:244;
    Canvas *hero=panel(_page,NSMakeRect(0,0,w,heroHeight),0x101216,5);
    Canvas *accent=panel(hero,NSMakeRect(0,0,3,heroHeight),0x8B1E2D,0);(void)accent;
    label(hero,@"PRIVATE EDITION  /  01",NSMakeRect(28,23,400,18),10,0xC9A45C,NSFontWeightSemibold);
    label(hero,@"MIZA TA.\nRITMUL TĂU.",NSMakeRect(26,51,compact?440:540,compact?90:106),compact?36:42,0xF3F3F3,NSFontWeightBlack);
    label(hero,@"Trei jocuri clasice. O experiență fără distrageri.",NSMakeRect(28,compact?145:166,540,22),12,0x9297A1);
    if(!compact){
        CasinoHeroArtwork *art=[[CasinoHeroArtwork alloc] initWithFrame:NSMakeRect(w-365,14,350,210)];[hero addSubview:art];
    }
    NSButton *start=button(hero,_casino->blackjackActive()?@"Continuă mâna  →":@"Intră la masă  →",NSMakeRect(28,heroHeight-51,174,34),self,@selector(navigate:),YES);start.tag=_casino->blackjackActive()?1:0;
    label(hero,@"EXCLUSIV CREDITE VIRTUALE",NSMakeRect(219,heroHeight-41,270,17),9,0x9297A1,NSFontWeightMedium);
    CGFloat y=heroHeight+29;
    label(_page,@"JOCURILE TALE",NSMakeRect(0,y,340,26),19,0xF3F3F3,NSFontWeightBold);
    label(_page,@"03 / COLECȚIA COMPLETĂ",NSMakeRect(w-235,y+5,235,18),9,0x9297A1,NSFontWeightMedium).alignment=NSTextAlignmentRight;
    y+=40;
    NSArray *filters=@[@"Toate jocurile",@"Jocuri de masă",@"Sloturi"];
    for(NSInteger i=0;i<3;++i){CasinoActionButton*b=(CasinoActionButton*)button(_page,filters[i],NSMakeRect(i*148,y,138,32),self,@selector(filterLobby:));b.tag=i;b.selectedStyle=i==_lobbyFilter;}
    y+=49;
    NSArray *names=@[@"Ruletă europeană",@"Blackjack",@"Golden Seven · sloturi"];
    NSArray *subtitles=@[@"37 de numere · Un singur zero",@"52 de cărți · Dealerul stă la 17",@"Trei role · Cinci simboluri"];
    NSArray *badges=@[@"MASĂ / 01",@"MASĂ / 02",@"SLOTURI / 03"];
    NSInteger columns=compact?2:3,index=0;
    CGFloat gap=14,tileWidth=(w-gap*(columns-1))/columns;
    for(NSInteger game=0;game<3;++game){
        if((_lobbyFilter==1 && game==2)||(_lobbyFilter==2 && game!=2))continue;
        CasinoGameTile *tile=[[CasinoGameTile alloc] initWithFrame:NSMakeRect((index%columns)*(tileWidth+gap),y+(index/columns)*244,tileWidth,230)];
        tile.title=names[game];tile.subtitle=subtitles[game];tile.badge=badges[game];tile.gameIndex=game;
        tile.tag=game;tile.target=self;tile.action=@selector(navigate:);[tile setAccessibilityLabel:[@"Deschide " stringByAppendingString:names[game]]];[_page addSubview:tile];++index;
    }
    y+=((index+columns-1)/columns)*244+22;
    CGFloat colWidth=(w-16)/2;
    Canvas *recent=panel(_page,NSMakeRect(0,y,colWidth,218),0x101216,5);
    label(recent,@"JUCATE RECENT",NSMakeRect(20,17,colWidth-40,23),13,0xF3F3F3,NSFontWeightBold);
    std::array<int,3> counts{{0,0,0}};
    std::array<bool,3> seen{{false,false,false}};int recentIndex=0;
    for(auto i=_casino->history().rbegin();i!=_casino->history().rend();++i){
        if(i->playerId!=_casino->currentPlayer().id)continue;
        int game=i->game=="Ruletă"?0:i->game=="Blackjack"?1:2;++counts[game];
        if(seen[game])continue;seen[game]=true;
        NSButton *b=button(recent,names[game],NSMakeRect(16,52+recentIndex*48,colWidth-32,40),self,@selector(navigate:));b.tag=game;
        ++recentIndex;
    }
    if(!recentIndex)label(recent,@"Mesele tale apar aici după prima rundă.\nAlege un joc din colecție pentru a începe.",NSMakeRect(20,76,colWidth-40,76),13,0x9297A1);
    Canvas *popular=panel(_page,NSMakeRect(colWidth+16,y,colWidth,218),0x101216,5);
    label(popular,@"CELE MAI JUCATE DE TINE",NSMakeRect(20,17,colWidth-40,23),13,0xF3F3F3,NSFontWeightBold);
    std::array<int,3> order{{0,1,2}};
    std::stable_sort(order.begin(),order.end(),[&](int a,int b){return counts[a]>counts[b];});
    int rank=0;
    for(int game:order)if(counts[game]){
        NSString *title=[NSString stringWithFormat:@"%02d   %@  ·  %d %@",rank+1,names[game],counts[game],counts[game]==1?@"rundă":@"runde"];
        NSButton *b=button(popular,title,NSMakeRect(16,52+rank*48,colWidth-32,40),self,@selector(navigate:));b.tag=game;++rank;
    }
    if(!rank)label(popular,@"Clasamentul se formează din rundele\njucate pe profilul tău.",NSMakeRect(20,76,colWidth-40,76),13,0x9297A1);
    y+=238;
    Canvas *lounge=panel(_page,NSMakeRect(0,y,w,120),0x15181E,5);
    label(lounge,@"PRIVATE LOUNGE",NSMakeRect(24,20,240,18),10,0xC9A45C,NSFontWeightSemibold);
    label(lounge,S(_casino->currentPlayer().name),NSMakeRect(24,44,w-340,30),22,0xF3F3F3,NSFontWeightBold);
    label(lounge,@"Profil local · Sold și istoric păstrate între sesiuni",NSMakeRect(24,83,w-340,19),11,0x9297A1);
    NSButton *history=button(lounge,@"Vezi istoricul  →",NSMakeRect(w-276,39,246,40),self,@selector(navigate:));history.tag=3;
    _page.frame=NSMakeRect(0,0,w,y+140);
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)sender { (void)sender; return YES; }
- (NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication *)sender {
    (void)sender;
    if(!_loadFailed && _casino && ![self persist]) {
        NSAlert *a=[[NSAlert alloc] init]; a.messageText=@"Închiderea ar pierde modificările nesalvate"; a.informativeText=@"Poți reveni în aplicație pentru a verifica dosarul proiectului sau închide fără salvare."; [a addButtonWithTitle:@"Rămâi în aplicație"]; [a addButtonWithTitle:@"Închide fără salvare"];
        if([a runModal]==NSAlertFirstButtonReturn) return NSTerminateCancel;
    }
    return NSTerminateNow;
}
- (void)alert:(NSString*)title detail:(NSString*)detail {
    NSAlert *a=[[NSAlert alloc] init]; a.messageText=title; a.informativeText=detail; [a addButtonWithTitle:@"OK"]; [a runModal];
}
- (BOOL)persist {
    if(_loadFailed)return NO;
    NSError *error=nil;
    [NSFileManager.defaultManager createDirectoryAtPath:[_statePath stringByDeletingLastPathComponent] withIntermediateDirectories:YES attributes:nil error:&error];
    if(error) { _status.stringValue=[@"Salvarea a eșuat: " stringByAppendingString:error.localizedDescription]; return NO; }
    try { _casino->save(_statePath.UTF8String); _status.stringValue=@"Salvat local. Poți închide și relua sesiunea, inclusiv mâna de blackjack."; return YES; }
    catch(const std::exception& e) { _status.stringValue=[@"Salvarea a eșuat: " stringByAppendingString:S(e.what())]; return NO; }
}
- (void)refresh {
    if(_animating)return;
    [_counterTimer invalidate];_counterTimer=nil;
    [_celebration removeFromSuperview];_celebration=nil;
    [self layoutShell];
    auto &p=_casino->currentPlayer();
    _displayedBalance=p.balance;_displayedNet=p.paid-p.wagered;_presentedRoundCount=_casino->history().size();
    _balance.stringValue=[money(p.balance) stringByAppendingString:@" cr."];
    _rounds.stringValue=[NSString stringWithFormat:@"%llu",(unsigned long long)p.rounds];
    casino::Money net=p.paid-p.wagered; _profit.stringValue=[NSString stringWithFormat:@"%@%@ cr.",net>0?@"+":@"",money(net)]; _profit.textColor=C(net<0?0xC57D86:net>0?0xC9A45C:0xF3F3F3);
    [_profiles removeAllItems];
    for(const auto &player:_casino->players()) { [_profiles addItemWithTitle:S(player.name)]; _profiles.lastItem.tag=player.id; if(player.id==p.id)[_profiles selectItem:_profiles.lastItem]; }
    for(NSButton *b in _nav) {
        b.enabled=YES;
        ((CasinoActionButton*)b).selectedStyle=b.tag==_selectedPage;
    }
    _profiles.enabled=YES; _addProfileButton.enabled=YES;
    for(NSView *v in [_page.subviews copy]) [v removeFromSuperview];
    _stake=nil; _number=nil; _search=nil; _table=nil; _result=nil; _bettingBoard=nil; _chips=nil;_gameSurface=nil;_gameControls=nil;
    _tableExtras=nil;_betPreview=nil;_turnCue=nil;_slotPayoutLabels=nil;_slotLever=nil;
    _sectionLabel.stringValue=@[@"RULETĂ",@"BLACKJACK",@"SLOTURI",@"ISTORIC",@"STATISTICI",@"ALGORITMI",@"LOBBY"][_selectedPage];
    switch(_selectedPage) { case 0:[self roulettePage];break;case 1:[self blackjackPage];break;case 2:[self slotsPage];break;case 3:[self historyPage];break;case 4:[self statisticsPage];break;case 5:[self algorithmsPage];break;default:[self lobbyPage]; }
    [self layoutPage];
}
- (void)disableControlsIn:(NSView*)view {
    if([view isKindOfClass:NSControl.class]) ((NSControl*)view).enabled=NO;
    for(NSView *child in view.subviews)[self disableControlsIn:child];
}
// Game actions and persistence happen once before presentation starts. Animation
// frames never call the engine or consume random values. Closing mid-animation
// therefore keeps the exact round and can never replay or refund the bet.
- (void)animateFor:(double)duration status:(NSString*)status finalStatus:(NSString*)finalStatus update:(void(^)(double))update {
    if(_animating)return;
    [_counterTimer invalidate];_counterTimer=nil;[_celebration removeFromSuperview];_celebration=nil;
    const auto balanceBefore=_displayedBalance,netBefore=_displayedNet;
    const auto previouslyPresented=_presentedRoundCount;
    _animating=YES;
    [self disableControlsIn:_page];
    for(NSButton *b in _nav)b.enabled=NO;
    _profiles.enabled=NO; _addProfileButton.enabled=NO;
    _result.outcome=0;_result.headline=_selectedPage==0?@"BILA ESTE ÎN JOC":_selectedPage==1?@"DEALERUL JOACĂ":@"ROLELE SE ÎNVÂRT";
    _result.detail=@"Așteaptă încheierea animației.";
    _roundProgress.doubleValue=0;_roundProgress.hidden=NO;[self layoutShell];
    _slotLever.spinning=YES;
    if(_turnCue)_turnCue.stringValue=@"●  DEALERUL ÎMPARTE";
    if(_page.bounds.size.width<906 && _gameSurface){
        [_pageScroll.contentView scrollToPoint:NSMakePoint(0,std::max(CGFloat(0),_gameSurface.frame.origin.y-14))];
        [_pageScroll reflectScrolledClipView:_pageScroll.contentView];
    }
    [self playSound:@"Tink"];
    _status.stringValue=status;
    const double start=CACurrentMediaTime();
    update(0);
    __weak CasinoApp *weakSelf=self;
    _animationTimer=[NSTimer timerWithTimeInterval:1.0/60.0 repeats:YES block:^(NSTimer *timer){
        CasinoApp *owner=weakSelf;
        if(!owner){[timer invalidate];return;}
        double elapsed=std::min(duration,CACurrentMediaTime()-start);
        owner->_roundProgress.doubleValue=elapsed/duration;
        update(elapsed);
        if(elapsed>=duration){
            [timer invalidate];owner->_animationTimer=nil;owner->_animating=NO;
            owner->_roundProgress.hidden=YES;
            [owner refresh];owner->_status.stringValue=finalStatus;
            [owner animateCountersFromBalance:balanceBefore net:netBefore];
            if(owner->_page.bounds.size.width<906){
                [owner->_pageScroll.contentView scrollToPoint:NSZeroPoint];
                [owner->_pageScroll reflectScrolledClipView:owner->_pageScroll.contentView];
            }
            if(owner->_casino->history().size()>previouslyPresented && !(owner->_selectedPage==1 && owner->_casino->blackjackActive())){
                const auto &r=owner->_casino->history().back();
                if(r.playerId==owner->_casino->currentPlayer().id && r.payout>r.wager){
                    [owner playSound:@"Glass"];
                    owner->_celebration=[[CasinoWinCelebration alloc] initWithFrame:owner->_gameSurface.bounds];
                    [owner->_gameSurface addSubview:owner->_celebration];
                    [owner->_celebration startWithAmount:money(r.payout-r.wager)];
                }
            }
        }
    }];
    [NSRunLoop.mainRunLoop addTimer:_animationTimer forMode:NSRunLoopCommonModes];
}
- (void)rememberInput { if(_stake) _wagerText=_stake.stringValue; if(_number) _numberText=_number.stringValue; }
- (void)applicationWillTerminate:(NSNotification*)notification {
    (void)notification;[_animationTimer invalidate];[_counterTimer invalidate];
    if(_keyboardMonitor){[NSEvent removeMonitor:_keyboardMonitor];_keyboardMonitor=nil;}
}
- (BOOL)handleGameKey:(NSEvent*)event {
    if(event.window!=_window || !_window.isKeyWindow || NSApp.modalWindow || _window.attachedSheet || _selectedPage>2)return NO;
    if(event.modifierFlags&(NSEventModifierFlagCommand|NSEventModifierFlagControl|NSEventModifierFlagOption))return NO;
    NSResponder *focus=_window.firstResponder;
    if([focus isKindOfClass:NSTextView.class] || [focus isKindOfClass:NSTextField.class])return NO;
    NSString *key=event.charactersIgnoringModifiers.lowercaseString;
    BOOL space=[key isEqualToString:@" "],hit=[key isEqualToString:@"h"],stand=[key isEqualToString:@"s"];
    if(!space && !hit && !stand)return NO;
    if(space && [focus isKindOfClass:NSButton.class])return NO; // Preserve keyboard activation of the focused control.
    if(_animating)return YES;
    BOOL active=_casino->blackjackActive();
    if((_selectedPage!=1 && active) || (_selectedPage==1 && ((space&&active)||((hit||stand)&&!active))))return NO;
    if(_selectedPage!=1 && !space)return NO;
    if(event.isARepeat)return YES;
    if(_selectedPage==0)[self spinRoulette:nil];
    else if(_selectedPage==2)[self spinSlots:nil];
    else if(hit)[self hit:nil];else if(stand)[self stand:nil];else [self startBlackjack:nil];
    return YES;
}
- (void)animateCountersFromBalance:(casino::Money)balance net:(casino::Money)net {
    const auto targetBalance=_displayedBalance,targetNet=_displayedNet;
    if(NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion || (balance==targetBalance && net==targetNet))return;
    const double started=CACurrentMediaTime();__weak CasinoApp *weakSelf=self;
    _counterTimer=[NSTimer timerWithTimeInterval:1.0/60.0 repeats:YES block:^(NSTimer *timer){
        CasinoApp *owner=weakSelf;if(!owner){[timer invalidate];return;}
        double progress=std::min(1.0,(CACurrentMediaTime()-started)/0.6),eased=1-std::pow(1-progress,3);
        casino::Money b=balance+std::llround((targetBalance-balance)*eased),n=net+std::llround((targetNet-net)*eased);
        owner->_balance.stringValue=[money(b) stringByAppendingString:@" cr."];
        owner->_profit.stringValue=[NSString stringWithFormat:@"%@%@ cr.",n>0?@"+":@"",money(n)];
        if(progress>=1){[timer invalidate];owner->_counterTimer=nil;}
    }];
    [NSRunLoop.mainRunLoop addTimer:_counterTimer forMode:NSRunLoopCommonModes];
}
- (void)tableExtrasFor:(NSInteger)game {
    _tableExtras=panel(_page,NSMakeRect(0,536,906,88),0x101216,4);
    if(game==0){
        label(_tableExtras,@"ULTIMELE NUMERE",NSMakeRect(16,9,170,16),9,0x9297A1,NSFontWeightSemibold);
        label(_tableExtras,@"Clic pentru selecție · Spațiu pentru rotire",NSMakeRect(194,9,356,16),10,0x9297A1).alignment=NSTextAlignmentRight;
        int index=0;
        for(auto it=_casino->history().rbegin();it!=_casino->history().rend() && index<10;++it){
            if(it->playerId!=_casino->currentPlayer().id || it->game!="Ruletă")continue;
            int number=rouletteNumber(*it);if(number<0)continue;
            RecentNumberButton *b=[[RecentNumberButton alloc] initWithFrame:NSMakeRect(16+index*44,33,38,34)];
            b.tag=number;b.title=[NSString stringWithFormat:@"%d",number];b.target=self;b.action=@selector(selectRecentNumber:);
            b.selectedStyle=index==0;b.enabled=!_casino->blackjackActive();
            [b setAccessibilityLabel:[NSString stringWithFormat:@"Selectează numărul %d din istoricul ruletei",number]];
            b.toolTip=@"Selectează acest număr. Rotirea se pornește separat.";[_tableExtras addSubview:b];++index;
        }
        if(!index)label(_tableExtras,@"Numerele apar aici după prima rundă de ruletă.",NSMakeRect(16,38,540,24),12,0x9297A1);
        else label(_tableExtras,@"Cel mai recent →",NSMakeRect(16,69,300,14),9,0x9297A1);
    }else{
        NSString *title=game==1?@"LA MASA DE BLACKJACK":@"MANETA ESTE PREGĂTITĂ";
        NSString *detail=game==1?@"Spațiu: împarte cărțile   ·   H: mai ia o carte   ·   S: mă opresc":@"Trage maneta, apasă butonul sau folosește Spațiu pentru o rotire.";
        label(_tableExtras,title,NSMakeRect(18,12,534,18),10,0xC9A45C,NSFontWeightSemibold);
        label(_tableExtras,detail,NSMakeRect(18,40,536,34),12,0x9297A1);
    }
}
- (void)selectRecentNumber:(NSButton*)sender {
    if(_animating || _casino->blackjackActive())return;
    _rouletteKind=4;_numberText=[NSString stringWithFormat:@"%ld",(long)sender.tag];_number.stringValue=_numberText;
    [_betType selectItemAtIndex:4];_number.enabled=YES;[self syncBettingBoard];[self updateBetPreview];[self playSound:@"Pop"];
    [_pageScroll.contentView scrollToPoint:NSMakePoint(0,std::max(CGFloat(0),_gameSurface.frame.origin.y-14))];
    [_pageScroll reflectScrolledClipView:_pageScroll.contentView];
}
- (void)updateBetPreview {
    if(!_stake)return;
    try{
        auto wager=[self wager];_bettingBoard.wagerCredits=(NSInteger)(wager/100);
        if(wager>_casino->currentPlayer().balance && !_casino->blackjackActive()){
            _bettingBoard.wagerCredits=0;for(NSTextField *v in _slotPayoutLabels)v.stringValue=@"—";
            _betPreview.stringValue=@"Miza depășește soldul disponibil.";_betPreview.textColor=C(0xC57D86);return;
        }
        _betPreview.textColor=C(0xC9A45C);
        if(_selectedPage==0){
            if(_rouletteKind==4){
                std::string number=_numberText.UTF8String;
                if(number.empty() || number.size()>2 || number.find_first_not_of("0123456789")!=std::string::npos || std::stoi(number)>36){
                    _betPreview.stringValue=@"Alege un număr întreg de la 0 la 36.";_betPreview.textColor=C(0xC57D86);return;
                }
            }
            NSString *selection=_rouletteKind==4?[@"Numărul " stringByAppendingString:_numberText]:@[@"Roșu",@"Negru",@"Par",@"Impar"][_rouletteKind];
            _betPreview.stringValue=[NSString stringWithFormat:@"%@ · miză %@ cr.\nPlată posibilă: %@ cr.",selection,money(wager),money(wager*(_rouletteKind==4?36:2))];
        }else if(_selectedPage==2){
            _betPreview.stringValue=[NSString stringWithFormat:@"7 · 7 · 7\nPlată totală: %@ cr.",money(wager*20)];
            const int multipliers[]={20,10,1};
            for(NSUInteger i=0;i<_slotPayoutLabels.count;++i){
                NSTextField *value=_slotPayoutLabels[i];value.stringValue=[money(wager*multipliers[i]) stringByAppendingString:@" cr."];
                value.font=[NSFont monospacedDigitSystemFontOfSize:value.stringValue.length>12?13:18 weight:NSFontWeightBold];
            }
        }
    }catch(const std::exception&){
        _bettingBoard.wagerCredits=0;_betPreview.stringValue=@"Alege o miză întreagă validă.";_betPreview.textColor=C(0xC57D86);
        for(NSTextField *v in _slotPayoutLabels)v.stringValue=@"—";
    }
}
- (void)navigate:(NSButton*)sender {
    if(_animating)return;[self rememberInput];_selectedPage=sender.tag;[self refresh];[_pageScroll.contentView scrollToPoint:NSZeroPoint];[_pageScroll reflectScrolledClipView:_pageScroll.contentView];
    if(!NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion){CATransition *transition=[CATransition animation];transition.type=kCATransitionFade;transition.duration=0.16;[_page.layer addAnimation:transition forKey:@"pageTransition"];}
    _status.stringValue=_casino->blackjackActive()?@"Mâna de blackjack este în curs. Revino la masă pentru a o finaliza.":@"Pregătit. Alege miza și acțiunea dorită.";
}
- (void)changeProfile:(id)sender { (void)sender;if(_animating)return; try { _casino->selectPlayer((int)_profiles.selectedItem.tag); [self persist]; } catch(const std::exception& e){[self alert:@"Profilul nu poate fi schimbat" detail:S(e.what())];} [self refresh]; }
- (void)addProfile:(id)sender {
    (void)sender;
    if(_animating)return;
    if(_casino->blackjackActive()){[self alert:@"Finalizează mâna de blackjack" detail:@"Profilul activ se poate schimba după decontarea rundei."];return;}
    NSAlert *a=[[NSAlert alloc] init]; a.messageText=@"Profil nou"; a.informativeText=@"Fiecare profil începe cu 1 000 de credite virtuale. Introdu numele jucătorului.";
    NSTextField *name=[[NSTextField alloc] initWithFrame:NSMakeRect(0,0,300,26)]; a.accessoryView=name; [a addButtonWithTitle:@"Creează profil"]; [a addButtonWithTitle:@"Renunță"];
    if([a runModal]==NSAlertFirstButtonReturn) {try {int id=_casino->addPlayer(name.stringValue.UTF8String);_casino->selectPlayer(id);[self persist];[self refresh];}catch(const std::exception&e){[self alert:@"Numele nu este valid" detail:S(e.what())];}}
}
- (casino::Money)wager {
    [self rememberInput]; std::string t=_wagerText.UTF8String; size_t pos=0; long long value=0;
    if(t.empty() || t.find_first_not_of("0123456789")!=std::string::npos)throw std::invalid_argument("Introdu o miză întreagă, pozitivă, în credite.");
    try{value=std::stoll(t,&pos);}catch(...){throw std::invalid_argument("Miza introdusă este prea mare.");}
    if(pos!=t.size()||value<=0||value>casino::MaxWager/100)throw std::invalid_argument("Miza trebuie să fie între 1 și 1 000 000 de credite și să nu depășească soldul.");
    return value*100;
}
- (void)playSound:(NSString*)name { if(_soundEnabled)[[NSSound soundNamed:name] play]; }
- (void)toggleSound:(id)sender {
    (void)sender;_soundEnabled=!_soundEnabled;
    _soundButton.title=_soundEnabled?@"Sunet: pornit":@"Sunet: oprit";
    ((CasinoActionButton*)_soundButton).selectedStyle=_soundEnabled;
    [self playSound:@"Tink"];
}
- (void)updateChipSelection {
    for(CasinoChipButton *chip in _chips)
        chip.selectedStyle=[_stake.stringValue isEqualToString:[NSString stringWithFormat:@"%ld",(long)chip.denomination]];
    [self updateBetPreview];
}
- (void)controlTextDidChange:(NSNotification*)notification {
    if(notification.object==_stake){_wagerText=_stake.stringValue;[self updateChipSelection];}
    if(notification.object==_number){
        _numberText=_number.stringValue;
        [self syncBettingBoard];[self updateBetPreview];
    }
}
- (void)chooseChip:(CasinoChipButton*)sender {
    if(_animating||_casino->blackjackActive())return;
    _stake.stringValue=[NSString stringWithFormat:@"%ld",(long)sender.denomination];
    _wagerText=_stake.stringValue;[self updateChipSelection];[self playSound:@"Pop"];
}
- (void)adjustStake:(NSButton*)sender {
    if(_animating||_casino->blackjackActive())return;
    try{
        const auto credits=[self wager]/100;
        const auto limit=std::min(_casino->currentPlayer().balance/100,casino::MaxWager/100);
        if(limit<1)throw std::invalid_argument("Soldul disponibil este sub un credit.");
        const auto value=sender.tag<0?std::max(casino::Money(1),credits/2):std::min(limit,credits*2);
        _stake.stringValue=[NSString stringWithFormat:@"%lld",(long long)value];
        _wagerText=_stake.stringValue;[self updateChipSelection];[self playSound:@"Pop"];
    }catch(const std::exception&e){[self alert:@"Verifică miza" detail:S(e.what())];}
}
- (void)stakeIn:(NSView*)v y:(CGFloat)y {
    label(v,@"MIZA TA · CREDITE VIRTUALE",NSMakeRect(24,y,264,18),10,0x9297A1,NSFontWeightSemibold);
    _stake=input(v,_wagerText,NSMakeRect(24,y+24,144,32));_stake.delegate=self;
    [_stake setAccessibilityLabel:@"Miză în credite"];
    _halfStake=button(v,@"½",NSMakeRect(176,y+24,50,32),self,@selector(adjustStake:));_halfStake.tag=-1;_halfStake.toolTip=@"Înjumătățește miza";
    _doubleStake=button(v,@"2×",NSMakeRect(234,y+24,50,32),self,@selector(adjustStake:));_doubleStake.tag=1;_doubleStake.toolTip=@"Dublează miza, în limita soldului";
    _chips=[NSMutableArray array];
    const NSInteger values[]={1,5,10,25,100};
    for(int i=0;i<5;++i){
        CasinoChipButton *chip=[[CasinoChipButton alloc] initWithFrame:NSMakeRect(23+i*53,y+66,46,46)];
        chip.denomination=values[i];chip.target=self;chip.action=@selector(chooseChip:);
        chip.toolTip=[NSString stringWithFormat:@"Alege miza de %ld credite",(long)values[i]];
        [v addSubview:chip];[_chips addObject:chip];
    }
    BOOL available=!_casino->blackjackActive();_stake.enabled=available;_halfStake.enabled=available;_doubleStake.enabled=available;
    for(CasinoChipButton *chip in _chips)chip.enabled=available;
    [self updateChipSelection];
}
- (const casino::Round*)lastRoundFor:(NSString*)game {
    for(auto i=_casino->history().rbegin();i!=_casino->history().rend();++i)
        if(i->playerId==_casino->currentPlayer().id && S(i->game).length && [S(i->game) isEqualToString:game])return &*i;
    return nullptr;
}
- (int)displayedRouletteNumber {
    const auto *round=[self lastRoundFor:@"Ruletă"];
    return round?rouletteNumber(*round):-1;
}
- (std::array<int,3>)displayedSlots {
    std::array<int,3> symbols{{-1,-1,-1}};
    const auto *round=[self lastRoundFor:@"Sloturi"];
    if(!round)return symbols;
    NSArray<NSString*> *parts=[S(round->details) componentsSeparatedByString:@" | "];
    if(parts.count!=3)return symbols;
    for(size_t i=0;i<3;++i)
        for(size_t j=0;j<casino::slotLabels().size();++j)
            if([parts[i] isEqualToString:S(casino::slotLabels()[j])])symbols[i]=static_cast<int>(j);
    return symbols;
}
- (void)syncBettingBoard {
    std::string text=_numberText.UTF8String;
    int number=-1;
    if(!text.empty() && text.size()<=2 && text.find_first_not_of("0123456789")==std::string::npos){
        number=std::stoi(text);if(number>36)number=-1;
    }
    [_bettingBoard selectBetKind:_rouletteKind number:number];
}
- (void)gameHeader:(NSString*)title subtitle:(NSString*)subtitle game:(NSString*)game {
    label(_page,title,NSMakeRect(0,0,548,34),25,0xF3F3F3,NSFontWeightSemibold);
    label(_page,subtitle,NSMakeRect(0,40,548,28),12,0x9297A1);
    _result=[[CasinoResultView alloc] initWithFrame:NSMakeRect(574,0,332,70)];
    const auto *r=[self lastRoundFor:game];
    if([game isEqualToString:@"Blackjack"] && _casino->blackjackActive()){
        _result.headline=@"MÂNĂ ÎN JOC";_result.detail=[NSString stringWithFormat:@"Miză rezervată: %@ cr.",money(_casino->blackjack().wager)];
    }else if(r){
        auto net=r->payout-r->wager;_result.outcome=(net>0)-(net<0);
        _result.headline=net>0?[NSString stringWithFormat:@"CÂȘTIG +%@ cr.",money(net)]:net<0?[NSString stringWithFormat:@"REZULTAT −%@ cr.",money(-net)]:@"MIZĂ RETURNATĂ";
        _result.detail=[NSString stringWithFormat:@"Ultima rundă · Miză %@ · Plată %@",money(r->wager),money(r->payout)];
    }else{
        _result.headline=@"MASA ESTE DESCHISĂ";_result.detail=@"Alege miza și începe prima rundă.";
    }
    [_page addSubview:_result];
}
- (void)roulettePage {
    [self gameHeader:@"Ruletă europeană" subtitle:@"Așază jetonul pe număr, culoare sau paritate." game:@"Ruletă"];
    CasinoFeltView *table=[[CasinoFeltView alloc] initWithFrame:NSMakeRect(0,76,574,432)];[_page addSubview:table];_gameSurface=table;
    label(table,@"RULETĂ\nEUROPEANĂ",NSMakeRect(26,46,132,48),13,0xC9A45C,NSFontWeightSemibold);
    label(table,@"Număr exact  36×\nCuloare / paritate  2×",NSMakeRect(26,125,137,48),11,0x9297A1);
    label(table,@"UN SINGUR\nZERO",NSMakeRect(430,46,116,48),13,0xC9A45C,NSFontWeightSemibold).alignment=NSTextAlignmentCenter;
    label(table,@"37 de numere\n0 – 36",NSMakeRect(432,125,112,48),12,0x9297A1).alignment=NSTextAlignmentCenter;
    _wheel=[[CasinoRouletteWheel alloc] initWithFrame:NSMakeRect(165,12,244,244)];
    [_wheel showNumber:[self displayedRouletteNumber]];[table addSubview:_wheel];
    _bettingBoard=[[CasinoRouletteBettingBoard alloc] initWithFrame:NSMakeRect(18,264,538,146)];
    [self syncBettingBoard];
    [_bettingBoard showWinningNumber:[self displayedRouletteNumber]];
    _bettingBoard.target=self;_bettingBoard.action=@selector(boardBetChanged:);[table addSubview:_bettingBoard];
    Canvas *controls=panel(_page,NSMakeRect(594,76,312,432),0x15181E);_gameControls=controls;
    label(controls,@"Plasează pariul",NSMakeRect(24,18,265,26),18,0xF3F3F3,NSFontWeightSemibold);
    _betType=[[NSPopUpButton alloc] initWithFrame:NSMakeRect(20,54,268,32) pullsDown:NO];
    [_betType addItemsWithTitles:@[@"Roșu · plată 2×",@"Negru · plată 2×",@"Par · plată 2×",@"Impar · plată 2×",@"Număr exact · plată 36×"]];
    [_betType selectItemAtIndex:_rouletteKind];_betType.target=self;_betType.action=@selector(betChanged:);[controls addSubview:_betType];
    label(controls,@"Număr ales (0–36)",NSMakeRect(24,100,156,22),12,0x9297A1);
    _number=input(controls,_numberText,NSMakeRect(185,95,99,30));_number.delegate=self;_number.enabled=_rouletteKind==4;
    [self stakeIn:controls y:145];
    button(controls,[self lastRoundFor:@"Ruletă"]?@"Rotește din nou  ↻":@"Rotește ruleta  ↻",NSMakeRect(20,285,272,46),self,@selector(spinRoulette:),YES).enabled=!_casino->blackjackActive();
    _betPreview=label(controls,@"",NSMakeRect(24,339,266,43),12,0xC9A45C,NSFontWeightMedium);
    label(controls,@"Un pariu pe rundă. Plata include miza.\nZero pierde culoarea și paritatea.",NSMakeRect(24,390,266,32),10,0x9297A1);
    [self updateBetPreview];[self tableExtrasFor:0];
    if(_casino->blackjackActive())[self disableControlsIn:_bettingBoard];
}
- (void)betChanged:(id)sender {
    (void)sender;if(_animating)return;[self rememberInput];_rouletteKind=_betType.indexOfSelectedItem;
    _number.enabled=_rouletteKind==4;[self syncBettingBoard];[self updateBetPreview];[self playSound:@"Pop"];
}
- (void)boardBetChanged:(CasinoRouletteBettingBoard*)board {
    if(_animating||_casino->blackjackActive())return;
    _rouletteKind=board.selectedKind;_numberText=[NSString stringWithFormat:@"%ld",(long)std::max(NSInteger(0),board.selectedNumber)];
    [_betType selectItemAtIndex:_rouletteKind];_number.stringValue=_numberText;_number.enabled=_rouletteKind==4;[self updateBetPreview];[self playSound:@"Pop"];
}
- (void)spinRoulette:(id)sender {
    (void)sender;if(_animating)return;
    try {
        auto w=[self wager];int n=0;
        if(_rouletteKind==4){
            std::string t=_numberText.UTF8String;
            if(t.empty()||t.find_first_not_of("0123456789")!=std::string::npos)throw std::invalid_argument("Numărul trebuie să fie un întreg între 0 și 36.");
            try{n=std::stoi(t);}catch(...){throw std::invalid_argument("Numărul trebuie să fie între 0 și 36.");}
            if(n>36)throw std::invalid_argument("Numărul trebuie să fie între 0 și 36.");
        }
        auto r=_casino->playRoulette(w,static_cast<casino::RouletteBet>(_rouletteKind),n);
        BOOL saved=[self persist];
        NSString *end=saved?[NSString stringWithFormat:@"%@  ·  Plată: %@ cr.  ·  Net: %@ cr.",S(r.details),money(r.payout),money(r.payout-r.wager)]:_status.stringValue;
        CasinoRouletteWheel *wheel=_wheel;
        [wheel beginSpinToNumber:_casino->lastRouletteNumber()];
        __block int tick=0;__weak CasinoApp *weakSelf=self;
        [self animateFor:3.4 status:@"Ruleta se învârte… așteaptă oprirea bilei." finalStatus:end update:^(double elapsed){
            [wheel setSpinProgress:elapsed/3.4];
            int next=(int)(12*(1-std::pow(1-elapsed/3.4,2)));if(next>tick){tick=next;[weakSelf playSound:@"Tink"];}
        }];
    }
    catch(const std::exception&e){[self alert:@"Pariul nu a fost plasat" detail:S(e.what())];}
}
- (void)cards:(const std::vector<casino::Card>&)cards in:(NSView*)v y:(CGFloat)y hide:(BOOL)hide into:(NSMutableArray<CasinoCardView*>*)views {
    if(cards.empty()){label(v,@"Cărțile vor fi împărțite la începutul rundei.",NSMakeRect(28,y+20,510,34),14,0x9297A1);return;}
    CGFloat step=std::min(72.0,490.0/std::max(size_t(1),cards.size()));
    for(size_t i=0;i<cards.size();++i){
        CasinoCardView *card=[[CasinoCardView alloc] initWithFrame:NSMakeRect(28+i*step,y,62,86)];
        [card showRank:cards[i].rank suit:cards[i].suit faceDown:hide&&i==1];
        [v addSubview:card];[views addObject:card];
    }
}
- (void)blackjackPage {
    auto b=_casino->blackjack();
    if(!b.active){
        // The engine retains one completed hand; never display another profile's cards.
        for(auto i=_casino->history().rbegin();i!=_casino->history().rend();++i)if(i->game=="Blackjack"){
            if(i->playerId!=_casino->currentPlayer().id)b=casino::BlackjackState{};
            break;
        }
    }else _wagerText=[NSString stringWithFormat:@"%lld",(long long)(b.wager/100)];
    [self gameHeader:@"Blackjack · masa de 21" subtitle:@"O carte în plus sau te oprești? Tu alegi." game:@"Blackjack"];
    CasinoFeltView *table=[[CasinoFeltView alloc] initWithFrame:NSMakeRect(0,76,574,432)];[_page addSubview:table];_gameSurface=table;
    label(table,@"BLACKJACK  PAYS  3 : 2",NSMakeRect(126,153,330,24),14,0x9297A1,NSFontWeightSemibold).alignment=NSTextAlignmentCenter;
    _playerCards=[NSMutableArray array];_dealerCards=[NSMutableArray array];
    CasinoCardView *deck=[[CasinoCardView alloc] initWithFrame:NSMakeRect(484,54,62,86)];
    [deck showRank:1 suit:0 faceDown:YES];[table addSubview:deck];
    label(table,@"PACHET",NSMakeRect(480,27,74,20),10,0x9297A1).alignment=NSTextAlignmentCenter;
    NSString *dealer=b.active?@"DEALER · o carte ascunsă":[NSString stringWithFormat:@"DEALER%@",b.dealer.empty()?@"":[NSString stringWithFormat:@" · %d puncte",casino::handValue(b.dealer)]];
    _dealerCaption=label(table,dealer,NSMakeRect(28,22,430,22),12,0x9297A1,NSFontWeightSemibold);[self cards:b.dealer in:table y:60 hide:b.active into:_dealerCards];
    _playerCaption=label(table,[NSString stringWithFormat:@"MÂNA TA%@",b.player.empty()?@"":[NSString stringWithFormat:@" · %d puncte",casino::handValue(b.player)]],NSMakeRect(28,180,520,22),12,0x9297A1,NSFontWeightSemibold);[self cards:b.player in:table y:218 hide:NO into:_playerCards];
    _turnCue=label(table,b.active?@"●  E RÂNDUL TĂU":@"●  MASA ESTE PREGĂTITĂ",NSMakeRect(28,317,518,18),10,0xC9A45C,NSFontWeightSemibold);
    _playerCaption.textColor=C(b.active?0xC9A45C:0x9297A1);
    _handMessage=label(table,b.active?@"Mai iei o carte sau te oprești?":b.message.empty()?@"Apropie-te de 21 fără să depășești.":S(b.message),NSMakeRect(28,347,518,60),17,0xF3F3F3,NSFontWeightMedium);
    Canvas *controls=panel(_page,NSMakeRect(594,76,312,432),0x15181E);_gameControls=controls;[self stakeIn:controls y:20];
    button(controls,b.finished?@"O mână nouă  ↻":@"Împarte cărțile",NSMakeRect(20,151,272,44),self,@selector(startBlackjack:),!b.active).enabled=!b.active;
    button(controls,@"Mai ia o carte",NSMakeRect(20,209,272,42),self,@selector(hit:),b.active).enabled=b.active;
    button(controls,@"Mă opresc",NSMakeRect(20,261,272,42),self,@selector(stand:)).enabled=b.active;
    label(controls,@"Victorie 2× · Blackjack natural 2,5×\nEgalitate: miza se întoarce.\nDealerul se oprește la 17 (inclusiv soft 17).\nFără split, double sau asigurare.",NSMakeRect(24,331,267,85),11,0x9297A1);
    [self tableExtrasFor:1];
}
- (void)animateBlackjackFrom:(const casino::BlackjackState&)before initialDeal:(BOOL)initialDeal {
    const auto after=_casino->blackjack();
    BOOL saved=[self persist];
    NSString *end=saved?(after.active?@"Alege «Mai ia o carte» sau «Mă opresc».":
        [NSString stringWithFormat:@"%@  ·  Plată: %@ cr.  ·  Net: %@ cr.",S(after.message),money(after.payout),money(after.payout-after.wager)]):_status.stringValue;
    // Rebuild the table only; counters keep their previous values until the final
    // frame, so a settled win or loss is not revealed before the card sequence.
    for(NSView *v in [_page.subviews copy])[v removeFromSuperview];
    [self blackjackPage];[self layoutPage];
    NSArray<CasinoCardView*> *players=[_playerCards copy], *dealers=[_dealerCards copy];
    NSMutableArray<NSValue*> *playerTargets=[NSMutableArray array], *dealerTargets=[NSMutableArray array];
    for(CasinoCardView *v in players)[playerTargets addObject:[NSValue valueWithRect:v.frame]];
    for(CasinoCardView *v in dealers)[dealerTargets addObject:[NSValue valueWithRect:v.frame]];
    const size_t oldPlayers=initialDeal?0:before.player.size(), oldDealers=initialDeal?0:before.dealer.size();
    const BOOL tookCard=!initialDeal && after.player.size()>before.player.size();
    const double revealStart=initialDeal?1.48:(tookCard?0.76:0.08);
    const double extraDealerStart=revealStart+0.60;
    double duration=initialDeal?1.45:0.72;
    if(!after.active){
        duration=revealStart+0.72;
        if(after.dealer.size()>2)duration=extraDealerStart+(after.dealer.size()-3)*0.48+0.68;
    }
    NSTextField *playerCaption=_playerCaption,*dealerCaption=_dealerCaption,*message=_handMessage;
    NSString *phase=initialDeal?@"Se împart cărțile…":tookCard?@"Primești o carte…":@"Dealerul își întoarce cartea…";
    message.stringValue=phase;
    __block size_t previousVisible=0;__weak CasinoApp *weakSelf=self;
    [self animateFor:duration status:phase finalStatus:end update:^(double elapsed){
        size_t visiblePlayers=0,visibleDealers=0;
        for(size_t i=0;i<players.count;++i){
            CasinoCardView *v=players[i];NSRect target=playerTargets[i].rectValue;
            const BOOL isNew=i>=oldPlayers;
            double start=initialDeal?0.05+i*0.50:0.05;
            double p=isNew?std::clamp((elapsed-start)/0.48,0.0,1.0):1.0;
            v.hidden=isNew&&elapsed<start;
            double eased=1-std::pow(1-p,3);
            v.frame=NSMakeRect(484+(target.origin.x-484)*eased,54+(target.origin.y-54)*eased,target.size.width,target.size.height);
            v.alphaValue=isNew?std::min(1.0,p*4):1;
            [v setRevealProgress:isNew?std::clamp((elapsed-start-0.10)/0.34,0.0,1.0):1];
            if(!v.hidden && p>=1)++visiblePlayers;
        }
        const BOOL holeVisible=!after.active && elapsed>=revealStart+0.48;
        for(size_t i=0;i<dealers.count;++i){
            CasinoCardView *v=dealers[i];NSRect target=dealerTargets[i].rectValue;
            const BOOL isNew=i>=oldDealers;
            double start=initialDeal?0.30+i*0.50:extraDealerStart+(static_cast<double>(i)-2)*0.48;
            double p=isNew?std::clamp((elapsed-start)/0.48,0.0,1.0):1.0;
            v.hidden=isNew&&elapsed<start;
            double eased=1-std::pow(1-p,3);
            v.frame=NSMakeRect(484+(target.origin.x-484)*eased,54+(target.origin.y-54)*eased,target.size.width,target.size.height);
            v.alphaValue=isNew?std::min(1.0,p*4):1;
            double flip=i==1?(after.active?0:std::clamp((elapsed-revealStart)/0.48,0.0,1.0)):
                (isNew?std::clamp((elapsed-start-0.10)/0.34,0.0,1.0):1);
            [v setRevealProgress:flip];
            if(!v.hidden && p>=1)++visibleDealers;
        }
        std::vector<casino::Card> shownPlayer(after.player.begin(),after.player.begin()+visiblePlayers);
        playerCaption.stringValue=visiblePlayers?[NSString stringWithFormat:@"MÂNA TA · %d puncte",casino::handValue(shownPlayer)]:@"MÂNA TA · se împart cărțile";
        if(holeVisible){
            std::vector<casino::Card> shownDealer(after.dealer.begin(),after.dealer.begin()+visibleDealers);
            dealerCaption.stringValue=[NSString stringWithFormat:@"DEALER · %d puncte",casino::handValue(shownDealer)];
            message.stringValue=after.dealer.size()>2?@"Dealerul își completează mâna…":@"Se dezvăluie mâna dealerului…";
        }else dealerCaption.stringValue=visibleDealers?@"DEALER · o carte ascunsă":@"DEALER · se împart cărțile";
        size_t visible=visiblePlayers+visibleDealers;
        if(visible>previousVisible){previousVisible=visible;[weakSelf playSound:@"Pop"];}
    }];
}
- (void)startBlackjack:(id)sender {
    (void)sender;if(_animating)return;
    try{auto before=_casino->blackjack();_casino->startBlackjack([self wager]);[self animateBlackjackFrom:before initialDeal:YES];}
    catch(const std::exception&e){[self alert:@"Runda nu a început" detail:S(e.what())];}
}
- (void)hit:(id)sender {
    (void)sender;if(_animating)return;
    try{[self rememberInput];auto before=_casino->blackjack();_casino->hit();[self animateBlackjackFrom:before initialDeal:NO];}
    catch(const std::exception&e){[self alert:@"Acțiune indisponibilă" detail:S(e.what())];}
}
- (void)stand:(id)sender {
    (void)sender;if(_animating)return;
    try{[self rememberInput];auto before=_casino->blackjack();_casino->stand();[self animateBlackjackFrom:before initialDeal:NO];}
    catch(const std::exception&e){[self alert:@"Acțiune indisponibilă" detail:S(e.what())];}
}
- (void)slotsPage {
    [self gameHeader:@"Golden Seven · sloturi" subtitle:@"Trei role. Cinci simboluri. O singură linie de plată." game:@"Sloturi"];
    Canvas *table=panel(_page,NSMakeRect(0,76,574,432),0x101216,5);_gameSurface=table;
    table.layer.borderColor=[NSColor colorWithWhite:1 alpha:0.07].CGColor;table.layer.borderWidth=1;
    label(table,@"G O L D E N   S E V E N",NSMakeRect(20,24,534,38),22,0xF3F3F3,NSFontWeightBold).alignment=NSTextAlignmentCenter;
    label(table,@"7  ·  7  ·  7    PLATĂ TOTALĂ 20×",NSMakeRect(25,65,524,23),12,0x9297A1,NSFontWeightSemibold).alignment=NSTextAlignmentCenter;
    NSMutableArray<CasinoReelView*> *reels=[NSMutableArray array];
    const auto *round=[self lastRoundFor:@"Sloturi"];
    const auto symbols=[self displayedSlots];
    for(int i=0;i<3;++i){
        CasinoReelView*r=[[CasinoReelView alloc] initWithFrame:NSMakeRect(26+i*146,113,134,152)];
        [r showSymbol:symbols[i]];
        // Only a net win is highlighted; a refunded pair is a neutral result.
        r.winning=round && round->payout>round->wager;
        [table addSubview:r];[reels addObject:r];
    }
    _reels=reels;
    _slotLever=[[CasinoSlotLever alloc] initWithFrame:NSMakeRect(481,101,64,180)];
    _slotLever.target=self;_slotLever.action=@selector(spinSlots:);_slotLever.enabled=!_casino->blackjackActive();[table addSubview:_slotLever];
    label(table,@"TRAGE ↓",NSMakeRect(476,282,76,20),9,0xC9A45C,NSFontWeightSemibold).alignment=NSTextAlignmentCenter;
    label(table,@"LINIA DE PLATĂ  ━━━━━━━━━━━━━━━",NSMakeRect(26,280,426,24),11,0x9297A1,NSFontWeightSemibold).alignment=NSTextAlignmentCenter;
    NSArray *payTitles=@[@"7 7 7 · 20×",@"ALTE TRIPLE · 10×",@"O PERECHE · 1×"];
    _slotPayoutLabels=[NSMutableArray array];
    for(int i=0;i<3;++i){
        Canvas *pay=panel(table,NSMakeRect(26+i*176,323,170,82),0x15181E,4);
        label(pay,payTitles[i],NSMakeRect(8,12,154,18),10,0x9297A1,NSFontWeightSemibold).alignment=NSTextAlignmentCenter;
        NSTextField *value=label(pay,@"",NSMakeRect(8,34,154,35),19,0xC9A45C,NSFontWeightBold);value.alignment=NSTextAlignmentCenter;
        value.cell.lineBreakMode=NSLineBreakByTruncatingTail;[_slotPayoutLabels addObject:value];
    }
    Canvas *controls=panel(_page,NSMakeRect(594,76,312,432),0x15181E);_gameControls=controls;[self stakeIn:controls y:20];
    button(controls,round?@"Rotește din nou  ↻":@"Rotește rolele  ↻",NSMakeRect(20,151,272,50),self,@selector(spinSlots:),YES).enabled=!_casino->blackjackActive();
    _betPreview=label(controls,@"",NSMakeRect(24,222,264,45),13,0xC9A45C,NSFontWeightSemibold);
    label(controls,@"Plățile se actualizează cu miza aleasă.\nO pereche returnează doar miza.\nSimbolurile distincte plătesc 0.\n\nReturnare teoretică: 96%. Nu prezice rezultatul unei sesiuni.",NSMakeRect(24,286,264,130),11,0x9297A1);
    [self updateBetPreview];[self tableExtrasFor:2];
}
- (void)spinSlots:(id)sender {
    (void)sender;if(_animating)return;
    try{
        auto r=_casino->playSlots([self wager]);BOOL saved=[self persist];
        NSString *end=saved?[NSString stringWithFormat:@"%@  ·  Plată: %@ cr.  ·  Net: %@ cr.",S(r.details),money(r.payout),money(r.payout-r.wager)]:_status.stringValue;
        NSArray<CasinoReelView*> *reels=_reels;
        CasinoSlotLever *lever=_slotLever;__block int stopped=0;__weak CasinoApp *weakSelf=self;
        for(int i=0;i<3;++i)[reels[i] beginSpinToSymbol:_casino->lastSlots()[i]];
        [self animateFor:2.85 status:@"Rolele se învârt… se vor opri pe rând." finalStatus:end update:^(double elapsed){
            [lever setPullProgress:elapsed<0.18?elapsed/0.18:std::max(0.0,1-(elapsed-0.18)/0.50)];
            for(int i=0;i<3;++i)[reels[i] setSpinProgress:std::clamp(elapsed/(1.65+i*0.52),0.0,1.0)];
            int next=elapsed>=2.69?3:elapsed>=2.17?2:elapsed>=1.65?1:0;
            if(next>stopped){stopped=next;[weakSelf playSound:@"Tink"];}
        }];
    }catch(const std::exception&e){[self alert:@"Runda nu a fost jucată" detail:S(e.what())];}
}
- (void)historyPage {
    label(_page,@"Istoricul rundelor",NSMakeRect(0,0,600,36),24,0xFFFFFF,NSFontWeightSemibold);
    label(_page,@"Caută după ID cu Binary Search sau AVL. Dublu clic pe o rundă pentru detalii.",NSMakeRect(0,42,880,24),13,0x9297A1);
    _search=input(_page,@"",NSMakeRect(0,84,140,30));_search.placeholderString=@"ID rundă";button(_page,@"Caută ID",NSMakeRect(147,82,110,34),self,@selector(searchRound:));
    _historyFilter=[[NSPopUpButton alloc] initWithFrame:NSMakeRect(278,82,180,34) pullsDown:NO];[_historyFilter addItemsWithTitles:@[@"Toate jocurile",@"Ruletă",@"Blackjack",@"Sloturi"]];_historyFilter.target=self;_historyFilter.action=@selector(filterHistory:);[_page addSubview:_historyFilter];
    _searchMethod=[[NSPopUpButton alloc] initWithFrame:NSMakeRect(466,82,174,34) pullsDown:NO];
    [_searchMethod addItemsWithTitles:@[@"Binary Search",@"Arbore AVL"]];
    [_searchMethod selectItemAtIndex:_searchAlgorithm];
    [_searchMethod setAccessibilityLabel:@"Metodă de căutare"];
    _searchMethod.target=self;_searchMethod.action=@selector(searchMethodChanged:);[_page addSubview:_searchMethod];
    button(_page,@"Exportă toate profilurile",NSMakeRect(648,82,256,34),self,@selector(exportHistory:));
    NSScrollView *sc=[[NSScrollView alloc] initWithFrame:NSMakeRect(0,134,906,366)];sc.hasVerticalScroller=YES;sc.hasHorizontalScroller=YES;sc.autohidesScrollers=YES;
    _table=[[NSTableView alloc] initWithFrame:sc.bounds];_table.rowHeight=38;_table.backgroundColor=C(0x101216);_table.gridColor=[NSColor colorWithWhite:1 alpha:0.07];_table.usesAlternatingRowBackgroundColors=NO;_table.style=NSTableViewStyleFullWidth;
    NSArray *names=@[@"ID",@"Joc",@"Miză",@"Plată",@"Net",@"Sold",@"Rezultat"];
    CGFloat widths[]={48,100,76,76,76,96,395};
    for(int i=0;i<7;++i){NSTableColumn*c=[[NSTableColumn alloc] initWithIdentifier:[NSString stringWithFormat:@"%d",i]];c.title=names[i];c.width=widths[i];c.editable=NO;((NSTextFieldCell*)c.dataCell).textColor=C(0xF3F3F3);((NSTextFieldCell*)c.dataCell).font=[NSFont monospacedDigitSystemFontOfSize:12 weight:NSFontWeightRegular];[_table addTableColumn:c];}
    _table.dataSource=self;_table.delegate=self;_table.target=self;_table.doubleAction=@selector(roundDetails:);sc.documentView=_table;[_page addSubview:sc];[self filterHistory:nil];
}
- (void)roundDetails:(id)sender {
    (void)sender; NSInteger row=_table.clickedRow;
    if(row<0||(size_t)row>=_rows.size())return;
    const auto&r=_rows[row];
    [self alert:[NSString stringWithFormat:@"Runda %llu · %@",(unsigned long long)r.id,S(r.game)]
        detail:[NSString stringWithFormat:@"%@\n\nProfil: %@\nData (UTC): %@\nMiză: %@ credite\nPlată totală: %@ credite\nRezultat net: %@ credite\nSold după rundă: %@ credite\n\nPlata totală include miza returnată.",S(r.details),S(r.playerName),S(r.timestamp),money(r.wager),money(r.payout),money(r.payout-r.wager),money(r.balanceAfter)]];
}
- (void)filterHistory:(id)sender { (void)sender;_rows.clear();NSInteger filter=_historyFilter.indexOfSelectedItem;for(auto it=_casino->history().rbegin();it!=_casino->history().rend();++it){if(it->playerId!=_casino->currentPlayer().id)continue;NSString*g=S(it->game);if(filter==1&&![g isEqualToString:@"Ruletă"]&&![g isEqualToString:@"Roulette"])continue;if(filter==2&&![g isEqualToString:@"Blackjack"])continue;if(filter==3&&![g isEqualToString:@"Sloturi"]&&![g isEqualToString:@"Slots"])continue;_rows.push_back(*it);}[_table reloadData];if(_rows.empty())_status.stringValue=@"Nu există runde finalizate pentru selecția curentă."; }
- (NSInteger)numberOfRowsInTableView:(NSTableView*)table { (void)table;return _rows.size(); }
- (id)tableView:(NSTableView*)table objectValueForTableColumn:(NSTableColumn*)col row:(NSInteger)row { (void)table;if(row<0||(size_t)row>=_rows.size())return @"";const auto&r=_rows[row];switch(col.identifier.intValue){case 0:return [NSString stringWithFormat:@"%llu",(unsigned long long)r.id];case 1:return S(r.game);case 2:return money(r.wager);case 3:return money(r.payout);case 4:return money(r.payout-r.wager);case 5:return money(r.balanceAfter);default:return S(r.details);} }
- (void)searchMethodChanged:(id)sender {
    (void)sender;_searchAlgorithm=_searchMethod.indexOfSelectedItem;
}
- (void)searchRound:(id)sender {
    (void)sender;
    try{
        std::string t=_search.stringValue.UTF8String;
        if(t.empty()||t.find_first_not_of("0123456789")!=std::string::npos)
            throw std::invalid_argument("Introdu un ID numeric pozitiv.");
        uint64_t id=0;
        try{id=std::stoull(t);}catch(const std::out_of_range&){
            throw std::invalid_argument("ID-ul introdus este prea mare.");
        }
        if(id==0)throw std::invalid_argument("ID-urile rundelor încep de la 1.");
        // Binary Search works directly on the ascending history vector. The
        // reverse chronological table is only a presentation of that history.
        const auto*r=_searchAlgorithm==0?_casino->findRoundBinary(id):_casino->findRound(id);
        _rows.clear();
        if(r&&r->playerId==_casino->currentPlayer().id)_rows.push_back(*r);
        [_table reloadData];
        _status.stringValue=_rows.empty()?@"ID-ul nu a fost găsit în istoricul acestui profil.":
            _searchAlgorithm==0?@"Rundă găsită prin Binary Search în istoricul ordonat după ID.":
                                @"Rundă găsită în indexul arborelui AVL.";
    }catch(const std::exception&e){[self alert:@"Căutare invalidă" detail:S(e.what())];}
}
- (void)exportHistory:(id)sender { (void)sender;NSSavePanel *p=[NSSavePanel savePanel];p.nameFieldStringValue=@"istoric_casino.csv";p.directoryURL=[NSURL fileURLWithPath:_root];if([p runModal]==NSModalResponseOK){try{_casino->exportCSV(p.URL.path.UTF8String);_status.stringValue=@"Istoricul tuturor profilurilor a fost exportat.";}catch(const std::exception&e){[self alert:@"Exportul a eșuat" detail:S(e.what())];}} }
- (void)statisticsPage {
    CGFloat w=_page.bounds.size.width;
    auto&p=_casino->currentPlayer();label(_page,@"Statistici și clasament",NSMakeRect(0,0,800,36),24,0xFFFFFF,NSFontWeightSemibold);
    label(_page,@"Statistici calculate din rundele finalizate. Clasamentul ordonează rezultatul net.",NSMakeRect(0,42,900,24),13,0x9297A1);
    NSArray *titles=@[@"VICTORII",@"PIERDERI",@"EGALITĂȚI"];
    uint64_t counts[]={p.wins,p.losses,p.pushes};
    for(int i=0;i<3;++i){Canvas*v=panel(_page,NSMakeRect(i*(w+12)/3,84,(w-24)/3,94),0x15181E);label(v,titles[i],NSMakeRect(20,15,250,18),10,0x9297A1,NSFontWeightSemibold);label(v,[NSString stringWithFormat:@"%llu",(unsigned long long)counts[i]],NSMakeRect(20,42,250,40),29,0xF3F3F3,NSFontWeightSemibold);}
    Canvas *totals=panel(_page,NSMakeRect(0,198,350,302),0x15181E);
    label(totals,@"Bilanțul profilului",NSMakeRect(22,20,300,28),19,0xF3F3F3,NSFontWeightSemibold);
    NSString*t=[NSString stringWithFormat:@"Total mizat: %@ cr.\nTotal returnat: %@ cr.\nRunde cu profit: %.1f%%\n\nVictorie = plată mai mare decât miza.\nEgalitate = plată egală cu miza.\n\nMizele rundelor active sunt rezervate și apar în statistici la finalizare.",money(p.wagered),money(p.paid),p.rounds?100.0*p.wins/p.rounds:0.0];
    label(totals,t,NSMakeRect(22,65,306,215),14,0x9297A1);
    Canvas *rank=panel(_page,NSMakeRect(370,198,w-370,302),0x15181E);label(rank,@"Clasamentul profilurilor locale",NSMakeRect(22,20,w-414,50),19,0xF3F3F3,NSFontWeightSemibold);
    NSMutableString*lines=[NSMutableString string];int i=1;for(const auto&player:_casino->leaderboard()){[lines appendFormat:@"%d.  %@\n     Net %@ cr.   ·   %llu runde\n\n",i++,S(player.name),money(player.paid-player.wagered),(unsigned long long)player.rounds];}
    textArea(rank,lines,NSMakeRect(18,76,w-406,205));
}
- (void)algorithmsPage {
    label(_page,@"Laborator de algoritmi",NSMakeRect(0,0,800,36),24,0xFFFFFF,NSFontWeightSemibold);
    label(_page,@"Insertion Sort · Merge Sort · Heap Sort — aceeași problemă și aceleași date.",NSMakeRect(0,42,900,24),13,0x9297A1);
    button(_page,_benchRunning?@"Experiment în curs…":@"Rulează experimentul",NSMakeRect(0,82,240,42),self,@selector(runBenchmark:),YES).enabled=!_benchRunning;
    button(_page,@"Exportă rezultate CSV",NSMakeRect(258,82,220,42),self,@selector(exportBenchmark:)).enabled=!_bench.empty();
    label(_page,@"Seed 42 · 5 repetări · mediană · 3 dimensiuni",NSMakeRect(0,133,_page.bounds.size.width,22),12,0x9297A1);
    NSString *t=_bench.empty()?@"Experiment reproductibil\n\nSunt sortate valori sintetice ale rezultatelor nete, în trei distribuții:\naleatoare, deja ordonate și invers ordonate.\n\nDimensiuni: 250, 1 000 și 4 000 de elemente.\nDatele se generează și se copiază înaintea cronometrării.\nRezultatele sunt verificate față de o sortare de referință.\nComparațiile sunt numărate separat de măsurarea timpilor.\n\nInsertion Sort: O(n²) în cazul mediu și defavorabil, O(n) pe date ordonate.\nMerge Sort și Heap Sort: O(n log n) în cazul defavorabil.\n\nTimpii depind de calculator și de compilator. Experimentul susține\nanaliza complexității, fără să înlocuiască demonstrația matematică.":S(casino::bench::describe(_bench));
    textArea(_page,t,NSMakeRect(0,168,_page.bounds.size.width,356));
}
- (void)runBenchmark:(id)sender {
    (void)sender;if(_benchRunning)return;_benchRunning=YES;[self refresh];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{
        auto result=std::make_shared<std::vector<casino::bench::Result>>();std::string error;
        try{*result=casino::bench::run(42);}catch(const std::exception&e){error=e.what();}
        dispatch_async(dispatch_get_main_queue(),^{self->_benchRunning=NO;if(error.empty()){self->_bench=*result;if(!self->_animating)self->_status.stringValue=@"Experiment încheiat. Toate sortările au fost verificate.";}else{[self alert:@"Experimentul a eșuat" detail:S(error)];}if(self->_selectedPage==5)[self refresh];});
    });
}
- (void)exportBenchmark:(id)sender { (void)sender;if(_bench.empty())return;NSSavePanel*p=[NSSavePanel savePanel];p.nameFieldStringValue=@"rezultate_algoritmi.csv";p.directoryURL=[NSURL fileURLWithPath:_root];if([p runModal]==NSModalResponseOK){try{casino::bench::exportCSV(_bench,p.URL.path.UTF8String);_status.stringValue=@"Rezultatele experimentului au fost exportate.";}catch(const std::exception&e){[self alert:@"Exportul a eșuat" detail:S(e.what())];}} }
@end

int main(int argc, const char *argv[]) {
    (void)argc;(void)argv;
    @autoreleasepool {
        NSApplication *app=[NSApplication sharedApplication]; [app setActivationPolicy:NSApplicationActivationPolicyRegular];
        NSMenu *menu=[[NSMenu alloc] init];NSMenuItem *item=[[NSMenuItem alloc] init];[menu addItem:item];NSMenu *sub=[[NSMenu alloc] initWithTitle:@"CasinoLab"];[sub addItemWithTitle:@"Închide CasinoLab" action:@selector(terminate:) keyEquivalent:@"q"];item.submenu=sub;
        NSMenuItem *editItem=[[NSMenuItem alloc] init];[menu addItem:editItem];NSMenu *edit=[[NSMenu alloc] initWithTitle:@"Editare"];[edit addItemWithTitle:@"Copiază" action:@selector(copy:) keyEquivalent:@"c"];[edit addItemWithTitle:@"Lipește" action:@selector(paste:) keyEquivalent:@"v"];[edit addItemWithTitle:@"Selectează tot" action:@selector(selectAll:) keyEquivalent:@"a"];editItem.submenu=edit;app.mainMenu=menu;
        CasinoApp *delegate=[[CasinoApp alloc] init];app.delegate=delegate;[app run];
    }return 0;
}
