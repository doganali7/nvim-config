# Config log

Dated notes on config reviews and the reasoning behind them, oldest first. The
two lists at the top are the part to read before changing or reviewing
anything.

Entries before 2026-12-16 were condensed on 2026-12-22. The full text is in git:
`git show eb9d934:OPTIMIZATIONS.md`.

---

# Left alone on purpose

Reviewed and kept by choice. Not oversights, so don't raise them again.

**Keymaps**

- **`"v"` mappings also fire in Select mode**, i.e. while a snippet placeholder
  is highlighted: typing `J` there moves the line instead of replacing the
  text. Affects `J`/`K`, `<leader>y`, `<leader>d`, `<leader>f`, `<leader>hr`
  and `<leader>hs`. If it ever gets annoying, `"x"` (Visual only) fixes it and
  still moves selected lines.
- **Duplicates of builtins:** `<leader>vca`/`vrr`/`vrn`/`vd` and
  `gra`/`grr`/`grn`/`<C-w>d`; `<C-k>`/`<C-j>` and `]q`/`[q`. Muscle memory; the
  builtins work too.
- **`<C-g>` scrolls down** and hides the builtin file-info command, because
  harpoon owns `<C-e>`.
- **`<C-f>` tmux-sessionizer** stays commented out: tmux doesn't exist on Windows.

**Options**

- **Search is exact-case.** `ignorecase`/`smartcase` stay commented in `set.lua`.
- **No format-on-save.** `conform.lua` says what to change to enable it.
- **Redundant but harmless:** `smartindent`, `termguicolors`, `guicursor`,
  `isfname:append("@-@")`.
