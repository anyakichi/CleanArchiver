//
// CarcSecurityTests.m:
// 	Regression tests for the security fixes: passwords stay out of
// 	process arguments, file names cannot inject commands or options,
// 	and the tool search path is fixed.
//

#import <XCTest/XCTest.h>
#import "Carc.h"
#import "CATestSupport.h"

@interface CarcSecurityTests : XCTestCase
@property (nonatomic, copy) NSString *tmp;
@end

@implementation CarcSecurityTests

- (void)setUp
{
    self.continueAfterFailure = YES;
    self.tmp = CATestMakeTempDir();
    [self write:@"hello\n" to:@"src/a.txt"];
}

- (void)tearDown
{
    [[NSFileManager defaultManager] removeItemAtPath:self.tmp error:NULL];
}

- (NSString *)path:(NSString *)rel
{
    return [self.tmp stringByAppendingPathComponent:rel];
}

- (void)write:(NSString *)text to:(NSString *)rel
{
    NSString *p = [self path:rel];
    [[NSFileManager defaultManager]
	createDirectoryAtPath:[p stringByDeletingLastPathComponent]
	withIntermediateDirectories:YES attributes:nil error:NULL];
    [text writeToFile:p atomically:NO encoding:NSUTF8StringEncoding error:NULL];
}

- (Carc *)carcType:(enum archiveType)type input:(id)input output:(NSString *)out
{
    Carc *c = [[Carc alloc] init];
    [c setResourcePath:CATestResourcePath()];
    [c setCurrentDirectoryPath:self.tmp];
    [c setArchiveType:type];
    [c setInput:input];
    [c setOutput:[self path:out]];
    return c;
}

- (int)run:(Carc *)c
{
    [c launch];
    [c waitUntilExit];
    return [c terminationStatus];
}

#pragma mark - Passwords

- (void)testPasswordIsNotACommandLineArgument
{
    Carc *c = [self carcType:ZIP input:@"src" output:@"a.zip"];
    [c setArchivePassword:@"TopSecret-123"];
    NSArray *args = [c arguments];
    XCTAssertFalse([args containsObject:@"TopSecret-123"], @"%@", args);
    for (NSString *a in args)
	XCTAssertFalse([a containsString:@"TopSecret"], @"%@", args);
}

// Watches every process's command line while an encrypted archive is
// being made and fails if the password ever shows up.
- (void)assertPasswordInvisibleWhileRunning:(Carc *)c password:(NSString *)pw
{
    __block BOOL seen = NO;
    __block int samples = 0;
    dispatch_semaphore_t done = dispatch_semaphore_create(0);
    __block BOOL finished = NO;

    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
	while (!finished) {
	    CAToolResult *r = CATestRun(@"/bin/ps", @[@"-axww", @"-o", @"args="],
		nil, nil);
	    samples++;
	    if ([r.output containsString:pw])
		seen = YES;
	}
	dispatch_semaphore_signal(done);
    });

    int st = [self run:c];
    finished = YES;
    dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER);

    XCTAssertEqual(st, 0);
    XCTAssertGreaterThan(samples, 0);
    XCTAssertFalse(seen, @"password visible in the process list");
}

- (void)testZipPasswordNeverInProcessList
{
    // A few MB so the archiver runs long enough to be sampled.
    NSMutableData *d = [NSMutableData dataWithLength:8 << 20];
    arc4random_buf([d mutableBytes], [d length]);
    [d writeToFile:[self path:@"src/random.bin"] atomically:NO];

    Carc *c = [self carcType:ZIP input:@"src" output:@"a.zip"];
    [c setArchivePassword:@"Zip-Pw-7f3a9c"];
    [self assertPasswordInvisibleWhileRunning:c password:@"Zip-Pw-7f3a9c"];

    CAToolResult *r = CATestRun(@"/usr/bin/bsdtar",
	@[@"-xOf", [self path:@"a.zip"], @"--passphrase", @"Zip-Pw-7f3a9c",
	  @"src/a.txt"], nil, nil);
    XCTAssertEqualObjects(r.output, @"hello\n");
}

- (void)testDiskImagePasswordNeverInProcessList
{
    Carc *c = [self carcType:DMG input:@"src" output:@"a.dmg"];
    [c setArchivePassword:@"Dmg-Pw-51be02"];
    [self assertPasswordInvisibleWhileRunning:c password:@"Dmg-Pw-51be02"];
    XCTAssertTrue([[NSFileManager defaultManager]
	fileExistsAtPath:[self path:@"a.dmg"]]);
}

