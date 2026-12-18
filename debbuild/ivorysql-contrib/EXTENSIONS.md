# IvorySQL contrib for PostgreSQL 18 and 19

Build each package with its own server's pg_config, headers and PGXS. Install
the corresponding kernel first. The two private prefixes can coexist.

| Target | Core | Reference | Projects | Controls | Modules |
| --- | --- | --- | ---: | ---: | ---: |
| /usr/ivory-18 | 5.7 | 5.6 release | 31 | 39 | 39 |
| /usr/ivory-19 | 6.0 | 6.0 release | 29 | 32 | 34 |

For 5.7 use [IVORY_REL_5_STABLE at aa3bf9e36825](https://github.com/IvorySQL/IvorySQL/commit/aa3bf9e36825659d45260a28dfc614da0008c090)
(PostgreSQL 18.7). There was no 5.7 release bundle at packaging time.
Keep the external extension set from the 5.6 packages (74c405c, 20261016).
The secondary control file for pg_proctab is included in the count of 39.
Create that extension with VERSION '0.0.10-compat'. There are 38 extension names.

For [6.0](https://github.com/IvorySQL/IvorySQL/releases/tag/IvorySQL_6.0),
compare the 2269591 release (20261203) with the 6.0-2PGSTY kernel. In both
RPM and DEB the upstream ARM64 build has 99 controls and 132 modules. The
x86-64 builds omit postgis_sfcgal and its module. Ship the union on both
architectures, excluding the 67 controls and 98 modules already in the kernel.
Use the upstream module names as the target, with maintained source versions
including anon 3.4.0 and PGroonga 4.1.1. Do not copy upstream binaries,
external daemons, or system libraries into these packages.

## Reproducing the builds

The RPM repository holds the input manifests and bundle.py under
`bin/ivorysql-contrib/`. Run that script with Python 3.11+ and GNU tar.
Pass 18 or 19, the source archive directory, and the extracted sources/
directory of ivorysql-18-contrib-5.6-sources-pgroonga-4.1.1.tar.gz for
older inputs. Both formats consume the same generated archives. For example

```sh
python3 bin/ivorysql-contrib/bundle.py 19 /path/to/src /path/to/old/sources --output /path/to/output
```

Each archive includes projects.txt, checksums, source roots, and exact control
and module lists. RPM Source1 and Source2 are the shared build script and
this document, also carried in the DEB recipe. Run make ivorysql-18-contrib
or make ivorysql-19-contrib in the corresponding build tree after supplying
the inputs. Use cargo-pgrx 0.19.2 for vectorscale on PG18 and 0.20.1 for
anon on PG19. On x86-64 vectorscale requires AVX2 and FMA. PGroonga uses
Groonga 16.2.0 except on Debian 12, which uses 16.0.5.

IvorySQL 6.0 adds tdhasrowid before the compact attributes in TupleDescData.
For anon only, bindgen receives a copy of the catalog declaration with
two-byte alignment. The build verifies all attribute offsets against the
original server headers and compares OIDs by value in a local copy of pgrx.
The server installation, shared Cargo cache and upstream SQL are unchanged.

## Source inputs

| Project | PG18 | PG19 |
| --- | --- | --- |
| age | age-1.7.0-pg18.tar.gz | age-PG19-d03d1cb07aab.tar.gz |
| anon | — | postgresql_anonymizer-3.4.0.tar.gz |
| ddlx | pgddl-0.31.tar.gz | pgddl-0.32.tar.gz |
| http | pgsql-http-1.7.1.tar.gz | pgsql-http-1.7.2.tar.gz |
| pg_bigm | pg_bigm-1.2-20250903.tar.gz | pg_bigm-1.2-20261118.tar.gz |
| pg_bulkload | pg_bulkload-VERSION3_1_23.tar.gz | — |
| pg_cron | pg_cron-1.6.7.tar.gz | pg_cron-1.6.8.tar.gz |
| pg_curl | pg_curl-2.4.5.tar.gz | pg_curl-2.5.0.tar.gz |
| pg_hint_plan | pg_hint_plan-REL18_1_8_0.tar.gz | pg_hint_plan-REL19_1_9_0.tar.gz |
| pg_jieba | ivy_jieba-d0ffac8.tar.gz | ivy_jieba-d0ffac8.tar.gz |
| pg_partman | pg_partman-5.4.2.tar.gz | pg_partman-5.5.1.tar.gz |
| pg_profile | pg_profile-4.11.tar.gz | pg_profile-4.16.tar.gz |
| pg_readonly | pg_readonly-1.0.6.tar.gz | pg_readonly-1.0.6.tar.gz |
| pg_repack | percona-pg_repack-1.5.3.tar.gz | percona-pg_repack-1.5.3.tar.gz |
| pg_show_plans | pg_show_plans-2.1.8.tar.gz | pg_show_plans-2.1.8.tar.gz |
| pg_stat_monitor | pg_stat_monitor-2.3.2.tar.gz | pg_stat_monitor-2.4.1.tar.gz |
| pg_textsearch | pg_textsearch-1.2.0.tar.gz | pg_textsearch-1.6.0.tar.gz |
| pg_track_settings | — | pg_track_settings-2.1.2.tar.gz |
| pgagent | pgagent-4.2.3.tar.gz | pgagent-4.2.3.tar.gz |
| pgaudit | pgaudit-18.0.tar.gz | pgaudit-19.0.tar.gz |
| pgnodemx | pgnodemx-1.7.tar.gz | — |
| pgroonga | pgroonga-4.1.1.tar.gz | pgroonga-4.1.1.tar.gz |
| pgrouting | pgrouting-3.8.0.tar.gz | pgrouting-4.0.3.tar.gz |
| pgtt | pgtt-4.5.tar.gz | pgtt-4.6.tar.gz |
| plpgsql_check | plpgsql_check-2.8.11.tar.gz | plpgsql_check-2.11.3.tar.gz |
| postgis | postgis-3.5.4.tar.gz | postgis-3.7.0.tar.gz |
| redis_fdw | redis_fdw-20a4c07.tar.gz | redis_fdw-2.0+git20260808.ff37a7c8.tar.gz |
| set_user | percona-pgaudit18_set_user-4.2.0.tar.gz | set_user-4.3.0.tar.gz |
| system_stats | system_stats-4.0.tar.gz | system_stats-4.0.tar.gz |
| vector | pgvector-1.0.0.tar.gz | — |
| vectorscale | pgvectorscale-0.9.1.tar.gz | — |
| wal2json | wal2json-2.6.tar.gz | wal2json-2.7.tar.gz |
| zhparser | zhparser-2.3.tar.gz | zhparser-2.3.tar.gz |
