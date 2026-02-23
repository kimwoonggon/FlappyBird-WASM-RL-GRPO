---
name: medium-writing
description: Plan, draft, and refine technical Medium articles with SEO-aware titles, subtitles, topic tags, narrative structure, and publication-ready markdown. Use when asked to write or improve a Medium post, convert project work into an article, strengthen storytelling in technical writing, map research ideas to implementation, or add figure/equation/table placeholders for later upload.
---

# Medium Writing

## Overview

Turn raw technical work into readable, publication-ready Medium content.
Keep technical rigor while improving narrative flow, discoverability, and reader retention.

## Workflow

### 1) Define article goal and reader

Set these before drafting:
- Primary reader: `engineer`, `researcher`, `builder`, `product audience`
- Main promise: one sentence stating what the reader will learn
- Evidence boundary: what can be claimed from source files and what cannot

### 2) Gather source truth

Read only what is needed:
- Existing draft files (for tone and prior claims)
- Core implementation files (for technical proof points)
- Test/verification reports (for measurable statements)

Never invent metrics or outcomes.
Use placeholders when data is missing: `[INSERT MEASURED: ...]`.

### 3) Build the narrative spine

Use this sequence:
1. Hook: identify the concrete pain/problem.
2. Gap: explain why common approaches fail.
3. Approach: summarize the architecture or method.
4. Traps: add 1-3 implementation friction points.
5. Proof: show parity, tests, or benchmark evidence.
6. Takeaway: state what generalizes beyond this project.

If the article risks reading like a spec sheet, add short reflective lines:
- Why this tradeoff was chosen
- What failed first
- What fixed it and why

### 4) Connect research ideas to implementation

When discussing algorithm transfer (example: LLM-oriented RL ideas to visual RL), force explicit mapping:
- Source concept
- Adapted mechanism in this project
- Code-level evidence or pseudocode-level evidence
- Practical implication

Use a compact mapping block:

```markdown
- Original context: ...
- Adaptation in this system: ...
- Evidence file(s): ...
- Why it matters in deployment: ...
```

### 5) Produce output by requested mode

#### `plan` mode
Deliver:
- 3-5 title options
- Story arc outline
- Required figures/equations/tables list
- SEO topic tags (5) and keyword cluster

#### `draft` mode
Deliver:
- Full publishable markdown draft
- Embedded placeholders:
  - `[INSERT FIGURE: ...]`
  - `[INSERT EQUATION: ...]`
  - `[INSERT TABLE: ...]`
- SEO package block:
  - primary title
  - alternate titles
  - subtitle
  - meta description
  - topic tags
  - social hashtags

#### `refine` mode
Apply requested feedback while preserving technical truth.
Prioritize:
- clarity of research-to-implementation mapping
- narrative rhythm
- proof quality
- SEO quality

### 6) Apply quality gates before handoff

Run this checklist:
- Title is specific and not clickbait.
- Intro states problem and promise in under 120 words.
- At least one "trap/failure -> fix" section exists.
- Claims tie to concrete sources.
- Unknown values use explicit placeholders.
- Cross-platform/performance claims include evidence table or callouts.
- Conclusion states reusable lessons, not only project summary.

### 7) Use bundled resources

- For structural QA, read `references/editorial-rubric.md`.
- For discoverability packaging, read `references/seo-topic-tags.md`.
- For fast drafting, start from `assets/technical-medium-template.md`.

## Output format contract

When writing a full draft, include sections in this order:
1. `Title`
2. `Subtitle`
3. `Recommended Medium Topics (5)`
4. `SEO keyword cluster`
5. article body
6. `Suggested SEO package for publication`
7. `References` (only if needed by user/request)

Keep writing concise, concrete, and technically defensible.
