#!/bin/sh
set -eu
source_file="$SRCROOT/Runner/GoogleService-Info.plist"
output_directory="$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH"
if [ -f "$source_file" ]; then
    mkdir -p "$output_directory"
    cp "$source_file" "$output_directory/GoogleService-Info.plist"
else
    rm -f "$output_directory/GoogleService-Info.plist"
fi
