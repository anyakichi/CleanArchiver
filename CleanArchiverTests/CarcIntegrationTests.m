//
// CarcIntegrationTests.m:
// 	Run the real carc (and mkdmg) through Carc on a fixture folder and
// 	inspect the archives with the system tools.
//

#import <XCTest/XCTest.h>
#import <sys/xattr.h>
#import "Carc.h"
#import "CATestSupport.h"

static NSString *const kIconName = @"Icon\r";

@interface CarcIntegrationTests : XCTestCase
@property (nonatomic, copy) NSString *tmp;
@end

@implementation CarcIntegrationTests

#pragma mark - Fixture

- (void)write:(NSString *)text to:(NSString *)relPath
{
    NSString *p = [self.tmp stringByAppendingPathComponent:relPath];
    [[NSFileManager defaultManager]
	createDirectoryAtPath:[p stringByDeletingLastPathComponent]
	withIntermediateDirectories:YES attributes:nil error:NULL];
    XCTAssertTrue([text writeToFile:p atomically:NO
	encoding:NSUTF8StringEncoding error:NULL], @"%@", p);
}

- (void)setUp
{
    self.continueAfterFailure = YES;
    self.tmp = CATestMakeTempDir();
    XCTAssertNotNil(self.tmp);

    // src/
    //   a.txt (with an extended attribute -> ._a.txt in tar archives)
    //   .DS_Store, Icon\r
    //   sub/b.txt, sub/.DS_Store
    [self write:@"hello\n" to:@"src/a.txt"];
    [self write:@"dsstore" to:@"src/.DS_Store"];
    [self write:@"" to:[@"src" stringByAppendingPathComponent:kIconName]];
    [self write:@"bee\n" to:@"src/sub/b.txt"];
    [self write:@"dsstore" to:@"src/sub/.DS_Store"];
    NSString *a = [self.tmp stringByAppendingPathComponent:@"src/a.txt"];
    setxattr([a fileSystemRepresentation], "com.example.test", "x", 1, 0, 0);

    [self write:@"single file\n" to:@"single.txt"];
}

- (void)tearDown
{
    [[NSFileManager defaultManager] removeItemAtPath:self.tmp error:NULL];
}

#pragma mark - Helpers

- (NSString *)path:(NSString *)rel
{
    return [self.tmp stringByAppendingPathComponent:rel];
}

// Runs carc in the temp folder and returns its exit status.
- (int)runType:(enum archiveType)type input:(id)input output:(NSString *)out
    configure:(void (^)(Carc *c))configure
{
    Carc *c = [[Carc alloc] init];
    [c setResourcePath:CATestResourcePath()];
    [c setCurrentDirectoryPath:self.tmp];
    [c setArchiveType:type];
    [c setInput:input];
    [c setOutput:[self path:out]];
    if (configure)
	configure(c);
    [c launch];
    [c waitUntilExit];
    return [c terminationStatus];
}

- (NSArray<NSString *> *)tarList:(NSString *)rel
{
    CAToolResult *r = CATestRun(@"/usr/bin/tar", @[@"-tf", [self path:rel]],
	nil, nil);
    XCTAssertEqual(r.status, 0, @"%@", r.output);
    return [r.output componentsSeparatedByString:@"\n"];
}

- (NSArray<NSString *> *)zipList:(NSString *)rel
{
    CAToolResult *r = CATestRun(@"/usr/bin/zipinfo", @[@"-1", [self path:rel]],
	nil, nil);
    XCTAssertEqual(r.status, 0, @"%@", r.output);
    return [r.output componentsSeparatedByString:@"\n"];
}

// Extracts an archive with bsdtar and returns the relative paths inside.
- (NSArray<NSString *> *)extracted:(NSString *)rel
{
    NSString *dir = [self path:[@"x-" stringByAppendingString:rel]];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir
	withIntermediateDirectories:YES attributes:nil error:NULL];
    CAToolResult *r = CATestRun(@"/usr/bin/bsdtar",
	@[@"-xf", [self path:rel], @"-C", dir], nil, nil);
    XCTAssertEqual(r.status, 0, @"%@", r.output);
    return [[[NSFileManager defaultManager] enumeratorAtPath:dir] allObjects];
}

- (BOOL)list:(NSArray<NSString *> *)list hasName:(NSString *)name
{
    for (NSString *e in list) {
	NSString *trimmed = [e hasSuffix:@"/"]
	    ? [e substringToIndex:[e length] - 1] : e;
	if ([[trimmed lastPathComponent] isEqualToString:name])
	    return YES;
    }
    return NO;
}