- **`C:/nvim-undo` is readable by other accounts on the PC**, because it
  inherits the permissions of `C:\`. Accepted.

**Plugins**

- **netrw stays the directory handler.** The nvim-tree hijack switches are off so
  `<leader>pv`, `:Ex` and `nvim .` keep opening netrw. Restoring nvim-tree's
  defaults would break that.
- **`fugitive.lua` lists only 8 of fugitive's commands in `cmd`.** The list only
  matters before fugitive loads; after `<leader>gs` or `:Git`, all of them work.
  If one like `:Gvsplit` is "Not an editor command", do that first or add it.
- **nvim-treesitter is eager.** Its README says it doesn't support lazy-loading.
- **Specs with a `config` function instead of `opts`** each need one:
  mason-tool-installer, nvim-lspconfig, treesitter, harpoon and the colorscheme
  do more than call `setup()`. gitsigns could be converted, for no real gain.
- **No `gofumpt` or `clang-format`.** `gofmt` ships with Go and clangd formats C.

---

# Reminders

- **Before Neovim 0.15:** update lazydev.nvim. It calls `vim.uri_from_bufnr` and
  `vim.uri_to_fname`, which 0.15 removes (still true on 2026-12-22).
- **Once Angular fixes the crash:** remove the `angularls` restart hook. See
  2026-12-18 for how to tell.
- **Don't pin nvim-tree before `2b78110`** on Windows with Neovim 0.13, or
  `<leader>n` freezes again. See 2026-12-14.
- **mason.nvim and mason-lspconfig are pinned to `^2`:** `automatic_enable` is a
  2.x key, and a 3.x release could leave every server disabled.

Found on 2026-12-22 and not fixed:

- `<leader>p` over the last word of a line puts the text one column too early
  (`foo bar` → `fooNEW `). The builtin visual `P` gets it right and also keeps
  the register.
- In the completion docs window `<C-f>` scrolls up and `<C-d>` down. blink's
  default is `<C-b>` up, `<C-f>` down. The 2026-08-09 audit swapped the two keys
  believing it matched the default.
- A failed `<leader>f` notifies twice: once from `conform.lua`, once from conform
  itself (`notify_on_error = false` would stop the second).

---

# First reviews — 2026-07-06 and 2026-07-10

- **Lazy-loading** for telescope, harpoon, undotree, fugitive, mason and conform.
  Startup went from 174.7 ms to 115.9 ms. Eager: lazy.nvim, nvim-treesitter and
  the colorscheme, still the same set today.
- **lazydev.nvim replaced full lua_ls indexing.** The old `workspace.library`
  setting made lua_ls index the runtime and every plugin on each start.
- **`[d` / `]d` are the builtins**, with the float opened through
  `vim.diagnostic.config({ jump = { on_jump = … } })`.
- **angularls root markers are `angular.json` and `nx.json`, not `project.json`.**
  In Nx workspaces `project.json` exists per app, where the TypeScript check
  always fails and the server silently never starts.
- **html-ls also attaches to `htmlangular`**, so templates in legacy projects,
  where angularls is skipped, still have a server.
- **`:TSUpdate` failed with E492** because nvim-treesitter was lazy-loaded:
  lazy.nvim only sources a plugin's `plugin/` directory when the plugin loads.
  The same applies to any command missing from a `cmd` list.
- Removing a parser from the `install()` list doesn't uninstall it; use
  `:TSUninstall`.

---

# Picker readability: telescope + harpoon — 2026-08-05

With deeply nested Angular paths both pickers lost the end of the path, which is
the part that matters. Each now has a `fit_path()` helper: if the path doesn't
fit, drop whole leading directories behind `…`, never abbreviate them, and cut
the file name only as a last resort.

- **telescope:** full-screen. Grep pickers give the path 60% of the line and
  list pickers 50%, right-aligned so the `:lnum:col:` parts line up. `--trim`
  drops the matched line's indentation.
- **harpoon:** same shortening, menu at full editor width.

The workarounds this needed are explained in the two files.

---

# Conventions audit — 2026-08-09

- **blink.cmp was loading on every launch.** A spec with its own entry and no
  trigger is a start plugin; being a dependency of a lazy plugin doesn't make it
  lazy. It uses `event = "InsertEnter"` and not `lazy = true`, which would leave a
  bare `nvim` without completion.
- **Autocmds need an augroup with `clear = true`**, or every reload stacks
  another copy.
- **lua_ls never attached**, with no error. Mason's package was installed but its
  shim in `mason/bin` was missing, and `:Mason` doesn't show that. Reinstalling
  the package fixed it.

**Checking that a tool works:** `vim.fn.executable()` on each entry in `servers`
and `tools` catches a missing shim. It doesn't prove the tool runs: prettierd
passed this check while failing on every call (2026-09-21).

---

# Mason: install failing on a locked staging dir — 2026-08-26

`:MasonInstall css-lsp` kept failing with `Link target "…" does not exist`. The
message points at the wrong thing.

**Cause:** three terminal tabs had their working directory in
`mason\staging\css-lsp\`. On Windows that locks the directory, so Mason couldn't
rename it from `staging` to `packages` (`EBUSY`). Mason ignores the result of
the rename and only fails later, when it creates the link.

**How to diagnose it again:**

1. Look in `mason\staging\<pkg>\`, not just `mason\packages\<pkg>\`. If the file
   is in staging, the rename failed, not the install.
2. Try `[System.IO.Directory]::Move()` on the staging dir by hand. "Being used by
   another process" confirms it.
3. If only the root dir is locked and its children aren't, a process has it as
   its working directory. Close the shells sitting there, delete the staging dir
   and reinstall.

So don't leave a shell in `mason\staging\<pkg>\`: `cd`-ing in to investigate makes
the next attempt fail too.

**Upstream bug, not reported:** `mason-core/fs.lua` discards the return values of
`uv.fs_rename` (`:146`) and `uv.fs_rmdir` (`:139`, `:99`). Still the case in
v2.3.1.

---

# File tree and undo overflow — 2026-09-16

- **nvim-tree added** on `<leader>n` / `<leader>N`. It follows the current buffer
  but never changes its root (`update_root = false`), so it always shows the
  project telescope and harpoon search.
- **The tree resizes itself** (35 to 70 columns, indent 1), because file names
  past the edge are invisible, not truncated. Rejected alternatives:
  - `renderer.full_name`: only works in a left-docked tree that isn't scrolled
    sideways, and is mostly redundant once the window grows.
  - `view.centralize_selection`: that's vertical (`zz`), not horizontal.
  - A `CursorMoved` autocmd running `zs`: re-scrolls on every render.
- **Undo files failing with E828.** The limit is NTFS's 255 characters for one
  *name*, not the path length, so a shorter `undodir` can't fix it. An undo
  file's name is the source file's whole path. `plugin/undofile.lua` gives only
  the files that overflow a hashed name.
- **Harpoon's `<C-S-N>` / `<C-S-P>`** bind directly since the move from WezTerm to
  Noctty, once Noctty's own bindings for them are removed.

---

# Plugin failures that never reach a log file — 2026-09-21

nvim-tree, gitsigns and conform report through `vim.notify`, which ends up only in
`:messages` and is gone when the session ends. To save it first:
`:redir! > messages.txt | messages | redir END`.

**Logs on disk**, in `stdpath("log")` (`%LOCALAPPDATA%\nvim-data\logs` since
Neovim 0.13):

| File | Useful for |
|---|---|
| `lsp.log` | Server errors. All server stderr is tagged `[ERROR]`, even startup banners. Never rotates; safe to delete while nvim is closed |
| `mason.log` | Installs, with the limits described in 2026-08-26 |
| `conform.log` | Formatter failures, WARN and above |
| `nvim.log` | Neovim internals, rarely useful |
| `nvim-tree.log` | Only when enabled, see below |

**nvim-tree turns off its git icons after five git timeouts.** The counter covers
the whole session and never resets. `git.timeout` went from 400 to 2000 here, and
to 5000 on 2026-12-22. To log the git jobs again, add this to the nvim-tree
`opts` and look for `job timed out` and `job fail rc`:

```lua
log = { enable = true, truncate = true, types = { git = true, profile = true } },
```

**conform hid every formatter error**, so prettierd was broken from June to
September without anyone noticing. `<leader>f` now reports failures.
`stop_after_first` doesn't help here: it picks the first formatter that is
*installed*, and conform doesn't try the next one if that fails. prettierd is
also a daemon, so one bad start (here, under an old Node) keeps failing until it
is restarted.

---

# Neovim 0.13 on Windows — 2026-12-14 and 2026-12-15

- **`<leader>n` froze nvim in any git repo with changes.** In 0.13
  `fnamemodify(p, ":h")` returns forward slashes on Windows, and nvim-tree's walk
  up the directories never ended. Fixed upstream in `2b78110` (#3424), so the
  local workaround is gone.
  Finding an endless loop that logs nothing: a `debug.sethook` count hook never
  fired (the loop was JIT-compiled), but a `"c"` (call) hook that wrote the last C
  call to a file did.
- **netrw mouse** (`plugin/netrw.lua`): double-click opens and right-click does
  nothing. netrw's own maps opened on a single click and deleted on right-click.
  Shift-click marking and the middle-click maps went with them.
- **`Q` is no longer disabled.** In 0.13 it toggles a multicursor.
- **Minimum version is 0.12**, because of gitsigns.
- **Colorscheme is kanagawa `wave`** with the background set to `#1E1E1E` and the
  text toned down from beige. When changing it, also change `install.colorscheme`
  in `lazy_init.lua`.
