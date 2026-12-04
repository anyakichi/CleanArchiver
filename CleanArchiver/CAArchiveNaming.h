//
// CAArchiveNaming.h:
// 	Pure helpers for CAController: archive names, extensions and the
// 	values read from the preference controls. No AppKit, no file I/O,
// 	so they can be unit tested.
//

#import <Foundation/Foundation.h>

// Index of the items in the archive type pop-up menu.
enum archiveTypeMenuIndex {
    DMGT = 0,
    BZIP2T,
    GZIPT,
    ZIPT,
};

// Index of the items in the compression level pop-up menu.
enum compressionLevelMenuIndex {
    FAST = 0,
    NORMAL,
    BEST,
};

// File name extension for an archive of `count` sources of the given type.
// `firstIsDirectory` tells whether the first source is a folder.
// Returns nil for a disk image of a non-folder or for an unknown type.
NSString *CAArchiveExtension(enum archiveTypeMenuIndex type,
    NSUInteger count, BOOL firstIsDirectory);

// Candidate destination for the archive: "<source>.<ext>" for a single
// source, "Archive.<ext>" (no directory) for several sources.
// Returns nil when CAArchiveExtension returns nil.
NSString *CACandidateArchivePath(NSArray<NSString *> *sources,
    enum archiveTypeMenuIndex type, BOOL firstIsDirectory);

// YES when the user must pick the destination in a save panel: the
// candidate already exists or has no directory part.
BOOL CANeedsSavePanel(NSString *candidate, BOOL candidateExists);

// Encoding name from the combo box text: trimmed, cut at the first space
// ("CP932 (Japanese)" -> "CP932").
NSString *CAEncodingFromComboValue(NSString *value);

// Compression level passed to carc for a level menu index; -1 means the
// archiver's default.
int CACompressionLevelForMenuIndex(NSInteger index);

// Menu index for a stored compression level.
enum compressionLevelMenuIndex CAMenuIndexForCompressionLevel(NSInteger level);
