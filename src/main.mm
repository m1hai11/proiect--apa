#import <Cocoa/Cocoa.h>
#include "casino.hpp"
#include "benchmarks.hpp"
#include <memory>
#include <sstream>
#include <iomanip>
#include <filesystem>
#include <algorithm>
#include <stdexcept>

static NSString *S(const std::string& s) { NSString *value=[NSString stringWithUTF8String:s.c_str()]; return value ? value : @""; }
static NSColor *C(unsigned rgb) { return [NSColor colorWithSRGBRed:((rgb>>16)&255)/255.0 green:((rgb>>8)&255)/255.0 blue:(rgb&255)/255.0 alpha:1]; }
static NSString *money(casino::Money v) { return [NSString stringWithFormat:@"%.2f", v/100.0]; }
@interface Canvas : NSView @end
@implementation Canvas
- (BOOL)isFlipped { return YES; }
@end
static Canvas *panel(NSView *parent, NSRect frame, unsigned color, CGFloat radius=16) {
    Canvas *v=[[Canvas alloc] initWithFrame:frame]; v.wantsLayer=YES;
    v.layer.backgroundColor=C(color).CGColor; v.layer.cornerRadius=radius; [parent addSubview:v]; return v;
}
static NSTextField *label(NSView *p, NSString *text, NSRect f, CGFloat size=14, unsigned color=0xE9EDF4, NSFontWeight weight=NSFontWeightRegular) {
    NSTextField *v=[NSTextField wrappingLabelWithString:text]; v.frame=f;
    v.font=[NSFont systemFontOfSize:size weight:weight]; v.textColor=C(color); v.maximumNumberOfLines=0; [p addSubview:v]; return v;
}
static NSButton *button(NSView *p, NSString *text, NSRect f, id target, SEL action, BOOL primary=NO) {
    NSButton *b=[NSButton buttonWithTitle:text target:target action:action]; b.frame=f;
    b.bezelStyle=NSBezelStyleRounded; b.font=[NSFont systemFontOfSize:14 weight:NSFontWeightSemibold];
    if(primary) b.bezelColor=C(0x2EBB9A); [p addSubview:b]; return b;
}
static NSTextField *input(NSView *p, NSString *text, NSRect f) {
    NSTextField *v=[[NSTextField alloc] initWithFrame:f]; v.stringValue=text; v.font=[NSFont systemFontOfSize:16];
    v.bezelStyle=NSTextFieldRoundedBezel; [p addSubview:v]; return v;
}
static NSTextView *textArea(NSView *p, NSString *text, NSRect f) {
    NSScrollView *sc=[[NSScrollView alloc] initWithFrame:f]; sc.hasVerticalScroller=YES; sc.autohidesScrollers=YES;
    NSTextView *t=[[NSTextView alloc] initWithFrame:NSMakeRect(0,0,f.size.width,f.size.height)];
    t.editable=NO; t.selectable=YES; t.backgroundColor=C(0x18212E); t.textColor=C(0xD2DBE8);
    t.font=[NSFont monospacedSystemFontOfSize:12 weight:NSFontWeightRegular]; t.textContainerInset=NSMakeSize(16,16);
    t.autoresizingMask=NSViewWidthSizable; t.verticallyResizable=YES; t.horizontallyResizable=NO;
    t.textContainer.widthTracksTextView=YES; t.string=text; sc.documentView=t; [p addSubview:sc]; return t;
}

