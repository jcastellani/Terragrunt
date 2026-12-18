#!/usr/bin/env bash
# Runs every test in the repo: the Python tests under tests/ and `tofu test` in every module that
# has a tests/ directory. Module tests use mocked providers, so no AWS credentials are needed and
# nothing is created. Registry modules are still downloaded by `tofu init`.
#
#   scripts/run_tests.sh              # everything
#   scripts/run_tests.sh modules/aws/vpc   # just the given module(s)
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

failed=()

if [[ $# -eq 0 ]]; then
  echo "==> python tests"
  python3 -m unittest discover -s tests || failed+=("tests/ (python)")
  modules=$(find modules -type d -name tests -not -path '*/.terraform/*' -exec dirname {} \; | sort)
else
  modules="$*"
fi

for module in $modules; do
  echo "==> $module"
  # Don't leave behind a lock file init creates for a module that doesn't commit one.
  lockfile="$module/.terraform.lock.hcl"
  [[ -e "$lockfile" ]] && created_lockfile=false || created_lockfile=true
  if tofu -chdir="$module" init -backend=false -input=false >/dev/null; then
    tofu -chdir="$module" test || failed+=("$module")
  else
    failed+=("$module (init)")
  fi
  $created_lockfile && rm -f "$lockfile"
done

if [[ ${#failed[@]} -gt 0 ]]; then
  printf '\nFAILED:\n' >&2
  printf '  %s\n' "${failed[@]}" >&2
  exit 1
fi
printf '\nAll tests passed.\n'
