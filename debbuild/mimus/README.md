# Mimus 19 Debian 包

在 PGSTY 的 Debian/Ubuntu builder 进入 `debbuild/`。`mimus/debian/` 是内核配方，一次生成 `mimus-19`、`mimus-19-dev` 和上游 `mimus-19-contrib`。每种外部扩展使用 `mimus/components/<组件>.control` 和共享的 `components/rules`，生成独立 Debian 源码树并调用 `dpkg-buildpackage`。

```sh
export PKG_OUTPUT_DIR="$HOME/ext/pkg"
make mimus-19
apt-get install "$PKG_OUTPUT_DIR"/mimus-19_*.deb "$PKG_OUTPUT_DIR"/mimus-19-dev_*.deb
make mimus-19-vector
```

在干净的输出目录执行示例。构建器从 `debbuild/SOURCES/`、`MIMUS_INPUT` 和仓库的 `src` 按需取源。使用当前发行版的 PGSTY / PGDG 通用库仓库安装 Build-Depends，运行机也需能取得所链接的系统库。包版本带发行版代号。结果包括二进制包、dbgsym、buildinfo 和 changes。按组件名替换 `vector` 可构建其他包。[来源清单](mimus-19.sources.lock)

| 按需安装 | 额外的 Mimus 运行依赖 |
| --- | --- |
| `mimus-19-pgtde`、`mimus-19-mysql`、`mimus-19-spock` | 仅主包。TDE 专用工具随 pgtde，Spock 的输出插件和 spockctrl 随 spock |
| `mimus-19-babelfish` | contrib 提供 uuid-ossp，系统仓库提供 ANTLR 4.13.2 |
| `mimus-19-documentdb` | cron、contrib、vector、postgis。包含单节点引擎、Extended RUM 和已冻结的逻辑备份修复。MongoDB 协议网关另行部署 |
| `mimus-19-postgis`、`mimus-19-vector`、`mimus-19-anon`、`mimus-19-wal2json` | 仅主包。PostGIS 交付 geometry 和 topology，wal2json 由逻辑槽加载 |
| `mimus-19-vchord` | mimus-19-vector ≥ 0.8.0 |
| `mimus-19-cron`、`mimus-19-lolor`、`mimus-19-snowflake`、`mimus-19-pgaudit`、`mimus-19-pg-stat-monitor`、`mimus-19-set-user`、`mimus-19-credcheck` | 仅主包 |

安装匹配的 SDK 后，`make mimus-19-extensions` 可按清单构建全部 17 个外部组件。

Mimus PostGIS 跟随同发行版的 PGDG PostGIS 构建。Debian 12/13 和 Ubuntu 24.04/26.04 使用 PGDG 的 GEOS 3.15.1 和 PROJ 9.9.0，Ubuntu 22.04 使用 PGDG 在 Jammy 上选用的 GEOS 3.10.2 和 PROJ 8.2.1。

从 `19.0.1-2PGSTY` 起，内核按 PGDG PostgreSQL 19 的配置编入 `io_uring`。Pigsty 的 `pg_io_method: auto` 为 Mimus 选择 `worker`，兼容已发布的 `19.0.1-1PGSTY`。使用新修订且运行环境允许 `io_uring` 时，可显式设置 `pg_io_method: io_uring`，启动后用 `SHOW io_method` 确认。

主包安装到 `/usr/mimus-19`。由部署方准备非 root 运行账户和 PGDATA。扩展保留上游版本，包管理器精确匹配它们构建时使用的内核包版本。安装后由实例管理员按需配置预加载并创建 SQL 扩展。MySQL、TDS 和 DocumentDB 各用独立实例。

来源清单记录 r4 原件或共享源码镜像文件及 SHA-256。Spock 使用与 r4 同树的 `spock-5.0.15.tar.gz`。anon 和 vchord 使用共享镜像的 3.4.0 和 1.5.0 源码，19.0.1-2 批次使用 Rust 1.100.1。anon 还需 cargo-pgrx 0.20.1。两个 Rust 配方沿用 Cargo.lock，可预填 Cargo 缓存后离线构建。

vchord 构建需要 Clang 16 或更高版本。构建机同时安装多个 LLVM 版本时，配方按编译器主版本加载 libclang。Debian 12 和 Ubuntu 22.04 的默认 Clang 为 14，配方会调用 `clang-19`。Debian 12 可从发行版仓库安装，Ubuntu 22.04 的构建机需启用 LLVM 的签名仓库并安装 `clang-19` 和 `libclang-19-dev`。[Ubuntu 22.04 工具链配置](../../docs/vchord-suite.md)

接入新的 PGXS 扩展时，登记源码摘要，在 `components/versions` 写组件版本和模块名，添加对应的 `.control` 并注册 Makefile 目标。常规组件沿用同一份 Debian rules。