@interface CasinoApp : NSObject <NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate, NSWindowDelegate> {
    std::unique_ptr<casino::Casino> _casino;
    std::vector<casino::bench::Result> _bench;
    std::vector<casino::Round> _rows;
    NSWindow *_window;
    Canvas *_main, *_page;
    NSTextField *_balance, *_rounds, *_profit, *_status, *_stake, *_number, *_search;
    NSPopUpButton *_profiles, *_betType, *_historyFilter;
    NSMutableArray<NSButton*> *_nav;
    NSTableView *_table;
    NSString *_root, *_statePath, *_wagerText, *_numberText;
    NSInteger _selectedPage, _rouletteKind;
    BOOL _benchRunning, _loadFailed;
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
    _window=[[NSWindow alloc] initWithContentRect:NSMakeRect(0,0,1180,790) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskMiniaturizable backing:NSBackingStoreBuffered defer:NO];
    _window.title=@"CasinoLab • Simulator educațional"; _window.delegate=self; _window.releasedWhenClosed=NO;
    [_window center];
    Canvas *root=[[Canvas alloc] initWithFrame:NSMakeRect(0,0,1180,790)]; root.wantsLayer=YES; root.layer.backgroundColor=C(0x101722).CGColor; _window.contentView=root;
    Canvas *side=panel(root,NSMakeRect(0,0,220,790),0x141E2B,0);
    label(side,@"♠",NSMakeRect(26,25,44,50),40,0x52D0AF,NSFontWeightBold);
    label(side,@"CasinoLab",NSMakeRect(76,31,132,30),23,0xFFFFFF,NSFontWeightBold);
    label(side,@"ÎNVAȚĂ PRIN SIMULARE",NSMakeRect(27,88,185,20),10,0x8F9CAD,NSFontWeightSemibold);
    NSArray *titles=@[@"01   Ruletă",@"02   Blackjack",@"03   Sloturi",@"04   Istoric",@"05   Statistici",@"06   Algoritmi"];
    _nav=[NSMutableArray array];
    for(NSInteger i=0;i<6;++i) { NSButton *b=button(side,titles[i],NSMakeRect(18,146+i*54,184,40),self,@selector(navigate:)); b.tag=i; [_nav addObject:b]; }
    label(side,@"PROIECT DE ECHIPĂ",NSMakeRect(28,657,175,18),10,0x8F9CAD,NSFontWeightSemibold);
    label(side,@"Credite exclusiv virtuale\nDate păstrate pe calculator",NSMakeRect(28,685,175,46),12,0xA9B6C7);
    label(side,@"C++  ·  Simulare & algoritmi",NSMakeRect(28,751,182,20),11,0x61758C);
    _main=panel(root,NSMakeRect(220,0,960,790),0x101722,0);
    label(_main,@"Laboratorul tău de jocuri",NSMakeRect(28,25,555,38),28,0xF7F9FC,NSFontWeightBold);
    label(_main,@"Explorează regulile. Urmărește rezultatele. Compară algoritmii.",NSMakeRect(30,70,620,24),13,0x9CAABD);
    _profiles=[[NSPopUpButton alloc] initWithFrame:NSMakeRect(690,28,162,32) pullsDown:NO]; _profiles.target=self; _profiles.action=@selector(changeProfile:); [_main addSubview:_profiles];
    button(_main,@"+",NSMakeRect(860,28,62,32),self,@selector(addProfile:));
    NSArray *metricTitles=@[@"SOLD VIRTUAL",@"RUNDE FINALIZATE",@"REZULTAT NET"];
    for(int i=0;i<3;++i) { Canvas *p=panel(_main,NSMakeRect(28+i*306,112,294,88),0x1B2635); label(p,metricTitles[i],NSMakeRect(18,14,260,18),10,0x93A5BA,NSFontWeightSemibold); NSTextField *v=label(p,@"",NSMakeRect(18,39,260,36),25,0xEAF3FA,NSFontWeightSemibold); if(i==0)_balance=v; else if(i==1)_rounds=v; else _profit=v; }
    _page=panel(_main,NSMakeRect(28,218,906,520),0x101722,0);
    _status=label(_main,@"Pregătit. Alege un joc pentru a începe.",NSMakeRect(30,754,900,24),12,0x92A5B9);
    if(_casino->blackjackActive()) _selectedPage=1;
    [self refresh]; [_window makeKeyAndOrderFront:nil]; [NSApp activateIgnoringOtherApps:YES];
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
    auto &p=_casino->currentPlayer();
    _balance.stringValue=[money(p.balance) stringByAppendingString:@" cr."];
    _rounds.stringValue=[NSString stringWithFormat:@"%llu",(unsigned long long)p.rounds];
    casino::Money net=p.paid-p.wagered; _profit.stringValue=[NSString stringWithFormat:@"%@%@ cr.",net>0?@"+":@"",money(net)]; _profit.textColor=C(net<0?0xF3A4A4:0x58D7B5);
    [_profiles removeAllItems];
    for(const auto &player:_casino->players()) { [_profiles addItemWithTitle:S(player.name)]; _profiles.lastItem.tag=player.id; if(player.id==p.id)[_profiles selectItem:_profiles.lastItem]; }
    for(NSButton *b in _nav) {
        b.bezelColor=C(b.tag==_selectedPage?0x2C6B62:0x202D3E);
        b.contentTintColor=C(b.tag==_selectedPage?0x59DEB9:0xCCD5E1);
    }
    for(NSView *v in [_page.subviews copy]) [v removeFromSuperview];
    _stake=nil; _number=nil; _search=nil; _table=nil;
    switch(_selectedPage) { case 0:[self roulettePage];break;case 1:[self blackjackPage];break;case 2:[self slotsPage];break;case 3:[self historyPage];break;case 4:[self statisticsPage];break;default:[self algorithmsPage]; }
}
- (void)rememberInput { if(_stake) _wagerText=_stake.stringValue; if(_number) _numberText=_number.stringValue; }
- (void)navigate:(NSButton*)sender { [self rememberInput]; _selectedPage=sender.tag; [self refresh]; }
- (void)changeProfile:(id)sender { (void)sender; try { _casino->selectPlayer((int)_profiles.selectedItem.tag); [self persist]; } catch(const std::exception& e){[self alert:@"Profilul nu poate fi schimbat" detail:S(e.what())];} [self refresh]; }
- (void)addProfile:(id)sender {
    (void)sender;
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
- (void)stakeIn:(NSView*)v y:(CGFloat)y {
    label(v,@"MIZĂ ÎN CREDITE",NSMakeRect(24,y,250,18),10,0xA1B2C5,NSFontWeightSemibold);
    _stake=input(v,_wagerText,NSMakeRect(24,y+26,245,32));
}
- (void)roulettePage {
    label(_page,@"Ruletă europeană",NSMakeRect(0,0,600,36),24,0xFFFFFF,NSFontWeightSemibold);
    label(_page,@"Un număr din 37. Reguli și plăți vizibile înainte de fiecare rundă.",NSMakeRect(0,42,850,24),13,0x9DAFC2);
    Canvas *table=panel(_page,NSMakeRect(0,84,574,416),0x113F39);
    label(table,@"MASA DE JOC",NSMakeRect(24,20,300,20),11,0x85BEB0,NSFontWeightSemibold);
    int n=_casino->lastRouletteNumber(); NSString *num=n<0?@"? ":[NSString stringWithFormat:@"%d",n];
    Canvas *ball=panel(table,NSMakeRect(208,62,152,126),n<0||n==0?0x247A65:casino::isRed(n)?0xB24755:0x18212B,30);
    NSTextField *big=label(ball,num,NSMakeRect(0,18,152,94),68,0xFFFFFF,NSFontWeightBold);big.alignment=NSTextAlignmentCenter;
    label(table,n<0?@"Rezultatul următoarei runde apare aici.":n==0?@"ZERO · verde":casino::isRed(n)?@"ROȘU":@"NEGRU",NSMakeRect(115,204,360,28),14,0xB4D5CC,NSFontWeightMedium).alignment=NSTextAlignmentCenter;
    for(int i=0;i<37;++i) { int col=i%13,row=i/13; Canvas *cell=panel(table,NSMakeRect(20+col*41,254+row*39,36,32),i==0?0x25886A:casino::isRed(i)?0x9E4151:0x1B2A31,5); NSTextField *l=label(cell,[NSString stringWithFormat:@"%d",i],NSMakeRect(0,7,36,20),12);l.alignment=NSTextAlignmentCenter; }
    Canvas *controls=panel(_page,NSMakeRect(594,84,312,416),0x1B2635);
    label(controls,@"Alege pariul",NSMakeRect(24,20,265,26),18,0xEDF5FC,NSFontWeightSemibold);
    _betType=[[NSPopUpButton alloc] initWithFrame:NSMakeRect(20,62,258,34) pullsDown:NO];[_betType addItemsWithTitles:@[@"Roșu · plată 2×",@"Negru · plată 2×",@"Par · plată 2×",@"Impar · plată 2×",@"Număr exact · plată 36×"]];[_betType selectItemAtIndex:_rouletteKind];_betType.target=self;_betType.action=@selector(betChanged:);[controls addSubview:_betType];
    label(controls,@"Număr ales (0–36)",NSMakeRect(24,108,245,20),12,0xA1B2C5);_number=input(controls,_numberText,NSMakeRect(24,135,245,30));_number.enabled=_rouletteKind==4;
    [self stakeIn:controls y:189];
    button(controls,@"Rotește ruleta",NSMakeRect(20,278,258,44),self,@selector(spinRoulette:),YES).enabled=!_casino->blackjackActive();
    label(controls,@"Plata include miza returnată.\nZero pierde pariurile pe culoare și paritate.",NSMakeRect(24,343,266,58),12,0x95A8BE);
}
- (void)betChanged:(id)sender { (void)sender;_rouletteKind=_betType.indexOfSelectedItem; _number.enabled=_rouletteKind==4; }
- (void)spinRoulette:(id)sender {
    (void)sender;try {auto w=[self wager];int n=0;if(_rouletteKind==4){std::string t=_numberText.UTF8String;if(t.empty()||t.find_first_not_of("0123456789")!=std::string::npos)throw std::invalid_argument("Numărul trebuie să fie un întreg între 0 și 36.");try{n=std::stoi(t);}catch(...){throw std::invalid_argument("Numărul trebuie să fie între 0 și 36.");}if(n>36)throw std::invalid_argument("Numărul trebuie să fie între 0 și 36.");}auto r=_casino->playRoulette(w,static_cast<casino::RouletteBet>(_rouletteKind),n);BOOL saved=[self persist];[self refresh];if(saved)_status.stringValue=[NSString stringWithFormat:@"%@  ·  Plată: %@ cr.  ·  Net: %@ cr.",S(r.details),money(r.payout),money(r.payout-r.wager)];}
    catch(const std::exception&e){[self alert:@"Pariul nu a fost plasat" detail:S(e.what())];}
}
- (void)cards:(const std::vector<casino::Card>&)cards in:(NSView*)v y:(CGFloat)y hide:(BOOL)hide {
    if(cards.empty()){label(v,@"Cărțile vor fi împărțite la începutul rundei.",NSMakeRect(28,y+20,510,34),14,0x80B2A7);return;}
    CGFloat step=std::min(72.0,490.0/std::max(size_t(1),cards.size()));
    for(size_t i=0;i<cards.size();++i){BOOL hidden=hide&&i==1;Canvas*c=panel(v,NSMakeRect(28+i*step,y,62,86),hidden?0x276F66:0xEAF0E9,8);NSTextField*l=label(c,hidden?@"♠":S(cards[i].label()),NSMakeRect(5,23,53,45),23,hidden?0x9EE5CD:(cards[i].suit==1||cards[i].suit==2)?0xB54253:0x1A3035,NSFontWeightSemibold);l.alignment=NSTextAlignmentCenter;}
}
- (void)blackjackPage {
    auto &b=_casino->blackjack();
    label(_page,@"Blackjack",NSMakeRect(0,0,600,36),24,0xFFFFFF,NSFontWeightSemibold);
    label(_page,@"Un pachet de 52 de cărți. Dealerul se oprește la 17, inclusiv soft 17.",NSMakeRect(0,42,870,24),13,0x9DAFC2);
    Canvas *table=panel(_page,NSMakeRect(0,84,574,416),0x113F39);
    NSString *dealer=b.active?@"DEALER · o carte ascunsă":[NSString stringWithFormat:@"DEALER%@",b.dealer.empty()?@"":[NSString stringWithFormat:@" · %d puncte",casino::handValue(b.dealer)]];
    label(table,dealer,NSMakeRect(28,22,520,22),12,0x96C7BA,NSFontWeightSemibold);[self cards:b.dealer in:table y:60 hide:b.active];
    label(table,[NSString stringWithFormat:@"MÂNA TA%@",b.player.empty()?@"":[NSString stringWithFormat:@" · %d puncte",casino::handValue(b.player)]],NSMakeRect(28,180,520,22),12,0x96C7BA,NSFontWeightSemibold);[self cards:b.player in:table y:218 hide:NO];
    label(table,b.message.empty()?@"Apropie-te de 21 fără să depășești.":S(b.message),NSMakeRect(28,334,518,60),17,0xEFFCF6,NSFontWeightMedium);
    Canvas *controls=panel(_page,NSMakeRect(594,84,312,416),0x1B2635);[self stakeIn:controls y:24];_stake.enabled=!b.active;
    button(controls,@"Împarte cărțile",NSMakeRect(20,111,258,42),self,@selector(startBlackjack:),YES).enabled=!b.active;
    button(controls,@"Mai ia o carte",NSMakeRect(20,171,258,40),self,@selector(hit:)).enabled=b.active;
    button(controls,@"Mă opresc",NSMakeRect(20,221,258,40),self,@selector(stand:)).enabled=b.active;
    label(controls,@"Victorie: plată totală 2×\nBlackjack natural: 2,5×\nEgalitate: miza se întoarce\n\nFără split, double sau asigurare.",NSMakeRect(24,289,269,108),12,0x9AAFC5);
}
- (void)startBlackjack:(id)sender { (void)sender;try{_casino->startBlackjack([self wager]);[self persist];[self refresh];}catch(const std::exception&e){[self alert:@"Runda nu a început" detail:S(e.what())];} }
- (void)hit:(id)sender { (void)sender;try{_casino->hit();[self persist];[self refresh];}catch(const std::exception&e){[self alert:@"Acțiune indisponibilă" detail:S(e.what())];} }
- (void)stand:(id)sender { (void)sender;try{_casino->stand();[self persist];[self refresh];}catch(const std::exception&e){[self alert:@"Acțiune indisponibilă" detail:S(e.what())];} }
- (void)slotsPage {
    label(_page,@"Sloturi cu trei role",NSMakeRect(0,0,600,36),24,0xFFFFFF,NSFontWeightSemibold);
    label(_page,@"Cinci simboluri echiprobabile. Fiecare rolă este extrasă independent.",NSMakeRect(0,42,870,24),13,0x9DAFC2);
    Canvas *table=panel(_page,NSMakeRect(0,84,574,416),0x26314A);
    label(table,@"TREI ROLE · O COMBINAȚIE",NSMakeRect(28,24,518,24),12,0x9DABD0,NSFontWeightSemibold);
    NSArray *icons=@[@"🍒",@"🍋",@"🔔",@"★",@"7"];
    for(int i=0;i<3;++i){int s=_casino->lastSlots()[i];Canvas*c=panel(table,NSMakeRect(30+i*176,96,160,152),0xF1EFE7,14);NSTextField*l=label(c,s<0?@"?":icons[s],NSMakeRect(0,22,160,96),68,s==4?0xB34454:0x273549,NSFontWeightBold);l.alignment=NSTextAlignmentCenter;}
    label(table,@"Plăți totale pentru combinațiile finale",NSMakeRect(30,278,520,24),16,0xE3E8F8,NSFontWeightSemibold);
    label(table,@"7 · 7 · 7 → 20×    Alte triple → 10×\nExact o pereche → 1×    Simboluri distincte → 0",NSMakeRect(30,319,518,58),14,0xAFBDD8);
    Canvas *controls=panel(_page,NSMakeRect(594,84,312,416),0x1B2635);[self stakeIn:controls y:24];
    button(controls,@"Rotește rolele",NSMakeRect(20,112,258,44),self,@selector(spinSlots:),YES).enabled=!_casino->blackjackActive();
    label(controls,@"CE ÎNSEAMNĂ 96%",NSMakeRect(24,209,260,20),11,0x60CEB0,NSFontWeightSemibold);
    label(controls,@"Rata teoretică de returnare este 96% din mize, calculată pe toate cele 125 de combinații.\n\nNu prezice rezultatul unei runde sau al unei sesiuni.",NSMakeRect(24,244,265,138),13,0xA8B9CD);
}
- (void)spinSlots:(id)sender { (void)sender;try{auto r=_casino->playSlots([self wager]);BOOL saved=[self persist];[self refresh];if(saved)_status.stringValue=[NSString stringWithFormat:@"%@  ·  Plată: %@ cr.  ·  Net: %@ cr.",S(r.details),money(r.payout),money(r.payout-r.wager)];}catch(const std::exception&e){[self alert:@"Runda nu a fost jucată" detail:S(e.what())];} }
- (void)historyPage {
    label(_page,@"Istoricul rundelor",NSMakeRect(0,0,600,36),24,0xFFFFFF,NSFontWeightSemibold);
    label(_page,@"Rundele profilului activ, de la cea mai recentă. Dublu clic pe o rundă pentru detalii.",NSMakeRect(0,42,880,24),13,0x9DAFC2);
    _search=input(_page,@"",NSMakeRect(0,84,140,30));_search.placeholderString=@"ID rundă";button(_page,@"Caută ID",NSMakeRect(147,82,110,34),self,@selector(searchRound:));
    _historyFilter=[[NSPopUpButton alloc] initWithFrame:NSMakeRect(278,82,180,34) pullsDown:NO];[_historyFilter addItemsWithTitles:@[@"Toate jocurile",@"Ruletă",@"Blackjack",@"Sloturi"]];_historyFilter.target=self;_historyFilter.action=@selector(filterHistory:);[_page addSubview:_historyFilter];
    button(_page,@"Exportă toate profilurile",NSMakeRect(648,82,256,34),self,@selector(exportHistory:));
    NSScrollView *sc=[[NSScrollView alloc] initWithFrame:NSMakeRect(0,134,906,366)];sc.hasVerticalScroller=YES;sc.hasHorizontalScroller=YES;sc.autohidesScrollers=YES;
    _table=[[NSTableView alloc] initWithFrame:sc.bounds];_table.rowHeight=33;_table.usesAlternatingRowBackgroundColors=YES;_table.style=NSTableViewStyleFullWidth;
    NSArray *names=@[@"ID",@"Joc",@"Miză",@"Plată",@"Net",@"Sold",@"Rezultat"];
    CGFloat widths[]={48,100,76,76,76,96,395};
    for(int i=0;i<7;++i){NSTableColumn*c=[[NSTableColumn alloc] initWithIdentifier:[NSString stringWithFormat:@"%d",i]];c.title=names[i];c.width=widths[i];c.editable=NO;[_table addTableColumn:c];}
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
- (void)searchRound:(id)sender { (void)sender;try{std::string t=_search.stringValue.UTF8String;if(t.empty()||t.find_first_not_of("0123456789")!=std::string::npos)throw std::invalid_argument("Introdu un ID numeric pozitiv.");uint64_t id=std::stoull(t);const auto*r=_casino->findRound(id);_rows.clear();if(r&&r->playerId==_casino->currentPlayer().id)_rows.push_back(*r);[_table reloadData];_status.stringValue=_rows.empty()?@"ID-ul nu a fost găsit în istoricul acestui profil.":@"Rundă găsită în indexul arborelui AVL.";}catch(const std::exception&e){[self alert:@"Căutare invalidă" detail:S(e.what())];} }
- (void)exportHistory:(id)sender { (void)sender;NSSavePanel *p=[NSSavePanel savePanel];p.nameFieldStringValue=@"istoric_casino.csv";p.directoryURL=[NSURL fileURLWithPath:_root];if([p runModal]==NSModalResponseOK){try{_casino->exportCSV(p.URL.path.UTF8String);_status.stringValue=@"Istoricul tuturor profilurilor a fost exportat.";}catch(const std::exception&e){[self alert:@"Exportul a eșuat" detail:S(e.what())];}} }
- (void)statisticsPage {
    auto&p=_casino->currentPlayer();label(_page,@"Statistici și clasament",NSMakeRect(0,0,800,36),24,0xFFFFFF,NSFontWeightSemibold);
    label(_page,@"Statistici calculate din rundele finalizate. Clasamentul ordonează rezultatul net.",NSMakeRect(0,42,900,24),13,0x9DAFC2);
    NSArray *titles=@[@"VICTORII",@"PIERDERI",@"EGALITĂȚI"];
    uint64_t counts[]={p.wins,p.losses,p.pushes};
    for(int i=0;i<3;++i){Canvas*v=panel(_page,NSMakeRect(i*306,84,294,94),0x1B2635);label(v,titles[i],NSMakeRect(20,15,250,18),10,0x9AAEC4,NSFontWeightSemibold);label(v,[NSString stringWithFormat:@"%llu",(unsigned long long)counts[i]],NSMakeRect(20,42,250,40),29,0xEEF6FB,NSFontWeightSemibold);}
    Canvas *totals=panel(_page,NSMakeRect(0,198,350,302),0x1B2635);
    label(totals,@"Bilanțul profilului",NSMakeRect(22,20,300,28),19,0xF4F7FA,NSFontWeightSemibold);
    NSString*t=[NSString stringWithFormat:@"Total mizat: %@ cr.\nTotal returnat: %@ cr.\nRunde cu profit: %.1f%%\n\nVictorie = plată mai mare decât miza.\nEgalitate = plată egală cu miza.\n\nMizele rundelor active sunt rezervate și apar în statistici la finalizare.",money(p.wagered),money(p.paid),p.rounds?100.0*p.wins/p.rounds:0.0];
    label(totals,t,NSMakeRect(22,65,306,215),14,0xAEBFD2);
    Canvas *rank=panel(_page,NSMakeRect(370,198,536,302),0x1B2635);label(rank,@"Clasamentul profilurilor locale",NSMakeRect(22,20,490,30),19,0xF4F7FA,NSFontWeightSemibold);
    NSMutableString*lines=[NSMutableString string];int i=1;for(const auto&player:_casino->leaderboard()){[lines appendFormat:@"%d.  %@\n     Net %@ cr.   ·   %llu runde\n\n",i++,S(player.name),money(player.paid-player.wagered),(unsigned long long)player.rounds];}
    textArea(rank,lines,NSMakeRect(18,60,500,221));
}
- (void)algorithmsPage {
    label(_page,@"Laborator de algoritmi",NSMakeRect(0,0,800,36),24,0xFFFFFF,NSFontWeightSemibold);
    label(_page,@"Insertion Sort · Merge Sort · Heap Sort — aceeași problemă și aceleași date.",NSMakeRect(0,42,900,24),13,0x9DAFC2);
    button(_page,_benchRunning?@"Experiment în curs…":@"Rulează experimentul",NSMakeRect(0,82,240,42),self,@selector(runBenchmark:),YES).enabled=!_benchRunning;
    button(_page,@"Exportă rezultate CSV",NSMakeRect(258,82,220,42),self,@selector(exportBenchmark:)).enabled=!_bench.empty();
    label(_page,@"Seed 42 · 5 repetări · mediană · 3 dimensiuni",NSMakeRect(500,93,405,24),12,0x93AAC1);
    NSString *t=_bench.empty()?@"Experiment reproductibil\n\nSunt sortate valori sintetice ale rezultatelor nete, în trei distribuții:\naleatoare, deja ordonate și invers ordonate.\n\nDimensiuni: 250, 1 000 și 4 000 de elemente.\nDatele se generează și se copiază înaintea cronometrării.\nRezultatele sunt verificate față de o sortare de referință.\nComparațiile sunt numărate separat de măsurarea timpilor.\n\nInsertion Sort: O(n²) în cazul mediu și defavorabil, O(n) pe date ordonate.\nMerge Sort și Heap Sort: O(n log n) în cazul defavorabil.\n\nTimpii depind de calculator și de compilator. Experimentul susține\nanaliza complexității, fără să înlocuiască demonstrația matematică.":S(casino::bench::describe(_bench));
    textArea(_page,t,NSMakeRect(0,144,906,356));
}
- (void)runBenchmark:(id)sender {
    (void)sender;if(_benchRunning)return;_benchRunning=YES;[self refresh];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{
        auto result=std::make_shared<std::vector<casino::bench::Result>>();std::string error;
        try{*result=casino::bench::run(42);}catch(const std::exception&e){error=e.what();}
        dispatch_async(dispatch_get_main_queue(),^{self->_benchRunning=NO;if(error.empty()){self->_bench=*result;self->_status.stringValue=@"Experiment încheiat. Toate sortările au fost verificate.";}else{[self alert:@"Experimentul a eșuat" detail:S(error)];}if(self->_selectedPage==5)[self refresh];});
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
