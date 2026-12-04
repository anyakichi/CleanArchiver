# CleanArchiver (fork)

Fork of [anyakichi/CleanArchiver](https://github.com/anyakichi/CleanArchiver): a drop-target Mac app that makes gzip/bzip2/zip archives and disk images without `.DS_Store`, `._*` and `Icon\r`. Remotes: `origin` = `chatchavan/CleanArchiver`, `upstream` = `anyakichi/CleanArchiver`. Work is committed on `master`, local only unless asked to push.

## Layout
- `CleanArchiver/` app sources (Objective-C, ARC, `MainMenu.xib` in `Localized/{en,ja}.lproj`).
  - `CAController` UI controller; `CAView` drop target; `Carc` builds the `carc` command line and runs it with `NSTask`.
  - `CAArchiveNaming` pure helpers (extensions, candidate names, encoding/level parsing), unit-tested.
  - `carc` (Ruby, `/usr/bin/ruby` 2.6) does the archiving: tar + gzip/bzip2/xz, zip via `bsdtar`, dmg via `mkdmg`.
  - `mkdmg` (Perl, `/usr/bin/perl`) builds a disk image with `hdiutil`.
- `CleanArchiverTests/` XCTest bundle (no host app): `CAArchiveNamingTests`, `CarcTests` (arguments), `CarcIntegrationTests` (runs the real scripts, inspects archives), `CarcSecurityTests`.
- `docs-dev/security.md` security review and decisions.
- `MainMenu.nib/` folders in `Localized/` are stale upstream build artifacts, not used by the build.

## Commands
- Build + test, double-clickable: `Ω build CleanArchiver.command` (tests, then Release universal app in `build/Release/`).
- Tests: `xcodebuild -project CleanArchiver.xcodeproj -scheme CleanArchiver -destination "platform=macOS,arch=$(uname -m)" test` (~35 s; the dmg tests call `hdiutil`).
- `make build|test|clean` wrap `xcodebuild`.

## Decisions (agreed 2026-12-04)
- Keep Objective-C + xib and the Ruby/Perl scripts (no Swift rewrite). Minimum macOS 14, universal arm64 + x86_64, hardened runtime, ad-hoc signing, no App Sandbox (it would block writing next to the sources).
- Sparkle removed (was Intel-only 1.22 with CVE-2025-0509, feed pointed at upstream). Bundled Info-ZIP 3.1b removed (no longer compiles); zip archives come from the system `bsdtar`: AES-256 encryption, `-E` maps to `zip:hdrcharset`.
- Legacy carc options kept (7zip, xz, `-O`, `-I`); the no-op "Internet-Enabled Disk Image" checkbox is hidden (hdiutil dropped internet-enable). Disk images stay HFS+.
- Passwords never on a command line: app → `carc -S` (stdin) → `bsdtar` (stdin, detached with `setsid` so it doesn't prompt on a tty) / `mkdmg -S` → `hdiutil -stdinpass`.

## Gotchas
- macOS `/usr/bin/unzip` (6.0) cannot open AES zips; verify with `bsdtar -xf … --passphrase …`. Users on old unzip tools need 7-Zip/Keka/Archive Utility.
- `tar -t` prints `\r` as a literal `\r`, so check `Icon\r` by extracting, not by listing.
- Without `--passphrase`, `bsdtar` prompts on `/dev/tty` if there is one; `carc` runs it in a new session so it reads stdin.
- `carc` must get `--` before file names: Ruby OptionParser permutes, so a dropped file named `--help` was parsed as an option.
- Opening several files at once makes the app show a save panel for `Archive.<ext>`; headless smoke tests should open one folder at a time (`open -a build/Release/CleanArchiver.app <folder>` archives and quits).
- The bundle id is still `jp.sopht.CleanArchiver`, so the fork shares preferences with an installed upstream copy.
- `/usr/bin/ruby` is a deprecated system runtime; if Apple removes it, `carc` must be ported (the app only needs the zip/tar/dmg paths).
