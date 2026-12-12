#!/bin/bash
# installOhMyZshOthers.sh — 依据 home/.zshrc 实际用到的命令/插件安装依赖
#
# 覆盖范围(对照 home/.zshrc):
#   oh-my-zsh + powerlevel10k 主题     ($ZSH / ZSH_THEME)
#   chroma                             (ZSH_COLORIZE_TOOL=chroma,colorize 插件)
#   zsh-autosuggestions / zsh-syntax-highlighting  ([darwin/*] source 块)
#   nvm                                ([darwin] brew 路径块 / [linux] /usr/share/nvm 块)
#   lla / nvim / lazygit / kitty       (alias ls=lla、vim=nvim、lg()、kitty +kitten ssh)
#   python3                            (lg() 里的 detect_theme.py)
#   openjdk                            ([macOS] OpenJDK 块)
#   wl-clipboard / xclip               (Linux 下 clip alias)
#
# 不含: flutter/cuda/texlive/anaconda/Android SDK 等大件(在 .zshrc 里只是 PATH 探测,非必需)。
#
# 支持 macOS(Homebrew)与 Arch 系(含 Manjaro,pacman);已安装的自动跳过。
# 只装依赖,不改任何配置文件。

set -uo pipefail

C_G='\033[32m'; C_Y='\033[33m'; C_R='\033[31m'; C_0='\033[0m'
info() { printf "${C_G}==>${C_0} %s\n" "$*"; }
warn() { printf "${C_Y}==> WARN:${C_0} %s\n" "$*"; }
fail() { printf "${C_R}==> FAIL:${C_0} %s\n" "$*"; }
have() { command -v "$1" >/dev/null 2>&1; }

OMZ_URL='https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh'
# 国内网络慢可换 gitee 镜像:
# OMZ_URL='https://gitee.com/mirrors/oh-my-zsh/raw/master/tools/install.sh'
P10K_URL='https://github.com/romkatv/powerlevel10k.git'

# ---------- oh-my-zsh + powerlevel10k(两平台共用) ----------
install_omz() {
	local omz="$HOME/.oh-my-zsh"

	# 以 oh-my-zsh.sh 存在与为准:目录在但文件缺 => 上次安装中断过,
	# 挪走(不删,保留可能存在的 custom/)后重装
	if [ -f "$omz/oh-my-zsh.sh" ]; then
		info 'oh-my-zsh 已存在,跳过'
	else
		if [ -d "$omz" ]; then
			local bak="$omz.broken-$(date +%Y%m%d%H%M%S)"
			warn "$omz 不完整(缺 oh-my-zsh.sh),先移到 $bak"
			mv "$omz" "$bak" || { fail "无法移动 $omz,请手动处理后重跑"; return 1; }
		fi
		if have curl && have git; then
			info '安装 oh-my-zsh...'
			# KEEP_ZSHRC=yes:不覆盖/备份已部署的 ~/.zshrc(来自本仓库);RUNZSH/CHSH:全程不交互
			RUNZSH=no CHSH=no KEEP_ZSHRC=yes sh -c "$(curl -fsSL "$OMZ_URL")" \
				|| fail 'oh-my-zsh 安装失败,可按脚本顶部 OMZ_URL 手动重试'
		else
			fail '缺少 curl/git,无法安装 oh-my-zsh'
		fi
	fi

	local p10k="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/themes/powerlevel10k"
	if [ -f "$p10k/powerlevel10k.zsh-theme" ]; then
		info 'powerlevel10k 已存在,跳过'
	elif ! have git; then
		fail '缺少 git,无法安装 powerlevel10k'
	elif [ -d "$p10k" ]; then
		# 半截克隆:删掉重克隆(--depth=1 很小)
		warn "$p10k 不完整,删除后重新克隆"
		rm -rf "$p10k"
		git clone --depth=1 "$P10K_URL" "$p10k" || fail 'powerlevel10k 克隆失败'
	else
		info '克隆 powerlevel10k...'
		git clone --depth=1 "$P10K_URL" "$p10k" || fail 'powerlevel10k 克隆失败'
	fi
}

