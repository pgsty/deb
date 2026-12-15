# Mimus 19 Debian 包

[共享源码、构建顺序和实包测试](../kernels/README.md)

在 PGSTY 的 Debian/Ubuntu builder 进入 `debbuild/`。`mimus/debian/` 是内核配方，一次生成 `mimus-19`、`mimus-19-dev` 和上游 `mimus-19-contrib`。每种外部扩展使用 `mimus/components/<组件>.control` 和共享的 `components/rules`，生成独立 Debian 源码树并调用 `dpkg-buildpackage`。

```sh
export PKG_OUTPUT_DIR="$HOME/ext/pkg"
make mimus-19-core
make mimus-19-install-sdk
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

## 19.0.2 正式版取源和包修订

主源码为社区 PostgreSQL 19.0。直接应用 [Mimus v19.0.2 发布的压缩补丁](https://github.com/pgsty/mimus/releases/download/v19.0.2/mimus-19.0.2.patch.gz)，重放后必须匹配签名标签的源码树。上游 [BUILD_DIGESTS.json](https://github.com/pgsty/mimus/releases/download/v19.0.2/BUILD_DIGESTS.json) 记录内核提交 `2b12cab18309`、PostgreSQL 基线、测试用扩展和校验值。内核的完整导出归档只用于核对。

Ubuntu 26.04 默认使用 GCC 15 和 C23，PostgreSQL 会把 `pg_noreturn` 展开为 `[[noreturn]]`。通过源码树校验后，[内核构建规则](debian/rules) 仅在 `resolute` 上调整 `mimus_exec_tde` 的声明，把该属性放在 `extern` 之前。上游补丁和重放锁保持不变。

正式配方统一使用 `10PGSTY`。内核合入 Babelfish 索引和选择性 pg_dump 修复。Babelfish 汇总补丁增加登录映射修复。pg_tde 和 Spock 沿用已核验的 r7 差异。所有扩展保持各自版本，并依赖当批内核和 SDK。

| 构建单元 | 共享源码 | Mimus 增量 | 编译前校验的 Git 树 |
| --- | --- | --- | --- |
| 内核、SDK、contrib | `postgresql-19.0.tar.gz` | `mimus-19.0.2.patch.gz` | `3d6f51aa6baf` |
| pg_tde | `percona-pg_tde19-2.3.0.tar.gz` | `mimus-19.0.1-r7-pg_tde.patch.gz` | `80c6eaeec31f` |
| Spock | `spock-5.0.15.tar.gz` | `mimus-19.0.1-r7-spock.patch.gz` | `91a1e1a44400` |
| Babelfish | `babelfish-extensions-a6e79da1.tar.gz` | `mimus-19.0.2-babelfish.patch.gz` | `a8c5d28bf379` |

[组件来源锁](mimus-19.sources.lock) 每组第一项是原包，后续 `.patch.gz` 按顺序重放。[重放锁](../kernels/pg-sources.json) 记录基线和增量的 SHA-256，以及应用打包适配前的完整结果树。pg_tde 的维护树 `291eb6f096ac` 包含 libkmip 提交引用 `1bf36d7ecdb8`，上表记录展开子模块后的树。标准工具归主包，`pg_tde_*` 专用工具归扩展包。

[pg_mysql 1.0](https://github.com/pgsty/pg_mysql/tree/1.0) 独立取源，使用 `pg_mysql-1.0.tar.gz`，提交 `56b7dcb6`，源码树 `ff5755dab978`。内核联测记录中的 `350a4d84` 缺少单表 UPDATE 的赋值顺序和行数修复，不能作为此归档的别名。pg_cron 仍允许使用校验值相同的旧文件名。

DocumentDB 保留备份补丁、libbson 和 jsonsl 声明。anon 3.4.0 和 vchord 1.5.0 使用各自的 Cargo.lock，可预填 Rust 1.100.1 的 Cargo 缓存后离线构建。anon 还需 cargo-pgrx 0.20.1。

只编 Spock 时，在已装配套 SDK 的 builder 上执行以下命令。按输出逐个运行 `pig build get -m <文件名>`，缺失项从本地权威目录补齐。将目标换成 `mimus-19-bundle` 可列出整套去重输入。

```sh
make -s kernel-inputs TARGETS=mimus-19-spock
make mimus-19-spock
```

[components/versions](components/versions) 保留组件、上游版本、模块名三列。[components/revisions](components/revisions) 单独登记包修订，构建时追加发行版代号。只修扩展时可单独递增该扩展修订。`debian/changelog` 决定内核与 SDK 的精确依赖，更换内核修订时须重建全部绑定组件。整批候选按各自的发行约定统一修订。

`dpkg-buildpackage -b` 直接使用临时构建树，省去重复生成内核和扩展的 `.orig.tar.gz`。候选导出和双仓核对见[来源与小版本升级](../kernels/README.md#来源与小版本升级)。

vchord 构建需要 Clang 16 或更高版本。构建机同时安装多个 LLVM 版本时，配方按编译器主版本加载 libclang。Debian 12 和 Ubuntu 22.04 的默认 Clang 为 14，配方会调用 `clang-19`。Debian 12 可从发行版仓库安装，Ubuntu 22.04 的构建机需启用 LLVM 的签名仓库并安装 `clang-19` 和 `libclang-19-dev`。[Ubuntu 22.04 工具链配置](../../docs/vchord-suite.md)

接入新的 PGXS 扩展时，登记源码摘要，在 `components/versions` 写组件版本和模块名，在 `components/revisions` 写包修订，添加对应的 `.control` 并注册 Makefile 目标。常规组件沿用同一份 Debian rules。
