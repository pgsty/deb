# pg_living_assertions 0.5.12

Source: [official v0.5.12 tag archive](https://codeload.github.com/Manuelreyesbravo/pg_living_assertions/tar.gz/refs/tags/v0.5.12).
The official archive is used unchanged.
SHA256: `ad94782e97c7f77654520917fd69c3b398d21a5af0a7d8550fb4567ff85a4035`.
License: Apache-2.0.

PostgreSQL targets: 15, 16, 17, 18, 19.

pg_living_assertions stores SQL checks, their results, verification times
and assertion replacement history. Checks run on demand in a read-only
subtransaction that is always rolled back. This is not a per-write SQL ASSERTION constraint.
