# PostgreSQL 衍生内核与扩展构建

在干净的 Linux builder 上操作。RPM 进入 `~/rpmbuild`，DEB 进入 `~/debbuild`。两边使用同一套目标。以下命令要求先装配方中声明的系统构建依赖，Babelfish 还需系统中的 ANTLR 4.13.2 开发包。生产环境或已有旧合包的主机不要当作构建机。

## 构建顺序

| 产品 | 社区 PostgreSQL 基线 | 内核及开发包 | 独立构建的组件 |
| --- | --- | --- | --- |
| Percona `pgtde-18/19` | 18.7 / 19.0 | `pgtde-N-core`、开发包、`pgtde-N-core-contrib` | `pgtde-N-tde` 生成 `pgtde-N`，`pgtde-N-contrib` 生成外部扩展集合 |
| OrioleDB `orioledb-16/17/18` | 16.15 / 17.11 / 18.6 | `orioledb-N-core`、开发包 | `orioledb-N-extensions` 生成 `orioledb-N` 存储引擎，依次配对 16_50、17_23、18_4 |
| Babelfish `babelfish-17/18/19` | 17.11 / 18.6 / 19.0 | `babelfish-N-core`、开发包 | `babelfish-N-extensions` 生成 `babelfish-N`，包括 money、common、tds、tsql，19 仍为 7.0.0~alpha1 |
| Mimus `mimus-19` | 19.0 | `mimus-19`、开发包、`mimus-19-contrib` | `mimus-19-pgtde`、`mimus-19-babelfish` 等 17 个独立目标 |

开发包在 RPM 叫 `<产品>-devel`，在 DEB 叫 `<产品>-dev`。核心自带的 contrib 与服务器同源，随内核编译。PGXS、头文件、静态库和链接用的 .so 符号链接归开发包。Babelfish 和 Mimus 的开发包还带 T-SQL 要读的 PostgreSQL 语法、扫描器、编码表和生成脚本。扩展构建只读已安装的私有开发包和自身源码，使用相应前缀里的 pg_config。Percona 的 TDE 用 Meson。各产品之间不能互换动态库和开发包。

### 取源

普通目标和 `-core` 目标只产内核这一组包。`-extensions` 只编外部组件。`-bundle` 是整套构建的显式入口，顺序执行内核构建、安装本批本机包、构建扩展。需要按批次装系统依赖时，分三步执行。Mimus 的 `-extensions` 会编译全部 17 个组件，按需构建时直接点名。

```sh
make -s kernel-inputs TARGETS="pgtde-19-bundle mimus-19-core mimus-19-pgtde"
```

PGEXT 和公共源码镜像更新前，按列出的文件逐个运行 `pig build get -m <文件名>`，缺哪个才从本地权威目录带入哪一个。保持 RPM builder 的 SOURCES 与 DEB builder 的 SOURCES 指向对应构建输入。补丁目录、工具、锁和清单随配方分发。不要把源码归档、生成的压缩差异或二进制包放进配方仓库。

```sh
make pgtde-19-core
make pgtde-19-install-sdk
make pgtde-19-tde
make pgtde-19-contrib

make mimus-19-core
make mimus-19-install-sdk
make mimus-19-pgtde
make mimus-19-babelfish

make orioledb-18-bundle
make babelfish-19-bundle
```

分机编译时，将第一步产出的匹配架构、发行版、版本和修订的内核及开发包转交扩展 builder。RPM 放在 `RPMS/$(uname -m)/`，DEB 放在 `$PKG_OUTPUT_DIR`（默认 `~/ext/pkg`），再执行安装目标。安装入口不会从仓库挑另一版 SDK。独立的扩展 builder 不需要内核构建目录。Mimus 的安装目标还安装同批 contrib。RPM 另出 SRPM 和 debug 包，DEB 另收集 dbgsym、buildinfo 和 changes。

### 运行与升级

用户仍安装原来的产品名，包管理器拉入精确匹配的内核。开发包改为可选，在原来依赖合包头文件的构建机上需要显式安装。升级旧合包时，必须将外部包和新内核放进同一笔事务。装过 Percona contrib 的机器还要一并升级 contrib 和 core-contrib。Mimus 旧版扩展精确依赖旧内核，随内核一起更新。

Percona 六个标准工具名由 `pgtde-N` 提供，`pg_tde_*` 仍指向标准名。`pg_upgrade-core` 由内核提供。单装内核不足以运行 TDE 或使用这六个入口。安装包不执行数据库迁移、重启或 SQL 扩展升级。新包验证要检查实例重启、加密读写和备份恢复。开发包只负责对应产品的编译环境。

## 实包复查

在隔离的 Linux builder 安装对应产品的运行包、开发包和待测扩展后，进入本说明所在目录，用非 root 账户执行。每次创建临时集群，验证 pg_config、PGXS、扩展和重启后的结果，结束时清理临时集群。Babelfish 在 127.0.0.1 的 51738 端口启动监听，同机逐个运行。

