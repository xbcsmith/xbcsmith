# Mac OS X Dev Machine

## Firefox

<https://www.mozilla.org/en-US/firefox/new>

## Xcode

App Store

## Keka

<https://www.keka.io/en>

## Rancher Desktop

<https://rancherdesktop.io/>

To use x86_64 images on Apple Silicon (M1-M4) export the following:

```bash
export DOCKER_DEFAULT_PLATFORM=linux/amd64
```

## Insync

<https://www.insynchq.com/downloads>

## Iterm2

<https://www.iterm2.com/downloads.html>

<https://www.iterm2.com/documentation-status-bar.html>

## Fonts

```bash
defaults -currentHost write -globalDomain AppleFontSmoothing -int 3
```

## Brew

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/master/install.sh)"
echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> /Users/${USER}/.zprofile
eval "$(/opt/homebrew/bin/brew shellenv)"
```

## Bash 5

```bash
brew install bash bash-completion
which -a bash
/opt/homebrew/bin/bash --version
sudo vim /etc/shells
chsh -s /opt/homebrew/bin/bash
```

Add the following to `~/.bashrc`

```bash
export PATH="/opt/homebrew/bin:$PATH"
[[ -r "/opt/homebrew/etc/profile.d/bash_completion.sh" ]] && . "/opt/homebrew/etc/profile.d/bash_completion.sh"
```

## Core Utils

```bash
brew install coreutils findutils gnu-tar gnu-sed gawk gnutls gnu-indent gnu-getopt grep gnutls
```

```bash
PATHS=$(brew info coreutils findutils gnu-tar gnu-sed gawk gnutls gnu-indent | grep PATH=)
for path in $PATHS;do
    echo "export $path";
done
```

Add output to bashrc

```bash
# GNU Paths
export PATH="/opt/homebrew/opt/coreutils/libexec/gnubin:$PATH"
export PATH="/opt/homebrew/opt/findutils/libexec/gnubin:$PATH"
export PATH="/opt/homebrew/opt/gnu-tar/libexec/gnubin:$PATH"
export PATH="/opt/homebrew/opt/gnu-sed/libexec/gnubin:$PATH"
export PATH="/opt/homebrew/opt/gnu-indent/libexec/gnubin:$PATH"
```

## Cloud

```bash
brew install kubectl kind minikube
```

```bash
brew tap argoproj/tap
brew install argoproj/tap/argocd
brew install argoproj/tap/argo
```

## Vim

**brings** in a lot of things

```bash
brew install vim
```

<https://github.com/macvim-dev/macvim/releases>

## Git

```bash
brew install git
```

## Git Config

```bash
git config --global user.name "John Doe"
git config --global user.email johndoe@example.com
git config --global core.editor vim
git config --global pull.rebase true
```

## Git Aliases

```bash
git config --global alias.st status
git config --global alias.last "log -1 HEAD"
git config --global alias.br "branch -r"
git config --global alias.co checkout
git config --global alias.ci commit
git config --global alias.unstage "reset HEAD --"
git config --global alias.b branch
git config --global alias.t "tag --list -n"
git config --global alias.cb "checkout -b"
git config --global alias.can "commit --amend --no-edit"
git config --global alias.lt "describe --tags"
git config --global alias.pl "pull --rebase --autostash"
```

## GnuPG and GPG Keychain

Post-quantum keys need GnuPG 2.5 or newer (Kyber support, libgcrypt 1.11+).
Check what brew ships:

```bash
brew install gnupg pinentry-mac
gpg --version | head -1
gpg --version | grep -i -A1 "Pubkey"
```

If `gpg --version` is older than 2.5 or Kyber is not listed under `Pubkey:`,
build GnuPG 2.5 from <https://gnupg.org/download> or use a brew tap that
provides it before continuing.

GPG Keychain (GUI) is part of GPG Suite. GPG Suite bundles its own GnuPG, so
install it only if you want the GUI and remember it puts its `gpg` in
`/usr/local/MacGPG2/bin`. Keep Homebrew's `gpg` first in your `PATH`.

<https://gpgtools.org>

Add the following to `~/.bashrc`

```bash
# GnuPG
export GPG_TTY=$(tty)
export PATH="/opt/homebrew/bin:$PATH"
```

### gpg-agent

```bash
mkdir -p ~/.gnupg
chmod 700 ~/.gnupg