- (BOOL)list:(NSArray<NSString *> *)list hasPrefix:(NSString *)prefix
{
    for (NSString *e in list)
	if ([[e lastPathComponent] hasPrefix:prefix])
	    return YES;
    return NO;
}

- (void)assertContentFiles:(NSArray<NSString *> *)list
{
    XCTAssertTrue([self list:list hasName:@"a.txt"], @"%@", list);
    XCTAssertTrue([self list:list hasName:@"b.txt"], @"%@", list);
}

#pragma mark - gzip / bzip2 / xz

- (void)testGzipFolderExcludesDSStoreAndResourceForks
{
    int st = [self runType:GZIP input:@"src" output:@"out.tar.gz"
	configure:^(Carc *c) { [c setExcludeDSS:YES]; [c setDiscardRsrc:YES]; }];
    XCTAssertEqual(st, 0);
    NSArray *list = [self tarList:@"out.tar.gz"];
    [self assertContentFiles:list];
    XCTAssertFalse([self list:list hasName:@".DS_Store"], @"%@", list);
    XCTAssertFalse([self list:list hasPrefix:@"._"], @"%@", list);
}

- (void)testGzipFolderKeepsDSStoreWhenNotExcluded
{
    int st = [self runType:GZIP input:@"src" output:@"out.tar.gz"
	configure:nil];
    XCTAssertEqual(st, 0);
    NSArray *list = [self tarList:@"out.tar.gz"];
    [self assertContentFiles:list];
    XCTAssertTrue([self list:list hasName:@".DS_Store"], @"%@", list);
}

- (void)testExcludeMacFilesRemovesIcon
{
    XCTAssertEqual([self runType:GZIP input:@"src" output:@"plain.tar.gz"
	configure:nil], 0);
    int st = [self runType:GZIP input:@"src" output:@"out.tar.gz"
	configure:^(Carc *c) { [c setExcludeMacFiles:YES]; }];
    XCTAssertEqual(st, 0);
    XCTAssertTrue([self list:[self extracted:@"plain.tar.gz"] hasName:kIconName],
	@"fixture check: Icon\\r is kept without -C");
    NSArray *list = [self extracted:@"out.tar.gz"];
    [self assertContentFiles:list];
    XCTAssertFalse([self list:list hasName:kIconName], @"%@", list);
    XCTAssertFalse([self list:list hasName:@".DS_Store"], @"%@", list);
    XCTAssertFalse([self list:list hasPrefix:@"._"], @"%@", list);
}

- (void)testExcludedPattern
{
    int st = [self runType:GZIP input:@"src" output:@"out.tar.gz"
	configure:^(Carc *c) { [c setExcludedFiles:@[@"b.txt"]]; }];
    XCTAssertEqual(st, 0);
    NSArray *list = [self tarList:@"out.tar.gz"];
    XCTAssertTrue([self list:list hasName:@"a.txt"], @"%@", list);
    XCTAssertFalse([self list:list hasName:@"b.txt"], @"%@", list);
}

- (void)testGzipSingleFileRoundTrip
{
    int st = [self runType:GZIP input:@"single.txt" output:@"single.txt.gz"
	configure:^(Carc *c) { [c setDiscardRsrc:YES]; }];
    XCTAssertEqual(st, 0);
    CAToolResult *r = CATestRun(@"/usr/bin/gzip",
	@[@"-dc", [self path:@"single.txt.gz"]], nil, nil);
    XCTAssertEqual(r.status, 0);
    XCTAssertEqualObjects(r.output, @"single file\n");
}

- (void)testBzip2Folder
{
    int st = [self runType:BZIP2 input:@"src" output:@"out.tar.bz2"
	configure:^(Carc *c) { [c setExcludeDSS:YES]; [c setDiscardRsrc:YES]; }];
    XCTAssertEqual(st, 0);
    NSArray *list = [self tarList:@"out.tar.bz2"];
    [self assertContentFiles:list];
    XCTAssertFalse([self list:list hasName:@".DS_Store"], @"%@", list);
    NSData *head = [[NSFileHandle fileHandleForReadingAtPath:
	[self path:@"out.tar.bz2"]] readDataOfLength:3];
    XCTAssertEqualObjects(head, [@"BZh" dataUsingEncoding:NSASCIIStringEncoding]);
}

