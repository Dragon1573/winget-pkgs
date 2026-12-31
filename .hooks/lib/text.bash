is_text_file() {
  text_file_name=$1
  text_staged_file=$2
  text_extension=${text_file_name##*.}
  text_extension=$(printf '%s' "$text_extension" | tr '[:upper:]' '[:lower:]')

  case ".$text_extension" in
    .ai|.asar|.avif|.bmp|.bz2|.bz3|.dll|.ear|.eot|.eps|.exe|.fits|.ggb|.gif|.gz|.icns|.ico|.jar|.jpeg|.jpg|.mscz|.otf|.p12|.pdf|.png|.pyz|.pyzw|.so|.swf|.tar|.tgz|.tiff|.ttf|.war|.wav|.webp|.whl|.woff|.woff2|.zip)
      return 1
      ;;
  esac

  if [ ! -s "$text_staged_file" ]; then
    return 0
  fi

  if head -c 1024 "$text_staged_file" | grep -Iq ''; then
    :
  else
    text_grep_status=$?
    if [ "$text_grep_status" -eq 1 ]; then
      return 1
    fi
    echo "Error: could not determine whether $text_file_name is text." >&2
    return 2
  fi

  text_control_pattern=$(printf '[\001-\006\016-\032\034-\037\177]')
  if head -c 1024 "$text_staged_file" |
    LC_ALL=C grep -q "$text_control_pattern"; then
    return 1
  else
    text_grep_status=$?
    if [ "$text_grep_status" -gt 1 ]; then
      echo "Error: could not inspect text bytes in $text_file_name." >&2
      return 2
    fi
  fi

  return 0
}

normalize_file() {
  awk -v BINMODE=3 -v markdown="$2" '
    {
      carriage_return = sub(/\r$/, "", $0) ? "\r" : ""
      preserve_markdown_break = markdown && $0 !~ /^[[:space:]]*$/ && $0 ~ /  $/
      sub(/[ \t\v\f]+$/, "", $0)
      if (preserve_markdown_break) {
        $0 = $0 "  "
      }

      if ($0 == "") {
        pending_blank_lines++
        pending_carriage_returns[pending_blank_lines] = carriage_return
        next
      }

      for (line = 1; line <= pending_blank_lines; line++) {
        printf "%s\n", pending_carriage_returns[line]
      }
      pending_blank_lines = 0
      printf "%s%s\n", $0, carriage_return
    }
  ' "$1" > "$3"
}

check_staged_text_file() {
  text_file_name=$1
  text_staged_file=$2
  text_fixed_file=$text_staged_file.fixed
  text_markdown=0
  case "$text_file_name" in
    *.md|*.markdown|*.mdx|*.MD|*.MARKDOWN|*.MDX) text_markdown=1 ;;
  esac

  if ! normalize_file "$text_staged_file" "$text_markdown" "$text_fixed_file"; then
    echo "Error: could not normalize staged file: $text_file_name" >&2
    return 1
  fi

  if cmp -s "$text_staged_file" "$text_fixed_file"; then
    return 0
  else
    text_compare_status=$?
  fi

  if [ "$text_compare_status" -gt 1 ]; then
    echo "Error: could not compare staged file: $text_file_name" >&2
    return 1
  fi

  if [ ! -f "$text_file_name" ] || [ -L "$text_file_name" ]; then
    echo "$text_file_name: cannot apply fixes because the working-tree file is missing or is a symlink" >&2
    return 1
  fi

  if cmp -s "$text_staged_file" "$text_file_name"; then
    :
  else
    text_compare_status=$?
    if [ "$text_compare_status" -gt 1 ]; then
      echo "Error: could not compare working-tree file: $text_file_name" >&2
      return 1
    fi

    sed 's/\r$//' "$text_file_name" > "$text_staged_file.working-normalized"
    if cmp -s "$text_staged_file" "$text_staged_file.working-normalized"; then
      :
    else
      text_compare_status=$?
      if [ "$text_compare_status" -gt 1 ]; then
        echo "Error: could not compare working-tree file: $text_file_name" >&2
      else
        echo "$text_file_name: cannot apply fixes because the working tree differs from the index" >&2
      fi
      return 1
    fi
  fi

  if ! normalize_file "$text_file_name" "$text_markdown" "$text_staged_file.working-fixed"; then
    echo "Error: could not fix working-tree file: $text_file_name" >&2
    return 1
  fi
  if ! cat "$text_staged_file.working-fixed" > "$text_file_name"; then
    echo "Error: could not write fixed file: $text_file_name" >&2
    return 1
  fi

  echo "Fixing $text_file_name" >&2
  return 1
}
