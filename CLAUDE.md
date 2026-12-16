# CLAUDE.md

## Project

`tix` is a keyboard-driven curses TUI over a tree of markdown ticket briefs. Stdlib-only Python. Single surface:

- `src/tix/tui.py` — curses reader. Renders, filters, navigates, pickups.
- `src/tix/__main__.py` — CLI router (default → TUI; `tix <project>` → resolve `~/.pi/agent/tickets/<project>/` as primary when present, include legacy `~/.claude/tickets/<project>/` / repo-local `.claude/tickets/` as extra read roots when present; sets `TICKETS_DIR`/`TIX_EXTRA_TICKETS_DIRS` before the TUI imports).

**tix is a pure reader.** It does not write `status:` frontmatter. Users who want status auto-derived wire up their own script via `TIX_PRELOAD_HOOK`. That contract is load-bearing — do not bundle a reconciler.

## Invariants

1. **No *derived* status writes from tix.** The only frontmatter mutations are direct user actions: `i`/`d`/`x` sticky pins and `p` pickup (writes `in-progress`). None of these derive state from external signals — that stays the reconciler's job (`TIX_PRELOAD_HOOK`). Don't add filesystem/git inspection to tix's write paths.
2. **Stdlib-only.** No PyYAML, no `rich`, no `prompt_toolkit`. Adds startup latency we don't accept. Frontmatter parser is intentionally line-based; preserve that contract.
3. **Filename = slug.** Never derive a slug from frontmatter `id:` or filename munging. `path.stem` is authoritative.
4. **Filesystem = DB.** No `.tix-cache`, no SQLite. `ACTIVE_LANES_FILE` is an *optional read-only* sidecar — tix consumes it if present (a preload hook might populate it) but never writes it itself.
5. **Claude dispatch goes through `claude_argv()`.** `R` rescope / `n`,`N` new all hand off to interactive claude via `claude_argv(prompt)`, which defaults to `claude --dangerously-skip-permissions` (parity with `p` pickup, whose `wt` lane runs the same bypass). `WT_CLAUDE` overrides binary+flags — same env var `wt` honors. Don't reintroduce a bare `["claude", prompt]`: it drops the user into a permission-prompting session, breaking parity with pickup.
6. **Pickup uses the ticket's owning root.** When a ticket was loaded from `TIX_EXTRA_TICKETS_DIRS`, `p` must pass that root as `TICKETS_DIR` to `wt`; otherwise `wt <slug>` creates a lane with no brief and Pi starts with no kickoff prompt.
7. **Pickup agent routing is policy-via-env.** `TIX_PICKUP_AGENTS` (a `<root>=<cmd>` map) decides which launcher `p` hands the lane to by setting `WT_AGENT_CMD` on the `wt` env. tix only *routes* — it picks the deepest-ancestor root and never invents a command. An explicit `WT_AGENT_CMD` already in the environment must win (caller override). No match → leave `WT_AGENT_CMD` unset so `wt` uses its own default. Don't hardcode pi/claude binaries in the routing layer; the consuming dotfiles own the policy.

## Status vocab (pinned)

`draft`, `open`, `in-progress`, `in-review`, `done`, `cancelled` — Linear's words, matching `linear-brief.py`. Adding one requires changes in two places:

- `tui.py` → `STATUS_META`, `FILTER_ORDER`
- `docs/ticket-schema.md` → contract update

`active`, `review`, and the pre-migration title-case variants (`In Progress`, `Todo`, etc.) are read-only aliases — don't extend that set further.

`other` is a **synthetic filter chip, not a status** — `filter_chip()` folds any blank/off-vocab `status:` onto it so junk-status tickets stay findable instead of hiding under `All`. It's deliberately absent from `STATUS_META` (that absence is what makes it the fallback, rendered `?` via `DEFAULT_STATUS_META`) — don't add a `STATUS_META["other"]` entry. The `b` key toggles `draft`↔`open`, the only keyboard route into the backlog states and the way to normalize an `other` ticket.

## TICKETS_DIR resolution

Order: `$TICKETS_DIR` (explicit) → `~/.pi/agent/tickets` (fallback). If `$TICKETS_DIR` names a project under `~/.pi/agent/tickets/<project>` or `~/.claude/tickets/<project>`, `__main__.py` adds the matching other-side project root as `TIX_EXTRA_TICKETS_DIRS` before importing the TUI. No broader in-binary project autodiscovery from cwd.

The `tix <project>` form (`resolve_project` in `__main__.py`) does two things:

**Picks the primary brief tree** (sets `TICKETS_DIR`) and any extra read roots (`TIX_EXTRA_TICKETS_DIRS`). The list may render tickets from either root, but pickup rewrites `TICKETS_DIR` per ticket to the root that actually contains the selected brief:

1. `~/.pi/agent/tickets/<project>/` if it exists (centralized — preferred)
2. else `~/.claude/tickets/<project>/` (legacy centralized)
3. else `$TIX_CODE_DIR/<project>/.claude/tickets/` (repo-local)
4. else `./<project>/.claude/tickets/` (cwd-relative legacy)
5. else error

Every other existing project tree from that same candidate list is included as an extra read root, so Pi-created and Claude-created tickets both appear while writes still target the primary tree.

**chdirs into the project's git repo** so pickup (`p` → `wt`) operates on the right repo — wt fails silently when cwd isn't a repo root. Lookup root is `$TIX_CODE_DIR` (default `~/Documents/code`); falls back to a cwd-relative `./<project>` repo for the legacy layout. The chdir is independent of which brief tree was chosen — centralized tickets + chdir into the code repo is the common case.

Per-project autoswitch on `cd` lives in the user's shell, not tix. The README documents a zsh `chpwd` hook recipe for the centralized layout.

## Preload hook

`run_preload_hook()` reads `TIX_PRELOAD_HOOK` and runs it as a shell command before curses takes over. Output is captured. Failures are swallowed. This is the only extension point tix exposes — keep it minimal. Do not add an "after" hook or per-action hooks; users with that level of need should fork.

## Editing rules

- `tui.py` runs inside `curses.wrapper`. Anything that prints or raises can wreck the terminal. Wrap subprocess calls in `try/except (OSError, subprocess.SubprocessError)`.
- Status bar rendering is hot. Don't read filesystem inside the render loop — `App.rebuild_rows()` is the bulk-read step.
- `subprocess.run` w/ `wt`/`git` returns are mostly best-effort. Keep them that way — surfacing transient failures into the TUI is worse than hiding them.

## Tests

Fixture-driven under `tests/fixtures/tickets/`. No network. Run:

```bash
pytest -q
```

## CI and releases

- CI is `.github/workflows/ci.yml`. `verify` runs `ruff check src tests` and `pytest -q` on Python 3.8, 3.11 and 3.12. It is pinned to `ubuntu-24.04` because `ubuntu-latest` has no Python 3.8 build. `package` builds the distributions and runs `twine check --strict`, so a bad package stops before its tag exists.
- Its `release` job runs on `main` after `verify` and `package` pass. It reads `version` from `pyproject.toml` and, if no `v<version>` release exists, creates the tag and a GitHub release with generated notes. Cut a release by merging a PR that bumps `pyproject.toml`, `src/tix/__init__.py` and `CHANGELOG.md`. Never push a tag by hand.
- `build` and `publish` run after `release`. `build` asks PyPI whether it has both the wheel and the sdist, separately from the GitHub release check, so a failed or half-finished upload is retried on the next run. It builds from the `v<version>` tag, not from the pushed commit, and fails if that tag is not on `main` or declares another version.
- `publish` uploads through PyPI trusted publishing, so the repo stores no token. PyPI trusts owner `gitpancake`, repo `tix`, workflow `ci.yml`, environment `pypi`. Renaming any of them breaks uploads until the publisher is changed on pypi.org. The GitHub environment `pypi` accepts deployments from `main` only; that rule is what stops another branch from publishing. Only `publish` gets `id-token: write`; keep build steps out of it.
- `.github/release/build.sh` builds the package for both `package` and `build`, with tools locked by hash in `.github/release/requirements.txt`. Change `requirements.in`, then regenerate with the command at the top of the lock file. `hatchling` stays unpinned in `pyproject.toml` because its current versions do not support Python 3.8.
- The README opens with `docs/banner.svg`. Its version badge reads the newest GitHub release.
- The README is also the PyPI project page, which cannot resolve relative paths. Every image and link in it is an absolute URL (`raw.githubusercontent.com` for images, `github.com/.../blob/main/` for files).

## Distribution

- PyPI distribution name: `tix-cli`. Import name + executable: `tix`.
- One console script: `tix`.
- No native deps. `pipx install tix-cli` is the recommended install.
- Templates ship in `src/tix/templates/` and are accessed via `importlib.resources` (or `tix.__file__`-relative paths) — never hardcode an install prefix.

## Org-specific bits to keep configurable

- `AREAS` in `tui.py` is currently a fixed list. **Don't hardcode org-specific area names** when extending — make it configurable via env or a config file before any new area lands.
- `LINEAR_WORKSPACE` is the only external-tracker breadcrumb. No GitHub Issues / Jira integration creep — that belongs in a preload hook.

## Non-goals

- No remote sync.
- No mouse support.
- No realtime collab.
- No bundled markdown renderer — full rendering defers to `glow` / `$PAGER`. The preview pane does line-level decoration only (`preview_lines`: headings, `•` bullets, backtick-span coloring, reflow + wrap) — no parser, don't grow it into one. `Enter` pipes `reflow_markdown` output to glow at terminal width because glamour preserves source newlines and hard-wrapped briefs render ragged otherwise.
- No bundled status reconciler — defer to `TIX_PRELOAD_HOOK`.