cat > ~/.gnupg/gpg-agent.conf <<EOF
pinentry-program /opt/homebrew/bin/pinentry-mac
default-cache-ttl 600
max-cache-ttl 7200
enable-ssh-support
EOF

cat > ~/.gnupg/gpg.conf <<EOF
use-agent
keyid-format 0xlong
with-fingerprint
EOF

gpgconf --kill gpg-agent
gpgconf --launch gpg-agent
```

### Generate a PQC key

Certify and sign with ed25519 and encrypt with a hybrid Kyber768 + X25519
subkey. GnuPG has no post-quantum signature algorithm yet, so only the
encryption subkey is post-quantum.

```bash
GPG_NAME="John Doe <johndoe@example.com>"

gpg --quick-generate-key "${GPG_NAME}" ed25519 cert 2y
FPR=$(gpg --list-keys --with-colons "johndoe@example.com" | awk -F: '/^fpr:/ {print $10; exit}')

gpg --quick-add-key "${FPR}" ed25519 sign 2y
gpg --quick-add-key "${FPR}" ky768_cv25519 encr 2y

gpg --list-secret-keys --keyid-format 0xlong
```

Back up the key and a revocation certificate somewhere safe:

```bash
gpg --armor --export-secret-keys "${FPR}" > ~/gpg-secret-backup.asc
gpg --output ~/gpg-revoke.asc --gen-revoke "${FPR}"
```

### Git signing

```bash
SIGNKEY=$(gpg --list-secret-keys --with-colons "${FPR}" | awk -F: '/^ssb:/ && $12 ~ /s/ {getline; print $10; exit}')

