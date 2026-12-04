#!/usr/bin/env bash
# Double-click to run the tests and build CleanArchiver.app (Release,
# universal) into ./build/Release/.
cd "$(dirname "$0")" || exit 1
export PATH="/usr/bin:/bin:/usr/sbin:/sbin:$PATH"

DERIVED="$PWD/build/DerivedData"

if xcodebuild -project CleanArchiver.xcodeproj -scheme CleanArchiver \
       -destination "platform=macOS,arch=$(uname -m)" \
       -derivedDataPath "$DERIVED" -quiet test &&
   xcodebuild -project CleanArchiver.xcodeproj -scheme CleanArchiver \
       -configuration Release -derivedDataPath "$DERIVED" -quiet build; then
  rm -rf build/Release
  mkdir -p build/Release
  ditto "$DERIVED/Build/Products/Release/CleanArchiver.app" \
        build/Release/CleanArchiver.app
  echo
  echo "Done: tests passed; app at $PWD/build/Release/CleanArchiver.app"
  status=0
else
  echo
  echo "Build FAILED (see the messages above)."
  status=1
fi
exit $status
