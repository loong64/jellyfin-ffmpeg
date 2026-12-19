#!/bin/bash
set -euo pipefail

if [[ $# -ne 2 ]]; then
    echo "Usage: $0 <toolchain-triple> <zig-target>" >&2
    exit 1
fi

TRIPLE="$1"
ZIG_TARGET="$2"
BINDIR="/usr/local/bin"

find_tool() {
    local tool="$1" candidate
    if command -v "$tool" >/dev/null 2>&1; then
        command -v "$tool"
        return 0
    fi
    while IFS= read -r candidate; do
        if [[ -x "$candidate" ]]; then
            echo "$candidate"
            return 0
        fi
    done < <(compgen -G "/usr/lib/llvm-*/bin/$tool" | sort -Vr)
    echo "Unable to find $tool" >&2
    return 1
}

mkdir -p "$BINDIR"

make_wrapper() {
    local name="$1"
    shift
    cat > "${BINDIR}/${TRIPLE}-${name}" <<EOF
#!/bin/sh
exec $* "\$@"
EOF
    chmod +x "${BINDIR}/${TRIPLE}-${name}"
}

make_cc_wrapper() {
    local name="$1"
    local driver="$2"
    cat > "${BINDIR}/${TRIPLE}-${name}" <<EOF
#!/bin/bash
preprocess=0
for arg in "\$@"; do
    case "\$arg" in
        -print-prog-name=ld|--print-prog-name=ld)
            echo "${BINDIR}/${TRIPLE}-ld"
            exit 0
            ;;
        -E|-M|-MM) preprocess=1 ;;
    esac
done
args=()
while [[ \$# -gt 0 ]]; do
    arg="\$1"
    shift
    if [[ "\$arg" == "-Wl,--version-script" && \$# -gt 0 ]]; then
        args+=("-Wl,--version-script=\$1")
        shift
        continue
    fi
    [[ "\$preprocess" == 1 && "\$arg" == "-c" ]] && continue
    [[ "\$arg" == "-flto=auto" ]] && arg="-flto=thin"
    args+=("\$arg")
done
args+=("-Wno-error=date-time")
exec zig ${driver} -target "${ZIG_TARGET}" "\${args[@]}"
EOF
    chmod +x "${BINDIR}/${TRIPLE}-${name}"
}

LLVM_NM="$(find_tool llvm-nm)"
LLVM_OBJCOPY="$(find_tool llvm-objcopy)"
LLVM_STRIP="$(find_tool llvm-strip)"
LLVM_STRINGS="$(find_tool llvm-strings)"

make_cc_wrapper gcc cc
make_cc_wrapper g++ c++
make_wrapper gcc-ar zig ar
make_wrapper gcc-ranlib zig ranlib
make_wrapper gcc-nm "$LLVM_NM"
make_wrapper ar zig ar
make_wrapper ranlib zig ranlib
make_wrapper nm "$LLVM_NM"
make_wrapper strip "$LLVM_STRIP"
make_wrapper strings "$LLVM_STRINGS"
make_wrapper objcopy "$LLVM_OBJCOPY"
make_wrapper ld zig ld.lld
