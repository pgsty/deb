# Mimus 19 Debian 包

在 PGSTY 的 Debian/Ubuntu builder 进入 `debbuild/`。`mimus/debian/` 是内核配方，一次生成 `mimus-19`、`mimus-19-dev` 和上游 `mimus-19-contrib`。

```sh
export MIMUS_INPUT=/var/tmp/mimus-r4-20261205/candidate/input
export PKG_OUTPUT_DIR="$HOME/ext/pkg"
make mimus-19
apt-get install "$PKG_OUTPUT_DIR"/mimus-19_*.deb "$PKG_OUTPUT_DIR"/mimus-19-dev_*.deb
```

在干净的输出目录执行示例。构建器从 `debbuild/SOURCES/`、`MIMUS_INPUT` 和仓库的 `src` 按需取源。使用当前发行版的 PGSTY / PGDG 通用库仓库安装 Build-Depends，运行机也需能取得所链接的系统库。包版本带发行版代号。结果包括二进制包、dbgsym、buildinfo 和 changes。[来源清单](mimus-19.sources.lock)

主包安装到 `/usr/mimus-19`。由部署方准备非 root 运行账户和 PGDATA。

来源清单记录 r4 原件或共享源码镜像文件及 SHA-256。
