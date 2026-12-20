# Fedora 45 Development Machine

## Enable SSH access

```bash
rpm -qa | grep openssh-server
```

If openssh is not installed:

```bash
sudo dnf install openssh-server
```

```bash
sudo systemctl enable sshd
sudo systemctl start sshd
sudo systemctl status sshd
sudo ss -lt
```

## Back to VIM

```bash
sudo dnf install vim-default-editor --allowerasing
```

```bash
echo "export EDITOR=$(which vim)" >> ~/.bashrc
```

## Headless

```bash
sudo systemctl get-default
sudo systemctl set-default multi-user.target
```

## Updates

```bash
sudo dnf upgrade --refresh
```

## Install basics

```bash
sudo dnf install -y \
    rpm-build \
    python3-rpm \
    redhat-rpm-config \
    rpmdevtools \
    fakeroot \
    gcc \
    gcc-c++ \
    clang \
    make \
    cmake \
    vim-enhanced \
    bzip2-devel \
    git \
    hostname \
    openssl \
    openssl-devel \
    sqlite-devel \
    sudo \
    tar \
    wget \
    readline \
    readline-devel \
    zlib-devel \
    qemu \
    unzip \
    zip \
    p7zip \
    xz \
    tree \
    jq \
    pwgen \
    kcat \
    wl-clipboard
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

## GnuPG

Post-quantum keys need GnuPG 2.5 or newer (Kyber support, libgcrypt 1.11+).
Fedora 45 ships GnuPG 2.4.9, which does not have Kyber. Check what is installed:

```bash
sudo dnf install -y gnupg2 pinentry-gnome3 pinentry-tty
gpg --version | head -2
gpg --version | grep -i -A1 "Pubkey"
```

If `gpg --version` is 2.5 or newer and Kyber is listed under `Pubkey:`, skip to
[gpg-agent](#gpg-agent).

### Build GnuPG 2.5

Install GnuPG 2.5 into `/opt/gnupg` so the system `gpg` that Fedora tools use is
left alone. Fedora's libgcrypt (1.12) is new enough, but GnuPG 2.5 needs
libassuan 3, so build that into the same prefix first. Check
<https://gnupg.org/download> for the current versions.

```bash
sudo dnf install -y \
    libgpg-error-devel \
    libgcrypt-devel \
    libksba-devel \
    npth-devel \
    gnutls-devel \
    openldap-devel \
    sqlite-devel \
    bzip2-devel \
    zlib-devel \
    readline-devel

export LIBASSUAN_VERSION=3.0.2
export GNUPG_VERSION=2.5.24
export GNUPG_PREFIX=/opt/gnupg

mkdir -p ~/build/gnupg && cd ~/build/gnupg
curl -LO https://gnupg.org/signature_key.asc
gpg --import signature_key.asc

for TARBALL in libassuan/libassuan-${LIBASSUAN_VERSION} gnupg/gnupg-${GNUPG_VERSION};do
    curl -LO https://gnupg.org/ftp/gcrypt/${TARBALL}.tar.bz2
    curl -LO https://gnupg.org/ftp/gcrypt/${TARBALL}.tar.bz2.sig
    gpg --verify $(basename ${TARBALL}).tar.bz2.sig $(basename ${TARBALL}).tar.bz2
done

tar -xjf libassuan-${LIBASSUAN_VERSION}.tar.bz2
cd libassuan-${LIBASSUAN_VERSION}
./configure --prefix=${GNUPG_PREFIX}
make -j$(nproc)
sudo make install
cd ..

tar -xjf gnupg-${GNUPG_VERSION}.tar.bz2
cd gnupg-${GNUPG_VERSION}
./configure --prefix=${GNUPG_PREFIX} \
    --with-libassuan-prefix=${GNUPG_PREFIX} \
    LDFLAGS="-Wl,-rpath,${GNUPG_PREFIX}/lib"
make -j$(nproc)
sudo make install
cd ~

