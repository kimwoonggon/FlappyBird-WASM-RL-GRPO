# medium_automation_script

Automation package for writing and preparing technical Medium posts.

## Contents

- `scripts/prepare_medium_post.sh`
  - Converts Markdown to Medium-friendly outputs:
    - `.medium.html`
    - `.medium.txt`
    - `.medium.docx`
  - Optional macOS clipboard RTF copy via `--copy-rtf`
- `skills/medium-writing/`
  - Reusable Codex skill for planning, drafting, and refining technical Medium articles
  - Includes SEO/topic guidance, editorial rubric, and a reusable article template

## Quick start

```bash
./scripts/prepare_medium_post.sh <input.md> --copy-rtf
```

## Notes

- `pandoc` is required for conversion.
- `--copy-rtf` requires macOS `textutil` and `pbcopy`.
