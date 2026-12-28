# Neovim config

| Command | Config folder | Used for |
| --- | --- | --- |
| `vcp` | `nvim/` | C++ programming |
| `v` | `nvim-cp/` | Programming competitions |

`mac/include/` holds a Mac version of `bits/stdc++.h`, which Apple's compiler does not include.

## Mac setup

You need an admin account on the Mac. Do the steps in order.

### 1. Install Apple's C++ compiler

Open Terminal, run this, click Install and wait for it to finish:

```bash
xcode-select --install
```

Check it. It should say "Apple clang":

```bash
g++ --version
```

### 2. Install Homebrew

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

Run the "Next steps" commands it prints at the end, or `brew` will not be found.

### 3. Install the tools

```bash
brew install neovim gh ripgrep fd node cmake tree-sitter-cli
brew install --cask ghostty font-jetbrains-mono-nerd-font
nvim --version
```

WSL uses Neovim 0.13.0. An older version could break plugins.

**Switch to the Ghostty app for the remaining steps.**

### 4. Download the configs

If `~/.config/nvim` already exists on the Mac, rename it first.

```bash
gh auth login
gh repo clone bbods16/nvim-config ~/nvim-config
mkdir -p ~/.config
cp -R ~/nvim-config/nvim ~/nvim-config/nvim-cp ~/.config/
```

### 5. Add the aliases and header path

Run this once:

```bash
cat >> ~/.zshrc <<'EOF'
alias vcp="nvim"
alias v="NVIM_APPNAME=nvim-cp nvim"
export CPLUS_INCLUDE_PATH="$HOME/nvim-config/mac/include"
EOF
source ~/.zshrc
```

### 6. Install the plugins

1. Run `vcp` and let the plugins finish installing.
2. Inside Neovim, run `:MasonInstallAll`.
3. Quit when it is done.

### 7. Set up clangd for `v`

```bash
mkdir -p ~/.local/share/nvim-cp/clangd/bin
ln -s ~/.local/share/nvim/mason/bin/clangd ~/.local/share/nvim-cp/clangd/bin/clangd
```

Run `v` once so its plugins install.

### 8. Test it

Run `vcp test.cpp`, type this, then press **F5** (probably **fn+F5** on a Mac keyboard):

```cpp
#include <bits/stdc++.h>
using namespace std;
int main() {
    vector<int> v{3, 1, 2};
    sort(v.begin(), v.end());
    for (int x : v) cout << x << ' ';
}
```

It should print `1 2 3`. Then try the debugger with `Space d r`. macOS may ask for your password the first time.

## Mac differences

- `__gcd` and `pb_ds` do not compile. Use `std::gcd` instead of `__gcd`.
- The precompiled header in `v` gives no speedup, but does no harm.
- The AI plugin needs Ollama installed separately.

## Updating

After changing a config in WSL:

```bash
cd ~/nvim-config && cp -r ~/.config/nvim ~/.config/nvim-cp . && git add . && git commit -m "update" && git push
```

Then on the Mac:

```bash
cd ~/nvim-config && git pull && cp -R nvim nvim-cp ~/.config/
```
