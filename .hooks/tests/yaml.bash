#!/usr/bin/env bash

set -eu

hooks_directory=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
test_directory=$(mktemp -d "${TMPDIR:-/tmp}/winget-yaml-test.XXXXXX")
trap 'rm -rf "$test_directory"' EXIT
git init -q --template= "$test_directory/repo"
cd "$test_directory/repo"

events=$test_directory/events
detect_yq=0
detect_pwsh=0
validation_failure=0

command() {
  if [ "$1" = -v ]; then
    echo "detect:$2" >> "$events"
    case "$2" in
      yq) [ "$detect_yq" -eq 1 ] ;;
      pwsh) [ "$detect_pwsh" -eq 1 ] ;;
      *) return 1 ;;
    esac
  else
    builtin command "$@"
  fi
}

yq() {
  echo "validate:yq" >> "$events"
  if [ "$validation_failure" -eq 1 ]; then
    echo "parser error" >&2
    return 1
  fi
}

pwsh() {
  case "$5" in
    *Get-Command*) echo "probe:pwsh" >> "$events" ;;
    *) echo "validate:pwsh" >> "$events" ;;
  esac
}

cygpath() {
  printf '%s\n' "$2"
}

. "$hooks_directory/lib/yaml.bash"

detect_yq=1
validate_yaml_file test.yaml "$test_directory/file.yaml" "$test_directory"
[ "$(git config --local --get yaml.parser)" = yq ]
yaml_parser=unknown
detect_yq=0
validate_yaml_file test.yaml "$test_directory/file.yaml" "$test_directory"
[ "$(grep -c '^detect:' "$events")" -eq 1 ]
[ "$(grep -c '^validate:yq$' "$events")" -eq 2 ]

git config --local --unset-all yaml.parser
: > "$events"
yaml_parser=unknown
detect_pwsh=1
validate_yaml_file test.yaml "$test_directory/file.yaml" "$test_directory"
[ "$(git config --local --get yaml.parser)" = pwsh ]
yaml_parser=unknown
detect_pwsh=0
validate_yaml_file test.yaml "$test_directory/file.yaml" "$test_directory"
[ "$(grep -c '^probe:pwsh$' "$events")" -eq 1 ]
[ "$(grep -c '^detect:' "$events")" -eq 2 ]
[ "$(grep -c '^validate:pwsh$' "$events")" -eq 2 ]

git config --local --unset-all yaml.parser
: > "$events"
yaml_parser=unknown
if select_yaml_parser 2>"$test_directory/error"; then
  echo "Expected parser detection to fail" >&2
  exit 1
fi
[ "$(git config --local --get yaml.parser)" = unavailable ]
yaml_parser=unknown
detect_yq=1
if select_yaml_parser 2>"$test_directory/error"; then
  echo "Expected cached unavailable parser to fail" >&2
  exit 1
fi
[ "$(grep -c '^detect:' "$events")" -eq 4 ]
grep -q 'requires Mike Farah yq' "$test_directory/error"

git config --local --unset-all yaml.parser
yaml_parser=unknown
select_yaml_parser
[ "$(git config --local --get yaml.parser)" = yq ]
validation_failure=1
if validate_yaml_file test.yaml "$test_directory/file.yaml" "$test_directory" 2>"$test_directory/error"; then
  echo "Expected invalid YAML to fail" >&2
  exit 1
fi
grep -q 'test.yaml: invalid YAML' "$test_directory/error"
grep -q 'parser error' "$test_directory/error"

git config --local yaml.parser invalid
yaml_parser=unknown
if select_yaml_parser 2>"$test_directory/error"; then
  echo "Expected invalid parser configuration to fail" >&2
  exit 1
fi
grep -q 'invalid local yaml.parser value' "$test_directory/error"

echo "YAML parser cache tests passed"
