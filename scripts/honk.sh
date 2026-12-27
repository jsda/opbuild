#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (C) 2026 VIKINGYFY

# dae/honk
# 删除官方的默认插件
rm -rf ../feeds/luci/applications/luci-app-{passwall*,dae*,honk*}
rm -rf ../feeds/packages/net/{momo,dae*,honk*}
UPDATE_PACKAGE "honk" "QiuSimons/luci-app-daeuniverse" "master"
# 构建 honk-core 需要 Rust、Zig 和 bpf-linker。以下命令以 Ubuntu/Debian x86_64 为例：
sudo apt-get install -y clang llvm libbpf-dev cmake libclang-dev zstd \
	make perl file binutils git curl xz-utils pkg-config ca-certificates jq
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal --no-modify-path
# shellcheck disable=SC1091
. "$HOME/.cargo/env"

# 从 honk/Makefile 的 pin 解析版本
eval "$(./luci-app-daeuniverse/honk/honk_toolchain.sh)"

curl -fsSL -o /tmp/bpf-linker.tar.zst \
	"https://github.com/aya-rs/bpf-linker/releases/download/v${BPF_LINKER_VERSION}/bpf-linker-x86_64-unknown-linux-musl.tar.zst"
echo "${BPF_LINKER_SHA256}  /tmp/bpf-linker.tar.zst" | sha256sum -c -
sudo tar --zstd -xf /tmp/bpf-linker.tar.zst -C /usr/local/bin

# 安装 Zig 官方索引中的最新稳定版（排除 master 开发版）
ZIG_INDEX_FILE="/tmp/zig-index.json"
ZIG_ARCHIVE="/tmp/zig.tar.xz"

echo "Fetching latest stable Zig release..."
curl --fail --location --silent --show-error \
	--retry 3 --retry-delay 3 \
	-o "$ZIG_INDEX_FILE" "https://ziglang.org/download/index.json"

ZIG_RELEASE=$(jq -cer '
  to_entries
  | map(select(
      .key != "master"
      and (.key | test("^[0-9]+\\.[0-9]+\\.[0-9]+$"))
    ))
  | max_by(.key | split(".") | map(tonumber))
  | .key as $version
  | .value["x86_64-linux"]
  | select(.tarball and .shasum)
  | {version: $version, tarball: .tarball, shasum: .shasum}
' "$ZIG_INDEX_FILE")

ZIG_VERSION=$(jq -r '.version' <<<"$ZIG_RELEASE")
ZIG_URL=$(jq -r '.tarball' <<<"$ZIG_RELEASE")
ZIG_SHA256=$(jq -r '.shasum' <<<"$ZIG_RELEASE")

echo "Installing Zig $ZIG_VERSION"
echo "Zig URL: $ZIG_URL"

curl --fail --location --silent --show-error \
	--retry 3 --retry-delay 3 \
	-o "$ZIG_ARCHIVE" "$ZIG_URL"

echo "$ZIG_SHA256  $ZIG_ARCHIVE" | sha256sum -c -

ZIG_DIR=$(tar -tJf "$ZIG_ARCHIVE" | sed -n '1{s,/.*,,;p;}')
if [[ -z "$ZIG_DIR" || "$ZIG_DIR" != zig-* ]]; then
	echo "Invalid Zig archive layout." >&2
	exit 1
fi

sudo tar -xJf "$ZIG_ARCHIVE" -C /usr/local
sudo ln -sfn "/usr/local/$ZIG_DIR/zig" /usr/local/bin/zig
echo "Installed Zig: $(zig version)"

# UPDATE_PACKAGE "vmlinux-btf" "QiuSimons/vmlinux-btf" "master"
# Kernel-native CONFIG_DEBUG_INFO_BTF requires host pahole (dwarves).
sudo apt-get install -y dwarves