- **Wrap is on by default**, breaking at words and keeping the indent.
  `<leader>tW` toggles it.
- **Line endings are always LF** through `.gitattributes`, whatever the machine's
  `core.autocrlf` says.

---

# Scrolling with wrap on — 2026-12-16

Follow-up to wrap becoming the default (2026-12-15) — `lua/ali/set.lua`.
On trial: chosen for feel, nothing was measured.

- `scrolloff` 8 → 4. It counts screen rows, not file lines, so wrapped lines use
  it up faster, and 8 reserved 16 rows per window. The `zz` in the `<C-d>` /
  `<C-u>` / `n` / `N` maps still centers the cursor regardless.
- `smoothscroll = true` (was unset, default off). The mouse wheel and the existing
  `<C-g>` / `<C-y>` line scrolls move by screen row instead of dropping a whole
  wrapped line at once. Option only, no keymap added. No effect in `nowrap`
  windows. Trade-off: the top line can be partly hidden, which Neovim marks with
  `<<<`.
- `sidescrolloff` 32 → 8, the value it had before 2026-10-08. 32 reserved 64
  columns per window, most of a split. Only applies in `nowrap` windows.

To revert: `scrolloff = 8`, `sidescrolloff = 32` and drop the `smoothscroll` line.

---

# Config review: harpoon data file, small cleanups — 2026-12-16

