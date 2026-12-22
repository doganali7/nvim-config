# Config review & optimizations — 2026-07-06

Full review of this config (Neovim 0.12.3, Windows, lazy.nvim). Overall verdict:
the config was already healthy — modern `vim.lsp.config`/`vim.lsp.enable` API,
correct lazy.nvim bootstrap, working Angular chain (`htmlangular` filetype →
`angular` treesitter parser → angularls/ts_ls → prettier). The changes below
removed dead weight rather than fixing broken behavior.

**Measured result: startup 174.7 ms → 115.9 ms (~34% faster), 3/27 plugins
loaded at startup (was ~24).**

---

## 1. Windows-dead keymaps commented out — `lua/ali/remap.lua`

| Key | Was | Problem |
|---|---|---|
| `<C-f>` | `:silent !tmux neww tmux-sessionizer` | tmux doesn't exist on Windows; also shadowed Vim's built-in page-down |
| `<leader>x` | `:!chmod +x %` | chmod doesn't exist (`:!` runs via cmd.exe) |

Both are kept as comments (not deleted) so they can be re-enabled if this
config is ever used on Linux/macOS. Bonus: `<C-f>` does normal page-down again.

## 2. lua_ls indexing replaced with lazydev.nvim — `lua/ali/plugins/lsp.lua` + new `lua/ali/plugins/lazydev.lua`

The old setting made lua_ls index the **entire runtime plus every installed
plugin on every start**:

```lua
workspace = { library = vim.api.nvim_get_runtime_file("", true) }
```

That was the single biggest LSP slowdown in the config. `folke/lazydev.nvim`
(loaded only on `ft = lua`) achieves the same completions by lazily feeding
lua_ls only the modules the config actually `require()`s. The manual
`settings.Lua` block (including `diagnostics.globals = { "vim" }`) became
unnecessary and was removed.

## 3. Lazy-loading for plugins that aren't needed at startup

These were fully loaded and initialized on every launch even when unused.
lazy.nvim now registers cheap stubs and loads the real plugin on first use —
identical behavior, zero startup cost:

| Plugin | Now loads on |
|---|---|
| telescope.nvim | `<leader>pf` / `<C-p>` / `<leader>ps` / `<leader>vh` (`keys` spec) |
| harpoon | any of its keys (trigger-only `keys` list; real maps stay in `config()`) |
| undotree | `<leader>u` or `:UndotreeToggle` |
| vim-fugitive | `<leader>gs` or `:Git`/`:G`/`:Gdiffsplit`/… |
| mason.nvim | `:Mason`, or as a dependency when nvim-lspconfig loads at `BufReadPre` |
| mason-lspconfig.nvim | `lazy = true` — pulled in by nvim-lspconfig's dependency chain |

Dependency order is preserved: mason → mason-lspconfig → nvim-lspconfig, all
triggered by the first real file read (`BufReadPre`), before which no LSP is
needed anyway.

**Deliberately left eager:** the colorscheme (must apply before the first
frame renders or you get a flash) and nvim-treesitter (its `FileType` autocmd
must exist before the first buffer's filetype fires; the `main` branch is
lightweight and its `install()` call is async/idempotent).

> **Update 2026-07-10:** nvim-treesitter is now lazy too, on
> `BufReadPre`/`BufNewFile`/`StdinReadPre` — those events fire before the
> buffer's filetype detection, so the `FileType` autocmd is still registered
> in time. Only the colorscheme (plus lazy.nvim itself) loads eagerly now:
> **2/27 plugins at startup.** See the follow-up section at the bottom.

> **Superseded 2026-07-10 (later the same day):** Reverted. Upstream's README
> states verbatim that the plugin **"does not support lazy-loading"**, and the
> `:TSUpdate` E492 episode below was itself a symptom of lazy-loading it.
> nvim-treesitter is eager again (`lazy = false`): **3/27 plugins at startup.**
> The original "deliberately left eager" reasoning above was correct all along.
> See "diagnosis corrected" section at the bottom.

## 4. conform.nvim load trigger cleanup — `lua/ali/plugins/conform.lua`

- Removed `event = { "BufWritePre" }`: `format_on_save` is disabled, so the
  plugin was being loaded on the first save *to do nothing*. It now loads only
  on `<leader>f` or `:ConformInfo`.
- Removed the duplicate `vim.keymap.set` inside `config()` — the `keys` spec
  already registers the mapping.

## 5. Search-case note — `lua/ali/set.lua`

Search stays exact-case by choice. A commented `ignorecase`/`smartcase` block
was added with an explanation for easy enabling later (the `<leader>s`
substitute mapping is unaffected either way — its `I` flag forces
case-sensitivity).

---

## Verified after the changes

- Startup: 174.7 ms → 115.9 ms (`--startuptime`); 3 of 27 plugins load eagerly.
- All lazy triggers registered at startup: `:Git`, `:Mason`, `:UndotreeToggle`,
  `:ConformInfo`, `<leader>pf/ps/vh/gs/u/f/a`, all harpoon keys.
- Opening a Lua file: lua_ls attaches; lazydev and the mason → lspconfig chain
  load correctly; no "undefined global vim" diagnostics.
- `conform.format()` with stylua works (Mason-installed binaries found).

## Known gaps (no action taken)

