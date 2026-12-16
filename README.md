# nvim-config

Personal Neovim config. Neovim **0.12+** required (gitsigns.nvim's floor; the
config itself uses `vim.lsp.config` / `vim.lsp.enable` from 0.11); developed
against 0.13.x to work cross-platform on Windows / Linux / macOS.

Plugin management is [lazy.nvim](https://github.com/folke/lazy.nvim), which
bootstraps itself on first launch — plugin versions come from `lazy-lock.json`.
LSP servers and formatters are installed by Mason and declared in
`lua/ali/plugins/lsp.lua`, so a new machine needs almost nothing done by hand.

## Setting up on a new machine

### 1. Prerequisites

Mason downloads each package using the toolchain that package is published
for, so these must be on `PATH` before first launch:

| Needed | For |
|---|---|
| **node + npm** | typescript-language-server, angular-language-server, html-lsp, css-lsp, pyright, prettierd |
| **Python 3 + pip** | black (Debian/Ubuntu: also `python3-venv`) |
| **Go toolchain** | gopls (also provides `gofmt`, which Mason does not install) |
| **cargo** (optional) | rust_analyzer — only installed and enabled when `cargo` is on `PATH` |
| *nothing* | clangd, lua-language-server, stylua — prebuilt binaries |

Mason doesn't install these, so get them from your package manager:

| Needed | For |
|---|---|
| **git** | lazy.nvim, fugitive, gitsigns |
| **tree-sitter-cli** >= 0.26.1 (not the npm package), a **C compiler**, `curl`, `tar` | building the treesitter parsers; without the CLI none of them install |
| **ripgrep** (`rg`) | telescope's `live_grep` / `grep_string`, which are dead without it |
| **wl-clipboard** (Wayland) or **xclip** (X11), Linux only | the system clipboard: `<leader>y`, `<leader>cf`, `<leader>cF` |
| **clangd**, Linux on ARM only | Mason has no build for that platform: it reports `failed to install clangd`, and the config uses the one on `PATH` instead |

Run `:checkhealth mason nvim-treesitter` after launching — it reports most of
what is missing.

### 2. First launch

Start `nvim`, let lazy.nvim install the plugins, then **open any file**. That
fires `BufReadPre`, which loads the Mason chain and installs everything
declared in `lua/ali/plugins/lsp.lua`:

- `servers` — lua_ls, ts_ls, angularls, html, cssls, clangd, gopls, pyright,
  plus rust_analyzer where `cargo` exists
  (via `mason-lspconfig`'s `ensure_installed`)
- `tools` — stylua, black, prettierd
  (via `mason-tool-installer`, driven from `config()`)

Watch progress with `:Mason`. Nothing here needs `:MasonInstall` — see
[Managing servers and tools](#managing-servers-and-tools) for adding or
removing things later.

### 3. Verify

| Command | Expect |
|---|---|
| `:checkhealth` | no missing prerequisites |
| `:Mason` | the 8 servers (9 with `cargo`) + 3 tools installed |
| `:checkhealth vim.lsp` (in a `.ts` file) | `ts_ls` attached (`:LspInfo` is an alias) |
| `:ConformInfo` | formatter for the current filetype found |
| `<leader>f` | "Formatted" / "No changes (already formatted)" — a broken formatter shows "Format failed: …" |

## Managing servers and tools

Everything Mason installs is declared in two lists at the top of
`lua/ali/plugins/lsp.lua`. **Always edit the lists — don't use
`:MasonInstall`.** An ad-hoc install lives on one machine only and silently
goes missing on the next one.

| List | Contains | Installed by |
|---|---|---|
| `servers` | language servers, by **lspconfig** name (`lua_ls`, `ts_ls`, …) | `mason-lspconfig`'s `ensure_installed` |
| `tools` | everything else — formatters, linters (`stylua`, `black`, …) | `mason-tool-installer` |

### Why two lists (i.e. why mason-tool-installer exists)

`mason-lspconfig`'s `ensure_installed` accepts **only lspconfig server
names**. Formatters aren't language servers, so they had nowhere to be
declared and were installed by hand — meaning they existed on one machine and
nowhere else. `mason-tool-installer` is purely the equivalent list for non-LSP
packages; no other feature of it is used.

Two real bugs prompted adding it:

- `stylua` was installed but declared nowhere, so it worked here and would
  have vanished on a new machine.
- `black` and `prettierd` were referenced in `conform.lua` but never installed
  at all, so `<leader>f` silently did nothing in `json` / `yaml` / `markdown`.
  (js/ts/html/css still worked, falling back to the language servers.)

### Adding

Add the name to the appropriate list and restart. Use the **Mason package
name** in `tools` (`prettierd`, not `prettier`) and the **lspconfig name** in
`servers` (`ts_ls`, not `typescript-language-server`) — mason-lspconfig
translates the latter. Formatters also need an entry in `formatters_by_ft` in
`lua/ali/plugins/conform.lua` to actually be used.

### Removing — e.g. dropping `black`

Two steps. The lists only ever install; removing a name never uninstalls
anything:

```lua
-- lua/ali/plugins/lsp.lua — drop the line
local tools = {
	"stylua",
	"prettierd",
}
```

```vim
:MasonUninstall black
```

Then optionally drop `python = { "black" }` from `formatters_by_ft` in
`lua/ali/plugins/conform.lua`. If you leave it, `<leader>f` on Python
formats nothing: pyright has no formatter to fall back to.

> **Don't use `:MasonToolsClean` for this.** It uninstalls everything absent
> from `mason-tool-installer`'s `ensure_installed`, which includes all the
> language servers — those live in the separate `servers` list, which it knows
> nothing about.

## Notes

- **Tested platforms.** Developed on Windows and macOS. On Linux, a clean install
  was tested once, in a Debian 13 ARM container (2026-12-16, Neovim 0.13.0);
  x86-64 Linux has not been tried.
- **`black` after a Homebrew Python upgrade.** Mason builds it in a venv tied to
  one Python minor version. When Homebrew removes that version, `<leader>f`
  fails with `ENOENT` while `:Mason` still lists black as installed. Fix:
  `:MasonUninstall black`, then `:MasonInstall black`.
- **Mason has no lockfile.** `lazy-lock.json` pins plugins, but Mason packages
  install at latest — versions will differ between machines. Pin individual
  ones with `{ "black", version = "26.5.1" }` in the `tools` list if that
  matters.
- **Legacy Angular projects.** `angularls` is gated on the project's own
  TypeScript being >= 5.0 and warns (once) when it skips.
- **Node version.** Every Node-based server and `prettierd` runs on the `node`
  that is on `PATH`, so keep that one current. typescript-language-server 6.1.0
  asks for Node >= 22.22.2.
- **Picker layout.** Telescope opens full-screen and both telescope and harpoon
  shorten long paths by dropping whole leading directories rather than
  abbreviating them (`…/app/feature/file.ts`). Rationale and the tuning knobs
  are in `lua/ali/plugins/telescope.lua` / `harpoon.lua`.
- **Harpoon cycling needs the kitty keyboard protocol.** `<C-S-N>` / `<C-S-P>`
  have no legacy terminal encoding, so they only reach Neovim in a terminal
  that speaks the protocol — and doesn't bind the chords itself (Noctty does by
  default; unbind them in `%LOCALAPPDATA%\noctty\config.ghostty`).
- **File tree vs. netrw.** nvim-tree is on `<leader>n` / `<leader>N`, but netrw
  is deliberately left as the directory handler: `nvim .`, `:Ex` and
  `<leader>pv` still open netrw. In netrw, double-click opens an entry and
  right-click does nothing (`plugin/netrw.lua`) — netrw's own mouse maps would
  otherwise delete on right-click.
- **Neovim 0.13 on Windows.** 0.13 returns forward slashes from
  `fnamemodify(p, ":h")`, which made `<leader>n` hang in any git repo with
  changes. `lua/ali/plugins/nvim-tree.lua` patches nvim-tree for this (only when
  that behavior is detected) and warns if the patched function disappears
  upstream. `Q` is no longer disabled: in 0.13 it toggles a multicursor
  (`:help multicursor`).
- **Undo history on Windows** lives in `C:/nvim-undo`, not under
  `stdpath("data")`, for name-length headroom. Files whose undofile name would
  still exceed NTFS's 255-char limit get a hashed name instead
  (`plugin/undofile.lua`) rather than failing with E828.
- `OPTIMIZATIONS.md` is a dated log of config reviews and their rationale —
  useful history, not setup instructions.
