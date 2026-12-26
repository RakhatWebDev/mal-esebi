#!/bin/bash
# Lets the fingers touch the screen. Leaves the file `touched` when they are done.
for _ in 1 2 3; do  # A slow simulator may not be ready.
  xcodebuild test-without-building -project check/fingers/Fingers.xcodeproj -scheme Fingers -destination "id=$UDID" -derivedDataPath check/fingers/build > xcode.log 2>&1 && break
  tail -8 xcode.log
  grep -q "failed to initialize" xcode.log || break
done
touch touched
