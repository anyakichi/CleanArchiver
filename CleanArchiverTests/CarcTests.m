//
// CarcTests.m:
// 	Unit tests for the command line Carc builds for carc.
//

#import <XCTest/XCTest.h>
#import "Carc.h"

@interface CarcTests : XCTestCase
@end

@implementation CarcTests

- (Carc *)carcWithType:(enum archiveType)type
{
    Carc *c = [[Carc alloc] init];
    [c setArchiveType:type];
    [c setInput:@"src"];
    [c setOutput:@"/tmp/out.tar.gz"];
    return c;
}

- (void)testArchiveTypeNames
{
    NSDictionary *names = @{
	@(BZIP2): @"bzip2", @(DMG): @"dmg", @(GZIP): @"gzip",
	@(RAR): @"rar", @(SZIP): @"7zip", @(XZ): @"xz", @(ZIP): @"zip",
    };
    for (NSNumber *type in names) {
	NSArray *args = [[self carcWithType:[type intValue]] arguments];
	XCTAssertEqualObjects(args,
	    (@[@"-t", names[type], @"--", @"/tmp/out.tar.gz", @"src"]));
    }
}

- (void)testNoArgumentsWithoutTypeInputOrOutput
{
    Carc *c = [self carcWithType:NULL_TYPE];
    XCTAssertNil([c arguments]);

    c = [self carcWithType:GZIP];
    [c setInput:nil];
    XCTAssertNil([c arguments]);

    c = [self carcWithType:GZIP];
    [c setOutput:nil];
    XCTAssertNil([c arguments]);
}

- (void)testOptionsAreAddedBeforeOutputAndInput
{
    Carc *c = [self carcWithType:ZIP];
    [c setCompressionLevel:9];
    [c setDiscardRsrc:YES];
    [c setEncoding:@"CP932"];
    [c setExcludeDSS:YES];
    [c setExcludeMacFiles:YES];
    [c setExcludedFiles:@[@"*.o", @"build"]];
    [c setOutput:@"/tmp/a.zip"];
    [c setInput:@[@"x", @"y z"]];

    NSArray *args = [c arguments];
    NSArray *expected = @[@"-t", @"zip", @"-9", @"-R", @"-E", @"CP932",
	@"-D", @"-C", @"-x", @"*.o", @"-x", @"build", @"--", @"/tmp/a.zip",
	@"x", @"y z"];
    XCTAssertEqualObjects(args, expected);
}

- (void)testDefaultLevelIsNotPassed
{
    Carc *c = [self carcWithType:GZIP];
    XCTAssertEqual([c compressionLevel], -1);
    for (NSString *a in [c arguments])
	XCTAssertFalse([a hasPrefix:@"-"] && [a length] == 2 &&
	    isdigit([a characterAtIndex:1]), @"unexpected level %@", a);
}

- (void)testPipesBecomeDash
{
    Carc *c = [self carcWithType:GZIP];
    [c setOutput:[NSPipe pipe]];
    [c setInput:[NSPipe pipe]];
    XCTAssertEqualObjects([c arguments], (@[@"-t", @"gzip", @"--", @"-", @"-"]));
}

- (void)testEnvironmentPathStartsWithResourcePath
{
    Carc *c = [self carcWithType:GZIP];
    [c setResourcePath:@"/Apps/CA.app/Contents/Resources"];
    NSString *path = [c environment][@"PATH"];
    XCTAssertTrue([path hasPrefix:@"/Apps/CA.app/Contents/Resources:"], @"%@",
	path);
    XCTAssertTrue([[path componentsSeparatedByString:@":"]
	containsObject:@"/usr/bin"]);
}

- (void)testDefaultResourcePathIsMainBundleResources
{
    Carc *c = [[Carc alloc] init];
    XCTAssertEqualObjects([c resourcePath],
	[[NSBundle mainBundle] resourcePath]);
}

- (void)testPasswordIsRequestedOnStdin
{
    Carc *c = [self carcWithType:ZIP];
    [c setArchivePassword:@"pw"];
    NSArray *args = [c arguments];
    XCTAssertTrue([args containsObject:@"-S"], @"%@", args);
    XCTAssertFalse([args containsObject:@"-P"], @"%@", args);

    [c setArchivePassword:@""];
    XCTAssertFalse([[c arguments] containsObject:@"-S"]);
}

- (void)testDeallocWithoutLaunchDoesNotThrow
{
    @autoreleasepool {
	Carc *c = [self carcWithType:GZIP];
	(void)c;
    }
}

@end