${GNUPG_PREFIX}/bin/gpg --version | head -2
${GNUPG_PREFIX}/bin/gpg --version | grep -i -A1 "Pubkey"
```

Add the following to `~/.bashrc` so the new `gpg` is found first:

```bash
# GnuPG
export PATH="/opt/gnupg/bin:$PATH"
export GPG_TTY=$(tty)
```

Then restart the agent so the 2.5 agent is used:

```bash
gpgconf --kill all
gpg --version | head -1
```

### gpg-agent

Use `pinentry-gnome3` on the desktop and `pinentry-tty` on a headless box or
over SSH.

```bash
mkdir -p ~/.gnupg
chmod 700 ~/.gnupg

cat > ~/.gnupg/gpg-agent.conf <<EOF
pinentry-program /usr/bin/pinentry-gnome3
default-cache-ttl 600
max-cache-ttl 7200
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

Add the public key to GitHub and test signing (`wl-copy` on Wayland, or just
print it on a headless box):

```bash
gpg --armor --export "${FPR}" | wl-copy
echo test | gpg --clearsign
git commit --allow-empty -m "test: signed commit"
git log --show-signature -1
```

## Install golang

```bash
export GOVERSION=1.27.5
export GOARCH=amd64
export GOOS=linux
export GO_CHECKSUM=174b28eaedab04ef98bf14ee72d24122d14f66fcde618c76028b61d9f88fff91
curl -LO https://dl.google.com/go/go${GOVERSION}.${GOOS}-${GOARCH}.tar.gz
echo "${GO_CHECKSUM} go${GOVERSION}.${GOOS}-${GOARCH}.tar.gz" | sha256sum --check
sudo rm -rfv /usr/local/go
sudo tar -C /usr/local/ -xzf go${GOVERSION}.${GOOS}-${GOARCH}.tar.gz
export PATH=/usr/local/go/bin:$PATH
go version
rm -v go${GOVERSION}.${GOOS}-${GOARCH}.tar.gz
```

Checksums for new releases are at <https://go.dev/dl/>. Fedora 45 also ships a
current Go (`sudo dnf install -y golang`) if you would rather not manage the
tarball.

## Setup Go Tools

```bash
mkdir -p ~/go/{src,bin}

cat >> ~/.bashrc << EOF
# GO VARIABLES
export GOPATH=\$HOME/go
export PATH=\$PATH:/usr/local/go/bin:\$GOPATH/bin

EOF

go install github.com/go-delve/delve/cmd/dlv@latest
go install github.com/oklog/ulid/v2/cmd/ulid@latest

go install golang.org/x/tools/...@latest
go install golang.org/x/tools/cmd/goimports@latest
go install golang.org/x/tools/gopls@latest
go install github.com/fzipp/gocyclo/cmd/gocyclo@latest
go install github.com/uudashr/gocognit/cmd/gocognit@latest
go install github.com/go-critic/go-critic/cmd/gocritic@latest
go install github.com/wadey/gocovmerge@latest
go install github.com/axw/gocov/gocov@latest
go install github.com/AlekSi/gocov-xml@latest
go install github.com/tebeka/go2xunit@latest
go install github.com/josephspurrier/goversioninfo/cmd/goversioninfo@latest
go install google.golang.org/protobuf/cmd/protoc-gen-go@latest

export GOLANGCI_LINT_VERSION="2.16.0"
curl -sSfL https://github.com/golangci/golangci-lint/releases/download/v${GOLANGCI_LINT_VERSION}/golangci-lint-${GOLANGCI_LINT_VERSION}-linux-amd64.tar.gz -o golangci-lint-${GOLANGCI_LINT_VERSION}-linux-amd64.tar.gz
curl -sSfL https://github.com/golangci/golangci-lint/releases/download/v${GOLANGCI_LINT_VERSION}/golangci-lint-${GOLANGCI_LINT_VERSION}-checksums.txt | grep linux-amd64.tar.gz | sha256sum --check
tar -C $(go env GOPATH)/bin -xvzf golangci-lint-${GOLANGCI_LINT_VERSION}-linux-amd64.tar.gz golangci-lint-${GOLANGCI_LINT_VERSION}-linux-amd64/golangci-lint --strip-components 1
rm -vf golangci-lint-${GOLANGCI_LINT_VERSION}-linux-amd64.tar.gz
```

