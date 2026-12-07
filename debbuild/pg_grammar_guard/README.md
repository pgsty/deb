# pg_grammar_guard 0.5.0

Source: [official v0.5.0 tag archive](https://codeload.github.com/Manuelreyesbravo/pg_grammar_guard/tar.gz/refs/tags/v0.5.0).
The official archive is used unchanged.
SHA256: `0b5e616ff1f66503e59f31b5e7f5b03b227885f2cbfdc366f3f2c23a1b1ce09a`.
License: Apache-2.0.

PostgreSQL targets: 15, 16, 17, 18, 19.

pg_grammar_guard builds GBNF grammars and JSON Schema from PostgreSQL
catalog identifiers and detects changes to approved grammar definitions.
It requires pg_living_assertions 0.5.9 or later to store and check approved baselines.
Constraining identifiers does not establish query semantic correctness.