# ---------- macOS ----------
install_macos() {
	info 'macOS:检测 Homebrew'
	local brew
	if [ -x /opt/homebrew/bin/brew ]; then
		brew=/opt/homebrew/bin/brew
	elif [ -x /usr/local/bin/brew ]; then
		brew=/usr/local/bin/brew
	else
		warn '未找到 Homebrew,先安装(.zshrc 依赖 /opt/homebrew/bin)...'
		/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" \
			|| { fail 'Homebrew 安装失败'; return 1; }
		if [ -x /opt/homebrew/bin/brew ]; then
			brew=/opt/homebrew/bin/brew
		elif [ -x /usr/local/bin/brew ]; then
			brew=/usr/local/bin/brew
		else
			fail 'Homebrew 安装后仍未找到可执行文件'
			return 1
		fi
	fi

	# zsh/git/curl 系统自带(brew 本身也依赖 CLX),不重复装
	local pkgs=(neovim lazygit chroma lla nvm zsh-autosuggestions zsh-syntax-highlighting openjdk)
	local installed
	installed="$("$brew" list --formula 2>/dev/null || true)"
	local p
	for p in "${pkgs[@]}"; do
		if printf '%s\n' "$installed" | grep -qx "$p"; then
			info "brew: $p 已安装,跳过"
		else
			info "brew install $p"
			"$brew" install "$p" || fail "$p 安装失败"
		fi
	done

	# python3:brew 里正式名是 python@3.x,python3 只是别名,单独按前缀匹配
	if printf '%s\n' "$installed" | grep -q '^python@'; then
		info 'brew: python3 已安装,跳过'
	else
		info 'brew install python3'
		"$brew" install python3 || fail 'python3 安装失败'
	fi

	# kitty 是 cask
	if "$brew" list --cask kitty >/dev/null 2>&1; then
		info 'brew: kitty 已安装,跳过'
	else
		info 'brew install --cask kitty'
		"$brew" install --cask kitty || fail 'kitty 安装失败'
	fi
}

# ---------- Arch 系(Arch / Manjaro) ----------
install_archlinux() {
	local distro='arch'
	[ -r /etc/os-release ] && distro="$(sed -n 's/^ID=//p' /etc/os-release | head -n1)"
	case "$distro" in
		manjaro) info 'Manjaro: pacman 安装基础包(包名与 Arch 一致,--needed 自动跳过已装)' ;;
		*)       info 'Arch Linux: pacman 安装基础包(全部来自官方仓库,--needed 自动跳过已装)' ;;
	esac
	local pkgs=(zsh git curl python neovim lazygit kitty nvm zsh-autosuggestions zsh-syntax-highlighting rust wl-clipboard xclip)
	sudo pacman -S --needed --refresh "${pkgs[@]}" || fail 'pacman 部分包安装失败,请检查上方输出'

	# 注意:当前 .zshrc 只 source 了 Homebrew 路径的 autosuggestions/syntax-highlighting,
	# Arch 侧装好后如需生效,还得在 .zshrc 补 /usr/share/zsh/plugins 的 source 块。

	# chroma 无官方包:AUR(go-chroma-bin)优先,有 go 时用 go install 兜底
	if have chroma; then
		info 'chroma 已安装,跳过'
	elif have yay; then
		info 'yay -S go-chroma-bin'
		yay -S --needed go-chroma-bin || fail 'go-chroma-bin (AUR) 安装失败'
	elif have paru; then
		info 'paru -S go-chroma-bin'
		paru -S --needed go-chroma-bin || fail 'go-chroma-bin (AUR) 安装失败'
	elif have pamac; then
		info 'pamac build go-chroma-bin(需已在 pamac 里启用 AUR 支持)'
		pamac build go-chroma-bin || fail 'go-chroma-bin (AUR) 安装失败'
	elif have go; then
		info 'go install chroma CLI...'
		go install github.com/alecthomas/chroma/v2/cmd/chroma@latest || fail 'chroma 编译安装失败'
		warn "chroma 装到了 $(go env GOPATH)/bin,.zshrc 的 ~/go/bin 块会接管 PATH"
	else
		fail 'chroma 未装:用 AUR helper 装 go-chroma-bin,或装 go 后执行 go install github.com/alecthomas/chroma/v2/cmd/chroma@latest'
	fi

	# lla 无官方/AUR 包:cargo 安装(rust 已在 pacman 列表里)
	if have lla; then
		info 'lla 已安装,跳过'
	elif have cargo; then
		info 'cargo install lla...'
		cargo install lla || fail 'lla 编译安装失败'
	else
		fail '缺 cargo,无法安装 lla(请检查 rust 是否装好)'
	fi
}

# ---------- main ----------
case "$(uname -s)" in
	Darwin)
		install_macos
		;;
	Linux)
		if have pacman; then
			install_archlinux
		else
			fail '仅支持 macOS / Arch 系(未检测到 pacman),退出'
			exit 1
		fi
		;;
	*)
		fail "仅支持 macOS / Arch 系(含 Manjaro),当前系统: $(uname -s)"
		exit 1
		;;
esac

install_omz

echo
info '完成。收尾提示(如有需要手动执行):'
case "${SHELL:-}" in
	*zsh*) ;;
	*) echo "  - chsh -s $(have zsh && command -v zsh || echo /bin/zsh)   # 把默认 shell 换成 zsh" ;;
esac
echo '  - 新开终端跑 nvm install --lts(nvm 已装,node 需自装)'
echo '  - powerlevel10k 需要 Nerd Font(仓库 fonts/ 里已有),然后 p10k configure'