Full read-through plus headless checks on Neovim 0.13.0. No startup errors and
no normal-mode mapping waiting on a longer one. Startup was not properly
re-measured (one run, no median), so there is no number to compare here.

## 1. Harpoon errored in this folder — data file, not config

Opening the menu or adding a file with nvim started in `nvim/` failed with
`Harpoon: there was an error reading the data file, cannot read data`. Harpoon
keeps one JSON file per cwd in `stdpath("data")/harpoon/`, named
`sha256(cwd).json`. The one for this folder, last written 2026-08-05, had
unescaped backslashes in its key (`"C:\Users\…"` instead of `"C:\\Users\\…"`),
which is invalid JSON. What wrote it that way is unknown; the other 16 files
parse.

Fixed by deleting it: its list was empty, and harpoon recreates the file. If
the error comes back, find the file with
`:lua print(vim.fn.sha256(vim.uv.cwd()) .. ".json")` and look inside before
deleting, since a non-empty list is lost with it. (Not `getcwd()`: on Windows it
returns forward slashes, harpoon hashes the backslash form.)

## 2. Cleanups

- `lazy_init.lua`: a failed lazy.nvim clone now waits for a key before
  `os.exit(1)`, so the error can be read. Verified with a simulated failed
  clone. With no keyboard attached (a script) it waits instead of exiting.
- `nvim-tree.lua`: added `NvimTreeCollapseKeepBuffers`, `NvimTreeResize`,
  `NvimTreeClipboard` and `NvimTreeHiTest`.
- `cmp.lua`: dropped `lsp = { fallbacks = { "buffer" } }`, which is blink's
  default, and fixed the comment that called the docs window manual.
- `set.lua`: the wrap comment no longer describes wrap as off by default.
- New `stylua.toml`: StyLua's own defaults written out (tabs, 120 columns), so
  it changes nothing by itself. The 8 files that failed `stylua --check` were
  reformatted; `git diff -w` hides most of that noise.

---

# macOS pass: black, missing servers and filetypes — 2026-12-16

Same-day follow-up, run on the Mac (Neovim 0.13.0) instead of Windows.

- **`black` was broken, not missing.** Its Mason venv pointed at Homebrew's
  Python 3.14, removed by the upgrade to 3.15. Mason and mason-tool-installer
  only check that the package is installed, so neither noticed. Reinstalled.
  No config change; the next Python minor upgrade can do it again.
- **`pyright` added to `servers`**, and `rust_analyzer` only when `cargo` is on
  PATH (without it the server just reports "cargo not found"). Both were
  installed in Mason by hand but never enabled.
- **conform:** `jsonc` (tsconfig.json), `javascriptreact`, `typescriptreact`.
  **treesitter:** `tsx`.
- **`<leader>cx`** makes the file executable, non-Windows only. Replaces the
  commented-out `<leader>x`, which is a prefix of trouble's `<leader>x…` maps and
  would have waited out `timeoutlen`.

---

# Linux: first clean-install test — 2026-12-16

Fresh Debian 13 ARM container, Neovim 0.13.0, config copied in, nothing
preinstalled by hand except the prerequisites. No config change was needed.

**Works:** all 22 plugins and 22 parsers install. lua_ls, ts_ls, html, cssls,
pyright and gopls attach; stylua, black, prettierd and gofmt format. angularls
installs, but attaching was not tested.

**Prerequisites the README was missing, now added:**

- **`tree-sitter-cli`.** Without it 0 of 22 parsers build (`ENOENT … (cmd):
  'tree-sitter'`). It applies to every OS.
- **`python3-venv`** on Debian/Ubuntu. Without it black fails to install.
- **A clipboard tool.** With none, Neovim reports `clipboard: No provider`. With
  `xclip` installed it is detected; an actual copy needs a display, so that part
  is untested.
