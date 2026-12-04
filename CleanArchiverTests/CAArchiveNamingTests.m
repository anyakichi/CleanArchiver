//
// CAArchiveNamingTests.m:
// 	Unit tests for the archive naming and preference helpers.
//

#import <XCTest/XCTest.h>
#import "CAArchiveNaming.h"

@interface CAArchiveNamingTests : XCTestCase
@end

@implementation CAArchiveNamingTests

- (void)testExtensionForSingleFile
{
    XCTAssertEqualObjects(CAArchiveExtension(GZIPT, 1, NO), @"gz");
    XCTAssertEqualObjects(CAArchiveExtension(BZIP2T, 1, NO), @"bz2");
    XCTAssertEqualObjects(CAArchiveExtension(ZIPT, 1, NO), @"zip");
    XCTAssertNil(CAArchiveExtension(DMGT, 1, NO),
	@"a disk image needs a folder");
}

- (void)testExtensionForFolder
{
    XCTAssertEqualObjects(CAArchiveExtension(GZIPT, 1, YES), @"tar.gz");
    XCTAssertEqualObjects(CAArchiveExtension(BZIP2T, 1, YES), @"tar.bz2");
    XCTAssertEqualObjects(CAArchiveExtension(ZIPT, 1, YES), @"zip");
    XCTAssertEqualObjects(CAArchiveExtension(DMGT, 1, YES), @"dmg");
}

- (void)testExtensionForSeveralFiles
{
    XCTAssertEqualObjects(CAArchiveExtension(GZIPT, 3, NO), @"tar.gz");
    XCTAssertEqualObjects(CAArchiveExtension(BZIP2T, 2, NO), @"tar.bz2");
    XCTAssertEqualObjects(CAArchiveExtension(ZIPT, 2, NO), @"zip");
}

- (void)testExtensionForUnknownType
{
    XCTAssertNil(CAArchiveExtension((enum archiveTypeMenuIndex)42, 1, NO));
}

- (void)testCandidateForSingleSource
{
    XCTAssertEqualObjects(
	CACandidateArchivePath(@[@"/Users/me/Docs/report.txt"], GZIPT, NO),
	@"/Users/me/Docs/report.txt.gz");
    XCTAssertEqualObjects(
	CACandidateArchivePath(@[@"/Users/me/Project"], ZIPT, YES),
	@"/Users/me/Project.zip");
    XCTAssertEqualObjects(
	CACandidateArchivePath(@[@"/Users/me/Project"], DMGT, YES),
	@"/Users/me/Project.dmg");
}

- (void)testCandidateForSeveralSources
{
    XCTAssertEqualObjects(
	CACandidateArchivePath(@[@"/a/x", @"/a/y"], GZIPT, NO),
	@"Archive.tar.gz");
}

- (void)testCandidateIsNilWithoutSourcesOrForFileDiskImage
{
    XCTAssertNil(CACandidateArchivePath(@[], ZIPT, NO));
    XCTAssertNil(CACandidateArchivePath(@[@"/a/file.txt"], DMGT, NO));
}

- (void)testNeedsSavePanel
{
    XCTAssertFalse(CANeedsSavePanel(@"/a/b.zip", NO));
    XCTAssertTrue(CANeedsSavePanel(@"/a/b.zip", YES), @"would overwrite");
    XCTAssertTrue(CANeedsSavePanel(@"Archive.zip", NO), @"no folder given");
}

- (void)testEncodingFromComboValue
{
    XCTAssertEqualObjects(CAEncodingFromComboValue(@"CP932 (Japanese)"),
	@"CP932");
    XCTAssertEqualObjects(CAEncodingFromComboValue(@"  UTF-8  "), @"UTF-8");
    XCTAssertEqualObjects(CAEncodingFromComboValue(@""), @"");
    XCTAssertEqualObjects(CAEncodingFromComboValue(@"\tCP437\t"), @"CP437");
}

- (void)testCompressionLevelMapping
{
    XCTAssertEqual(CACompressionLevelForMenuIndex(FAST), 1);
    XCTAssertEqual(CACompressionLevelForMenuIndex(NORMAL), -1);
    XCTAssertEqual(CACompressionLevelForMenuIndex(BEST), 9);
    XCTAssertEqual(CAMenuIndexForCompressionLevel(1), FAST);
    XCTAssertEqual(CAMenuIndexForCompressionLevel(9), BEST);
    XCTAssertEqual(CAMenuIndexForCompressionLevel(-1), NORMAL);
    XCTAssertEqual(CAMenuIndexForCompressionLevel(5), NORMAL);
}

@end
