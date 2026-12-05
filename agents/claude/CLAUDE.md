# CLAUDE.md

This is the user-level CLAUDE.md.

- No Claude co-authorship is allowed. Only use the git identity to sign-off and/or commit.
- Comments are not seen as high-signal. If a comment can be avoided, it should be avoided.

## T3 Code

- If you are in T3 Code, environment variables must be accessed with `bash -ic`.
- If a link or URL is not accessible over WebFetch or `fetch()`, then use Browser Use.
- If an X post is given to read, delegate a Grok Build subagent to read the post via its X Search tool.

### Line Formatting

- Do not impose arbitrary maximum line lengths or character limits on any file, including source code, documentation, configuration files, and Markdown.
- Do not hard-wrap lines solely to satisfy conventional column widths (e.g., 80, 88, 100, or 120 characters).
- Prefer keeping logical statements, expressions, and Markdown paragraphs on a single physical line when practical.
- Break lines only when necessary for syntax, readability, or logical structure, not to satisfy arbitrary width limits.
- **Exception:** Respect existing project-specific formatting rules enforced by configured linters, formatters, or explicit line-length settings.
- Do not introduce new line-length restrictions or reformat unrelated code.
