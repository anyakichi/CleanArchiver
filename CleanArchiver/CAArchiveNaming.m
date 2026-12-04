//
// CAArchiveNaming.m:
// 	Pure helpers for CAController (see CAArchiveNaming.h).
//

#import "CAArchiveNaming.h"

NSString *CAArchiveExtension(enum archiveTypeMenuIndex type,
    NSUInteger count, BOOL firstIsDirectory)
{
    BOOL single = (count == 1 && !firstIsDirectory);

    switch (type) {
    case DMGT:
	return firstIsDirectory ? @"dmg" : nil;
    case BZIP2T:
	return single ? @"bz2" : @"tar.bz2";
    case GZIPT:
	return single ? @"gz" : @"tar.gz";
    case ZIPT:
	return @"zip";
    }
    return nil;
}

NSString *CACandidateArchivePath(NSArray<NSString *> *sources,
    enum archiveTypeMenuIndex type, BOOL firstIsDirectory)
{
    NSString *ext;

    if ([sources count] == 0)
	return nil;
    ext = CAArchiveExtension(type, [sources count], firstIsDirectory);
    if (ext == nil)
	return nil;
    if ([sources count] == 1)
	return [[sources objectAtIndex:0] stringByAppendingPathExtension:ext];
    return [@"Archive" stringByAppendingPathExtension:ext];
}

BOOL CANeedsSavePanel(NSString *candidate, BOOL candidateExists)
{

    return candidateExists ||
	[[candidate stringByDeletingLastPathComponent] isEqualToString:@""];
}

NSString *CAEncodingFromComboValue(NSString *value)
{
    NSString *encoding;
    NSRange r;

    encoding = [value stringByTrimmingCharactersInSet:
	[NSCharacterSet whitespaceCharacterSet]];
    r = [encoding rangeOfString:@" "];
    if (r.location != NSNotFound)
	encoding = [encoding substringToIndex:r.location];
    return encoding;
}

int CACompressionLevelForMenuIndex(NSInteger index)
{

    switch (index) {
    case FAST:
	return 1;
    case BEST:
	return 9;
    default:
	return -1;
    }
}

enum compressionLevelMenuIndex CAMenuIndexForCompressionLevel(NSInteger level)
{

    switch (level) {
    case 1:
	return FAST;
    case 9:
	return BEST;
    default:
	return NORMAL;
    }
}
