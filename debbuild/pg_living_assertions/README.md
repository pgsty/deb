# pg_living_assertions 0.5.11

Source: [official v0.5.11 tag archive](https://codeload.github.com/Manuelreyesbravo/pg_living_assertions/tar.gz/refs/tags/v0.5.11).
The official archive is used unchanged.
SHA256: `498775dd019d50724fc19d37ab4cc529180e169a17fb1b3e028c4ba9e0cd6873`.
License: Apache-2.0.

PostgreSQL targets: 15, 16, 17, 18, 19.

pg_living_assertions stores SQL checks, their results, verification times
and assertion replacement history. Checks run on demand in a read-only
subtransaction that is always rolled back. This is not a per-write SQL ASSERTION constraint.