```sh
bash smoke.sh pgtde-19
bash smoke.sh orioledb-18
bash smoke.sh babelfish-19
bash smoke.sh mimus-19 tde
bash smoke.sh mimus-19 babelfish
```

TDE 和 OrioleDB 分别写入 1000 行并校验，TDE 还检查表的加密状态。Babelfish 创建四个扩展、初始化数据库并核对 master。备份恢复、协议客户端和旧包升级另行测试。

## 来源与小版本升级

`pg-sources.json` 锁定实际输入的 SHA-256、重放结果的 Git 树和原始归档。构建时先校验文件，再解开基线并顺序应用压缩补丁，验证结果树后才应用原有包装补丁。原始厂商包仅用于生成和复核差异。Mimus 的组件锁和 Percona 的 contrib 清单记录其他输入。PG19 的 pg_tde 共用带 libkmip 的 2.3.0 源码，Babelfish 共用提交 a6e79da1 的扩展源码，PostGIS 共用 3.7.0。产品专用改动单独重放。PG17/18 的 Babelfish 扩展从历史原件拆出。EL8 的 Percona 18.6 仅保留历史配方，不在默认矩阵中。

在两个仓库的 kernels 目录都能执行以下只读校验。

```sh
python3 pg-source.py pgtde-19
python3 pg-source.py pgtde-19 "$HOME/ext/src"
python3 pg-source.py mimus-19-pgtde "$HOME/ext/src"
python3 pg-source.py mimus-19-spock "$HOME/ext/src"
```

维护差异时从 RPM 仓库根目录运行下列命令。输入目录应有对应厂商原件和社区归档，输出目录须位于仓库外且尚未创建。默认核对已有锁。用 `--refresh` 生成新锁供审查，只处理指定产品时输出部分条目。

```sh
python3 bin/freeze-kernels.py "$HOME/ext/src" /var/tmp/pgsty-replay pgtde-19 mimus-19
```

1. 先确认各厂商实际基线。更新 `bin/kernel-origins.json` 中的原件、基线、补丁名和已核实的目标树。可用 `bin/babelfish.sh` 准备固定版本的历史 Babelfish 原件，ANTLR zip 保持独立。PG19 公共扩展基线由上游本地 Git 仓库执行 `git archive --format=tar --prefix=babelfish_extensions/ a6e79da1b28c72e4801abbc9b58f946c10fcb6f9 | gzip -n` 生成。
2. 在 Linux builder 从原件重新导出，复核源码差异、依赖和输出树。确认包内容后只把新的归档或压缩差异放入源码镜像目录，替换两边锁中对应的条目。两边的重放脚本、SDK 拆分脚本、通用补丁和摘要要逐字节一致。
3. 同步实际涉及的 RPM Source、DEB 版本、Mimus 组件锁、contrib 清单、包修订和 PGEXT 取源元数据。PG 19.1 到来时，只切换已完成适配和验证的产品。OrioleDB 还要核对引擎 .pgtags，不能单独改 PG 版本。
4. 构建对应内核和 SDK，使用新 SDK 重建精确绑定的组件，检查原包名的安装和升级、debug、bitcode、依赖和运行测试。生产矩阵与发布另行安排。

### 冻结 Mimus 配方

在 RPM 仓库根目录运行。第一条只需两边配方和共享源码。第二条在 Linux builder 上另读 Mimus 冻结导出目录，内含 `PROVENANCE.json`、`input/{series.json,SHA256SUMS,...}` 和 `snapshot/patch/`。完整重放归档只用于导出差异和复核来源，常规打包按 `kernel-inputs` 取源。

```sh
python3 bin/freeze-mimus.py "$HOME/ext/src" --deb ../deb
python3 bin/freeze-mimus.py "$HOME/ext/src" --deb ../deb \
    --package "$MIMUS_PACKAGE" --build-digests "$RELEASE/BUILD_DIGESTS.json" \
    --output /var/tmp/mimus-replay
```

工具核对补丁链、子模块、两边版本、SDK 依赖、Makefile 目标和输入摘要。先用发布公钥校验 `SHA256SUMS.asc` 与 `SHA256SUMS`，再核对附件摘要。`$RELEASE` 指向该批发行附件所在目录。工具按 RPM 仓库的 `bin/mimus-release.json` 核对发布记录及 pg_mysql 正式标签。保留官方内核补丁的原始压缩字节，从共享原包重新导出三份扩展增量。四组输入都需重放并核对结果树。输出的 `release.json` 分别记录研发验收来源、本次发行输入和配方摘要。输出目录必须在仓库外且尚未创建。

新候选先在 `bin/kernel-origins.json` 和对应 spec 更新有变化的文件名，保留未变的原料。加 `--refresh` 生成待审查的来源计划和两份锁，工具不会改写仓库或镜像。复核后仅取 Mimus 的变更条目，同步两侧并重新运行默认校验。单独的外部扩展仍在组件来源锁里维护。