- (void)testPasswordRejectedForFormatsWithoutSafeInput
{
    for (NSNumber *t in @[@(SZIP), @(RAR)]) {
	Carc *c = [self carcType:[t intValue] input:@"src" output:@"x.out"];
	[c setArchivePassword:@"pw"];
	XCTAssertNotEqual([self run:c], 0, @"type %@", t);
    }
}

#pragma mark - File names

- (void)testDiskImageNameCannotInjectShellCommands
{
    NSString *evil = @"a$(touch INJECTED)b\"`touch INJECTED2`";
    [self write:@"x\n" to:[evil stringByAppendingPathComponent:@"f.txt"]];

    Carc *c = [self carcType:DMG input:evil
	output:[evil stringByAppendingPathExtension:@"dmg"]];
    int st = [self run:c];

    NSFileManager *fm = [NSFileManager defaultManager];
    XCTAssertFalse([fm fileExistsAtPath:[self path:@"INJECTED"]]);
    XCTAssertFalse([fm fileExistsAtPath:[self path:@"INJECTED2"]]);
    XCTAssertEqual(st, 0);
    XCTAssertTrue([fm fileExistsAtPath:
	[self path:[evil stringByAppendingPathExtension:@"dmg"]]]);
}

- (void)testFileNamesStartingWithDashAreFilesNotOptions
{
    [self write:@"dash\n" to:@"--help"];
    [self write:@"dash\n" to:@"-rf"];

    for (NSNumber *t in @[@(ZIP), @(GZIP), @(BZIP2)]) {
	NSString *out = [NSString stringWithFormat:@"out-%@", t];
	Carc *c = [self carcType:[t intValue] input:@[@"--help", @"-rf"]
	    output:out];
	[c setDiscardRsrc:YES];
	XCTAssertEqual([self run:c], 0, @"type %@", t);
	CAToolResult *r = CATestRun(@"/usr/bin/bsdtar",
	    @[@"-tf", [self path:out]], nil, nil);
	XCTAssertTrue([r.output containsString:@"--help"], @"%@ %@", t, r.output);
	XCTAssertTrue([r.output containsString:@"-rf"], @"%@ %@", t, r.output);
    }

    // A single file is compressed directly by gzip.
    Carc *c = [self carcType:GZIP input:@"-rf" output:@"single.gz"];
    [c setDiscardRsrc:YES];
    XCTAssertEqual([self run:c], 0);
    CAToolResult *r = CATestRun(@"/usr/bin/gzip",
	@[@"-dc", [self path:@"single.gz"]], nil, nil);
    XCTAssertEqualObjects(r.output, @"dash\n");
}

- (void)testEncodingCannotAddArchiverOptions
{
    Carc *c = [self carcType:ZIP input:@"src" output:@"e.zip"];
    [c setEncoding:@"CP932,zip:compression=store"];
    XCTAssertNotEqual([self run:c], 0);
}

- (void)testOutputSymlinkIsReplacedNotFollowed
{
    [self write:@"precious\n" to:@"victim.txt"];
    for (NSNumber *t in @[@(GZIP), @(ZIP)]) {
	NSString *out = [NSString stringWithFormat:@"link-%@", t];
	[[NSFileManager defaultManager]
	    createSymbolicLinkAtPath:[self path:out]
	    withDestinationPath:[self path:@"victim.txt"] error:NULL];

	Carc *c = [self carcType:[t intValue] input:@"src" output:out];
	[c setDiscardRsrc:YES];
	XCTAssertEqual([self run:c], 0);

	NSString *victim = [NSString stringWithContentsOfFile:
	    [self path:@"victim.txt"] encoding:NSUTF8StringEncoding error:NULL];
	XCTAssertEqualObjects(victim, @"precious\n", @"type %@", t);
	NSDictionary *attr = [[NSFileManager defaultManager]
	    attributesOfItemAtPath:[self path:out] error:NULL];
	XCTAssertEqualObjects(attr[NSFileType], NSFileTypeRegular);
    }
}

#pragma mark - Search path

- (void)testToolSearchPathHasOnlySystemFolders
{
    Carc *c = [[Carc alloc] init];
    [c setResourcePath:@"/Apps/CA.app/Contents/Resources"];
    NSArray *dirs = [[c environment][@"PATH"]
	componentsSeparatedByString:@":"];
    XCTAssertEqualObjects(dirs, (@[@"/Apps/CA.app/Contents/Resources",
	@"/usr/bin", @"/bin", @"/usr/sbin", @"/sbin"]));
}

@end