- (void)testSeveralSourcesInOneTar
{
    int st = [self runType:GZIP input:@[@"src", @"single.txt"]
	output:@"Archive.tar.gz"
	configure:^(Carc *c) { [c setDiscardRsrc:YES]; }];
    XCTAssertEqual(st, 0);
    NSArray *list = [self tarList:@"Archive.tar.gz"];
    [self assertContentFiles:list];
    XCTAssertTrue([self list:list hasName:@"single.txt"], @"%@", list);
}

- (void)testCompressionLevelChangesOutput
{
    NSMutableString *text = [NSMutableString string];
    for (int i = 0; i < 5000; i++)
	[text appendFormat:@"line %d of a compressible file\n", i % 7];
    [self write:text to:@"big.txt"];

    XCTAssertEqual([self runType:GZIP input:@"big.txt" output:@"fast.gz"
	configure:^(Carc *c) {
	    [c setDiscardRsrc:YES]; [c setCompressionLevel:1]; }], 0);
    XCTAssertEqual([self runType:GZIP input:@"big.txt" output:@"best.gz"
	configure:^(Carc *c) {
	    [c setDiscardRsrc:YES]; [c setCompressionLevel:9]; }], 0);

    NSFileManager *fm = [NSFileManager defaultManager];
    unsigned long long fast = [[fm attributesOfItemAtPath:[self path:@"fast.gz"]
	error:NULL] fileSize];
    unsigned long long best = [[fm attributesOfItemAtPath:[self path:@"best.gz"]
	error:NULL] fileSize];
    XCTAssertGreaterThan(fast, 0ULL);
    XCTAssertLessThanOrEqual(best, fast);
}

#pragma mark - zip

- (void)testZipFolderExcludesDSStoreAndResourceForks
{
    int st = [self runType:ZIP input:@"src" output:@"out.zip"
	configure:^(Carc *c) { [c setExcludeDSS:YES]; [c setDiscardRsrc:YES]; }];
    XCTAssertEqual(st, 0);
    NSArray *list = [self zipList:@"out.zip"];
    [self assertContentFiles:list];
    XCTAssertFalse([self list:list hasName:@".DS_Store"], @"%@", list);
    XCTAssertFalse([self list:list hasPrefix:@"._"], @"%@", list);
    for (NSString *e in list)
	XCTAssertFalse([e hasPrefix:@"__MACOSX"], @"%@", list);
}

- (void)testZipExcludeMacFilesRemovesIcon
{
    int st = [self runType:ZIP input:@"src" output:@"out.zip"
	configure:^(Carc *c) { [c setExcludeMacFiles:YES]; }];
    XCTAssertEqual(st, 0);
    NSArray *list = [self extracted:@"out.zip"];
    [self assertContentFiles:list];
    XCTAssertFalse([self list:list hasName:kIconName], @"%@", list);
    XCTAssertFalse([self list:list hasName:@".DS_Store"], @"%@", list);
}

- (void)testZipReplacesExistingArchive
{
    [self write:@"not a zip" to:@"out.zip"];
    int st = [self runType:ZIP input:@"single.txt" output:@"out.zip"
	configure:nil];
    XCTAssertEqual(st, 0);
    NSArray *list = [self zipList:@"out.zip"];
    XCTAssertTrue([self list:list hasName:@"single.txt"], @"%@", list);
}

- (void)testZipWithPasswordIsAESEncrypted
{
    int st = [self runType:ZIP input:@"single.txt" output:@"secret.zip"
	configure:^(Carc *c) { [c setArchivePassword:@"pa ss$word"]; }];
    XCTAssertEqual(st, 0);

    // AES encryption is marked by the 0x9901 extra field (WinZip AE-x).
    NSData *zip = [NSData dataWithContentsOfFile:[self path:@"secret.zip"]];
    const uint8_t aes[] = {0x01, 0x99};
    XCTAssertNotEqual([zip rangeOfData:[NSData dataWithBytes:aes length:2]
	options:0 range:NSMakeRange(0, [zip length])].location, NSNotFound,
	@"not AES encrypted");
    XCTAssertEqual([zip rangeOfData:[@"single file" dataUsingEncoding:
	NSUTF8StringEncoding] options:0
	range:NSMakeRange(0, [zip length])].location, NSNotFound,
	@"plain text found in the archive");

    CAToolResult *good = CATestRun(@"/usr/bin/bsdtar",
	@[@"-xOf", [self path:@"secret.zip"], @"--passphrase", @"pa ss$word"],
	nil, nil);
    XCTAssertEqual(good.status, 0, @"%@", good.output);
    XCTAssertEqualObjects(good.output, @"single file\n");

    CAToolResult *bad = CATestRun(@"/usr/bin/bsdtar",
	@[@"-xOf", [self path:@"secret.zip"], @"--passphrase", @"wrong"],
	nil, nil);
    XCTAssertNotEqual(bad.status, 0);
    XCTAssertFalse([bad.output containsString:@"single file"]);
}

