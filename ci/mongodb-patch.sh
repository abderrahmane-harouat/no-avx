#!/usr/bin/env bash
# Lower MongoDB's CPU floor from Sandy Bridge (AVX) to the legacy floor: x86-64 + CMPXCHG16B + LAHF/SAHF.
# Run in a checkout of mongodb/mongo. Each edit is checked: if upstream moved the line, this fails instead of
# building something that still needs the newer CPU.
#
#   mongodb-patch.sh [mongo source directory]
set -euo pipefail
cd "${1:-.}"

# swap <file> <exact old text> <new text> <how many times the old text must occur>
swap() {
  local n; n=$(grep -cF -- "$2" "$1" || true)
  [ "$n" = "$4" ] || { echo "::error::$1: expected $4 of '$2', found $n"; exit 1; }
  OLD=$2 NEW=$3 perl -0pi -e 's/\Q$ENV{OLD}\E/$ENV{NEW}/g' "$1"
  echo "patched $1: $2"
}

# 1. Every compile: the toolchain passes -march=sandybridge, which lets the compiler use AVX anywhere.
swap bazel/toolchains/cc/mongo_linux/mongo_linux_cc_toolchain_config.bzl \
  '"-march=sandybridge", "-mtune=generic", "-mprefer-vector-width=128"' \
  '"-march=x86-64", "-mcx16", "-msahf", "-mtune=generic"' 1

# 2. The JavaScript engine (mozjs) is compiled with -mavx2 as a whole, for one file of AVX2 string searches
#    that it chooses at run time. Without the flag that file cannot be compiled, so its own "AVX2 not supported
#    in this binary" branch is taken and the SSE2 searches are always used.
swap src/third_party/mozjs/BUILD.bazel '(["-mavx2"] if arch == "x86_64" and os != "windows" else [])' '[]' 1
swap src/third_party/mozjs/BUILD.bazel '"//bazel/config:linux_x86_64": ["-mavx2"],' '"//bazel/config:linux_x86_64": [],' 1
swap src/third_party/mozjs/extract/mozglue/misc/SIMD_avx2.cpp \
  '#if defined(MOZILLA_MAY_SUPPORT_AVX2) && defined(__x86_64__)' '#if 0 /* legacy CPU floor: no AVX2 path */' 1
swap src/third_party/mozjs/extract/mozglue/misc/SIMD.cpp \
  '#  if defined(MOZILLA_MAY_SUPPORT_AVX2) && defined(__x86_64__)' '#  if 0 /* legacy CPU floor: no AVX2 path */' 1

# 3. Snappy's settings for Linux x86-64 are written out by hand and say SSSE3 and SSE4.2 (crc32) exist.
c=src/third_party/snappy/platform/build_linux_x86_64/config.h
swap "$c" '#define SNAPPY_HAVE_SSSE3 1' '#define SNAPPY_HAVE_SSSE3 0' 1
swap "$c" '#define SNAPPY_HAVE_X86_CRC32 1' '#define SNAPPY_HAVE_X86_CRC32 0' 1

# Nothing else in the build files may ask for a newer CPU for a whole library. (Abseil's randen_hwaes is the
# one exception: a single file built with -maes -msse4.1 and entered only after a CPUID check.)
left=$(grep -rnE '"-m(avx|avx2|avx512[a-z]*|sse3|ssse3|sse4|sse4\.1|sse4\.2|popcnt|bmi2?|lzcnt|fma|pclmul|aes|march=[a-z0-9-]+)"' \
  --include='*.bazel' --include='*.bzl' --include=BUILD bazel src 2>/dev/null |
  grep -vE 'abseil-cpp/dist/absl/(random/internal/BUILD.bazel|copts/)|armv8|power|z196|march=x86-64"|/dist/third_party/|mongo_(apple|windows)|macos_x86_64' || true)
if [ -n "$left" ]; then echo "::error::other CPU flags are left in the build files:"; echo "$left"; exit 1; fi
echo "ok: no other CPU flags in the build files"
