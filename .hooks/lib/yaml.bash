yaml_parser=unknown

is_yaml_file() {
  yaml_name=$(basename "$1")
  yaml_extension=${yaml_name##*.}
  yaml_extension=$(printf '%s' "$yaml_extension" | tr '[:upper:]' '[:lower:]')

  case "$yaml_extension" in
    yaml|yml|eyaml|yamlld) return 0 ;;
  esac

  case "$yaml_name" in
    .ansible-lint|.clang-format|.clang-tidy|.salt-lint|.yamllint) return 0 ;;
    *) return 1 ;;
  esac
}

select_yaml_parser() {
  if [ "$yaml_parser" = unknown ]; then
    if yaml_selected_parser=$(git config --local --get yaml.parser); then
      :
    else
      yaml_config_status=$?
      if [ "$yaml_config_status" -ne 1 ]; then
        echo "Error: could not read local yaml.parser configuration." >&2
        return 1
      fi

      yaml_selected_parser=unavailable
      if command -v yq >/dev/null 2>&1; then
        yaml_selected_parser=yq
      else
        for powershell in pwsh pwsh.exe powershell.exe; do
          if command -v "$powershell" >/dev/null 2>&1 &&
            "$powershell" -NoLogo -NoProfile -NonInteractive -Command \
              'if (Get-Command ConvertFrom-Yaml -ErrorAction SilentlyContinue) { exit 0 }; exit 1' \
              >/dev/null 2>&1; then
            yaml_selected_parser=$powershell
            break
          fi
        done
      fi

      if ! git config --local yaml.parser "$yaml_selected_parser"; then
        echo "Error: could not write local yaml.parser configuration." >&2
        return 1
      fi
    fi
    yaml_parser=$yaml_selected_parser
  fi

  case "$yaml_parser" in
    yq|pwsh|pwsh.exe|powershell.exe) return 0 ;;
    unavailable)
      echo "Error: YAML validation requires Mike Farah yq v4 or PowerShell with ConvertFrom-Yaml." >&2
      return 1
      ;;
    *)
      echo "Error: invalid local yaml.parser value: $yaml_parser" >&2
      return 1
      ;;
  esac
}

validate_yaml_file() {
  yaml_file_name=$1
  yaml_staged_file=$2
  yaml_temporary_directory=$3

  if ! select_yaml_parser; then
    return 1
  fi

  if [ "$yaml_parser" != yq ]; then
    yaml_windows_file=$(cygpath -aw "$yaml_staged_file") || {
      echo "Error: could not convert the staged YAML path for PowerShell." >&2
      return 1
    }
    if YAML_FILE=$yaml_windows_file "$yaml_parser" -NoLogo -NoProfile -NonInteractive -Command \
      '$ErrorActionPreference = "Stop"; Get-Content -LiteralPath $env:YAML_FILE -Raw | ConvertFrom-Yaml -ErrorAction Stop | Out-Null' \
      >/dev/null 2>"$yaml_temporary_directory/yaml-error"; then
      return 0
    fi
  elif yq eval '.' "$yaml_staged_file" >/dev/null 2>"$yaml_temporary_directory/yaml-error"; then
    return 0
  fi

  echo "$yaml_file_name: invalid YAML" >&2
  cat "$yaml_temporary_directory/yaml-error" >&2
  return 1
}
