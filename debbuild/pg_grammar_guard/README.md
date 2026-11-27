# pg_grammar_guard 0.4.10

Source: [official v0.4.10 tag archive](https://codeload.github.com/Manuelreyesbravo/pg_grammar_guard/tar.gz/refs/tags/v0.4.10).
The official archive is used unchanged.
SHA256: `25f2794cf9a1f71ee8c7f99d9e1f47dfd8b38b426db840b3815eeabe1890f3a4`.
License: Apache-2.0.

PostgreSQL targets: 15, 16, 17, 18, 19.

pg_grammar_guard builds GBNF grammars and JSON Schema from PostgreSQL
catalog identifiers and detects changes to approved grammar definitions.
It requires pg_living_assertions 0.5.9 or later to store and check approved baselines.
Constraining identifiers does not establish query semantic correctness.