git config --global user.signingkey "${SIGNKEY}!"
git config --global commit.gpgsign true
git config --global tag.gpgsign true
git config --global gpg.program "$(which gpg)"
```

Add the public key to GitHub and test signing:

```bash
gpg --armor --export "${FPR}" | pbcopy
echo test | gpg --clearsign
git commit --allow-empty -m "test: signed commit"
git log --show-signature -1
```

## Python

Python is managed with **uv** (replaces virtualenv, virtualenvwrapper, pyenv and
global `pip3 install`). Brew's `python` is usually already installed as a
dependency of other formulae, so leave it alone and do not `pip install` into
it.

```bash
brew install uv
uv --version
```

Add the following to `~/.bashrc`

```bash
# uv tools
export PATH="$HOME/.local/bin:$PATH"
eval "$(uv generate-shell-completion bash)"
eval "$(uvx --generate-shell-completion bash)"
```

### Python versions

```bash
uv python install 3.13
uv python list --only-installed
uv python pin 3.13
```

### CLI tools (system wide)

Installed into isolated environments with their executables in `~/.local/bin`.

```bash
uv tool update-shell
uv tool install ruff
uv tool install pre-commit
uv tool install yamllint
uv tool install reuse
uv tool install pytest
uv tool list
uv tool upgrade --all
```

Run a tool once without installing it:

```bash
uvx ruff --version
uvx --from httpie http --version
```

### Projects and virtual environments

```bash
uv init myproject
cd myproject
uv add requests rfc3987 PyYAML jsonschema Jinja2 docker
uv add --dev pytest pdbpp pillow
uv sync
uv run pytest
```

Scratch virtualenv (the replacement for `mkvirtualenv foo`):

```bash
uv venv ~/.venvs/foo --python 3.13
source ~/.venvs/foo/bin/activate
uv pip install --upgrade PyYAML jsonschema Jinja2
deactivate
```

`workon` replacement. Add the following to `~/.bashrc`

```bash
# uv "workon" / "mkvirtualenv"
export UV_VENV_DIR="$HOME/.venvs"
workon() { source "$UV_VENV_DIR/${1:-foo}/bin/activate"; }
mkvenv() { uv venv "$UV_VENV_DIR/${1:-foo}" --python "${2:-3.13}"; }
_workon() { COMPREPLY=( $(compgen -W "$(ls "$UV_VENV_DIR" 2>/dev/null)" -- "${COMP_WORDS[1]}") ); }
complete -F _workon workon
```

Then the usual workflow is the same as before:

```bash
mkvenv foo
workon foo
uv pip install -r requirements.txt
deactivate
```

Run a single-file script with inline dependencies:

```bash
uv init --script hello.py --python 3.13
uv add --script hello.py requests
uv run hello.py
```

### ruff

Installed above with `uv tool install ruff`, and used by Zed through `PATH`.

```bash
eval "$(ruff generate-shell-completion bash)"
ruff check --fix .
ruff format .
```

Add the completion line to `~/.bashrc` as well.

## Rust

Installed with `rustup` (no brew). Edition 2024 requires Rust 1.85 or newer; the
`stable` toolchain satisfies this.

```bash
xcode-select --install
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --default-toolchain stable --profile default
. "$HOME/.cargo/env"
rustc --version
cargo --version
```

Add the following to `~/.bashrc`

```bash
# Rust PATH
. "$HOME/.cargo/env"
```

Components and tools:

```bash
rustup component add rustfmt clippy rust-src rust-analyzer
rustup update
cargo install cargo-edit cargo-watch cargo-audit cargo-deny cargo-nextest
```

Create a project on the 2024 edition and verify:

```bash
cargo new --edition 2024 hello2024
cd hello2024
grep edition Cargo.toml
cargo run
```

To migrate an existing 2021 crate to 2024:

```bash
cargo fix --edition
sed -i 's/^edition = "2021"/edition = "2024"/' Cargo.toml
cargo build
```

## Go

```bash
brew install go
```

```bash
brew install golangci-lint
brew upgrade golangci-lint

go install golang.org/x/tools/...@latest
go install golang.org/x/tools/cmd/goimports@latest
go install github.com/fzipp/gocyclo/cmd/gocyclo@latest
go install github.com/uudashr/gocognit/cmd/gocognit@latest
go install github.com/go-critic/go-critic/cmd/gocritic@latest
go install github.com/wadey/gocovmerge@latest
go install github.com/axw/gocov/gocov@latest
go install github.com/AlekSi/gocov-xml@latest
go install github.com/tebeka/go2xunit@latest
go install github.com/josephspurrier/goversioninfo/cmd/goversioninfo@latest
go install google.golang.org/protobuf/cmd/protoc-gen-go@latest
```

## Node

```bash
brew install node
```

add to bashrc

```bash
# Node PATH
export PATH="$PATH:/Users/$USER/node_modules/.bin"
```

## Lint

```bash
npm install markdownlint-cli
npm install remark-cli remark-preset-lint-recommended
npm install prettier
npm install @commitlint/cli @commitlint/config-conventional
echo "module.exports = {extends: ['@commitlint/config-conventional']}" > ~/commitlint.config.js
```

## AI tools

Requires Node (above). The agent CLIs are installed without brew; the local
model runtimes (Ollama, llama.cpp) use brew.

```bash
# Claude Code
curl -fsSL https://claude.ai/install.sh | bash

# Antigravity CLI (agy)
curl -fsSL https://antigravity.google/cli/install.sh | bash

# OpenAI Codex CLI
mkdir -p ~/.npm-global
npm config set prefix ~/.npm-global
npm install @openai/codex