- (void)testZipEncodingWritesNamesInThatEncoding
{
    NSString *name = @"日本語.txt";	// 日本語.txt
    [self write:@"nihongo\n" to:name];

    int st = [self runType:ZIP input:name output:@"jp.zip"
	configure:^(Carc *c) { [c setEncoding:@"CP932"]; }];
    XCTAssertEqual(st, 0);

    NSData *zip = [NSData dataWithContentsOfFile:[self path:@"jp.zip"]];
    NSData *sjis = [name dataUsingEncoding:
	CFStringConvertEncodingToNSStringEncoding(kCFStringEncodingDOSJapanese)];
    NSData *utf8 = [name dataUsingEncoding:NSUTF8StringEncoding];
    XCTAssertNotEqual([zip rangeOfData:sjis options:0
	range:NSMakeRange(0, [zip length])].location, NSNotFound);
    XCTAssertEqual([zip rangeOfData:utf8 options:0
	range:NSMakeRange(0, [zip length])].location, NSNotFound);
}

#pragma mark - failures

- (void)testFailureIsReportedForZip
{
    int st = [self runType:ZIP input:@"does-not-exist" output:@"x.zip"
	configure:nil];
    XCTAssertNotEqual(st, 0);
}

- (void)testFailureIsReportedForTar
{
    int st = [self runType:GZIP input:@[@"src", @"does-not-exist"]
	output:@"x.tar.gz" configure:nil];
    XCTAssertNotEqual(st, 0);
}

#pragma mark - disk image

- (NSArray<NSString *> *)dmgList:(NSString *)rel password:(NSString *)pw
{
    NSString *mnt = [self path:@"mnt"];
    [[NSFileManager defaultManager] createDirectoryAtPath:mnt
	withIntermediateDirectories:YES attributes:nil error:NULL];

    NSMutableArray *args = [@[@"attach", @"-nobrowse", @"-readonly",
	@"-noverify", @"-mountpoint", mnt, [self path:rel]] mutableCopy];
    if (pw != nil)
	[args addObject:@"-stdinpass"];
    CAToolResult *r = CATestRun(@"/usr/bin/hdiutil", args, nil, pw);
    if (r.status != 0)
	return nil;

    NSMutableArray *list = [NSMutableArray array];
    NSDirectoryEnumerator *en =
	[[NSFileManager defaultManager] enumeratorAtPath:mnt];
    for (NSString *p in en)
	[list addObject:p];
    CATestRun(@"/usr/bin/hdiutil", @[@"detach", @"-force", mnt], nil, nil);
    return list;
}

- (void)testDiskImageExcludesDSStore
{
    int st = [self runType:DMG input:@"src" output:@"out.dmg"
	configure:^(Carc *c) { [c setExcludeDSS:YES]; }];
    XCTAssertEqual(st, 0);
    NSArray *list = [self dmgList:@"out.dmg" password:nil];
    XCTAssertNotNil(list, @"could not attach the disk image");
    [self assertContentFiles:list];
    XCTAssertFalse([self list:list hasName:@".DS_Store"], @"%@", list);
    XCTAssertFalse([[NSFileManager defaultManager]
	fileExistsAtPath:[self path:@"out.temp.dmg"]], @"temp image left");
}

- (void)testEncryptedDiskImage
{
    int st = [self runType:DMG input:@"src" output:@"enc.dmg"
	configure:^(Carc *c) { [c setArchivePassword:@"s3cret pw"]; }];
    XCTAssertEqual(st, 0);
    XCTAssertNil([self dmgList:@"enc.dmg" password:@"wrong"]);
    NSArray *list = [self dmgList:@"enc.dmg" password:@"s3cret pw"];
    XCTAssertNotNil(list);
    [self assertContentFiles:list];
}

- (void)testDiskImageRefusesSingleFile
{
    int st = [self runType:DMG input:@"single.txt" output:@"x.dmg"
	configure:nil];
    XCTAssertNotEqual(st, 0);
}

@end
