#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/../../scripts/common.sh"
enter_kernel_source

setup_script="$RUNNER_TEMP/finasu-setup.sh"
curl -fsSL https://raw.githubusercontent.com/LyraVoid/FinaSU/v2.3.0/kernel/setup.sh \
  -o "$setup_script"
bash "$setup_script" v2.3.0
rm -f "$setup_script"

manager_repo="$KERNEL_SOURCE/FinaSU"
manager_kbuild="$KERNEL_SOURCE/drivers/kernelsu/Kbuild"
[[ -d "$manager_repo/.git" && -f "$manager_kbuild" ]] || {
  echo "::error::FinaSU checkout or drivers/kernelsu/Kbuild is missing."
  exit 1
}
git -C "$manager_repo" rev-parse --verify 'v2.3.0^{commit}' >/dev/null
git -C "$manager_repo" checkout --quiet v2.3.0
if [[ "$(git -C "$manager_repo" rev-parse --is-shallow-repository)" == "true" ]]; then
  git -C "$manager_repo" fetch --quiet --unshallow origin
fi
[[ "$(git -C "$manager_repo" rev-parse --is-shallow-repository)" == "false" ]] || {
  echo "::error::FinaSU history is shallow; refusing to calculate an incomplete version."
  exit 1
}
git_count="$(git -C "$manager_repo" rev-list --count HEAD)"
[[ "$git_count" =~ ^[0-9]+$ && "$git_count" -gt 0 ]] || {
  echo "::error::Could not calculate FinaSU's integer git version."
  exit 1
}
ksu_version=$((30000 + git_count))
python3 - "$manager_kbuild" "$git_count" "$ksu_version" <<'PY'
import pathlib
import re
import sys

path = pathlib.Path(sys.argv[1])
git_count, version = sys.argv[2:]
text = path.read_text()
text, git_matches = re.subn(
    r"(?m)^KSU_GIT_VERSION := \$\(shell .*?rev-list --count HEAD.*\)$",
    f"KSU_GIT_VERSION := {git_count}\nKSU_GIT_VERSION_VALID := 1",
    text,
    count=1,
)
if git_matches != 1:
    raise SystemExit("Could not patch FinaSU KSU_GIT_VERSION detection.")
text, version_matches = re.subn(
    r"(?m)^(\s*)\$\(eval KSU_VERSION=\$\(shell expr 30000 \+ \$\(KSU_GIT_VERSION\)\)\)",
    rf"\g<1>$(eval KSU_VERSION={version})",
    text,
    count=1,
)
if version_matches != 1:
    raise SystemExit("Could not pin FinaSU's computed KSU_VERSION.")
path.write_text(text)
PY
echo "FinaSU v2.3.0 KSU_VERSION=$ksu_version"