- `black` / `gofumpt` / `clang-format` are not installed — only matters when
  editing Python/Go (C falls back to clangd's built-in formatting).
  `:MasonInstall black gofumpt clang-format` if ever needed.
- Git prints LF→CRLF warnings on these files; a `.gitattributes` could
  normalize line endings — cosmetic, skipped.

---

# Follow-up review — 2026-07-10

A second full review (correctness / performance / LSP stack / keymaps /
structure, each finding verified empirically). Fixes applied:

**Broken things:**
- `<leader>aa` → `:ClaudeCodeAdd %` (the command requires a path argument;
  the bare call failed every time).

**Keymaps / APIs:**
- claudecode moved `<leader>a*` → `<leader>C*` (was shadowing harpoon's
  `<leader>a` behind a timeoutlen wait); wrap toggle moved `<leader>uw` →
  `<leader>tW` (was shadowing undotree's `<leader>u`).
- Custom `[d`/`]d` maps deleted; the count-aware builtins now open the float
  via `vim.diagnostic.config({ jump = { on_jump = … } })` (the old
  `opts.float` is deprecated, removed in 0.14).
- LuaSnip tabstop jumps added: `<C-l>` forward / `<C-j>` back (i and s modes).
- `desc=` added across remap.lua, the LspAttach maps, and harpoon key stubs.

**LSP stack:**
- html-ls also attaches to `htmlangular` (templates in legacy projects where
  the TS>=5 gate skips angularls otherwise had no LSP at all).
- angularls root markers `project.json` → `nx.json` (per-app project.json made
  the hoisted-typescript check fail in Nx workspaces, silently disabling the
  server); both skip branches now `vim.notify_once`.
- Server list deduplicated into one `servers` table (ensure_installed +
  vim.lsp.enable).

**Startup / hygiene:**
- nvim-treesitter lazy on `BufReadPre`/`BufNewFile`/`StdinReadPre` → 2/27
  plugins eager; `scss` parser added. *(Reverted later the same day — see
  the correction section below.)*
- lazy.nvim: `rocks.enabled = false` (kills the luarocks checkhealth ERROR),
  `change_detection.enabled = false`, builtin plugins disabled
  (gzip/tar/zip/tohtml/tutor — netrw and matchparen deliberately kept).
- telescope gained `cmd = "Telescope"`; fugitive cmd list gained
  `Gclog`/`Gedit`; cmp gained the `lazydev` source (`group_index = 0`).
- Dead rose-pine block removed from color.lua; `backup`/`incsearch` removed
  from set.lua (both are Neovim defaults).

---

# nvim-treesitter: `:TSUpdate` broken — 2026-07-10

> **CORRECTION — 2026-07-10 (see next section):** The root-cause analysis
> below is **wrong** and is preserved only as a record of what was believed
> at the time. Verified directly against upstream on 2026-07-10: the `main`
> branch — including the exact commit cited below, `4916d65` — **does** contain
> a `plugin/` directory, and `plugin/nvim-treesitter.lua` defines `:TSInstall`,
> `:TSInstallFromGrammar`, `:TSUpdate`, `:TSUninstall`, and `:TSLog` via five
> `nvim_create_user_command` calls. The E492 was caused by lazy-loading the
> plugin (lazy.nvim only sources a plugin's `plugin/` directory when the
> plugin loads), not by upstream removing commands.

`:TSUpdate` started failing with `E492: Not an editor command: TSUpdate`.
Root cause: the nvim-treesitter maintainer archived the repository on
2026-04-03 after a full rewrite of the `main` branch (the branch this config
already tracks) that **removed every Ex-command** — `:TSInstall`, `:TSUpdate`,
`:TSUninstall`, etc. — in favor of a pure Lua API
(`require("nvim-treesitter").install()` / `.update()`). The installed plugin
commit (`4916d65`, 2026-04-03) confirmed no `plugin/` directory and no
`create_user_command` calls anywhere in its source. Neovim version (0.12.3)
was not the issue — the commands are just gone.

This broke two things in `lua/ali/plugins/treesitter.lua`:
- `build = ":TSUpdate"` — the post-install/update build step silently failed.
- Manually typing `:TSUpdate` — same error.

**Fix:**
- `build` is now a function: `require("nvim-treesitter").update({ summary = true })`.
- A `:TSUpdate` user command is recreated in `config()`, calling
  `require("nvim-treesitter").update(nil, { summary = true })`, so existing
  muscle memory still works.

**Follow-up fix — command not available in a bare `nvim`:** the recreated
`:TSUpdate` only existed once `config()` ran, which only happens after one of
the `event` triggers (`BufReadPre`/`BufNewFile`/`StdinReadPre`) fires. Opening
a plain `nvim` with no file argument and typing `:TSUpdate` right away still
hit `E492`, since none of those events had fired yet. Fixed by adding
`cmd = { "TSUpdate" }` to the plugin spec so lazy.nvim stubs the command and
loads the plugin on demand, regardless of which trigger fires first.

**Follow-up fix — "nothing happens" on `:TSUpdate`:** by design, the new
`update()` API (`install.lua:553-573`) is silent unless called with
`{ summary = true }` — with no options it returns quietly whether or not
anything was installed, so seeing no output after running it just meant the
parsers were already current. Also caught and fixed in the same pass: the
`build` step had been passing `{ with_sync = true }`, an option that doesn't
exist on this API (valid `InstallOptions` fields are `force`, `generate`,
`max_jobs`, `summary`) — it was silently ignored rather than erroring, and is
now `{ summary = true }` too, so `:Lazy build nvim-treesitter` reports
something visible as well.

---

# nvim-treesitter: diagnosis corrected, lazy-loading reverted — 2026-07-10

The previous section's root cause was re-examined against upstream source
(fetched live from `github.com/nvim-treesitter/nvim-treesitter` on
2026-07-10) and does not hold up. Every checkable claim failed verification:

- **"main removed every Ex-command" — false.** The current `main` tree ships
  `plugin/nvim-treesitter.lua` (75 lines) defining `:TSInstall`,
  `:TSInstallFromGrammar`, `:TSUpdate`, `:TSUninstall`, `:TSLog`, with
  completion over available/installed parsers.
- **"commit `4916d65` has no `plugin/` directory" — false.** The tarball of
  that exact commit (`codeload.github.com/.../tar.gz/4916d65`) contains
  `plugin/nvim-treesitter.lua` with five `nvim_create_user_command` calls.
- **"repository archived 2026-04-03" — unverified.** The GitHub REST check
  was rate-limited; irrelevant either way, since archived repos still serve
  their branches and the commands demonstrably exist on `main`.

**Actual root cause of the E492:** the plugin spec was event-lazy
(`BufReadPre`/`BufNewFile`/`StdinReadPre`), and lazy.nvim does not source a
plugin's `plugin/` directory until the plugin loads — so in a bare `nvim`,
upstream's own `:TSUpdate` simply didn't exist yet. The earlier "follow-up
fix" (the `cmd = { "TSUpdate" }` stub) had already found this mechanism
without recognizing it as the root cause. Upstream's README is explicit
(`> [!IMPORTANT] This plugin does not support lazy-loading.`) and its
recommended lazy.nvim spec is `lazy = false, build = ':TSUpdate'`.

**A second bug found in the interim fix:** the build function called
`update({ summary = true })`, putting the options table in the *languages*
parameter (`update(languages?, options?)`). Verified in `install.lua`:
`#languages == 0` for a hash-only table, so it fell back to `'all'` and the
update still ran — but `options` was `nil`, so `summary = true` was silently
dropped. The custom `:TSUpdate` user command used the correct two-argument
form, but was itself redundant: `nvim_create_user_command` overwrites like
`:command!`, so it had been silently replacing upstream's richer built-in
(which accepts parser arguments with completion).

## Changes applied — `lua/ali/plugins/treesitter.lua`

- `lazy = false`; `event`/`cmd` triggers removed (eager plugins 2/27 → 3/27;
  cost is negligible — main's `init.lua` is ~30 lines of deferred requires
  plus the 75-line command file).
- `build = ":TSUpdate"` restored (upstream's command internally runs
  `update(args.fargs, { summary = true })`, exactly what the function
  version intended).
- Custom `:TSUpdate` user command deleted; upstream's is better.
- `FileType` autocmd: blanket `pcall(vim.treesitter.start, buf)` replaced
  with a `get_lang` + `vim.treesitter.language.add()` guard (`add()` returns
  a boolean rather than throwing). Missing parsers skip silently; genuine
  parser/query breakage now surfaces instead of being swallowed by `pcall`.
- Parser list trimmed to actual usage: dropped `c`, `go`, `bash`; kept
  `rust`, `typescript`, `javascript`, `angular`, `html`, `css`, `scss`,
  `python`, `lua`, `json`, `yaml`, `markdown`, `vim`, `vimdoc`; added
  `markdown_inline` (inline Markdown styling — links, emphasis, inline
  code — is injected into a separate parser; `markdown` alone only covers
  block structure).

> **Out of date as of 2026-08-09:** the parser list below no longer matches
> `treesitter.lua`. `c`, `go` and `bash` were all added back, and
> `gomod`/`gowork`/`gotmpl` were added when Go support landed (see the
> `gopls` entry in `servers`) — 21 parsers, not the 15 shown here. The code
> is correct; this section was never updated. The `lazy = false` /
> `build = ":TSUpdate"` / `FileType`-guard reasoning above still holds.

Final spec *(as written on 2026-07-10 — see the note above; the parser list
has since changed)*:

```lua
return {
    {
        "nvim-treesitter/nvim-treesitter",
        branch = "main",
        lazy = false, -- README: "This plugin does not support lazy-loading"
        build = ":TSUpdate",
        config = function()
            -- Async; no-op for parsers that are already installed.
            require("nvim-treesitter").install({
                "rust",
                "typescript", "javascript", "angular",
                "html", "css", "scss",
                "python", "lua",
                "json", "yaml",
                "markdown", "markdown_inline",
                "vim", "vimdoc",
            })

            vim.api.nvim_create_autocmd("FileType", {
                callback = function(ev)
                    local lang = vim.treesitter.language.get_lang(ev.match)
                    if lang and vim.treesitter.language.add(lang) then
                        vim.treesitter.start(ev.buf, lang)
                    end
                end,
            })
        end,
    },
}
```

## To verify locally

- `:Lazy sync`, restart, then in a bare `nvim` (no file): `:TSUpdate` works
  immediately, with parser-name completion on `:TSInstall`/`:TSUninstall`.
- `nvim-data/lazy/nvim-treesitter/plugin/nvim-treesitter.lua` exists in the
  local checkout — if it genuinely doesn't, the checkout is stale/corrupted
  and `:Lazy sync` should repair it.
- `:Lazy profile`: 3/27 plugins eager; startup delta from re-eagering
  treesitter should be low single-digit ms.

## Notes

- Removing a parser from the `install()` list does **not** uninstall it.
  One-time cleanup if desired: `:TSUninstall c go bash`.
- Candidate addition: `toml` (Cargo.toml highlighting for Rust work) — not
  added yet.

---

# Picker readability: telescope + harpoon — 2026-08-05

Not a startup change — a display one. On wide monitors with deeply nested
Angular paths, both pickers were unreadable for the same reason: the *end* of
the path (the file name) is the informative part, and both were losing it.
Telescope truncated with its built-in `path_display` strategies, harpoon showed
raw paths that overflowed a 95%-width float.

## Shared idea

One `fit_path()` helper per plugin, same algorithm: if the path fits, print it;
otherwise drop **whole leading directories** behind a `…` separator until it
fits (never abbreviate a directory to a letter, as `truncate`/`shorten` do), so
the file name plus as many parent folders as fit stay intact. Only if the bare
file name still doesn't fit is it cut, from the left.

## `lua/ali/plugins/telescope.lua`

- `defaults.path_display = fit_path()` — the path owns the whole line. No
  right-alignment here: it would strand the devicon at column 0.
- Per-picker shares for the pickers whose entry maker appends
  `":lnum:col: <text>"` after the path: `0.6` for `live_grep`/`grep_string`,
  `0.5` for `quickfix`/`loclist`/`lsp_references`/`lsp_document_symbols`/
  `diagnostics`, both right-aligned so the appended coordinates line up in a
  column. The budget is a *fraction* of the results window rather than a column
  count, so a narrow pane can't collapse it.
- Full-screen layout: `width`/`height = { padding = 0 }`. These stay top-level
  (`smarter_depth_2_extend` pushes them into every strategy table), while
  `preview_width = 0.35` must stay nested under `horizontal` —
  `validate_layout_config()` hard-errors on keys the active strategy doesn't
  declare, and only `horizontal`, `cursor` and `bottom_pane` declare it.
  `-- width = 0.95` is kept commented as the quick way back to a floating look.
- `vimgrep_arguments` = upstream's list plus `--trim`, which strips the matched
  line's leading indentation (~20 wasted columns in nested templates). The
  other flags can't be dropped — telescope parses rg's output positionally.

Three things the implementation has to work around, all noted in the file:

- `transform_path()` returns early for a *function* `path_display`, so its
  absolute → cwd-relative step never runs; the helper does it itself via
  plenary.
- git `ls-files` emits `/` even on Windows while fd/rg emit `\`, and
  `make_entry` passes `entry.value` through untouched. Without normalizing
  first, `vim.split()` sees a single element and no directory is ever dropped.
- `calc_result_length()` (the real width of the results window, minus the
  selection caret) is a local in `telescope/utils.lua`, so it's reimplemented —
  plus a nil-status guard, since `path_display` can run when the prompt buffer
  isn't current.

## `lua/ali/plugins/harpoon.lua`

- `harpoon:setup({ default = { display = … } })` applies the same shortening.
  Safe because `display()` runs while the harpoon float is current
  (`nvim_win_get_width(0)` is its real width) and harpoon matches list lines on
  their *displayed* form, so the real path survives save/select.
- Quick menu `ui_width_ratio` 0.95 → 1 (full editor width); the commented
  `-- ui_max_width = 120` is kept as the cap to re-enable if full width ever
  feels too wide.

## To verify locally

- `<leader>ps` in a nested project: file names right-aligned at ~60% of the
  window, `:lnum:col:` starting at the same column on every row, no leading
  whitespace in the matched text.
- `<C-p>` (git files, so `/` separators) shortens the same way as `<leader>pf`
  (fd, `\` separators) — that's the normalization working.
- `<C-e>`: full-width float, long paths as `…\app\feature\file.ts`, and
  `<CR>` still opens the right file.

---

# Conventions audit — 2026-08-09

A best-practices pass against current Neovim 0.11/0.12 and lazy.nvim
conventions. The config held up well: **zero deprecated Neovim APIs** (checked
for `vim.lsp.buf_get_clients`, `get_active_clients`, `tbl_islist`,
`tbl_add_reverse_lookup`, the old `vim.validate` signature,
`vim.highlight.on_yank`, the old `client.supports_method` signature, and
`sign_define`-style diagnostic signs — none present), no deprecated plugin repo
names, no `lspconfig.<server>.setup{}` framework usage, no `VimEnter` autocmds,
no duplicate specs, and `vim.keymap.set` with a `desc` on every mapping.

**Measured result: startup 170.3 ms → 116.6 ms median (~32% faster), 3/21
plugins eager (was 5).** Note the denominator: the config is 21 plugins now,
not the 27 quoted in the older sections — claudecode.nvim and its dependencies
were removed in `b2bf83f`.

## 1. Defects

**Inverted documentation-scroll keys — `lua/ali/plugins/cmp.lua`.** `<C-d>` was
bound to `scroll_documentation_up` and `<C-f>` to `scroll_documentation_down` —
backwards, and backwards relative to blink's own `default` preset. Swapped.

**Duplicate snippet keymap — same file.** `<C-h>` and `<C-j>` were both
`snippet_backward`. `<C-h>`/`<C-l>` already form the backward/forward pair, so
the `<C-j>` line was deleted rather than repurposed. (The 2026-07-10 entry above
records adding `<C-l>`/`<C-j>` as LuaSnip tabstop jumps; that pairing didn't
survive the move to blink, where `<C-h>`/`<C-l>` is the natural pair.)

**`FileType` autocmd with no augroup — `lua/ali/plugins/treesitter.lua`.** The
autocmd added in the 2026-07-10 rewrite had no `group`, so every re-source or
`config()` re-run stacked another copy, each calling `vim.treesitter.start` on
every filetype. Now in `UserTreesitter` with `clear = true`. Verified: two
forced `lazy.core.loader.reload("nvim-treesitter")` calls leave the count at 1,
where it would previously have been 3.

## 2. blink.cmp was loading eagerly

The single biggest finding. `blink.cmp` has its own top-level spec with no
`event`/`ft`/`cmd`/`keys` trigger, and a spec without a trigger is a **start
plugin** — being listed as a dependency of nvim-lspconfig doesn't make it lazy,
because that only applies to plugins referenced *solely* as dependencies. So
blink and `friendly-snippets` were loading on every launch.

This was a silent regression: the 2026-07-06 header claims 3 eager plugins and
115.9 ms, and after the fix the measurement is 116.6 ms with 3 eager plugins —
i.e. this restores the documented state rather than improving on it. Something
between then and now gave blink its own spec file without a trigger.

Fixed with `event = "InsertEnter"` rather than a bare `lazy = true`: the
dependency chain already pulls blink in at `BufReadPre` for any real file, but
`lazy = true` alone would leave the startup scratch buffer (`nvim` with no file
argument) without completion, since neither `BufReadPre` nor `BufNewFile` fires
for it. Both paths verified independently — loaded at `BufReadPre` on a file
buffer; not loaded at startup in a bare `nvim`, loaded after `InsertEnter`, with
`get_lsp_capabilities()` reachable afterwards.

| | min | median | max |
|---|---|---|---|
| before (`--startuptime`, n=8) | 163.3 ms | 170.3 ms | 185.5 ms |
| after (n=8) | 112.4 ms | **116.6 ms** | 121.0 ms |

## 3. `lua_ls` was never attaching

Found while verifying the LSP stack, and unrelated to any config change —
reproduced identically on an unmodified checkout via `git stash`.

`vim.fn.executable("lua-language-server")` returned `0`. The Mason *package* was
installed and `packages/lua-language-server/bin/lua-language-server.exe` existed,
but `mason/bin/lua-language-server.cmd` — the shim Mason puts on `PATH` — was
missing, alone among the ten managed executables. nvim-lspconfig's `lsp/lua_ls.lua`
resolves `cmd = { "lua-language-server" }`, found nothing, and `vim.lsp.enable`
silently no-opped. The failure mode gives no error: the server just never
attaches.

Isolated to the shim rather than to headless mode by checking a `.c` buffer in
the same conditions — `clangd` attached fine, and `executable("clangd")` was `1`.

Repaired by reinstalling the package through the registry API
(`mason-registry.get_package("lua-language-server"):install()`), which
regenerated the shim. `lua_ls` now attaches with the full `LspAttach` keymap set
bound, and lazydev loads alongside it on config files.

Worth knowing for next time: a missing shim is invisible from `:Mason`, which
reports the package as installed. `vim.fn.executable()` on each entry in
`servers`/`tools` is the check that actually catches it.

> **See also 2026-08-26:** a second Mason shim failure, with a fully traced
> root cause — Mason's `fs.rename` discards `uv.fs_rename`'s return value, so a
> failed staging→packages promote surfaces as a misleading "Link target … does
> not exist". Related mechanism, different trigger; the `lua_ls` case here was
> never traced to that depth.

## 4. lazy.nvim spec conventions

**`config = function() require(x).setup(y) end` → `opts = y`** in four specs —
mason.nvim (`opts = {}`), mason-lspconfig.nvim, nvim-autopairs, conform.nvim.
lazy.nvim calls `require(main).setup(opts)` itself; the wrapper adds nothing and
defeats `opts` merging from other specs. Verified live after conversion:
`check_ts = true`, `formatters_by_ft.lua = { "stylua" }`, and
`typescript = { "prettierd", "prettier", stop_after_first = true }` — the shared
module-level `prettier` local still resolves, since `opts` is evaluated at load
time.

Deliberately **not** converted, each for a reason: mason-tool-installer (calls
`check_install()` after setup), nvim-lspconfig (imperative `vim.lsp.config`
calls), treesitter (`main` has no `setup()`), harpoon (colon-call
`harpoon:setup` plus keymap definitions), color.lua (must call
`vim.cmd.colorscheme` after setup). gitsigns is convertible but the result is a
wash.

**`version = "^2"` on mason.nvim and mason-lspconfig.nvim.** Both tracked their
default branch while the config depends on `automatic_enable = false`, a
**2.x-only** key — a 3.x release would silently change the semantics and leave
every server disabled. Confirmed both are on 2.x tags before pinning
(`mason.nvim` at `stable`/v2.3.1; `mason-lspconfig.nvim` 8 commits past v2.3.0,
so the next `:Lazy update` will settle it back onto the v2.3.0 tag — intended).

**`vim.g.maplocalleader = "\\"`** set in `remap.lua` beside `mapleader`. It was
falling back to the default; lazy.nvim resolves `<localleader>` in plugin `keys`
specs at `setup()` time, so it has to exist before `lazy_init` runs.

**Explicit `lazy = false` beside `priority = 1000`** in `color.lua`. `priority`
only affects start plugins, and the spec was one only by the implicit
no-trigger default — adding any trigger later would have made the priority a
silent no-op.

**`install = { colorscheme = { "vscode" } }`** in `lazy_init.lua`, so a fresh
bootstrap shows the real colorscheme in the install window.

**`nvim_create_augroup("UserLspConfig", {})` → `{ clear = true }`.** Same
behavior (`clear` defaults true), spelled out to match the new
`UserTreesitter` group.

## 5. Doc drift fixed

- `conform.lua` still carried `python = { "black" }, -- needs :MasonInstall black`.
  `black` has been in the `tools` list in `lsp.lua` since Go support landed and
  is auto-installed by mason-tool-installer; comment dropped.
- The 2026-07-10 treesitter parser list is annotated as out of date — see the
  note in that section.
- The 2026-07-06 "known gaps" entry about `black`/`gofumpt`/`clang-format` is
  resolved for `black` (now in `tools`); `gofumpt` and `clang-format` remain
  unused by choice — `gofmt` ships with the Go toolchain and clangd formats C.

## Deliberately out of scope

Reviewed, judged intentional, left alone:

- `<leader>vca`/`vrr`/`vrn`/`vd` duplicate Neovim 0.11's built-in
  `gra`/`grr`/`grn`/`<C-w>d`, and `<C-k>`/`<C-j>` duplicate `]q`/`[q`. The
  built-ins still work alongside them; these are muscle memory.
- `<C-g>` → `<C-e>` (scroll down) overwrites the built-in file-info command,
  which is the one duplicate with a real cost. Kept anyway — harpoon owns
  `<C-e>` and the trade was made knowingly.
- `smartindent` (fights treesitter's `indentexpr`), `termguicolors` (auto-detected
  since 0.10), `guicursor` (~the default), `isfname:append("@-@")` (no-op on
  Windows) — all effectively redundant, none harmful.
- Cosmetic: no `.stylua.toml` (files are split between tabs and 4-space indent,
  so `<leader>f` on a space-indented file reformats it wholesale), no
  `.gitignore`, the 22-line commented rose-pine block in `color.lua`.

## Verified after the changes

- All 21 Lua files parse; `nvim --headless` exits 0 with no errors; both leaders
  resolve.
- Startup 116.6 ms median, eager set is exactly `lazy.nvim`, `nvim-treesitter`,
  `vscode.nvim`.
- All ten managed executables resolve: 7 servers + `stylua`/`prettierd`/`black`.
- Lua buffer: `lua_ls` attaches, lazydev and blink load, treesitter highlighter
  active, `LspAttach` maps bound.
- `.c` buffer: `clangd` attaches.
- blink keymap table reads `<C-d>`→down, `<C-f>`→up, `<C-l>`→forward,
  `<C-h>`→backward, `<C-j>`→nil.
- `UserTreesitter` stays at one `FileType` autocmd across repeated reloads.

## Known gaps (no action taken)

- The LF→CRLF `.gitattributes` gap from 2026-07-06 is still open, and still
  the reason `lazy-lock.json` shows as modified with an empty diff.
- `OPTIMIZATIONS.md` remains untracked, so these notes live outside git history.

> **Resolved 2026-09-16:** the file is staged for its first commit.

---

# Mason: `css-lsp` install failing on a locked staging dir — 2026-08-26

Not a config problem — nothing in `nvim/` was changed. Recorded because the
error message points at the wrong thing entirely, and the diagnosis is not
one you'd want to redo from scratch.

`:MasonInstall css-lsp` failed four times over ~25 minutes with:

```
Installation failed for Package(name=css-lsp) error='Link target
"…/mason/packages/css-lsp/node_modules/.bin/vscode-css-language-server.cmd"
does not exist.'
```

## What it is not

npm is fine. A plain `npm install vscode-langservers-extracted` in a scratch
dir produces `vscode-css-language-server{,.cmd,.ps1}` exactly as expected, and
so does the same install with Mason's own `install-strategy=shallow` in
`.npmrc`. The `.cmd` shim was present in the staging tree the whole time,
correct and 364 bytes, timestamped to the second of the failing run. Also ruled
out: `bin-links`, npm 11's new `allow-scripts` gating, Defender, and the
`sfw` socket firewall (`settings.firewall.enabled` defaults to `false` and no
`mason/opt/` existed).

Notably `html-lsp` — the **same** npm package, `vscode-langservers-extracted` —
installed successfully in the middle of the failing run.

## Actual cause

`InstallRunner.lua:112-140` runs: install into `mason\staging\<pkg>\` →
`promote_cwd()` renames `staging\<pkg>` → `packages\<pkg>` → `linker.link()`
creates the `mason\bin\*.cmd` shim.

The rename failed with `EBUSY`, and failed **silently**:

```lua
-- mason-core/fs.lua:144
function M.rename(path, new_path)
    uv.fs_rename(path, new_path)   -- return value discarded
end
```

luv's sync form *returns* `nil, err` rather than raising, so the
`Result.pcall(promote_cwd)` wrapping it sees success and the installer
continues. Confirmed directly against the locked directory:

```
ret=nil  err="EBUSY: resource busy or locked: …/staging/css-lsp -> …/packages/css-lsp"
pcall_ok=true      <- nothing raised, so Mason never notices
```

`linker.link()` then reported the only symptom visible to it — the target under
`packages\` doesn't exist — three steps downstream of the real failure.

**Why `EBUSY`:** three WezTerm tabs (`powershell.exe -NoLogo`, parent
`wezterm-gui.exe`) had their working directory set to
`…\mason\staging\css-lsp\`. On Windows a shell's cwd is an open handle on that
directory, which blocks rename/delete of the directory *itself* but not its
contents. That matches the measurements exactly: every subdirectory renamed
fine, only the root was locked, and a recursive delete emptied the tree but
could not remove the root. `html-lsp` succeeded because nothing was parked in
*its* staging dir.

This also explains the retry loop. `InstallContextCwd:initialize()` does
`rmrf(staging_dir)` then `mkdirp` — and `fs.rmrf` discards its return value the
same way, so each attempt cleared the contents, reused the still-locked root,
reinstalled into it, and failed at the identical spot.

## How to diagnose it again

`:Mason` reports nothing useful and `mason.log` only carries the misleading
link error. What actually found it, in order of usefulness:

1. Check whether the file really is missing — look in `mason\staging\<pkg>\`,
   not just `mason\packages\<pkg>\`. If it exists in staging, the promote is
   the failure, not the install.
2. Try `[System.IO.Directory]::Move()` on the staging dir by hand. "The process
   cannot access the file because it is being used by another process" is the
   whole answer.
3. If only the root dir is locked and its children aren't, it's a cwd handle.
   Find the owner by reading each process's `PEB → ProcessParameters →
   CurrentDirectory.DosPath`; a scan for processes whose cwd contains `mason`
   named all three in seconds.

Two approaches that **don't** work here: Restart Manager (`RmGetList` returns
`ERROR_ACCESS_DENIED` for directories unelevated), and enumerating the system
handle table (`NtQuerySystemInformation` + `NtQueryObject`) — correct in
principle but it blocks on synchronous named pipes and hadn't finished after
five minutes.

## Fix applied

Killed the three PowerShell processes, deleted the stale staging dir (it
removed cleanly once the handle was gone, confirming it was the only blocker),
and reinstalled. `Installation succeeded for Package(name=css-lsp)`;
`packages\css-lsp\`, the `.bin` shim, `mason\bin\vscode-css-language-server.cmd`
and `mason-receipt.json` are all present, no staging leftover. All ten managed
executables resolve again — the 2026-08-09 §3 check, re-run.

## Relation to the `lua_ls` missing shim (2026-08-09 §3)

Same family — the link phase not completing — but **not** demonstrably the same
trigger, and the signatures differ: there the package directory and the real
`.exe` were present and only `mason\bin\*.cmd` was missing, whereas here the
package directory never existed at all. Both share the practical lesson already
recorded in that section: `:Mason` shows the package as installed either way,
and `vim.fn.executable()` over `servers`/`tools` is the check that catches it.

## Habit worth keeping

Don't leave a shell sitting in `mason\staging\<pkg>\`. Investigating a failed
Mason install by `cd`-ing into its staging directory is exactly what makes the
next attempt fail, which is a nicely self-sustaining trap.

## Upstream bug (not reported)

`mason-core/fs.lua` discards the return value of `uv.fs_rename` (`:146`),
`uv.fs_rmdir` (`:139`) and the `fs_rmdir` inside `rmrf` (`:99`). Any of these
failing turns a precise, actionable error into a misleading one several steps
later. Observed on `mason.nvim` `stable` (2a6940a, v2.3.1), pinned by the
`version = "^2"` added on 2026-08-09.

---

# File tree, undo overflow, terminal swap — 2026-09-16

Three unrelated changes plus one open experiment, all still in the working tree.
None is a startup change; each is recorded because the reasoning isn't
recoverable from the diff.

## 1. nvim-tree added — new `lua/ali/plugins/nvim-tree.lua`

`<leader>n` toggles, `<leader>N` reveals the current file. Plugin count 21 → 22
(`nvim-web-devicons` was already present as a telescope dependency).

**netrw is deliberately left intact.** `hijack_netrw` defaults to *true*, which
leaves netrw loaded but hands every directory window to nvim-tree — silently
breaking `<leader>pv` / `:Ex` from `remap.lua`. All three switches
(`disable_netrw = false`, `hijack_netrw = false`, `hijack_directories.enable =
false`) exist only to keep that mapping working, so "restoring the defaults"
here is a regression, not a cleanup. Accepted trade: `nvim .` still opens netrw.

**The `cmd` list covers all eight user commands**, not just the two the `keys`
entries use. This is the same mechanism as the 2026-07-10 `:TSUpdate` E492:
lazy.nvim only stubs the commands named in the spec, so anything omitted is
"Not an editor command" until the plugin happens to load for another reason.

**`update_focused_file.enable = true` with `update_root = false`.** The tree
follows the buffer you're editing, but opening a file outside the root must not
silently re-root the whole tree — that would leave `<leader>n` showing a
different project than the one telescope and harpoon are searching.

### Readability: dynamic width instead of a fixed 35

Same problem as the 2026-08-05 telescope/harpoon entry — deep Angular paths,
and the informative end of the line falling off the right edge — with a
different fix available, because unlike a picker the tree window can resize.
The tree buffer is `nowrap`, so an overflowing filename isn't truncated, it is
simply invisible.

- `view.width` 35 → `{ min = 35, max = 70, padding = 1 }`. The window grows to
  the longest visible line. `lines_excluded` defaults to `{ "root" }`, so the
  long absolute root path can't drag it to `max` on its own.
- `renderer.indent_width` 2 → 1 (minimum permitted). At depth 8 that is 8
  columns of filename bought back; the nesting cue is worth less than the name.
- `renderer.group_empty` (already on) collapses single-child `a/b/c` chains,
  which is the other large saving.

Considered and rejected:

- `renderer.full_name = true` — opens a 1-line float over any line wider than
  the window. Correct, but it only works for a left-docked tree at column 0 and
  bails out once the window is horizontally scrolled (`leftcol ~= 0`, see
  `renderer/components/full-name.lua`), and it is mostly redundant once the
  window grows on its own.
- `view.centralize_selection` — despite the name this is `zz` (vertical), not
  horizontal. It does nothing for this problem.
- A `CursorMoved` autocmd running `normal! zs`. Works, because
  `explorer/init.lua:571` puts the cursor on the *first character of the node
  name* rather than column 0 — but it fights `full_name` and re-scrolls on
  every render. `zs` / `ze` / `zh` / `zl` remain available by hand for the same
  effect.

## 2. E828 on deep paths — new `plugin/undofile.lua`, comment fixed in `set.lua`

**The old diagnosis in `set.lua` was wrong.** It blamed MAX_PATH (260) and
claimed the drive-root `undodir` ("C:/nvim-undo") solved it. The real limit is
NTFS's 255-char cap on a single *name component*, which Win32 long-path support
does not raise: `undofile()` encodes the source file's full path with `%` in
place of every separator, producing one enormous name inside `undodir`. A short
`undodir` buys headroom in the path, but the overflow is in the name — westcore's
deeper Angular components still produced a 259-char name and every write failed
with E828.

`plugin/undofile.lua` handles only the buffers that still overflow:

- Sets `vim.bo.undofile = false` for them — without this Neovim keeps retrying
  the over-long native name on every `:w`.
- Writes/reads by hand via `wundo`/`rundo` against
  `<16 hex of sha256(path)>%<last 64 chars of filename>`, so the file stays
  identifiable by eye. `silent!` on the read: a stale or mismatched undofile is
  not worth a prompt.
- The hash key normalizes `\` → `/` and lowercases on win32, so a file hashes
  the same however it was reached.
- Every other buffer keeps the native scheme, so undo history already on disk
  stays addressable.

It lives in `plugin/` rather than `lua/ali/` so it loads without a `require` in
`init.lua`, and uses a `UserUndofile` augroup with `clear = true`, matching
`UserLspConfig` / `UserTreesitter`.

## 3. WezTerm → Noctty — `lua/ali/plugins/harpoon.lua`

The `<F13>` / `<F14>` harpoon maps (and their `keys` stubs) are gone. They
existed because WezTerm was configured to translate Ctrl+Shift+N/P into those
F-keys, terminals having no unambiguous legacy encoding for
Ctrl+Shift+`<letter>`. Noctty speaks the kitty keyboard protocol, which Neovim
requests, so Ctrl+Shift+N arrives as `CSI 110;6u` and `<C-S-N>` / `<C-S-P>`
bind directly.

One catch now noted in the file: Noctty binds both chords itself by default, so
`%LOCALAPPDATA%\noctty\config.ghostty` has to unbind them or the terminal
swallows the keys before Neovim sees them.

## 4. Open experiment — `lua/ali/plugins/color.lua`

`vscBack` `#121212` → `#282c34` and a new `vscFront = "#ffffff"`, trying
Noctty's defaults. The old value is kept commented.

**Loose end:** `vscTabCurrent` is still `#121212` and its comment still reads
"active tab matches the editor" — which is now false. Either revert `vscBack` or
move `vscTabCurrent` to `#282c34`; as it stands the active tab is darker than
the editor, which was the one thing that line existed to prevent.

## Not re-measured

Startup was **not** re-measured for this entry. The eager set is unchanged —
nvim-tree is `cmd`+`keys` lazy, and `plugin/undofile.lua` is a few autocmd
registrations — so the 116.6 ms median from 2026-08-09 should still stand, but
that is reasoning, not a measurement.

## To verify locally

- `<leader>n` in a nested Angular folder: the tree widens past 35 up to 70
  columns and filenames stay on screen; `<leader>pv` and `:Ex` still give netrw.
- In a bare `nvim`, every command in the `cmd` list completes and runs —
  `:NvimTreeFindFile`, `:NvimTreeCollapse`, etc., not just the toggles.
- Open a file deep enough to have produced E828 before, `:w`, then `u` after a
  restart: undo history survives, and `C:/nvim-undo` holds a
  `<hash>%<name>` entry for it.
- `<C-S-N>` / `<C-S-P>` cycle the harpoon list in Noctty without the F-key maps.

## Correction to an earlier entry

The 2026-08-09 "Known gaps" bullet — "`OPTIMIZATIONS.md` remains untracked, so
these notes live outside git history" — is out of date: the file is now staged
for its first commit. The `.gitattributes` / LF→CRLF gap from 2026-07-06 is
still open.

---

# Plugin failures that never reach a log file — 2026-09-21

Started as "how do I read nvim's logs" after an nvim-tree timeout, and turned
into the more useful finding: **the failures worth reading are the ones nothing
writes down.** nvim-tree, gitsigns and conform all report through `vim.notify`,
which lands in `:messages` and nowhere else, so every one of them is gone when
the session ends. Two of them had been failing silently for weeks.

## What is actually on disk

For reference, since this wasn't obvious. `stdpath("log")` is
`%LOCALAPPDATA%\nvim-data`, and it holds only what each plugin opts into
writing:

| File | Written by | Useful? |
|---|---|---|
| `nvim.log` | Neovim core | rarely — TUI/pipe internals only |
| `lsp.log` | `vim.lsp` | yes, but every server's stderr is tagged `[ERROR]` |
| `mason.log` | mason.nvim | yes (see 2026-08-26 for its limits) |
| `conform.log` | conform.nvim | yes — but only at WARN and above |
| `telescope.log` | telescope | only on finder crashes |
| `nvim-tree.log` | nvim-tree | **did not exist** — opt-in, now enabled |

A trap worth knowing: the single `[ERROR]` line in `lsp.log` is clangd printing
its own `I[…]` startup banner. Neovim's RPC layer tags all server stderr as
ERROR regardless of the server's own level, so grepping `lsp.log` for ERROR is
mostly noise.

## 1. nvim-tree git integration disables itself — `lua/ali/plugins/nvim-tree.lua`

The notification is
`5 git jobs have timed out after git.timeout 400ms, disabling git integration.`
Reading `git/runner.lua` explains why it is worse than it sounds:

- The `timeouts` counter (`runner.lua:29`) is **module-global and never
  reset**. It is not five timeouts in one repo or one burst — it is five across
  the entire session, however far apart.
- At the fifth, `finalise()` calls `disable_git_integration()`. Git status
  icons are then dead for the rest of the session; nothing re-enables them
  short of restarting.
- 400 ms is unrealistic on Windows. A cold `git.exe` spawn under Defender
  real-time scanning can consume most of that before git reads the index.
  `git.timeout` is a **kill deadline, not a delay**, so raising it costs
  nothing when jobs are fast.

`timeout = 2000`. `disable_for_dirs` was considered and **not** added: the
culprit repo is still unidentified, and a blanket exclusion would hide the
thing worth measuring. Notably it is *not* westcore's `ClientApp` — that tree
is a TFS workspace with no `.git` anywhere above it, so `git rev-parse
--show-toplevel` returns `fatal: not a git repository` and nvim-tree never
starts a status job there at all.

One asymmetry found while reading the source, worth recording because it makes
the counter misleading: `git/utils.lua:28`'s toplevel probe uses
`vim.system():wait(timeout)`, which blocks and **does not** increment
`timeouts` or notify. Only the `GitRunner` status jobs count. So a directory
that is slow to probe degrades the tree without ever tripping the warning.

### The logger, now enabled

`log = { enable = true, truncate = true, types = { git = true, profile = true } }`
→ `nvim-tree.log`. This is the only way to get these failures onto disk;
`nvim.log` never sees them. The lines that matter are `job timed out <toplevel>
<path>` and `job fail rc <N> <toplevel> <path>` — the latter is git itself
exiting non-zero, i.e. a real git error rather than a slow one. `truncate`
holds the file to one session so it can't grow the way `lsp.log` has (4 MB and
never rotated).

`types.all` exists but is not used — `watcher` and `diagnostics` are described
upstream as verbose, and neither is the suspect here.

## 2. conform swallowed every formatter error — `lua/ali/plugins/conform.lua`

`format_buffer()`'s callback was `if err then return end`. Success notified
(`"Formatted"` / `"No changes"`), failure said **nothing at all**. Now
notifies at `ERROR`.

This is not a cosmetic fix, because `stop_after_first` does not rescue it.
`prettier = { "prettierd", "prettier", stop_after_first = true }` picks the
first formatter that is *installed and executable* — and conform does not fall
back to the next entry when the chosen one fails at **runtime**. So a runtime
failure in `prettierd` means `<leader>f` does nothing on every `javascript`,
`typescript`, `html`, `htmlangular`, `css`, `scss`, `json`, `yaml` and
`markdown` buffer, silently, until someone thinks to read `conform.log`.

Which is what happened. `conform.log` carries `prettierd` failures on
2026-06-23, 06-24, 06-27, 08-03 and 08-13 — seven within 90 seconds on the
last of those — and nothing since.

**It is already fixed, incidentally rather than deliberately.** Mason
reinstalled `prettierd` on 2026-09-21 08:52 (registry
`2026-09-21-future-potato`, part of `71dfbac`), and a daemon state file was
written at 09:23 the same morning, so it has served a real request since.
Verified by hand: `prettierd 0.29.0`, and `const x   =  {a:1,   b:2}` →
`const x = { a: 1, b: 2 };`.

**Root cause of the August failures**, from the stack in the log:

```
internal/modules/cjs/loader.js:818
Error: Cannot find module 'node:fs/promises'
```

That path shape dates it. Node >= 16 prints `node:internal/modules/cjs/loader`
— no `.js` suffix, `node:`-prefixed. This is Node 12-era, and the installed
Node is `v24.19.0`, which handles `node:fs/promises` without complaint. So an
old Node was resolving prettierd at the time. Because prettierd is a
**daemon**, one bad start keeps serving every subsequent request from the same
process — which is why the log shows the identical error seven times in 90
seconds rather than a one-off, and why it persisted across days. The reinstall
killed that daemon.

Note that `format_on_save` is disabled, deliberately so (2026-07-06 §4), so
this only ever affected `<leader>f`. Saves were unaffected.

## Correction to 2026-08-09 §3

That section's lesson — "`vim.fn.executable()` on each entry in
`servers`/`tools` is the check that actually catches it" — catches a *missing
shim*, and `prettierd` is the case it cannot catch. The 2026-08-09 verification
list records "all ten managed executables resolve: 7 servers +
`stylua`/`prettierd`/`black`", and that was true: `executable("prettierd")`
returned 1 throughout, while the binary it pointed at failed on every
invocation. An executable check proves a path resolves, not that the tool runs.
Actually invoking each formatter is the stronger check — and `conform.log` had
the answer the whole time.

## Not fixed

- The `rg` spawn failure in `telescope.log` (2026-09-16, `Failed to spawn
  process: command = "rg", pid = "Unknown system error -1"`). `rg` 15.1.0 is on
  `PATH` and works; treating one transient Windows spawn failure as a bug would
  be premature.
- Two stale `~/.prettierd/.prettierd@…` state files from 2026-06-24 and 06-27
  pointing at directories no longer in use. Harmless — prettierd keys them per
  project root.
- `fd` is not on `PATH`, which telescope's `<leader>pf` prefers. It has been
  falling back to its default finder without anyone minding, so recorded rather
  than acted on.
- `lsp.log` is 4 MB and never rotates. Safe to delete while nvim is closed.

## To verify locally

- Restart, open the tree in the repo that timed out, then
  `Select-String -Path "$env:LOCALAPPDATA\nvim-data\nvim-tree.log" -Pattern "timed out|job fail|toplevel"`.
  `profile` entries name the slow repo; `job fail rc` lines are git errors
  proper. If 2000 ms still isn't enough, *then* add `disable_for_dirs`.
- Break a formatter on purpose (rename the `prettierd` shim) and press
  `<leader>f` on a `.ts` buffer: an ERROR notification appears where previously
  nothing did.
- To capture `:messages` before it is lost:
  `:redir! > messages.txt | messages | redir END`.

## Not re-measured

Startup unchanged and not re-measured. Both edits are `opts` values on
already-lazy plugins; the eager set is still `lazy.nvim`, `nvim-treesitter`,
`vscode.nvim`. The logger adds one `io.open` per nvim-tree git job, which only
happens once the tree is open.

---

# Neovim 0.13 on Windows: nvim-tree freeze, netrw mouse — 2026-12-14

## 1. `<leader>n` froze nvim in any git repo with changes — `lua/ali/plugins/nvim-tree.lua`

> **Resolved 2026-12-22:** fixed upstream in nvim-tree `2b78110` (#3424,
> 2026-12-16), which `lazy-lock.json` already includes. The override described
> below is removed and the spec is back to plain `opts`. Don't pin nvim-tree
> to an older commit on Windows with Nvim 0.13, or the freeze returns.

Not the 2026-12-13 plugin bump: `git/` is unchanged between the old and new
pinned commits. The cause is Nvim 0.13 itself:

- `fnamemodify(p, ":h")` on Windows now **always returns forward slashes**
  (`C:\a\b` → `C:/a`), even with `--clean` and `noshellslash`.
- nvim-tree's git toplevel and node paths are still backslashed
  (`runner.lua:56` converts git's output to `\`).
- `git/utils.lua` `project_files_to_project_dirs` walks each changed file's
  directory upward `while modified ~= cwd and modified ~= "/"`. With mixed
  separators it never equals `cwd`, and on Windows it tops out at `C:/`, never
  `/` — an infinite loop, entirely in C calls, so nothing logs and `<C-c>`
  doesn't help.

How it was found, for next time: `nvim-tree.log` stopped right after
`git job success`; a `debug.sethook` count hook never fired (LuaJIT-compiled
loop), but a `"c"` (call) hook that rewrote the last C call to a file pinned it
to `git/utils.lua:138`.

Fix: a `config` function (setup + override, so it is not convertible to
`opts`; see 2026-08-09 §4) that replaces that one function with the same
logic, but heads converted back to `\` and the walk stopped when the parent
equals the current dir (drive root). Gated on Windows **and** on the 0.13
behavior actually being present; warns if the function disappears upstream.
Verified: tree opens in ~150–300 ms in this repo and westcore; folder nodes
still carry status (`lua` → ` M`, `plugin` → `??`).

**Remove it** once nvim-tree fixes this upstream (not reported yet). The
override shadows any upstream change to that function, so re-check after each
nvim-tree bump.

## 2. netrw: double-click opens — new `plugin/netrw.lua`

netrw's built-in mouse maps (`g:netrw_mousemaps`, on whenever `'mouse'`
contains `n`) open on a single click, map `<2-LeftMouse>` to `-` (so a
double-click on a folder enters it then immediately goes back up) and map
`<RightMouse>` to delete. Now `g:netrw_mousemaps = 0`, plus buffer-local
`<2-LeftMouse>` → netrw's `<CR>` and `<RightMouse>` → `<Nop>`. Trade-off: the
shift-click marking and middle-click maps go with it.

---

# Catch-up: changes since 2026-09-21 that weren't logged — 2026-12-15

Backfill for commits between the last two entries, plus the stale statements
they leave in earlier sections. Nothing here was re-measured.

## 1. Colorscheme: vscode.nvim → kanagawa.nvim — `lua/ali/plugins/color.lua`

`7f0545b` / `13e0812` / `d9f46df` (2026-11-30 – 12-01). kanagawa `wave`,
italics off, `ui.bg = "#1E1E1E"` (VS Code's dark background) with
`bg_gutter = "none"`, and `fujiWhite` / `oldWhite` toned down from beige to warm
white because the defaults read as orange against a neutral background.
vscode.nvim and gruvbox stay as commented blocks; neither is in
`lazy-lock.json` any more. Plugin count unchanged at 22.

Consequences for earlier entries:

- The eager set is now `lazy.nvim`, `nvim-treesitter`, **`kanagawa.nvim`** —
  every "eager set is … `vscode.nvim`" line above (2026-08-09, 2026-09-21) is
  out of date in name only.
- The 2026-09-16 §4 "open experiment" and its `vscTabCurrent` loose end are
  moot: that spec is commented out.

**Fixed in this entry:** `lua/ali/lazy_init.lua` still had
`install = { colorscheme = { "vscode" } }` (added 2026-08-09 §4). On a fresh
bootstrap lazy.nvim couldn't find it and fell back to `habamax`, so the install
window no longer showed the real colorscheme. Now `{ "kanagawa" }`.

## 2. Neovim 0.13 adaptation — `6776e61`, `9b7b4bf` (2026-12-14)

- **Minimum version is now 0.12**, not 0.11: the 2026-12-13 plugin bump moved
  gitsigns.nvim to a commit that requires Neovim >= 0.12.0. README updated.
- **`Q` is no longer disabled** in `remap.lua` (left commented). In 0.13 it
  toggles a multicursor (`:help multicursor`), so `<nop>` would hide a real
  feature rather than ex mode.
- **`stdpath("log")` moved** to `%LOCALAPPDATA%\nvim-data\logs` in 0.13. The
  2026-09-21 table ("`stdpath("log")` is `%LOCALAPPDATA%\nvim-data`") and its
  `Select-String` verify command describe 0.12; the file now lives at
  `$env:LOCALAPPDATA\nvim-data\logs\nvim-tree.log`. The `nvim-tree.lua`
  comment was updated; this file wasn't.

## 3. Wrap on by default, wider side scroll — `lua/ali/set.lua`

- `0a9a0ff` (2026-12-15): `wrap = true` (was `false`), with `linebreak` (break
  at word boundaries), `breakindent` (continuation keeps the line's indent)
  and `showbreak = "↪ "`. `<leader>tW` still toggles it.
- `fd9bebb` (2026-10-08): `sidescrolloff` 8 → 32. Only takes effect in `nowrap`
  windows now that wrap is on by default.

## 4. Line endings: always LF — new `.gitattributes`

Closes the LF→CRLF gap carried as "known, skipped" since 2026-07-06. The repo
itself was already all LF; the CRLF came from Git for Windows' system-wide
`core.autocrlf=true`, which checked 9 of the 26 files out as CRLF and printed
the warnings on every commit. `* text=auto eol=lf` overrides that per repo, so
both the index and the working tree are LF on every machine. The 9 files were
re-checked out; `git ls-files --eol` now reports `i/lf w/lf` for all 26.

---

# Scrolling with wrap on — 2026-12-16

Follow-up to wrap becoming the default (2026-12-15 §3) — `lua/ali/set.lua`.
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

## 3. Reviewed and left alone by choice

Not oversights, so don't raise them again:

- **`"v"` mappings also fire in Select mode**, i.e. while a snippet placeholder
  is highlighted: typing `J` there moves the line instead of replacing the
  text. Affects `J`/`K`, `<leader>y`, `<leader>d`, `<leader>f`, `<leader>hr`
  and `<leader>hs`. If it ever gets annoying, `"x"` (Visual only) fixes it and
  still moves selected lines.
- **`C:/nvim-undo` is readable by other accounts on the PC**, because it
  inherits the permissions of `C:\`. Accepted.
- **`fugitive.lua` lists only 8 of fugitive's commands in `cmd`.** The list only
  matters before fugitive loads; after `<leader>gs` or `:Git`, all of them work.
  If one like `:Gvsplit` is "Not an editor command", do that first or add it.

## 4. Upstream, for later

lazydev.nvim calls `vim.uri_from_bufnr` and `vim.uri_to_fname`, both removed in
Neovim 0.15. Update it before upgrading.

## Corrections to earlier entries

- 2026-09-16 §1 says nvim-tree's `cmd` list "covers all eight user commands".
  The plugin defines 12; all are listed now.
- 2026-08-09 "Deliberately out of scope" lists the missing `.stylua.toml` and
  the tab/space split. Both are closed by §2 above.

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
- Deleted the pre-0.13 `nvim-data\lsp.log` (9 MB); the live one is in `logs\`.
