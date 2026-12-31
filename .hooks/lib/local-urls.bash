check_local_urls() {
  url_file_name=$1
  url_staged_file=$2
  url_temporary_directory=$3
  url_failed=0

  while IFS='|' read -r description pattern; do
    if grep -nE "$pattern" "$url_staged_file" > "$url_temporary_directory/url-matches"; then
      while IFS= read -r match; do
        printf '%s:%s: %s\n' "$url_file_name" "$match" "$description" >&2
      done < "$url_temporary_directory/url-matches"
      url_failed=1
    else
      url_grep_status=$?
      if [ "$url_grep_status" -gt 1 ]; then
        echo "Error: failed to scan $url_file_name for local URLs." >&2
        url_failed=1
      fi
    fi
  done <<'URL_RULES'
Prevent localhost URLs|https?://localhost(:[0-9]+)?/.*
Prevent local loopback URLs|https?://127(\.[0-9]+){3}(:[0-9]+)?/.*
Prevent URLs from Type-A local preserved domain|https?://10(\.[0-9]+){3}(:[0-9]+)?/.*
Prevent URLs from Type-B local preserved domain|https?://172\.(1[6-9]|2[0-9]|3[0-1])(\.[0-9]+){2}(:[0-9]+)?/.*
Prevent URLs from Type-C local preserved domain|https?://192.168(\.[0-9]+){2}(:[0-9]+)?/.*
Prevent preserved local domain|https?://.*\.local(:[0-9]+)?/.*
Prevent my private use domain|https?://alist\.dragon1573\.wang(:[0-9]+)?/.*
URL_RULES

  return "$url_failed"
}
