//
// CAController.m:
// 	Controller class of CleanArchiver
//
// Copyright (c) 2005, 2009 INAJIMA Daisuke All rights reserved.
//
// Redistribution and use in source and binary forms, with or without
// modification, are permitted provided that the following conditions
// are met:
// 1. Redistributions of source code must retain the above copyright
//    notice, this list of conditions and the following disclaimer.
// 2. Redistributions in binary form must reproduce the above copyright
//    notice, this list of conditions and the following disclaimer in the
//    documentation and/or other materials provided with the distribution.
//
// THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS ``AS IS'' AND ANY
// EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
// WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
// DISCLAIMED.  IN NO EVENT SHALL THE COPYRIGHT HOLDERS BE LIABLE FOR ANY
// DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
// (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
// SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
// CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT
// LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY
// OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF
// SUCH DAMAGE.
//

#import "CAController.h"
#import "CAView.h"
#import "Carc.h"

NSString *AOArchiveIndividually	= @"Archive Individually";
NSString *AOArchiveType		= @"Archive Type";
NSString *AOCompressionLevel	= @"Compression Level";
NSString *AOEncoding		= @"Encoding";
NSString *AODiscardRsrc		= @"Discard Resource Forks";
NSString *AOExcludeDSS		= @"Exclude .DS_Store";
NSString *AOInternetEnabledDMG	= @"Internet-Enabled Disk Image";
NSString *AOPassword		= @"Password";
NSString *AOReplaceAutomatically= @"Replace Automatically";

@implementation CAController

#pragma mark -
#pragma mark Initializing and deallocating

+ (void)initialize
{
    NSMutableDictionary *defaults;
    NSUserDefaults *ud;

    defaults = [NSMutableDictionary dictionary];
    ud = [NSUserDefaults standardUserDefaults];

    [defaults setObject:@"gzip" forKey:AOArchiveType];
    [defaults setObject:[NSNumber numberWithInt:-1] forKey:AOCompressionLevel];
    [defaults setObject:@"" forKey:AOEncoding];
    [defaults setObject:[NSNumber numberWithBool:YES] forKey:AODiscardRsrc];
    [defaults setObject:[NSNumber numberWithBool:YES] forKey:AOExcludeDSS];
    [defaults setObject:[NSNumber numberWithBool:NO]
	forKey:AOReplaceAutomatically];
    [defaults setObject:[NSNumber numberWithBool:NO]
	forKey:AOArchiveIndividually];
    [defaults setObject:[NSNumber numberWithBool:NO]
	forKey:AOInternetEnabledDMG];

    [ud registerDefaults:defaults];
}

- (void)awakeFromNib
{
    NSNotificationCenter *nc;
    NSUserDefaults *ud;

    nc = [NSNotificationCenter defaultCenter];
    ud = [NSUserDefaults standardUserDefaults];

    [_archiveTypeMenu selectItemWithTitle:
	[ud objectForKey:AOArchiveType]];
    [_compressionLevelMenu selectItemAtIndex:
	CAMenuIndexForCompressionLevel([ud integerForKey:AOCompressionLevel])];
    [self changeArchiveType:self];
    [_encodingCBox setStringValue:[ud objectForKey:AOEncoding]];
    [_discardRsrcCheck setState:[ud boolForKey:AODiscardRsrc]];
    [_excludeDSSCheck setState:[ud boolForKey:AOExcludeDSS]];
    [_replaceAutomaticallyCheck setState:
	[ud boolForKey:AOReplaceAutomatically]];
    [_archiveIndividuallyCheck
	setState:[ud boolForKey:AOArchiveIndividually]];
    [_internetEnabledDMGCheck
	setState:[ud boolForKey:AOInternetEnabledDMG]];

    [nc addObserver:self selector:@selector(handleFilesDropped:)
	name:AOFilesDroppedNotification object:nil];

    [nc addObserver:self selector:@selector(handleArchiveTerminated:)
	name:AOCarcDidFinishArchivingNotification object:nil];
}

