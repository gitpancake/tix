<p align="center">
  <img src="https://raw.githubusercontent.com/gitpancake/tix/main/docs/banner.svg" alt="tix: a terminal board for markdown tickets" width="100%">
</p>

<p align="center">
  <a href="https://github.com/gitpancake/tix/actions/workflows/ci.yml"><img src="https://github.com/gitpancake/tix/actions/workflows/ci.yml/badge.svg?branch=main" alt="ci"></a>
  <a href="https://github.com/gitpancake/tix/releases"><img src="https://img.shields.io/github/v/release/gitpancake/tix?sort=semver&label=version&color=blue" alt="version"></a>
  <a href="https://pypi.org/project/tix-cli/"><img src="https://img.shields.io/pypi/v/tix-cli.svg?color=blue" alt="PyPI"></a>
  <img src="https://img.shields.io/badge/python-3.8%2B-blue" alt="Python 3.8+">
  <a href="https://github.com/gitpancake/tix/blob/main/LICENSE"><img src="https://img.shields.io/github/license/gitpancake/tix" alt="MIT licence"></a>
</p>

Browse a folder of markdown tickets from your terminal, with the keyboard.

`tix` reads a tree of markdown files and shows them as a board: grouped by area, sorted by priority, filtered by status. A ticket is a file, so `grep`, `git log` and `ls` keep working on it.

- **The filesystem is the database.** There is no cache and no index. Change a file and the board reloads.
- **Nothing but Python.** The standard library and `curses`. No packages to install beside `tix` itself.
- **No account and no network.** It runs against a local folder.
- **Keys you already know.** `j`/`k` to move, `/` to search, `Enter` to read, `p` to pick a ticket up.
- **It writes only when you press a key.** Status, priority and label changes are one line of frontmatter each.

