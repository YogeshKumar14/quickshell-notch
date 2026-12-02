#!/bin/bash
# Quickshell Notch Codebase Validation Pipeline
# Batched syntax verification across QML (qmllint), Python (py_compile), and Bash (bash -n).

DIR="${QUICKSHELL_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
EXIT_CODE=0

echo "======================================"
echo " Starting Codebase Validation Pipeline"
echo "======================================"

echo -ne "[1/3] Validating QML Syntax (qmllint)... "
mapfile -t QML_FILES < <(find "$DIR" -name "*.qml" ! -name "scratch_*" ! -name "test_*")
if [ ${#QML_FILES[@]} -eq 0 ] || qmllint "${QML_FILES[@]}" > /dev/null 2>&1; then
    echo "✅ Passed (${#QML_FILES[@]} files)"
else
    echo ""
    qmllint "${QML_FILES[@]}" || true
    EXIT_CODE=1
fi

echo -ne "[2/3] Compiling Python Backend & Tests... "
mapfile -t PY_FILES < <(find "$DIR/scripts" "$DIR/tests" -name "*.py" 2>/dev/null)
if [ ${#PY_FILES[@]} -eq 0 ] || python3 -B -m py_compile "${PY_FILES[@]}" > /dev/null 2>&1; then
    echo "✅ Passed (${#PY_FILES[@]} files)"
else
    echo ""
    for file in "${PY_FILES[@]}"; do
        python3 -B -m py_compile "$file" || EXIT_CODE=1
    done
    EXIT_CODE=1
fi

echo -ne "[3/3] Validating Bash AST... "
mapfile -t SH_FILES < <(
    find "$DIR" -maxdepth 1 -name "*.sh"
    find "$DIR/scripts" -name "*.sh"
    [ -f "$DIR/bin/quickshell-notch" ] && echo "$DIR/bin/quickshell-notch"
    [ -f "$DIR/packaging/quickshell-notch.install" ] && echo "$DIR/packaging/quickshell-notch.install"
)
SH_FAILS=0
for file in "${SH_FILES[@]}"; do
    if ! bash -n "$file" > /dev/null 2>&1; then
        echo -e "\n  ❌ Failed: $file"
        bash -n "$file"
        SH_FAILS=$((SH_FAILS + 1))
    fi
done

if [ $SH_FAILS -eq 0 ]; then
    echo "✅ Passed (${#SH_FILES[@]} files)"
else
    EXIT_CODE=1
fi

echo "======================================"
if [ $EXIT_CODE -eq 0 ]; then
    echo "🚀 Success! Codebase is 100% valid."
else
    echo "🚨 Error: Validation failed. Do not reload the daemon."
fi

exit $EXIT_CODE