# GitHub Copilot CLI
npm install @github/copilot
```

Add the following to `~/.bashrc`

```bash
# AI tools PATH
export PATH="$HOME/.local/bin:$HOME/.npm-global/bin:$PATH"
```

Verify and log in:

```bash
claude --version && claude
agy --version
codex --version && codex login
copilot --version && copilot login
```

### Local models

Ollama:

```bash
brew install ollama
brew services start ollama
ollama --version
ollama pull llama3.2
ollama run llama3.2 "hello"
ollama list
curl http://localhost:11434/api/tags
```

llama.cpp (Metal is enabled by default on Apple Silicon):

```bash
brew install llama.cpp
llama-server --version
```

Download a GGUF model from Hugging Face and run it. Models are cached in
`~/Library/Caches/llama.cpp`.

```bash
llama-cli -hf ggml-org/gemma-3-1b-it-GGUF -p "hello"
llama-server -hf ggml-org/gemma-3-1b-it-GGUF --port 8080
curl http://localhost:8080/v1/models
```

Update both:

```bash
brew upgrade ollama llama.cpp
brew services restart ollama
```

## Zed Preview

Installed without brew. The install script puts `Zed Preview.app` in
`~/Applications`. Or download the dmg manually from
<https://zed.dev/download/preview>.

```bash
curl -f https://zed.dev/install.sh | ZED_CHANNEL=preview sh
```

Add the following to `~/.bashrc`

```bash
# Zed Preview CLI
alias zed="$HOME/Applications/Zed Preview.app/Contents/MacOS/cli"
```

Configure by editing `~/.config/zed/settings.json` (or `cmd+,`). The formatter
for shell scripts needs `shfmt`, and Python uses `ruff` from the Python section:

```bash
brew install shfmt
```

```bash
mkdir -p ~/.config/zed
cat > ~/.config/zed/settings.json <<'EOF'
{
  "autosave": { "after_delay": { "milliseconds": 300 } },
  "project_panel": { "dock": "left" },
  "outline_panel": { "dock": "left" },
  "collaboration_panel": { "dock": "left" },
  "git_panel": { "dock": "left" },
  "agent": {
    "threads_sidebar": { "position": "right" },
    "default_profile": "write",
    "dock": "right",
    "tool_permissions": {
      "tools": { "terminal": { "default": "allow" } }
    }
  },
  "agent_servers": {
    "antigravity-acp": { "type": "registry" },
    "claude-acp": { "type": "registry" },
    "github-copilot-cli": { "type": "registry" },
    "codex-acp": { "type": "registry" }
  },
  "auto_update": false,
  "edit_predictions": {
    "copilot": { "enable_next_edit_suggestions": true },
    "provider": "copilot",
    "mode": "subtle"
  },
  "base_keymap": "Atom",
  "buffer_font_family": ".ZedMono",
  "preview_tabs": { "enable_preview_from_file_finder": false },
  "tabs": { "file_icons": false, "git_status": false },
  "title_bar": { "show_branch_status_icon": true, "show_menus": true },
  "telemetry": { "diagnostics": false, "metrics": false },
  "vim_mode": true,
  "vim": { "use_system_clipboard": "always" },
  "confirm_quit": true,
  "format_on_save": "on",
  "formatter": "prettier",
  "prettier": {
    "allowed": true,
    "tabWidth": 2,
    "bracketSpacing": true,
    "semi": false,
    "jsxSingleQuote": true,
    "singleQuote": true
  },
  "ui_font_size": 16,
  "buffer_font_size": 14.0,
  "theme": { "mode": "system", "light": "One Light", "dark": "One Dark" },
  "languages": {
    "Rust": { "formatter": "language_server", "format_on_save": "on" },
    "Python": { "language_servers": ["ruff"], "format_on_save": "on" },
    "JSON": { "format_on_save": "on" },
    "JSONC": { "format_on_save": "on" },
    "Markdown": { "format_on_save": "on" },
    "Shell Script": {
      "formatter": {
        "external": {
          "command": "shfmt",
          "arguments": ["--stdin-filepath", "{buffer_path}"]
        }
      },
      "format_on_save": "on"
    }
  },
  "lsp": {
    "ruff": {
      "initialization_options": {
        "settings": {
          "lineLength": 88,
          "lint": { "select": ["E", "F", "W", "B", "I", "RUF"] }
        }
      }
    }
  }
}
EOF
```

The `agent_servers` entries are registry agents. Pick each agent's model and
mode in the agent panel after logging in with the CLIs from the AI tools
section. Do not put API keys in `settings.json`; it is easy to commit or share
by accident.

## Misc

```bash
brew install --cask macdown vscodium

