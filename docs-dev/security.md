# Security review (2026-12-04)

Scope: the app (`CAController`, `CAView`, `Carc`), `carc`, `mkdmg`, bundled third-party code. Each fixed item has a regression test in `CleanArchiverTests/CarcSecurityTests.m` unless noted.

| # | Issue | Impact | Fix |
|---|-------|--------|-----|
| 1 | Archive password passed as `carc -P pw`, then `zip -P pw`, `7za -ppw`, `mkdmg -P pw` | Any local user can read it with `ps -axww` while archiving | App writes it to carc's stdin (`-S`); carc pipes it to `bsdtar` (new session, no tty) and `mkdmg -S`; `hdiutil -stdinpass`. Formats that only take argv passwords (7zip) refuse a password. Test samples the process list during encrypted zip and dmg runs. |
| 2 | `mkdmg` ran `` `hdiutil attach -noverify "$dst_temp"` `` through the shell | Command injection through a folder name containing `"`, `$()` or backticks | All commands run without a shell (list form); image attached at a private mount point under a `File::Temp` folder. |
| 3 | File names were passed to `carc`/`tar`/`gzip`/`bsdtar`/`mkdmg` without `--` | A dropped file named `--help`, `-rf`, … was parsed as an option (carc printed help and "succeeded") | `--` before file operands everywhere. |
| 4 | Output opened with `STDOUT.reopen(dst)` / `zip` default | An existing symlink at the destination was followed, overwriting its target | `unlink` then `open(O_CREAT|O_EXCL|O_NOFOLLOW)`; bsdtar writes to that descriptor. |
| 5 | `-E` encoding interpolated into a bsdtar `--options` string | Extra archiver options could be smuggled in | Encoding names must match `[A-Za-z0-9][A-Za-z0-9._:-]*`. |
| 6 | Child `PATH` included `/usr/local/bin`, `/usr/pkg/bin`, `/opt/local/bin`, `/sw/bin` | A user-writable folder could shadow `tar`/`gzip`/`hdiutil` | `PATH` = bundle Resources + `/usr/bin:/bin:/usr/sbin:/sbin`. |
| 7 | Zip encryption was ZipCrypto | Easily cracked | AES-256 via `bsdtar` (`zip:encryption=aes256`). Encrypted disk images use AES-256 too. |
| 8 | Sparkle 1.22 | CVE-2025-0509 (update signature bypass); feed pointed at upstream's server | Removed (WP3). No test. |
| 9 | Bundled Info-ZIP 3.1b beta (2008-era) | Unmaintained code shipped in the app | Removed (WP3). No test. |

Correctness bugs found on the way: `-C` never excluded `Icon\r` (Ruby `'icon\r'` is a literal backslash); carc always exited 0, hiding archiver failures; `rar` silently did nothing; `CAView` never registered for drops itself (`initWithFrame:` is not called for nib views); `removeFileAtPath:handler:` (cancel) is gone from current AppKit.

## Not changed / residual risk
- A password typed into the app stays in memory as an `NSString` until the archive is made; not wiped.
- `carc -P` still exists for command-line use and is documented as visible to other users.
- No App Sandbox (agreed): the app runs the system archivers with the user's full file access.
- Ad-hoc signature only: Gatekeeper will warn when the app is copied to another Mac.