- **`clangd` on Linux ARM.** Mason has no build ("The current platform is
  unsupported"). With Debian's own `clangd` package it attaches normally.

**For the next headless test:** mason-lspconfig skips `ensure_installed` when
nvim has no UI (`platform.is_headless`), so `nvim --headless` on a clean machine
installs the formatters but no language servers. It looks like a config bug and
isn't. Run the first launch inside `tmux` instead.

**Not covered:** x86-64 Linux, colors, mouse, terminal key chords, and Windows
since the macOS pass above.

---

# ts_ls simplified: default command, Node from PATH — 2026-12-16

The `ts_ls` workarounds for old Node versions and for a missing TypeScript are
gone from `lua/ali/plugins/lsp.lua`; neither is needed any more. ts_ls runs with
its default command on the Node on PATH, so keep that Node current. The
angularls TypeScript >= 5 check stays: it is about the project's TypeScript.

Verified on the Mac with Node 26.15.0: ts_ls (also outside a project), html and
angularls attach. Not checked on Windows; if ts_ls doesn't attach there, run
`:MasonInstall typescript-language-server` to get a current build.

---

# angularls: restart after crashes — 2026-12-18

`Client angularls quit with exit code 1 and signal 0` appeared 6 times between
2026-12-14 and 12-18 in westcore (Windows, Node 26.15.0). Each time,
`@angular/language-service` threw an error while computing template
diagnostics, nothing caught it, and the Node process exited:

```
Error: Program does not contain "c:/…/<component>.component.ngtypecheck.ts"
    at getSourceFileOrError
    at TemplateTypeCheckerImpl.getDiagnosticsForFile
```

## What it is

- **Not this config.** The versions all match (project TypeScript 6.0.3 and
  Angular 22.3.3; language server and its bundled language service 22.3.3),
  and the TypeScript >= 5 check passes.
- **The component file is in the program; the type-check files aren't.** Every
  crash's file list holds the component `.ts` (along with `main.ts` and the
  other source files) but no `.ngtypecheck.ts` at all. Angular generates these
  internally to type-check templates. Why they go missing wasn't found, and no
  matching upstream report turned up.
- **Hours apart, not a loop.** A manual restart always got it working again.

How to read it next time: the server's error output is logged in chunks of
about 64 KB, so one crash spans several `lsp.log` lines, and the "available
files are …" list is cut across them. Join the chunks before concluding a file
is missing. The first diagnosis here did not, and wrongly blamed a component
missing from the program.

## Fix: automatic restart — `lua/ali/plugins/lsp.lua`

An `on_exit` hook on the angularls config:

- **What counts as a crash:** the same test Neovim uses for its own warning.
  The client wasn't being stopped, and the exit code isn't 0 or the signal
  isn't 0 or 15. Exits while Neovim is quitting (`v:exiting` set) are ignored.
- **Restart:** 1 s later it shows "angularls: crashed, restarting" and calls
  `vim.lsp.enable("angularls")`, which re-runs the auto-start on every loaded
  buffer. If `:lsp disable angularls` ran during that second, it does nothing.
- **Cap:** after more than 3 crashes in 5 minutes it stops restarting and shows
  an error pointing to `:log lsp` and `:lsp enable angularls` (`:lsp restart`
  fails once the server is dead). The window is 5 minutes, not 1, because
  westcore takes about 18 s from start to its first template diagnostics,
  where the crash happens. Four crash-on-start cycles take over a minute, so a
  60 s window could miss the loop.

Chosen on purpose:

- **It reads the private `client._is_stopping` field.** On Windows a forced
  stop exits with code 1 and signal 15, so the exit status alone can't tell it
  from a crash. If Neovim removes the field, a forced `:lsp stop` would get
  restarted too.
- **It calls the public `vim.lsp.enable`** rather than firing Neovim's private
  `nvim.lsp.enable` autocommand group. Accepted side effects of each restart:
  - Modelines are re-applied in every loaded buffer (westcore has none).
  - Any enabled server missing from an open buffer is started, so a server
    stopped by hand comes back.