brew install tree xz yamllint wget

brew install pwgen kcat jq gnutls

brew install --cask tigervnc-viewer

brew install gimp inkscape

```

# Ext4

Create a file called `ext4fuse.rb` and add this code:

```ruby
class MacFuseRequirement < Requirement
  fatal true

  satisfy(build_env: false) { self.class.binary_mac_fuse_installed? }

  def self.binary_mac_fuse_installed?
    File.exist?("/usr/local/include/fuse/fuse.h") &&
      !File.symlink?("/usr/local/include/fuse")
  end

  env do
    ENV.append_path "PKG_CONFIG_PATH", HOMEBREW_LIBRARY/"Homebrew/os/mac/pkgconfig/fuse"

    unless HOMEBREW_PREFIX.to_s == "/usr/local"
      ENV.append_path "HOMEBREW_LIBRARY_PATHS", "/usr/local/lib"
      ENV.append_path "HOMEBREW_INCLUDE_PATHS", "/usr/local/include/fuse"
    end
  end

  def message
    "macFUSE is required. Please run `brew install --cask macfuse` first."
  end
end

class Ext4fuse < Formula
  desc "Read-only implementation of ext4 for FUSE"
  homepage "https://github.com/gerard/ext4fuse"
  url "https://github.com/gerard/ext4fuse/archive/v0.1.3.tar.gz"
  sha256 "550f1e152c4de7d4ea517ee1c708f57bfebb0856281c508511419db45aa3ca9f"
  license "GPL-2.0"
  head "https://github.com/gerard/ext4fuse.git"

  bottle do
    sha256 cellar: :any, catalina:    "446dde5e84b058966ead0cde5e38e9411f465732527f6decfa1c0dcdbd4abbef"
    sha256 cellar: :any, mojave:      "88c4918bf5218f99295e539fe4499152edb3b60b6659e44ddd68b22359f512ae"
    sha256 cellar: :any, high_sierra: "fc69c8993afd0ffc16a73c9c036ca8f83c77ac2a19b3237f76f9ccee8b30bbc9"
    sha256 cellar: :any, sierra:      "fe8bbe7cd5362f00ff06ef750926bf349d60563c20b0ecf212778631c8912ba2"
    sha256 cellar: :any, el_capitan:  "291047c821b7b205d85be853fb005510c6ab01bd4c2a2193c192299b6f049d35"
    sha256 cellar: :any, yosemite:    "b11f564b7e7c08af0b0a3e9854973d39809bf2d8a56014f4882772b2f7307ac1"
  end

  depends_on "pkg-config" => :build

  on_macos do
    depends_on MacFuseRequirement => :build
  end

  on_linux do
    depends_on "libfuse"
  end

  def install
    system "make"
    bin.install "ext4fuse"
  end
end
```

```bash
brew install --cask macfuse
brew install --formula --build-from-source ./ext4fuse.rb
```

```bash
mkdir ~/tmp
```

After installing the Ext4 support software, you now need to determine the hard
drive you want to mount. To do this, run the following command:

```bash
diskutil list
```

Save the partition ID (will look like /dev/disk3s1). Then, run the following
command to mount the hard drive:

```bash
sudo ext4fuse /dev/disk3s1 ~/tmp/ext4_support_PARTITION -o allow_other
```

ext4_support above can be any name you choose. Now, navigate to the `tmp`
directory in the Finder and you will see the contents of the partition listed.
If your drive has multiple partitions, you can mount them using the same steps
as above. Just make sure to use different directory names to mount them.