**Contents:** [Quick start](#quick-start) · [Usage](#usage) · [Keys](#keys) · [Writing a ticket](#writing-a-ticket) · [Configuration](#configuration) · [How it works](#how-it-works) · [Hooks and other tools](#hooks-and-other-tools) · [Contributing](#contributing) · [Releases](#releases) · [Tests](#tests) · [Licence](#licence)

## Quick start

You need Python 3.8 or newer on macOS or Linux.

```sh
pipx install tix-cli
```

That installs one command, `tix`. The package on PyPI is `tix-cli`.

To try it on the two sample tickets in this repo:

```sh
git clone https://github.com/gitpancake/tix
cd tix
TICKETS_DIR=tests/fixtures/tickets tix
```

Press `?` for the key reference and `q` to quit.

To start your own tree, make an area folder and copy the template into it:

```sh
mkdir -p ~/tickets/spikes
cp "$(python3 -c 'import tix, pathlib; print(pathlib.Path(tix.__file__).parent / "templates" / "_TEMPLATE.md")')" \
   ~/tickets/spikes/my-first-ticket.md
TICKETS_DIR=~/tickets tix
```

With pipx, `python3` may not see the `tix` package. In that case copy [`src/tix/templates/_TEMPLATE.md`](https://github.com/gitpancake/tix/blob/main/src/tix/templates/_TEMPLATE.md) from the clone instead.

To install from the clone:

```sh
pipx install --editable .
```

## Usage

```
tix                  browse $TICKETS_DIR
tix <project>        browse one project's tickets and move into its code repo
tix --mini           a narrow list for a side pane
tix <project> --mini
```

| Form | What it does |
| --- | --- |
| `tix` | Opens the board on `$TICKETS_DIR`. The default is `~/.pi/agent/tickets`. It exits with an error if the folder is missing or holds no tickets. |
| `tix <project>` | Finds the project's ticket folder, then changes into the project's git repo so `p` starts work in the right place. See [Project lookup](#project-lookup). |
| `tix --mini` | A flat list, newest first, built for a pane as narrow as 20 columns. Done and cancelled tickets are hidden. |

The board has two panes when the terminal is wide enough: the list on the left and a preview of the selected ticket on the right. It reloads by itself when a file in the tree changes.

### Mini reader

`tix --mini` puts work that is in progress or in review under `IN FLIGHT` and the rest under `BACKLOG`. It has fewer keys:

| Key | Action |
| --- | --- |
| `↑` `↓` | Move |
| `PgUp` `PgDn` `Home` `End` | Page, top, bottom |
| `Enter` | Read the ticket in `glow`, or `$PAGER` |
| `p` | Pick up |
| `l` | Set or clear the label |
| `i` `b` `d` `x` | Toggle in-progress, draft, done, cancelled |
| `q` `Esc` | Quit |

It has no search, no filter chips and no groups. Use plain `tix` for those.

## Keys

Press `?` in the board for this list.

| Key | Action |
| --- | --- |
| `↑` `↓` / `j` `k` | Move |
| `PgUp` `PgDn` | Page up or down |
| `Ctrl-U` `Ctrl-D` | Half page up or down |
| `g` `G` | Top, bottom |
| `Enter` `→` | Read the ticket in `glow` (or `$PAGER`), or expand a group |
| `←` `h` | Collapse the current group |
| `Space` | Toggle the current group |
| `C` `z` | Collapse or expand every group |
| `Tab` `Shift-Tab` | Next or previous status filter |
| `1`–`9` | Jump to a status filter |
| `/` | Search. `Enter` keeps the search, `Esc` cancels it. |
| `s` | Pick a sort: priority (the default) or date, newest first |
| `p` | Pick up: mark the ticket `in-progress` and run `wt <slug>` |
| `e` | Edit the ticket in `$EDITOR` |
| `n` | New ticket: write a description in `$EDITOR`, then hand it to `claude "/scope ..."` |
| `N` | The same, starting from the clipboard |
| `R` | Rescope: write notes in `$EDITOR`, then hand them to `claude "/rescope <slug> ..."` |
| `+` `=` / `-` | Raise or lower the priority |
| `i` | Toggle `in-progress` |
| `b` | Toggle `draft` and `open` |
| `d` | Toggle `done` |
| `x` | Toggle `cancelled` |
| `l` | Set or clear the label |
| `m` | Move the ticket to another area |
| `o` | Open the ticket's URL in a browser |
| `H` | Read the ticket's handoff file, if it has one |
| `r` | Reload |
| `?` | Help |
| `q` `Esc` | Quit |

Done and cancelled tickets are hidden unless you pick their filter.

## Writing a ticket

A ticket is a markdown file with a few lines of frontmatter on top:

```markdown
---
status: open
priority: P1
label: backend
area: integrations
linear: PROJ-123
---

# teams-error-mapping

## Context
…

## Acceptance criteria
- [ ] …
```

Three rules cover most of it:

- **The filename is the slug.** `teams-error-mapping.md`, never `PROJ-123.md`.
- **A folder with `_epic.md` in it is an epic.** Its numbered children (`01-foo.md`, `02-bar.md`) are its stories.
- **Status is one of six words:** `draft`, `open`, `in-progress`, `in-review`, `done`, `cancelled`. Anything else shows with a `?` and lands under the `other` filter.

Priority is `P0` to `P3`, or blank. The frontmatter is read line by line, so keep each value on one line.

The full contract is in [`docs/ticket-schema.md`](https://github.com/gitpancake/tix/blob/main/docs/ticket-schema.md). Templates for a ticket, an epic and an epic child ship in [`src/tix/templates/`](https://github.com/gitpancake/tix/tree/main/src/tix/templates).

## Configuration

Everything is set with environment variables.

| Env | Default | Purpose |
|---|---|---|
| `TICKETS_DIR` | `~/.pi/agent/tickets` | Primary ticket tree / write root |
| `TIX_EXTRA_TICKETS_DIRS` | *(unset)* | Extra read roots, separated by `:` on macOS/Linux |
| `TIX_PICKUP_AGENTS` | *(unset)* | Per-root agent launcher for `p`: `<root>=<cmd>` pairs, separated by `:`. When a picked-up ticket lives under `<root>`, `wt` runs with `WT_AGENT_CMD=<cmd>`. No match → wt's own default. Longest-ancestor root wins. An explicit `WT_AGENT_CMD` in the environment overrides the map. |
| `TIX_CODE_DIR` | `~/Documents/code` | Lookup root for `tix <project>` — the repo it chdirs into so pickup works |
| `ACTIVE_LANES_FILE` | `~/.claude/active-lanes.json` | Optional sidecar map: slug → `{path, branch, repo, last_commit}`. Read by the TUI; tix never writes it. |
| `LINEAR_WORKSPACE` | *(unset)* | Slug used to derive `linear:` URLs (`o` key) |
| `TIX_PRELOAD_HOOK` | *(unset)* | Shell command run before launch. See below. |
| `WT_CLAUDE` | `claude --dangerously-skip-permissions` | The command `n`, `N` and `R` hand their prompt to |
| `EDITOR` | `vi` | Used by `e`, `n`, `N` and `R`. `VISUAL` is the fallback. |
| `PAGER` | `less` | Fallback when `glow` is absent |

### Project lookup

`tix <project>` looks for the project's tickets in four places and uses the first that exists as the primary tree:

1. `~/.pi/agent/tickets/<project>/`
2. `~/.claude/tickets/<project>/`
3. `$TIX_CODE_DIR/<project>/.claude/tickets/`
4. `./<project>/.claude/tickets/`

Any of the others that also exist are read as extra roots, so tickets from all of them show on one board. If none exists, `tix` prints where it looked and exits 1.

It then changes into `$TIX_CODE_DIR/<project>` if that is a git repo, or `./<project>` if that is one. Pick up needs this: it runs `wt` in the current repo.

Without a project argument, `tix` only pairs the two home trees: if `TICKETS_DIR` points at `~/.pi/agent/tickets/<project>` or `~/.claude/tickets/<project>`, it also reads the other one when it exists.

If you use zsh and want `TICKETS_DIR` to follow `cd`, add this `chpwd` hook to `~/.zshrc`:

```zsh
autoload -U add-zsh-hook
_tix_tickets_dir() {
  local root base
  root=$(git rev-parse --show-toplevel 2>/dev/null) || { unset TICKETS_DIR; return; }
  base=${root:t}
  if [[ -d "$HOME/.pi/agent/tickets/$base" ]]; then
    export TICKETS_DIR="$HOME/.pi/agent/tickets/$base"
  else
    unset TICKETS_DIR
  fi
}
add-zsh-hook chpwd _tix_tickets_dir
_tix_tickets_dir
```

## How it works

```mermaid
flowchart LR
    args["tix [project] [--mini]"] --> main["__main__.py<br/>pick the ticket roots"]
    main --> hook["TIX_PRELOAD_HOOK<br/>runs once, if set"]
    hook --> load["load_tickets<br/>read every .md file"]
    tree[("ticket tree<br/>markdown files")] --> load
    load --> board["tui.py or mini.py<br/>draw the board"]
    board -->|"a key you press"| tree
    board -->|"p"| wt["wt &lt;slug&gt;"]
    board -->|"Enter"| glow["glow or $PAGER"]
```

1. `__main__.py` reads the arguments. With a project name it finds the ticket roots and changes into the code repo. It sets `TICKETS_DIR` and `TIX_EXTRA_TICKETS_DIRS` before the board is imported.
2. If `~/.claude/scripts/ticket-status-sync.py` exists, `tix` starts it in the background and does not wait for it. See [Hooks and other tools](#hooks-and-other-tools).
3. If `TIX_PRELOAD_HOOK` is set, `tix` runs it as a shell command and waits up to 30 seconds. Its output is thrown away and a failure is ignored.
4. `load_tickets` walks each root for `*.md` files. It skips `README.md`, the templates, other files that start with `_` except `_epic.md`, handoff files (`<slug>.handoff.md`) and any file whose first line starts with `moved -> `.
5. Each file becomes a ticket. The parent folder is its group, the filename is its slug and the frontmatter gives its status, priority and label.
6. The board draws. While it is idle it adds up the modified times of every file in the tree, and reloads when the sum changes.

| File | Job |
| --- | --- |
| `src/tix/__main__.py` | The command line: arguments, project lookup, which board to start. |
| `src/tix/tui.py` | The full board. Also the ticket parser, the frontmatter writer, pick up and the pager, which `mini.py` reuses. |
| `src/tix/mini.py` | The narrow reader. |
| `src/tix/templates/` | Starting points for a ticket, an epic and an epic child. |
| `docs/ticket-schema.md` | The contract between `tix` and your ticket tree. |
| `tests/` | Tests, and the two sample tickets they read. |
| `CHANGELOG.md` | What changed in each version. |

## Hooks and other tools

`tix` does not work out a ticket's status from the outside world. It changes `status:` only when you press `p`, `i`, `b`, `d` or `x`. If you want status to follow your worktrees, branches or pull requests, write a script that edits the frontmatter and point `tix` at it:

```sh
export TIX_PRELOAD_HOOK=~/bin/my-status-sync
tix
```

The hook runs once, before the board is drawn. The board picks up whatever it wrote.

One script is found without configuration: if `~/.claude/scripts/ticket-status-sync.py` exists, `tix` runs it in the background on every launch.

These tools are optional. `tix` uses each one if it is on your `PATH`:

| Tool | Used for |
| --- | --- |
| `glow` | Reading a ticket. `tix` joins hard-wrapped lines and pipes the result to `glow`, wrapped at the terminal width. Without it, `$PAGER` shows the raw file. |
| `wt` | Pick up. `p` must be pressed inside a git repo. It marks the ticket `in-progress`, fetches `origin`, fast-forwards `main` when it can, then runs `wt <slug>` with `TICKETS_DIR` set to the root the ticket came from. `wt` comes from [wt-lanes](https://github.com/gitpancake/wt-lanes). Pick up is refused on an epic: pick up its children one at a time. |
| `claude` | `n`, `N` and `R` send what you wrote to the `/scope` and `/rescope` commands of a Claude Code setup. Those commands are not part of `tix`. Inside tmux they open in a new window. |
| `pbpaste` or `xclip` | `N` reads the clipboard. |
| `open` or `xdg-open` | `o` opens the ticket's URL. The URL comes from `linear:` and `LINEAR_WORKSPACE`, or from a `url:` field. |

What `tix` does not do: remote sync, accounts, a web UI, mouse support, notifications.

## Contributing

Pull requests are welcome. A few things are fixed on purpose:

- **Standard library only.** No PyYAML, no `rich`. The frontmatter parser stays line-based.
- **No cache.** The files are the only state.
- **The filename is the slug.** Never derive it from frontmatter.

To add a status word, change `STATUS_META` and `FILTER_ORDER` in `src/tix/tui.py` and update `docs/ticket-schema.md`. The area names offered by `m` are the `AREAS` list in `src/tix/tui.py`.

`tui.py` runs inside `curses`, so anything that prints or raises can wreck the terminal. Wrap subprocess calls in `try`/`except`.

`CLAUDE.md` has the full list of invariants.

## Releases

Versions follow [semantic versioning](https://semver.org/). The `version` in `pyproject.toml` is the source of truth. `__version__` in `src/tix/__init__.py` repeats it, so change both.

To cut a release:

1. On a branch, change the version in `pyproject.toml` and `src/tix/__init__.py`, and add a section to `CHANGELOG.md`.
2. Open a pull request with that change and merge it.

When the new version lands on `main` and CI passes, the workflow creates the `v0.4.0` tag and a GitHub release. The release notes list every pull request merged since the last release. If the version did not change, nothing happens. Nobody pushes a tag by hand.

The same workflow then builds the package from that tag and uploads it to [PyPI](https://pypi.org/project/tix-cli/), unless PyPI already has the version. If the upload fails, rerun the failed jobs. A version on PyPI is final: it cannot be replaced, so a mistake needs a new version.

All releases are on the [releases page](https://github.com/gitpancake/tix/releases).

## Tests

```sh
pip install -e . pytest ruff
ruff check src tests
pytest -q
```

The tests read the sample tickets in `tests/fixtures/tickets/` and need no network. CI runs the same commands on Python 3.8, 3.11 and 3.12 for every push to `main` and every pull request, in `.github/workflows/ci.yml`.

## Licence

MIT. See [`LICENSE`](https://github.com/gitpancake/tix/blob/main/LICENSE).
