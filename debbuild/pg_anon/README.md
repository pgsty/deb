# PostgreSQL Anonymizer 3.4.0

源码归档为 `postgresql_anonymizer-3.4.0.tar.gz`，SHA-256 为
`bf37fa28e61a459d0dbfe1f7bfa15a949a3a80e07cbfc673d636e334cf55d3dd`。本配方使用 Rust 1.100.0 和 cargo-pgrx 0.20.1，支持 PostgreSQL 15–19。

上游 Cargo.lock 已记录 3.4.0。`pg-anon-3.4.0-pgrx-0.20.1.patch` 适配 pgrx API，
`pg-anon-3.4.0-sql-order.patch` 声明安装 SQL 所引用的函数依赖。
适配后的 Cargo.lock 的 SHA-256 为
`15300819ec91f0befad84bbe8c330757d070991ad07e794a604aa80c87b068e5`。构建使用 `cargo fetch --locked`，
随后离线打包并核对锁文件校验值。

已有数据库按上游 3.4 说明重建扩展。具体步骤见[上游升级说明](https://gitlab.com/dalibo/postgresql_anonymizer/-/blob/3.4.0/docs/UPGRADE.md)。

在 builder 中先执行 `pig build get pg_anon`；缺少本版本归档时，仅复制上述
具体文件到 `~/ext/src/`。安装 `debian/control.in` 声明的构建依赖，以及
cargo-pgrx 0.20.1 后执行 `make`。配方在 Rust 编译之前检查 dpkg 构建依赖，
保留 release DWARF，由 debhelper 自动拆分 `-dbgsym`。

`anon.init()` 从 `extension/anon/` 直接读取默认 CSV。打包时保留全部 24 个
上游 CSV 的相对路径，并将 `en_US/fake/` 下的默认数据另外复制到该根目录；
仅保留 locale 子目录会使默认初始化缺少数据。静态脱敏测试应由普通表所有者
执行，遵守上游默认的 `anon.nosuperuser` 限制。

2026-11-03 已在 bookworm、trixie、jammy、noble、resolute 的原生 amd64/arm64
builder 中完成 PG14–18 全矩阵：50 个主包、50 个 dbgsym 包。每个包均核对
文件与依赖、CSV 原始字节、DWARF/build-id；每个 PG 组合均通过安装、预加载、
CREATE EXTENSION、anon.init()、假数据查询和普通表所有者静态脱敏检查。
产物仅收集到本仓库 `apt/`，尚未导入或发布。
