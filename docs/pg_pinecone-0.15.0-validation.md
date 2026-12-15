# pg_pinecone 0.15.0 验证记录

2026-12-16。DEB 源包名为 `pg-pinecone`，二进制包名为
`postgresql-<PG>-pg-pinecone`，版本为 `0.15.0-1PGSTY~<codename>`。
[上游 0.15.0](https://github.com/pinecone-io/pg_pinecone/releases/tag/v0.15.0)
使用 pgrx 0.19.2，支持 PG17 和 PG18。PG19 由 PGSTY 补丁适配。配方仅接受 PG17–19。

## 构建输入

- [官方归档](https://github.com/pinecone-io/pg_pinecone/archive/refs/tags/v0.15.0.tar.gz)
  对应提交 `f68b1a28bc2d0283f7b61144783e65cfca8ce601`。归档名为
  `pg_pinecone-0.15.0.tar.gz`，SHA-256 为
  `c5ecadd09cf9578f9d4f8e55267b690d7891176cb5a48848b7441ba7fec17fae`。
  各 builder 先执行 `pig build get pg_pinecone`，镜像返回 404 后只补入这一份归档。
- 依次应用与 RPM 逐字节相同的 [pgrx 补丁](../debbuild/pg_pinecone/patches/pg-pinecone-0.15.0-pgrx-0.20.1.patch)
  和 [兼容补丁](../debbuild/pg_pinecone/patches/pg-pinecone-0.15.0-compat.patch)。
  前者更新 pgrx、测试依赖、PG19 特性和锁文件，后者适配 pgrx 接口、PG19 缓冲区锁、
  表扫描、规划器和 VACUUM 回调。核对了 18 个变更文件。补丁后 `Cargo.lock` 的 SHA-256 为
  `85c855fa08ffd2f6b8a2ebeabe59dd3670e5dde88baf2c157d6d179f069a7541`。
- [配方](../debbuild/pg_pinecone/Makefile)使用 Rust 1.100.1 和 cargo-pgrx 0.20.1，
  在工作区执行 `cargo fetch --locked`，进入 `pg_pinecone` 子目录按 PG 主版本离线打包。
  每版使用独立的 pg_config、feature 和输出目录，打包后复核锁文件。

## 试点和平台差异

在 `pgsty/u24a:build` 的 Ubuntu 24.04.5 ARM64 上先执行
`make pg_pinecone PG_VERSIONS=19`。PG19.0 的六个上游示例通过，安装后的 237 个对象
与同版 RPM 的规范化转储一致。上游客户端测试通过 253 项，跳过 3 项真实云服务测试。
升级工具测试通过 40 项。DEB 覆盖升级路径和上游脚本校验，实际从 0.14.0 升级的演练在 RPM 侧完成。

- Noble 的 `debugedit` 报 `Unknown DWARF DW_FORM_0x25`，定位到 pgrx 生成的
  `pgrx_c_macros_pg19.o`。将 Clang 的 `BINDGEN_EXTRA_CLANG_ARGS` 加上 `-gdwarf-4`
  后重建，警告消失。保留 release 优化、完整调试信息及自动 dbgsym，跳过 dwz 去重。
- Jammy amd64 首次 `dpkg-checkbuilddeps` 未能匹配镜像中的 `clang-15`。
  [构建依赖](../debbuild/pg_pinecone/debian/control.in)已加入该候选项。打包前重新核对了
  全部平台的生成控制文件和依赖，未跳过依赖检查。
- 精简镜像默认排除 README 和 CHANGELOG。验收时通过 `dpkg --path-include`
  保留包私有文档，再执行 `dpkg -V`。主包不占用共享 PostgreSQL 文档目录。

## 安装和复验

在 builder 的 `~/debbuild` 执行 `make pg_pinecone`，默认构建 PG17、18、19。
每个主包依赖对应的 PostgreSQL 服务端和 PGDG 的 `postgresql-<PG>-pgvector`。
在独立空库先创建 `vector`，再创建 `pg_pinecone`。本地引擎无需预加载。
远程同步需要在 `shared_preload_libraries` 加入 `pg_pinecone` 并重启。

可在未安装这两个扩展的测试库中，以超级用户执行
`psql -X -v ON_ERROR_STOP=1 -f bin/qa/pg-pinecone.sql`。
[SQL 脚本](../bin/qa/pg-pinecone.sql)检查索引执行计划、最近邻、租户过滤、写入、删除、
VACUUM、REINDEX 和反斜杠结尾的元数据，结束时移除测试表及两个扩展。
在源码根目录执行 `bash scripts/run-examples.sh /usr/lib/postgresql/<PG>/bin/pg_config`
可用普通用户运行全部上游示例。

## 生产构建

以下十个原生 builder 均通过 PostgreSQL 17.12、18.7、19.0 的打包、安装和运行测试。

| 系统 | amd64 镜像 | arm64 镜像 | 主包 | dbgsym |
| --- | --- | --- | ---: | ---: |
| Debian 12 bookworm | `pgsty/d12:build` | `pgsty/d12a:build` | 6 | 6 |
| Debian 13 trixie | `pgsty/d13:build` | `pgsty/d13a:build` | 6 | 6 |
| Ubuntu 22.04.5 jammy | `pgsty/u22:build` | `pgsty/u22a:build` | 6 | 6 |
| Ubuntu 24.04.5 noble | `pgsty/u24:build` | `pgsty/u24a:build` | 6 | 6 |
| Ubuntu 26.04.1 resolute | `pgsty/u26:build` | `pgsty/u26a:build` | 6 | 6 |

每个平台同时安装三个主版本的主包和调试包。30 组 Build ID 均匹配，
`readelf` 可解析 Rust 和 pgrx 生成的 C 代码行号。Debian 的调试包后缀为 `.deb`，
Ubuntu 为 `.ddeb`。通过包头中的 `Section` 与 `Auto-Built-Package` 识别调试包。
部分镜像的 `dpkg-shlibdeps` 提示 libc6 路径重定向，已逐包检查实际依赖和动态库加载。

每个主包含一个共享库、control、安装 SQL、六份上游升级 SQL 和四份私有文档。
没有扩展级 LLVM 子包或 LLVM、Clang 运行时依赖。升级脚本与上游逐字节相同。
pgrx 生成的安装 SQL 顺序可变，与 RPM 逐块比对的 98 个语句块一致。
实际安装后，按上游脚本规范化的 237 个数据库对象与相同 PG 主版本的 RPM 一致。

30 组共通过 180 次上游示例运行，另逐组验证了预加载进程、原生索引、
过滤查询、重启前后检索和卸载。全部 60 个制品已拉回本地 `apt/<codename>/` 并核对 SHA-256。
构建原件和日志位于 `~/pgsty/artifacts/pg-pinecone-20261216/deb/`，各平台目录内的
`accept.log`、`installed.log` 和 `final-inputs.log` 分别记录运行测试、调试信息和最终输入校验。

## 本地入库

每个 APT 套件仅收录 6 个主包。使用 `stash/` 和 `include-pgsql` 导入，执行
`reprepro check` 和 `checkpool`，验签 `InRelease` 与 `Release.gpg`。
30 个主包的 SHA-256 保持不变，30 个调试包留在构建归档，未进入 APT 暂存目录或索引。
本批没有替换旧包，未同步公网仓库或源码镜像。
入库记录、包摘要及回退清单位于 `~/pgsty/artifacts/pgsql-pinecone-20261216/`。