Verified headless on a westcore component. The crash was simulated by
killing ngserver with `taskkill /T /F`, which gives the same exit code 1,
signal 0 as the real crash:

| Case | Result |
|---|---|
| Crash | Restarts about 1.0 s later |
| `:lsp disable angularls` within that second | Stays off |
| 4 crashes in a row | 3 restarts, then the cap error; `:lsp enable angularls` starts it again |
| `:lsp restart` / `:lsp stop` | Normal behavior, no extra restart |
| Forced stop (`client:stop(true)`) | Exits with code 1, signal 15; not restarted |
| Restart fires in insert mode or while typing a `:` command | Works, no errors, mode and command line untouched |

**Remove the hook** once the language service stops throwing this error.
Re-check `lsp.log` after each `angular-language-server` update: if no
`Program does not contain` crashes appear for a few weeks, it can go.

## Upstream, for later

- **The Angular crash itself.** Not reported: there's no reliable way to
  reproduce it yet.
- **Forced stops are slow on Windows.** Mason's `ngserver` is a `.cmd`
  wrapper, so a forced stop kills only `cmd.exe`. Neovim then waits for
  `node.exe` to close the pipes, which can take a while if node is busy
  (about 5 s when it was mid-load). Real crashes aren't affected, because node
  itself exits.

## Note

`stylua` isn't on the shell's PATH. Mason's copy is at
`%LOCALAPPDATA%\nvim-data\mason\bin\stylua.cmd`, and `lsp.lua` passes
`stylua --check` with it.

---

# Config review: Angular rename, small fixes — 2026-12-22

- **Rename and references with two servers — `lua/ali/plugins/lsp.lua`.** `ts_ls`
  and `angularls` both attach to Angular `.ts` files and Neovim asks both.
  `ts_ls` doesn't see template usages, so its rename left the template calling
  the old name, and the new name was prompted for twice. Rename now leaves
  `ts_ls` out where `angularls` is attached, and references drops duplicates.
  Applies to `<leader>vrn` / `<leader>vrr` and the builtin `grn` / `grr`.
  Verified in westcore without applying edits: one prompt, and `onSubmit` in
  `addPeriodDialog.component.ts` gets 3 edits (`ts_ls` alone: 1).
- **`<leader>f` in a bare `nvim` — `lua/ali/plugins/conform.lua`.** Mason is now a
  dependency, so its tools are on PATH before any file is opened.
- **lazydev only in Lua — `lua/ali/plugins/cmp.lua`.** Its completion source moved
  to `per_filetype.lua`; in `default` it loaded the plugin in every filetype.
- **Go templates — new `plugin/gotmpl.lua`.** `.tmpl`, `.gotmpl` and `.gohtml` are
  now `gotmpl`, so the treesitter parser and gopls (inside a module) apply. New
  `after/queries/gotmpl/injections.scm` highlights the text between the tags as
  HTML, which `.tmpl` had before through Neovim's `template` syntax file.
- **nvim-tree log off — `lua/ali/plugins/nvim-tree.lua`.** Added 2026-09-21 to
  diagnose git timeouts. They still happen: 15 on 2026-12-22 in westcore, in a
  burst of per-folder git jobs that ran past the 2000 ms limit (up to 2.8 s).
  Five are enough to turn off git icons for the session, so `git.timeout` went
  from 2000 to 5000. Not higher: the first scan of a repo blocks the editor, so
  a hung git freezes it for that long. nvim-tree still warns if it happens again.
- **`J` takes a count — `lua/ali/remap.lua`.** In ``mzJ`z`` the count went to `m`, so
  `3J` joined 2 lines. Now an `expr` map, which leaves mark `z` alone and
  still lets a failing `J` abort a macro.
- **`<leader>cf` / `<leader>cF` copy forward slashes — `lua/ali/remap.lua`.** Both
  gave backslashes on Windows. The paths are pasted into Claude Code, so the
  absolute one uses `/` too. `<leader>cf` also copied the full path when a file
  was opened by one (LSP jumps); it is now relative to the current directory.
- Deleted the pre-0.13 `nvim-data\lsp.log` (9 MB); the live one is in `logs\`.
