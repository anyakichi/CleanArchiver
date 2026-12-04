# CleanArchiver

CleanArchiver is a simple and nifty archiving utility for macOS.

It creates **clean** gzip, bzip2 and zip archives and compressed disk images
that don't include annoying files such as `.DS_Store`, `Icon\r` and `._*`.

This is a modernized fork of
[anyakichi/CleanArchiver](https://github.com/anyakichi/CleanArchiver):

- Runs natively on Apple silicon and Intel (universal), macOS 14 or later,
  including macOS 27 and later releases without Rosetta.
- Password-protected zip archives use AES-256, and disk images use AES-256
  too. Passwords never appear on a command line.
- No built-in updater (Sparkle was removed).
- Unit and integration tests (`CleanArchiverTests`).

## Usage

Drop files or folders on the window, or onto the app icon. Options:

- **Archive type**: disk image (folders only), tar.bz2/bz2, tar.gz/gz, zip.
- **Compression**: fast, normal, best.
- **Exclude .DS_Store**, **Discard resource forks** (`._*` files).
- **Encoding** (zip): file name encoding, e.g. `CP932` for Windows users in
  Japan.
- **Password** (zip, disk image).
- **Archive individually**, **Replace automatically**, **Save as default**.

Note: AES-encrypted zip files open with `bsdtar`, 7-Zip, Keka and WinZip,
but not with the old `unzip` command shipped with macOS. Check that the
recipient's tool supports AES before sending one.

## Building

Requirements: Xcode 16 or later (tested with Xcode 27.2), macOS 14 or later.
The app uses the system's `/usr/bin/ruby`, `/usr/bin/perl`, `bsdtar`, `tar`,
`gzip`, `bzip2` and `hdiutil`.

- Double-click `Ω build CleanArchiver.command`: runs the tests and builds the
  app into `build/Release/CleanArchiver.app`.
- Or: `make test`, `make build`, or open `CleanArchiver.xcodeproj` in Xcode.

The app is ad-hoc signed. On another Mac, open it with right-click → Open the
first time, or sign it with your own Developer ID.

## Command line

`CleanArchiver.app/Contents/Resources/carc` can be used on its own:

```
carc -t zip -D -R -- out.zip folder
echo 'secret' | carc -t zip -S -- secret.zip folder
carc -t dmg -D -- out.dmg folder
```

`-t` gzip|bzip2|xz|zip|dmg, `-0`…`-9` level, `-D` exclude `.DS_Store`,
`-R` discard resource forks, `-C` exclude all Mac-specific files,
`-x pattern` exclude, `-E encoding` (zip), `-S` read password from stdin.

## Development notes

See `CLAUDE.md` for the layout and gotchas, and `docs-dev/security.md` for the
security review.

## Authors

INAJIMA Daisuke, Park Chang-Beom; icon by taka Tombo. Original homepage:
http://www.sopht.jp/cleanarchiver/
