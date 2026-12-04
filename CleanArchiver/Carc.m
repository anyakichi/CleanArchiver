//
// Carc.m:
// 	carc front end
//
// Copyright (c) 2009 INAJIMA Daisuke All rights reserved.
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

#import "Carc.h"

@implementation Carc

#pragma mark -
#pragma mark Creating and Deallocating Objects

- (id)init
{
    NSNotificationCenter *nc;

    nc = [NSNotificationCenter defaultCenter];

    if (self = [super init]) {
	_task = [[NSTask alloc] init];
	[nc addObserver:self
	    selector:@selector(taskDidTerminate:)
	    name:NSTaskDidTerminateNotification
	    object:_task];

	[self setArchiveType:NULL_TYPE];
	[self setCompressionLevel:-1];
	[self setResourcePath:[[NSBundle mainBundle] resourcePath]];
    }
    return self;
}

- (void)dealloc
{
    NSNotificationCenter *nc;

    nc = [NSNotificationCenter defaultCenter];

    [self terminate];
    [nc removeObserver:self];
}

#pragma mark -
#pragma mark Running and Stopping a Task

- (NSArray<NSString *> *)arguments
{
    NSMutableArray *args;

    args = [NSMutableArray array];

    [args addObject:@"-t"];
    switch (_archiveType) {
    case BZIP2:
	[args addObject:@"bzip2"];
	break;
    case DMG:
	[args addObject:@"dmg"];
	break;
    case GZIP:
	[args addObject:@"gzip"];
	break;
    case RAR:
	[args addObject:@"rar"];
	break;
    case SZIP:
	[args addObject:@"7zip"];
	break;
    case XZ:
	[args addObject:@"xz"];
	break;
    case ZIP:
	[args addObject:@"zip"];
	break;
    default:
	return nil;
    }

    // The password itself goes to carc's standard input (see -launch):
    // command lines are visible to every user on the Mac.
    if ([_archivePassword length] > 0)
	[args addObject:@"-S"];

    if (_compressionLevel != -1)
	[args addObject:[NSString stringWithFormat:@"-%d", _compressionLevel]];

    if (_discardRsrc)
	[args addObject:@"-R"];

    if (_encoding != nil) {
	[args addObject:@"-E"];
	[args addObject:_encoding];
    }

    if (_excludeDSS)
	[args addObject:@"-D"];

    if (_excludeMacFiles)
	[args addObject:@"-C"];

    for (NSString *pattern in _excludedFiles) {
	[args addObject:@"-x"];
	[args addObject:pattern];
    }

    // Everything after "--" is a file name, even if it starts with "-".
    [args addObject:@"--"];

    if ([_output isKindOfClass:[NSFileHandle class]] ||
	[_output isKindOfClass:[NSPipe class]])
	[args addObject:@"-"];
    else if ([_output isKindOfClass:[NSString class]])
	[args addObject:_output];
    else
	return nil;

    if ([_input isKindOfClass:[NSFileHandle class]] ||
	[_input isKindOfClass:[NSPipe class]])
	[args addObject:@"-"];
    else if ([_input isKindOfClass:[NSArray class]])
	[args addObjectsFromArray:_input];
    else if ([_input isKindOfClass:[NSString class]])
	[args addObject:_input];
    else
	return nil;

    return args;
}

- (NSDictionary<NSString *, NSString *> *)environment
{
    NSString *path;

    // Only the bundle and system folders: user-writable folders such as
    // /usr/local/bin or /opt/homebrew/bin could shadow the system tools.
    path = [NSString stringWithFormat:@"%@:/usr/bin:/bin:/usr/sbin:/sbin",
	_resourcePath];

    return [NSDictionary dictionaryWithObject:path forKey:@"PATH"];
}

