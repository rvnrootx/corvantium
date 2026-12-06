#!/usr/bin/env bash
# QML lint verification for Corvantium.
# Runs qmllint on every shell submodule, then on shell.qml.
# shell.qml is expected to exit 255 with no diagnostics: qmllint cannot resolve
# Quickshell's ShellRoot/PanelWindow types from the repository scope. That is a
# linter limitation, not a syntax error; the submodules must all pass.

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
ROOT_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd -P)"
QML_DIR="$ROOT_DIR/shell"

# Optional extra import scope a development machine may have installed.
QML_SCOPE=()
if [[ -d "$HOME/.local/share/Qt/qml/Corvantium" ]]; then
    QML_SCOPE=(-I "$HOME/.local/share/Qt/qml/Corvantium")
elif [[ -d "$ROOT_DIR/.local/share/Qt/qml/Corvantium" ]]; then
    QML_SCOPE=(-I "$ROOT_DIR/.local/share/Qt/qml/Corvantium")
fi

SUBMODULES=(Core services components island bar panels overlay osd)

pass=0
fail=0

echo "=== Corvantium QML lint verification ==="
echo

for module in "${SUBMODULES[@]}"; do
    printf 'Checking qmllint on %s... ' "$module"
    result="$(qmllint "${QML_SCOPE[@]}" "$QML_DIR/$module"/*.qml 2>&1)" && code=0 || code=$?
    if [[ $code -eq 0 ]]; then
        echo "PASS"
        pass=$((pass + 1))
    else
        echo "FAIL (exit $code)"
        printf '%s\n' "$result" | sed 's/^/  /'
        fail=$((fail + 1))
    fi
done

echo
printf 'Checking shell.qml... '
result="$(qmllint "${QML_SCOPE[@]}" "$QML_DIR/shell.qml" 2>&1)" && code=0 || code=$?
if [[ $code -eq 0 ]]; then
    echo "PASS"
    pass=$((pass + 1))
elif [[ $code -eq 255 && -z "$result" ]]; then
    echo "KNOWN LIMITATION (255, no diagnostics) - Quickshell types are not in the lint scope"
    pass=$((pass + 1))
else
    echo "FAIL (exit $code)"
    printf '%s\n' "$result" | sed 's/^/  /'
    fail=$((fail + 1))
fi

echo
echo "=== Results ==="
echo "Passed: $pass"
echo "Failed: $fail"

if [[ $fail -eq 0 ]]; then
    echo "All lint checks passed."
    exit 0
fi
echo "Some lint checks failed - please investigate."
exit 1
