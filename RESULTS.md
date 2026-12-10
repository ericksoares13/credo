# Resultados no ExSmell-Gold

Gerado por `mix credo.smells.eval --markdown` em 2026-12-09, commit `7795225d`.
3423 exemplos com sintaxe válida (77 ignorados por sintaxe inválida).

Contagem por arquivo: **TP** = positivos do smell em que o check dispara; **FP** =
exemplos `smell_free` em que dispara; **precisão** = TP / (TP + FP); **F1** = média
harmônica de precisão e recall; **cross-FP** = disparos nos exemplos dos outros
smells (informativo; **prec(all)** os conta como FP). Ver `SMELLS.md`.

| Smell | Estratégia | Regra | Recall | FP | Precisão | F1 | Cross-FP | Prec(all) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Complex Branching | refined | LOC ≥ HIGH ∧ CC ≥ HIGH ∧ MBA ≥ MID | 50/50 | 0/1696 | 100.0% | 100.0% | 36/1677 | 58.1% |
| Complex else Clauses in with | refined | CEC ≥ HIGH ∨ (NES ≥ MID ∧ LEB) | 50/50 | 0/1696 | 100.0% | 100.0% | 7/1677 | 87.7% |
| Dynamic Atom Creation | refined | ATC ∧ ACF ∧ ¬BND | 50/50 | 3/1696 | 94.3% | 97.1% | 20/1677 | 68.5% |
| Modules with Identical Names | refined | DUP | 50/50 | 0/1696 | 100.0% | 100.0% | 0/1677 | 100.0% |
| Unnecessary Macros | refined | VAL ∧ ¬GEN ∧ ¬CTX | 40/50 | 0/1696 | 100.0% | 88.9% | 0/1677 | 100.0% |
| Accessing Non-Existent Map/Struct Fields | refined | NDK ≥ MID ∧ BRK ∧ ¬NIL | 31/31 | 19/1696 | 62.0% | 76.5% | 105/1696 | 20.0% |
| Alternative Return Types | refined | OPT ∧ NRS ≥ MID | 35/50 | 0/1696 | 100.0% | 82.4% | 5/1677 | 87.5% |
| Working with Invalid Data | refined | NUS ≥ MID ∧ ¬NBD | 40/50 | 81/1696 | 33.1% | 46.8% | 559/1677 | 5.9% |
| Compile-time Global Configuration | refined | ENV ∧ CT | 50/50 | 0/1696 | 100.0% | 100.0% | 0/1677 | 100.0% |
| Using App Configuration for Libraries | refined | ENV ∧ ¬BOOT ∧ OWN | 49/50 | 11/1696 | 81.7% | 89.1% | 13/1677 | 67.1% |
| Data Manipulation by Migration | refined | MIG ∧ STR ∧ WRT | 50/50 | 0/1696 | 100.0% | 100.0% | 0/1677 | 100.0% |
| Using Exceptions for Control-flow | refined | RCALL ∧ SWL | 50/50 | 0/1696 | 100.0% | 100.0% | 0/1677 | 100.0% |