## Install Rust

Installed with `rustup`. Edition 2024 requires Rust 1.85 or newer; the `stable`
toolchain satisfies this. The C toolchain from [Install basics](#install-basics)
is required for linking.

```bash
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

## Python

Python is managed with **uv** (replaces virtualenv, virtualenvwrapper, pyenv and
global `pip3 install`). Fedora 45's system Python is 3.15 and `dnf` depends on
it, so leave it alone and do not `sudo pip install` into it.

```bash
sudo dnf install -y python3-devel uv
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

uv uses the system Python by default. Install other versions as needed:

```bash
uv python install 3.13 3.14
uv python list --only-installed
uv python pin 3.15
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
uv venv ~/.venvs/foo --python 3.15
source ~/.venvs/foo/bin/activate
uv pip install --upgrade PyYAML jsonschema Jinja2
deactivate
```

`workon` replacement. Add the following to `~/.bashrc`

```bash
# uv "workon" / "mkvirtualenv"
export UV_VENV_DIR="$HOME/.venvs"
workon() { source "$UV_VENV_DIR/${1:-foo}/bin/activate"; }
mkvenv() { uv venv "$UV_VENV_DIR/${1:-foo}" --python "${2:-3.15}"; }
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
uv init --script hello.py --python 3.15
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

## Install Docker

### Install Upstream

```bash
sudo dnf install -y moby-engine

sudo usermod -aG docker ${USER}
```

Enable and Start

```bash
sudo systemctl enable docker.service

sudo systemctl start docker.service

docker run hello-world
```

Grab some more tools

```bash
sudo dnf install -y podman buildah
```

## Cloud

kubectl from upstream:

```bash
curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl.sha256"

echo "$(cat kubectl.sha256)  kubectl" | sha256sum --check  && \
sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl && \
rm -f kubectl kubectl.sha256
```

Or from Fedora, which ships a versioned client per Kubernetes release:

```bash
sudo dnf install -y kubernetes1.37-client
```

minikube:

```bash
curl -LO https://github.com/kubernetes/minikube/releases/latest/download/minikube-linux-amd64
curl -LO https://github.com/kubernetes/minikube/releases/latest/download/minikube-linux-amd64.sha256
echo "$(cat minikube-linux-amd64.sha256)  minikube-linux-amd64" | sha256sum --check  && \
sudo install minikube-linux-amd64 /usr/local/bin/minikube && \
rm -f minikube-linux-amd64 minikube-linux-amd64.sha256
```

kind:

```bash
go install sigs.k8s.io/kind@v0.33.0
```

Argo CD and Argo Workflows CLIs:

```bash
curl -sSL -o argocd-linux-amd64 https://github.com/argoproj/argo-cd/releases/latest/download/argocd-linux-amd64
sudo install -m 0755 argocd-linux-amd64 /usr/local/bin/argocd && rm -f argocd-linux-amd64

curl -sSL -o argo-linux-amd64.gz https://github.com/argoproj/argo-workflows/releases/latest/download/argo-linux-amd64.gz
gunzip argo-linux-amd64.gz
sudo install -m 0755 argo-linux-amd64 /usr/local/bin/argo && rm -f argo-linux-amd64

argocd version --client
argo version
```

## Install Java

```bash
sudo dnf install -y java-latest-openjdk-devel
```

## Node

```bash
sudo dnf install -y nodejs nodejs-npm yarnpkg
```

Add the following to `~/.bashrc`

```bash
# Node PATH
export PATH="$PATH:$HOME/node_modules/.bin"
```

## Lint

```bash
cd ~
npm install --save --save-exact remark-cli remark-preset-lint-recommended
npm install --save --save-exact markdownlint-cli
npm install --save --save-exact prettier
npm install --save --save-exact @commitlint/cli @commitlint/config-conventional
echo "module.exports = {extends: ['@commitlint/config-conventional']}" > ~/commitlint.config.js

sudo dnf install -y ShellCheck hadolint shfmt
```

`yamllint` and `pre-commit` are installed with `uv tool install` in the
[Python](#cli-tools-system-wide) section.

## AI tools

Requires Node (above). The agent CLIs are installed from their upstream
installers; the local model runtimes (Ollama, llama.cpp) come from Fedora.

```bash
# Claude Code
curl -fsSL https://claude.ai/install.sh | bash

# Antigravity CLI (agy)
curl -fsSL https://antigravity.google/cli/install.sh | bash

# OpenAI Codex CLI
mkdir -p ~/.npm-global
npm config set prefix ~/.npm-global
npm install -g @openai/codex

# GitHub Copilot CLI
npm install -g @github/copilot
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
sudo dnf install -y ollama
sudo systemctl enable --now ollama
ollama --version
ollama pull llama3.2
ollama run llama3.2 "hello"
ollama list
curl http://localhost:11434/api/tags
```

llama.cpp:

```bash
sudo dnf install -y llama-cpp
llama-server --version
```

Download a GGUF model from Hugging Face and run it. Models are cached in
`~/.cache/llama.cpp`.

```bash
llama-cli -hf ggml-org/gemma-3-1b-it-GGUF -p "hello"
llama-server -hf ggml-org/gemma-3-1b-it-GGUF --port 8080
curl http://localhost:8080/v1/models
```

Update both:

```bash
sudo dnf upgrade -y ollama llama-cpp
sudo systemctl disable ollama.service
```

## Zed Preview

Installed with the upstream script. On Linux it puts the app in
`~/.local/zed-preview.app` and links the CLI to `~/.local/bin/zed`. Or download
it manually from <https://zed.dev/download/preview>.

```bash
curl -f https://zed.dev/install.sh | ZED_CHANNEL=preview sh
zed --version
```

Configure by editing `~/.config/zed/settings.json` (or `ctrl+,`). The formatter
for shell scripts needs `shfmt` (installed in [Lint](#lint)), and Python uses
`ruff` from the Python section.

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

## bashrc

The sections above each add lines to `~/.bashrc`. All together, the bottom of
your `~/.bashrc` should look like this:

```bash
# EDITOR
export EDITOR=/usr/bin/vim

# PYTHON Vars
export PYTHONSTARTUP=~/.pythonrc

# GnuPG (only if you built 2.5 into /opt/gnupg)
export PATH="/opt/gnupg/bin:$PATH"
export GPG_TTY=$(tty)

# GRADLE
export GRADLE_USER_HOME=~/.gradle

# JAVA
export JAVA_BIN=$(readlink -f $(which java))
export JAVA_HOME=${JAVA_BIN%%/bin/java}

export PATH=$PATH:$HOME/bin

# GO VARIABLES
export GOPATH=$HOME/go
export GOBIN=$GOPATH/bin
export PATH=$PATH:$GOBIN
export PATH=$PATH:/usr/local/go/bin

# Rust PATH
. "$HOME/.cargo/env"

# Node PATH
export PATH=$PATH:$HOME/node_modules/.bin

# uv tools and AI tools PATH
export PATH="$HOME/.local/bin:$HOME/.npm-global/bin:$PATH"
eval "$(uv generate-shell-completion bash)"
eval "$(uvx --generate-shell-completion bash)"
eval "$(ruff generate-shell-completion bash)"

# uv "workon" / "mkvirtualenv"
export UV_VENV_DIR="$HOME/.venvs"
workon() { source "$UV_VENV_DIR/${1:-foo}/bin/activate"; }
mkvenv() { uv venv "$UV_VENV_DIR/${1:-foo}" --python "${2:-3.15}"; }
_workon() { COMPREPLY=( $(compgen -W "$(ls "$UV_VENV_DIR" 2>/dev/null)" -- "${COMP_WORDS[1]}") ); }
complete -F _workon workon
```

## pythonrc

Add a .pythonrc

```bash
cat > ~/.pythonrc << EOF
# enable syntax completion
try:
    import readline
except ImportError:
    print("Module readline not available.")
else:
    import rlcompleter
    readline.parse_and_bind("tab: complete")

EOF
```

## Format Scripts

```bash
mkdir -p ~/bin
```

### Format Python

```bash
cat > ~/bin/format_python << 'EOF'
#!/usr/bin/env bash

for FILE in "$@";do
    filename="$(basename "$FILE")"
    if [[ $FILE =~ \.py$ ]];then
        echo "Formatting : ${filename}"
        ruff check --select I --fix "${FILE}"
        ruff format --line-length=120 "${FILE}"
        ruff check --line-length=120 "${FILE}"
    else
        echo "Skipping : ${filename} is NOT a python file"
    fi
done

EOF

chmod +x ~/bin/format_python
```

### Format Markdown

```bash
cat > ~/bin/format_markdown << 'EOF'
#!/usr/bin/env bash

for FILE in "$@";do
    filename="$(basename "$FILE")"
    if [[ $FILE =~ \.md$ ]];then
        echo "Formatting : ${filename}"
        prettier --write --parser markdown --prose-wrap always "${FILE}"
    else
        echo "Skipping : ${filename} is NOT a markdown file"
    fi
done

EOF

chmod +x ~/bin/format_markdown
```

### Format YAML

```bash
cat > ~/bin/format_yaml << 'EOF'
#!/usr/bin/env bash

for FILE in "$@";do
    filename="$(basename "$FILE")"
    if [[ $FILE =~ \.yaml$ ]] || [[ $FILE =~ \.yml$ ]];then
        echo "Formatting : ${filename}"
        prettier --write "${FILE}"
    else
        echo "Skipping : ${filename} is NOT a yaml file"
    fi
done

EOF

chmod +x ~/bin/format_yaml
```

## Add New User

```bash
export NEW_USER="foo"
sudo groupadd ${NEW_USER}
sudo useradd -m -g ${NEW_USER} -G wheel,docker -s /bin/bash -d /home/${NEW_USER} ${NEW_USER}
echo 'ChangeME!' | sudo passwd ${NEW_USER} --stdin
```

```bash
USERS="joe strummer foo"
for U in $USERS;do
  sudo groupadd ${U}
  sudo useradd -m -g ${U} -G wheel,docker -s /bin/bash -d /home/${U} ${U}
  echo 'ChangeME!' | sudo passwd ${U} --stdin
done
```

## Desktop

### Customize Nautilus

Edit default folders

```bash
sudo vim /etc/xdg/user-dirs.defaults
```

```bash
vim ~/.config/user-dirs.dirs
rm -rf Downloads/ Music/ Public/ Templates/ Videos/ Pictures/ Desktop/ Documents/
mkdir ~/downloads
```

or

```bash
echo -en "DOWNLOAD=downloads\n" | sudo tee /etc/xdg/user-dirs.defaults
echo -en "XDG_DOWNLOAD_DIR=\"\$HOME/downloads\"\n" > ~/.config/user-dirs.dirs
rm -rf Downloads/ Music/ Public/ Templates/ Videos/ Pictures/ Desktop/ Documents/
mkdir -p ~/downloads
```

### Install Nice to Have

Install gnome tweaks

```bash
sudo dnf install -y gnome-tweaks
```

Install graphics tools and terminal

```bash
sudo dnf install -y gimp inkscape dia terminator
```

If running as a VM on VMWare

```bash
sudo dnf install -y open-vm-tools open-vm-tools-desktop
```

## ImageMagick with heic

```bash
sudo dnf remove ImageMagick
sudo dnf install -y libheif libheif-devel libjpeg-turbo libjpeg-turbo-devel
cd /tmp
git clone https://github.com/ImageMagick/ImageMagick.git
cd ./ImageMagick
./configure --with-heic --with-jpeg
make -j$(nproc)
sudo make install
sudo ldconfig
cd ..
rm -rf ImageMagick
```

### Add rpmfusion repos

```bash
sudo dnf install https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm
```

### Install VSCodium

<https://gitlab.com/paulcarroty/vscodium-deb-rpm-repo>

```bash
sudo tee /etc/yum.repos.d/vscodium.repo << 'EOF'
[gitlab.com_paulcarroty_vscodium_repo]
name=gitlab.com_paulcarroty_vscodium_repo
baseurl=https://paulcarroty.gitlab.io/vscodium-deb-rpm-repo/rpms/
enabled=1
gpgcheck=1
repo_gpgcheck=1
gpgkey=https://gitlab.com/paulcarroty/vscodium-deb-rpm-repo/raw/master/pub.gpg
metadata_expire=1h
EOF
```

```bash
sudo dnf install -y codium
```

### VSCode

Or you can install the actual VSCode.

```bash
sudo rpm --import https://packages.microsoft.com/keys/microsoft.asc
sudo sh -c 'echo -e "[code]\nname=Visual Studio Code\nbaseurl=https://packages.microsoft.com/yumrepos/vscode\nenabled=1\ngpgcheck=1\ngpgkey=https://packages.microsoft.com/keys/microsoft.asc" > /etc/yum.repos.d/vscode.repo'
sudo dnf install -y code
```

### Remote Desktop

GNOME on Fedora 45 is Wayland only and TigerVNC server is no longer packaged.
Use GNOME Remote Desktop instead. It serves RDP (recommended) and VNC.

```bash
sudo dnf install -y gnome-remote-desktop
```

If Firewalld is running, allow RDP (and VNC if you want it):

```bash
sudo firewall-cmd --add-service=rdp --permanent
sudo firewall-cmd --add-service=vnc-server --permanent
sudo firewall-cmd --reload
```

#### Share your logged in session

Run as the desktop user. Or use Settings > System > Remote Desktop > Desktop
Sharing.

```bash
grdctl rdp set-credentials "${USER}" 'ChangeME!'
grdctl rdp disable-view-only
grdctl rdp enable
systemctl --user enable --now gnome-remote-desktop.service
grdctl status
```

#### Remote login (headless, new session per connection)

This replaces the old `vncserver@:1` units: users connect over RDP and get a GDM
login screen. RDP needs a TLS certificate for the system daemon.

```bash
sudo -u gnome-remote-desktop mkdir -p ~gnome-remote-desktop/.local/share/gnome-remote-desktop
sudo -u gnome-remote-desktop openssl req -new -newkey rsa:4096 -days 720 -nodes -x509 \
    -subj "/CN=$(hostname)" \
    -keyout ~gnome-remote-desktop/.local/share/gnome-remote-desktop/tls.key \
    -out ~gnome-remote-desktop/.local/share/gnome-remote-desktop/tls.crt

sudo grdctl --system rdp set-tls-key ~gnome-remote-desktop/.local/share/gnome-remote-desktop/tls.key
sudo grdctl --system rdp set-tls-cert ~gnome-remote-desktop/.local/share/gnome-remote-desktop/tls.crt
sudo grdctl --system rdp set-credentials rdpuser 'ChangeME!'
sudo grdctl --system rdp enable
sudo systemctl enable --now gnome-remote-desktop.service
sudo grdctl --system status
```

Connect to `<hostname>:3389` with an RDP client (Remmina, `xfreerdp`, or Windows
App on macOS), authenticate with the RDP credentials above, then log in at the
GDM screen as your normal user.

### PCSD Socket problem work around

```bash
sudo systemctl stop pcscd.socket
sudo systemctl stop pcscd
sudo systemctl disable pcscd.socket
sudo systemctl disable pcscd.service
```

## Disable WIFI Power Saver

```bash
sudo tee /etc/NetworkManager/conf.d/00-wifi-powersave.conf << EOF > /dev/null
[connection]
wifi.powersave=2

EOF

sudo systemctl restart NetworkManager.service
```
