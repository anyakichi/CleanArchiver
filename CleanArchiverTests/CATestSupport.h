//
// CATestSupport.h:
// 	Helpers shared by the CleanArchiver tests: temp folders, running
// 	command-line tools and locating the source tree.
//

#import <Foundation/Foundation.h>

// Result of running a tool.
@interface CAToolResult : NSObject
@property (nonatomic) int status;
@property (nonatomic, copy) NSString *output;	// stdout + stderr, UTF-8
@property (nonatomic, copy) NSData *outputData;
@end

// Folder of the CleanArchiver app sources (holds carc and mkdmg).
NSString *CATestResourcePath(void);

// New empty temporary folder; removed by the caller.
NSString *CATestMakeTempDir(void);

// Runs `tool` with `args` in `cwd` (may be nil). `input` is written to its
// stdin when not nil.
CAToolResult *CATestRun(NSString *tool, NSArray<NSString *> *args,
    NSString *cwd, NSString *input);

// Absolute path of a tool found in PATH-like `dirs`, or nil.
NSString *CATestFindTool(NSString *name);
