#!/usr/bin/env bash
set -e

echo "=== Step 1: Installing System Dependencies via Homebrew ==="
if ! command -v brew &> /dev/null; then
    echo "Error: Homebrew is required but not found."
    exit 1
fi

brew install cmake ninja doxygen boost dcmtk openssl@3 jsoncpp libpng libjpeg sqlite libtiff

echo "=== Step 2: Preparing Orthanc Source Tree ==="
ORTHANC_VERSION="1.12.5"
TARGET_DIR="$HOME/orthanc-build-src"

if [ -d "$TARGET_DIR" ]; then rm -rf "$TARGET_DIR"; fi
mkdir -p "$TARGET_DIR"
cd "$TARGET_DIR"

curl -L "https://orthanc.uclouvain.be/downloads/sources/orthanc/Orthanc-${ORTHANC_VERSION}.tar.gz" -o orthanc.tar.gz
tar -xf orthanc.tar.gz
cd "Orthanc-${ORTHANC_VERSION}"

echo "=== Step 2b: Patching macOS/AppleClang build quirks ==="
# Homebrew's protobuf/jsoncpp headers under /opt/homebrew/include shadow the
# bundled copies Orthanc downloads for itself; make the bundled headers win.
perl -0pi -e 's/include_directories\(\s*\$\{JSONCPP_SOURCES_DIR\}\/include\s*\)/include_directories(\n    BEFORE\n    \${JSONCPP_SOURCES_DIR}\/include\n    )/' OrthancFramework/Resources/CMake/JsonCppConfiguration.cmake
perl -0pi -e 's/include_directories\(\s*\$\{PROTOBUF_SOURCE_DIR\}\/src\s*\)/include_directories(\n  BEFORE\n  \${PROTOBUF_SOURCE_DIR}\/src\n  )/' OrthancFramework/Resources/ProtocolBuffers/ProtobufLibrary.cmake
# AppleClang's compiler ID isn't "Clang", so this per-file macro helper was a no-op on macOS.
perl -0pi -e 's/(function\(DefineSourceBasenameForTarget targetname\)\s*\n(?:[^\n]*\n){2}\s*if \(CMAKE_COMPILER_IS_GNUCXX OR\s*\n\s*CMAKE_CXX_COMPILER_ID STREQUAL "Clang")\)/$1 OR\n      CMAKE_CXX_COMPILER_ID STREQUAL "AppleClang")/' OrthancFramework/Resources/CMake/Compiler.cmake

echo "=== Step 3: Configuring with System Libraries ==="
CMAKE_SOURCE_PATH=$(dirname "$(find . -name "CMakeLists.txt" | grep -v "Plugins" | grep -v "Framework" | head -n 1)")
if [ -z "$CMAKE_SOURCE_PATH" ] || [ "$CMAKE_SOURCE_PATH" == "." ]; then
    CMAKE_SOURCE_PATH="."
fi

mkdir -p build
cd build

OPENSSL_ROOT=$(brew --prefix openssl@3)
DCMTK_DICT_DIR=$(dirname "$(find "$(brew --prefix dcmtk)/share" -name "dicom.dic" | head -n 1)")

cmake -S "../$CMAKE_SOURCE_PATH" -B . \
  -G Ninja \
  -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
  -DCMAKE_BUILD_TYPE=Release \
  -DSTATIC_BUILD=OFF \
  -DSTANDALONE_BUILD=ON \
  -DUSE_SYSTEM_BOOST=OFF \
  -DUSE_SYSTEM_DCMTK=ON \
  -DUSE_SYSTEM_OPENSSL=ON \
  -DUSE_SYSTEM_JSONCPP=OFF \
  -DUSE_SYSTEM_CIVETWEB=OFF \
  -DUSE_SYSTEM_LUA=OFF \
  -DUSE_SYSTEM_PUGIXML=OFF \
  -DUSE_SYSTEM_GOOGLE_TEST=OFF \
  -DUSE_SYSTEM_PROTOBUF=OFF \
  -DUSE_SYSTEM_UUID=OFF \
  -DOPENSSL_ROOT_DIR="$OPENSSL_ROOT" \
  -DDCMTK_DICTIONARY_DIR="$DCMTK_DICT_DIR" \
  -DCMAKE_CXX_FLAGS="-DAT_NO_AUTOMOUNT=0" \
  -DCMAKE_EXE_LINKER_FLAGS="-L/opt/homebrew/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-L/opt/homebrew/lib" \
  -DALLOW_DOWNLOADS=ON

echo "=== Step 4: Compiling Native Orthanc Binary ==="
export CMAKE_POLICY_VERSION_MINIMUM=3.5
ninja

echo "=== Build Complete! ==="
echo "The native Apple Silicon Orthanc binary is available at: $(pwd)/Orthanc"
./Orthanc --version | head -n 1