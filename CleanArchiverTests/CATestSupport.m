//
// CATestSupport.m
//

#import "CATestSupport.h"

@implementation CAToolResult
@end

NSString *CATestResourcePath(void)
{
    // This file lives in <repo>/CleanArchiverTests/.
    NSString *repo = [[[NSString stringWithUTF8String:__FILE__]
	stringByDeletingLastPathComponent] stringByDeletingLastPathComponent];
    return [repo stringByAppendingPathComponent:@"CleanArchiver"];
}

NSString *CATestMakeTempDir(void)
{
    NSString *tmpl = [NSTemporaryDirectory()
	stringByAppendingPathComponent:@"CleanArchiverTests.XXXXXX"];
    char buf[PATH_MAX];

    strlcpy(buf, [tmpl fileSystemRepresentation], sizeof(buf));
    if (mkdtemp(buf) == NULL)
	return nil;
    // Resolve /var -> /private/var so paths compare equal to tool output.
    return [[NSString stringWithUTF8String:buf] stringByResolvingSymlinksInPath];
}

CAToolResult *CATestRun(NSString *tool, NSArray<NSString *> *args,
    NSString *cwd, NSString *input)
{
    NSTask *task = [[NSTask alloc] init];
    NSPipe *out = [NSPipe pipe];
    NSPipe *in = [NSPipe pipe];
    CAToolResult *r = [[CAToolResult alloc] init];
    NSData *data;

    task.executableURL = [NSURL fileURLWithPath:tool];
    task.arguments = args;
    if (cwd != nil)
	task.currentDirectoryURL = [NSURL fileURLWithPath:cwd];
    task.standardOutput = out;
    task.standardError = out;
    task.standardInput = in;

    NSError *err = nil;
    if (![task launchAndReturnError:&err]) {
	r.status = -1;
	r.output = [err description];
	return r;
    }
    if (input != nil)
	[in.fileHandleForWriting
	    writeData:[input dataUsingEncoding:NSUTF8StringEncoding]];
    [in.fileHandleForWriting closeFile];

    data = [out.fileHandleForReading readDataToEndOfFile];
    [task waitUntilExit];

    r.status = task.terminationStatus;
    r.outputData = data;
    r.output = [[NSString alloc] initWithData:data
	encoding:NSUTF8StringEncoding] ?: @"";
    return r;
}

NSString *CATestFindTool(NSString *name)
{
    NSArray *dirs = @[@"/usr/bin", @"/bin", @"/usr/sbin",
	@"/opt/homebrew/bin", @"/usr/local/bin"];

    for (NSString *d in dirs) {
	NSString *p = [d stringByAppendingPathComponent:name];
	if ([[NSFileManager defaultManager] isExecutableFileAtPath:p])
	    return p;
    }
    return nil;
}
