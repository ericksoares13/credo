# Resultados no ExSmell-Gold

Gerado por `mix credo.smells.eval --markdown` em 2026-12-10, commit `a027ae08`.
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
| Complex Extractions in Clauses | refined | MIX ∧ CXC ≥ MID | 50/50 | 9/1696 | 84.7% | 91.7% | 32/1677 | 54.9% |
| Code Organization by Process | refined | GS ∧ ¬RTP ∧ PHR ≥ HIGH | 50/50 | 8/1696 | 86.2% | 92.6% | 3/1677 | 82.0% |
| Unsupervised Process | refined | LONG ∧ ¬SUP | 50/50 | 2/1696 | 96.2% | 98.0% | 59/1677 | 45.0% |
| Large Code Generation by Macros | refined | QS ≥ MID ∧ ILQ ≥ LOW | 50/50 | 0/1696 | 100.0% | 100.0% | 0/1677 | 100.0% |
| Untested Polymorphic Behaviors | refined | COE | 24/50 | 9/1696 | 72.7% | 57.8% | 84/1677 | 20.5% |
| "Use" Instead of "Import" | refined | NOPT ∧ PROP ∧ ¬NEED | 49/49 | 0/1696 | 100.0% | 100.0% | 0/1678 | 100.0% |
| Agent Obsession | refined | ADA ≥ MID | 50/50 | 0/1696 | 100.0% | 100.0% | 0/1677 | 100.0% |
| GenServer Envy | refined | AWK ∨ PRL | 50/50 | 2/1696 | 96.2% | 98.0% | 22/1677 | 67.6% |
| Unrelated Multi-Clause Function | refined | ¬CBK ∧ NTY ≥ MID ∧ MCS ≥ MID | 47/50 | 0/1696 | 100.0% | 96.9% | 0/1677 | 100.0% |
| Large Messages | refined | VOL ∨ LOAD | 47/50 | 14/1696 | 77.0% | 84.7% | 19/1677 | 58.8% |
