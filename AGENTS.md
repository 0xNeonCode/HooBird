# HooBird — Agenten

HooBird ist ein experimenteller Familien-Messenger-Prototyp auf Matrix. Kein Store-Release, keine Beta, nicht für echte Personen.

Lies zuerst `docs/cloud-nachtlauf.md`. Die Regeln dort gelten für jeden Cloud-Lauf.

## Cursor Cloud specific instructions

- Arbeitsbranch: `local/voice-record`. Nicht `main`. Nicht `cursor/android-v1-milestone-1872`.
- [PR 2](https://github.com/0xNeonCode/HooBird/pull/2) nicht mergen und nicht verändern.
- `cursor/android-v1-milestone-1872` nicht pushen.
- Nachtarbeit auf `cloud/nacht-2026-12-25`, ab `local/voice-record`. Auftrag in `docs/cloud-nachtlauf.md`: QR härten, Sprach- und Chat-Tests, lokaler Stack, Doku, QR-Risikoanalyse, Bericht, PR. PR nur gegen `local/voice-record`. Nicht mergen. Kein APK in dieser Nacht.
- Flutter im PATH: `$HOME/flutter/bin`, Soll-Version 3.47.9.
- Keine Secrets, keine Testkonten, keine Keystores ins Repo, in Logs oder in den Chat.
- Kein Merge, kein Release, kein Deploy, kein Store.
- Xiaomi, USB und `~/Downloads/HooBird-TEST-ACCOUNTS.txt` sieht die Cloud nicht. Geräteabnahme nicht als erledigt markieren.