- (void)launch
{
    NSArray *args;
    NSPipe *passwordPipe;
    BOOL ok;

    if ((args = [self arguments]) == nil)
	return;

    passwordPipe = nil;
    if ([_archivePassword length] > 0) {
	// stdin carries the password, so it cannot also carry the input.
	if ([_input isKindOfClass:[NSFileHandle class]] ||
	    [_input isKindOfClass:[NSPipe class]])
	    return;
	passwordPipe = [NSPipe pipe];
	[_task setStandardInput:passwordPipe];
    }

    [_task setExecutableURL:[NSURL fileURLWithPath:
	[_resourcePath stringByAppendingPathComponent:@"carc"]]];
    [_task setEnvironment:[self environment]];

    if ([_output isKindOfClass:[NSFileHandle class]] ||
	[_output isKindOfClass:[NSPipe class]])
	[_task setStandardOutput:_output];
    if ([_input isKindOfClass:[NSFileHandle class]] ||
	[_input isKindOfClass:[NSPipe class]])
	[_task setStandardInput:_input];

    [_task setArguments:args];
    ok = [_task launchAndReturnError:NULL];

    if (passwordPipe != nil) {
	NSFileHandle *fh = [passwordPipe fileHandleForWriting];
	if (ok) {
	    NSString *line = [_archivePassword stringByAppendingString:@"\n"];
	    [fh writeData:[line dataUsingEncoding:NSUTF8StringEncoding]
		error:NULL];
	}
	[fh closeAndReturnError:NULL];
    }

    if (!ok)
	[[NSNotificationCenter defaultCenter]
	    postNotificationName:AOCarcDidFinishArchivingNotification
	    object:self];
}

- (void)resume
{

    [_task resume];
}

- (void)suspend
{

    [_task suspend];
}

- (void)terminate
{

    if ([_task isRunning])
	[_task terminate];
}

- (void)waitUntilExit
{

    [_task waitUntilExit];
}

#pragma mark -
#pragma mark Querying the Task State

- (int)terminationStatus
{

    // A task that failed to launch counts as a failure.
    if ([_task processIdentifier] == 0)
	return -1;
    return [_task terminationStatus];
}

- (void)taskDidTerminate:(NSNotification *)n
{

    if ([n object] == _task)
	[[NSNotificationCenter defaultCenter]
	    postNotificationName:AOCarcDidFinishArchivingNotification
	    object:self];
}

#pragma mark -
#pragma mark Setter and Getter method

- (NSString *)resourcePath
{

    return _resourcePath;
}
- (void)setResourcePath:(NSString *)path
{

    _resourcePath = path;
}

- (NSString *)currentDirectoryPath
{

    return [[_task currentDirectoryURL] path];
}
- (void)setCurrentDirectoryPath:(NSString *)path
{

    [_task setCurrentDirectoryURL:[NSURL fileURLWithPath:path]];
}

- (id)input
{

    return _input;
}
- (void)setInput:(id)anObject
{

    _input = anObject;
}

- (id)output
{

    return _output;
}
- (void)setOutput:(id)anObject
{

    _output = anObject;
}

- (NSString *)archivePassword
{

    return _archivePassword;
}
- (void)setArchivePassword:(NSString *)password
{

    _archivePassword = password;
}

- (enum archiveType)archiveType
{

    return _archiveType;
}
- (void)setArchiveType:(enum archiveType)type
{

    _archiveType = type;
}

- (int)compressionLevel
{

    return _compressionLevel;
}
- (void)setCompressionLevel:(int)level
{

    _compressionLevel = level;
}

- (BOOL)discardRsrc
{

    return _discardRsrc;
}
- (void)setDiscardRsrc:(BOOL)yn
{

    _discardRsrc = yn;
}

- (NSString *)encoding
{

    return _encoding;
}
- (void)setEncoding:(NSString *)encoding
{

    _encoding = encoding;
}

- (BOOL)excludeDSS
{

    return _excludeDSS;
}
- (void)setExcludeDSS:(BOOL)yn
{

    _excludeDSS = yn;
}

- (BOOL)excludeMacFiles
{

    return _excludeMacFiles;
}
- (void)setExcludeMacFiles:(BOOL)yn
{

    _excludeMacFiles = yn;
}

- (NSArray *)excludedFiles
{

    return _excludedFiles;
}
- (void)setExcludedFiles:(NSArray *)filenames
{

    _excludedFiles = filenames;
}

- (BOOL)internetEnabledDMG
{

    return _internetEnabledDMG;
}
- (void)setInternetEnabledDMG:(BOOL)yn
{

    _internetEnabledDMG = yn;
}

@end

NSString *const AOCarcDidFinishArchivingNotification =
	      @"AOCarcDidFinishArchivingNotification";
