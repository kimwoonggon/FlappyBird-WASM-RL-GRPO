#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage:
  ./scripts/prepare_medium_post.sh <input.md> [--copy-rtf]

What it generates next to the input file:
  - <name>.medium.html  (rendered HTML for browser copy/paste)
  - <name>.medium.txt   (plain text fallback)
  - <name>.medium.docx  (Google Docs/Word copy-paste path)

Option:
  --copy-rtf            Convert Markdown -> RTF and copy to clipboard (macOS)
EOF
}

if [[ $# -lt 1 ]]; then
  usage
  exit 1
fi

INPUT=""
COPY_RTF=0

for arg in "$@"; do
  case "${arg}" in
    --copy-rtf)
      COPY_RTF=1
      ;;
    -*)
      echo "[ERROR] Unknown option: ${arg}" >&2
      usage
      exit 1
      ;;
    *)
      if [[ -z "${INPUT}" ]]; then
        INPUT="${arg}"
      else
        echo "[ERROR] Multiple input files are not supported." >&2
        usage
        exit 1
      fi
      ;;
  esac
done

if [[ -z "${INPUT}" ]]; then
  echo "[ERROR] Input file is required." >&2
  usage
  exit 1
fi

if [[ ! -f "${INPUT}" ]]; then
  echo "[ERROR] File not found: ${INPUT}" >&2
  exit 1
fi

if ! command -v pandoc >/dev/null 2>&1; then
  echo "[ERROR] pandoc is required. Install it first (e.g., brew install pandoc)." >&2
  exit 1
fi

INPUT_DIR="$(cd "$(dirname "${INPUT}")" && pwd)"
INPUT_BASE="$(basename "${INPUT}")"
STEM="${INPUT_BASE%.*}"

HTML_OUT="${INPUT_DIR}/${STEM}.medium.html"
TXT_OUT="${INPUT_DIR}/${STEM}.medium.txt"
DOCX_OUT="${INPUT_DIR}/${STEM}.medium.docx"

echo "[INFO] Converting '${INPUT}' for Medium workflows..."

pandoc "${INPUT}" -f gfm -t html5 -s -o "${HTML_OUT}"
pandoc "${INPUT}" -f gfm -t plain -o "${TXT_OUT}"
pandoc "${INPUT}" -f gfm -t docx -o "${DOCX_OUT}"

echo "[OK] Generated:"
echo "  - ${HTML_OUT}"
echo "  - ${TXT_OUT}"
echo "  - ${DOCX_OUT}"

if [[ "${COPY_RTF}" -eq 1 ]]; then
  if command -v textutil >/dev/null 2>&1 && command -v pbcopy >/dev/null 2>&1; then
    pandoc "${INPUT}" -f gfm -t html | textutil -stdin -format html -convert rtf -stdout | pbcopy
    echo "[OK] RTF copied to clipboard."
  else
    echo "[WARN] --copy-rtf requires 'textutil' and 'pbcopy' on macOS."
  fi
fi

cat <<EOF

Next steps (recommended):
1) Open '${HTML_OUT}' in a browser, copy the rendered body, paste into Medium editor.
2) If formatting drifts, use '${DOCX_OUT}' via Google Docs/Word and paste into Medium.
3) Replace table sections with images if Medium table rendering is inconsistent.
EOF