- (void)dealloc {

    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

#pragma mark -
#pragma mark Alerts

- (void)showAlert:(NSString *)message
{
    NSAlert *alert;

    alert = [[NSAlert alloc] init];
    [alert setMessageText:message];
    [alert runModal];
}

#pragma mark -
#pragma mark Launching Applications

- (void)applicationWillFinishLaunching:(NSNotification *)n
{

    _operationQueue = [[NSMutableArray alloc] init];
    _archiveSessionInProgress = NO;
    _archivingCancelled = NO;
    _terminateAfterArchiving = -1;
}

- (void)applicationDidFinishLaunching:(NSNotification *)n
{

    if (_terminateAfterArchiving == -1)
	_terminateAfterArchiving = NO;
}

#pragma mark -
#pragma mark Opening Files

- (void)application:(NSApplication *)sender openFiles:(NSArray *)filenames
{

    if (_terminateAfterArchiving == -1)
	_terminateAfterArchiving = YES;
    [self prepare:filenames];
}

#pragma mark -
#pragma mark Notification handlers

- (void)handleFilesDropped:(NSNotification *)n
{

    [self prepare:[n object]];
}

- (void)handleArchiveTerminated:(NSNotification *)n
{

    if ([n object] != _mainTask)
	return;

    if (_archivingCancelled == NO && [_mainTask terminationStatus] != 0) {
	[self showAlert:[NSString
	    stringWithFormat:NSLocalizedString(@"Can't create %@.", nil),
	    [_mainTask output]]];
    }

    _mainTask = nil;

    if ([_operationQueue count] > 0)
	[self cleanArchive];
    else {
	[self endProgressPanel];
	_archiveSessionInProgress = NO;
	if (_terminateAfterArchiving == YES)
	    [NSApp terminate:self];
    }

    _archivingCancelled = NO;
}

#pragma mark -
#pragma mark Closing

- (void)windowWillClose:(NSNotification *)n
{

    [NSApp terminate:self];
}

#pragma mark -
#pragma mark Main menu outlet actions

- (IBAction)cancelArchiving:(id)sender
{
    NSFileManager *fm;
    NSString *dst;

    _archivingCancelled = YES;

    fm = [NSFileManager defaultManager];
    dst = [_mainTask output];

    [_mainTask terminate];
    [_mainTask waitUntilExit];

    if ([dst isKindOfClass:[NSString class]] && [dst length] > 0)
	[fm removeItemAtPath:dst error:NULL];
}

- (IBAction)changeArchiveType:(id)sender
{
    enum archiveTypeMenuIndex type;

    type = (enum archiveTypeMenuIndex)[_archiveTypeMenu indexOfSelectedItem];
    switch (type) {
    case DMGT:
	[_discardRsrcCheck setEnabled:NO];
	[_discardRsrcCheck setState:NSControlStateValueOff];
	[_encodingCBox setEnabled:NO];
	[_passwordField setEnabled:YES];
	break;
    case BZIP2T:
    case GZIPT:
	[_discardRsrcCheck setEnabled:YES];
	[_encodingCBox setEnabled:NO];
	[_passwordField setEnabled:NO];
	break;
    case ZIPT:
	[_discardRsrcCheck setEnabled:YES];
	[_encodingCBox setEnabled:YES];
	[_passwordField setEnabled:YES];
	break;
    }
}

- (IBAction)saveAsDefault:(id)sender
{
    NSUserDefaults *ud;
    int level;

    ud = [NSUserDefaults standardUserDefaults];

    [ud setObject:[_archiveTypeMenu titleOfSelectedItem] forKey:AOArchiveType];
    level = CACompressionLevelForMenuIndex(
	[_compressionLevelMenu indexOfSelectedItem]);
    [ud setInteger:level forKey:AOCompressionLevel];
    [ud setObject:[_encodingCBox stringValue] forKey:AOEncoding];
    [ud setBool:[_discardRsrcCheck state] forKey:AODiscardRsrc];
    [ud setBool:[_excludeDSSCheck state] forKey:AOExcludeDSS];
    [ud setBool:[_replaceAutomaticallyCheck state]
	forKey:AOReplaceAutomatically];
    [ud setBool:[_archiveIndividuallyCheck state] forKey:AOArchiveIndividually];
    [ud setBool:[_internetEnabledDMGCheck state] forKey:AOInternetEnabledDMG];
}

#pragma mark -
#pragma mark ProgressPanel actions

- (void)beginProgressPanel
{

    [_progressIndicator setIndeterminate:YES];
    [_progressIndicator startAnimation:self];
    [[_excludeDSSCheck window] beginSheet:_progressWindow
	completionHandler:nil];
}

- (void)beginProgressPanelWithText:(NSString *)s
{

    [_progressMessage setStringValue:s];
    [self beginProgressPanel];
}

- (void)endProgressPanel
{

    [_progressIndicator stopAnimation:self];
    [[_excludeDSSCheck window] endSheet:_progressWindow];
    [_progressWindow orderOut:self];
}

#pragma mark -
#pragma mark Treating filenames

- (NSString *)getFileNameWithCandidate:(NSString *)name
    inDirectory:(NSString *)dir
{
    NSFileManager *fm;
    NSSavePanel *sp;
    NSString *dirname;

    if (name == nil)
	return name;

    fm = [NSFileManager defaultManager];

    if (!CANeedsSavePanel(name, [fm fileExistsAtPath:name]))
	return name;

    dirname = [name stringByDeletingLastPathComponent];
    if ([dirname length] == 0)
	dirname = dir;

    sp = [NSSavePanel savePanel];
    [sp setNameFieldStringValue:[name lastPathComponent]];
    if ([dirname length] > 0)
	[sp setDirectoryURL:[NSURL fileURLWithPath:dirname isDirectory:YES]];
    if ([sp runModal] != NSModalResponseOK)
	return nil;
    return [[sp URL] path];
}

- (NSString *)getArchiveFileNameWithSourceFileNames:(NSArray *)srcnames
    withArchiveType:(enum archiveTypeMenuIndex)type
    withReplaceAutomatically:(BOOL)ra
{
    NSFileManager *fm;
    NSString *dstname, *srcname;
    BOOL isDir;

    fm = [NSFileManager defaultManager];

    if ((srcname = [srcnames objectAtIndex:0]) == nil)
	return nil;

    isDir = NO;
    [fm fileExistsAtPath:srcname isDirectory:&isDir];

    dstname = CACandidateArchivePath(srcnames, type, isDir);
    if (dstname == nil) {
	if (type == DMGT)
	    [self showAlert:NSLocalizedString(
		@"You can make a disk image only from a folder.", nil)];
	return nil;
    }

    if ([srcnames count] > 1 || !ra)
	dstname = [self getFileNameWithCandidate:dstname
	    inDirectory:[srcname stringByDeletingLastPathComponent]];

    return dstname;
}

#pragma mark -
#pragma mark Compressing and extracting

- (void)prepare:(NSArray *)srcs
{
    NSFileManager *fm;
    NSMutableDictionary *status;
    NSString *dst, *encoding, *password, *src;
    enum archiveTypeMenuIndex type;
    int i, level;
    BOOL ai, e_, ed, ie, ra;

    status = [NSMutableDictionary dictionary];

    fm = [NSFileManager defaultManager];
    type = (enum archiveTypeMenuIndex)[_archiveTypeMenu indexOfSelectedItem];
    src = [srcs objectAtIndex:0];
    ai = [_archiveIndividuallyCheck state];
    e_ = [_discardRsrcCheck state];
    ed = [_excludeDSSCheck state];
    password = [_passwordField stringValue];
    ie = [_internetEnabledDMGCheck state];
    ra = [_replaceAutomaticallyCheck state];

    encoding = CAEncodingFromComboValue([_encodingCBox stringValue]);
    level = CACompressionLevelForMenuIndex(
	[_compressionLevelMenu indexOfSelectedItem]);

    [status setObject:[NSNumber numberWithInt:type] forKey:AOArchiveType];
    [status setObject:[NSNumber numberWithInt:level] forKey:AOCompressionLevel];
    [status setObject:encoding forKey:AOEncoding];
    [status setObject:[NSNumber numberWithBool:e_] forKey:AODiscardRsrc];
    [status setObject:[NSNumber numberWithBool:ed] forKey:AOExcludeDSS];
    [status setObject:password forKey:AOPassword];
    [status setObject:[NSNumber numberWithBool:ie]
	forKey:AOInternetEnabledDMG];

    if (ai) {
	for (i = 0; i < [srcs count]; i++) {
	    src = [srcs objectAtIndex:i];

	    [status setObject:[NSArray arrayWithObject:src]
		    forKey:@"srcs"];

	    dst = [self getArchiveFileNameWithSourceFileNames:
		[NSArray arrayWithObject:src]
		withArchiveType:type withReplaceAutomatically:ra];
	    if (dst != nil) {
		[status setObject:dst forKey:@"dst"];
		[_operationQueue addObject:
		    [NSDictionary dictionaryWithDictionary:status]];
	    }
	}
    } else {
	[status setObject:srcs forKey:@"srcs"];

	dst = [self getArchiveFileNameWithSourceFileNames:srcs
		withArchiveType:type withReplaceAutomatically:ra];
	if (dst != nil) {
	    [status setObject:dst forKey:@"dst"];
	    [_operationQueue addObject:
		[NSDictionary dictionaryWithDictionary:status]];
	}
    }

    if (_archiveSessionInProgress == NO && [_operationQueue count] > 0) {
	_archiveSessionInProgress = YES;
	[self beginProgressPanelWithText:
	    NSLocalizedString(@"Preparing...", nil)];
	[self cleanArchive];
    } else if (_terminateAfterArchiving == YES)
	[NSApp terminate:self];
}

- (void)cleanArchive
{
    NSArray *srcs;
    NSDictionary *status;
    NSFileManager *fm;
    NSMutableArray *exfiles;
    NSMutableArray *srcbases;
    NSString *dst, *encoding, *password;
    enum archiveTypeMenuIndex type;
    int i, level;
    BOOL isDir;

    exfiles = [NSMutableArray array];
    fm = [NSFileManager defaultManager];

    status = [_operationQueue objectAtIndex:0];
    [_operationQueue removeObjectAtIndex:0];

    type = [[status objectForKey:AOArchiveType] intValue];
    level = [[status objectForKey:AOCompressionLevel] intValue];
    encoding = [status objectForKey:AOEncoding];
    password = [status objectForKey:AOPassword];

    dst = [status objectForKey:@"dst"];
    srcs = [status objectForKey:@"srcs"];
    [fm fileExistsAtPath:[srcs objectAtIndex:0] isDirectory:&isDir];

    _mainTask = [[Carc alloc] init];

    switch (type) {
    case DMGT:
	[_mainTask setArchiveType:DMG];
	[_mainTask setInternetEnabledDMG:
	    [[status objectForKey:AOInternetEnabledDMG] boolValue]];
	break;
    case BZIP2T:
	[_mainTask setArchiveType:BZIP2];
	break;
    case GZIPT:
	[_mainTask setArchiveType:GZIP];
	break;
    case ZIPT:
	[_mainTask setArchiveType:ZIP];
	break;
    default:
	exit(1);
    }

    if (level != -1)
	[_mainTask setCompressionLevel:level];

    if ([encoding length] > 0)
	[_mainTask setEncoding:encoding];

    if (![password isEqualToString:@""])
	[_mainTask setArchivePassword:password];

    if ([srcs count] == 1)
	[_mainTask setInput:[[srcs objectAtIndex:0] lastPathComponent]];
    else {
	srcbases = [NSMutableArray array];

	for (i = 0; i < [srcs count]; i++)
	    [srcbases addObject:
		[[srcs objectAtIndex:i] lastPathComponent]];

	[_mainTask setInput:srcbases];
    }

    if ([[status objectForKey:AODiscardRsrc] intValue])
	[_mainTask setDiscardRsrc:YES];

    if ([[status objectForKey:AOExcludeDSS] intValue])
	[_mainTask setExcludeDSS:YES];

    [_mainTask setCurrentDirectoryPath:
	[[srcs objectAtIndex:0] stringByDeletingLastPathComponent]];
    [_mainTask setOutput:dst];
    [_mainTask setExcludedFiles:exfiles];
    [_mainTask launch];

    [_progressMessage setStringValue:
	[NSString
	    stringWithFormat:NSLocalizedString(@"Archiving: %@", nil),
	    [dst lastPathComponent]]];
}

@end
