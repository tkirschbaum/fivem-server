# rp_bank

Bankfilialen, Geldautomaten, Bankkarten und Überweisungen. Entscheidungen von Tobias, 31.12.2026.

## Einrichten

In der `server.cfg` nach `rp_core` (ab 1.2.0) und `rp_inventory` (ab 1.3.0): `ensure rp_bank`. Die Tabelle `bank_accounts` legt das Skript selbst an.
Filialen, Limit, Kartenpreis: `shared/config.lua`. Taste (änderbar): `E`.

## Regeln

- **Filiale:** Kontostand, letzte 50 Buchungen, abheben, einzahlen, überweisen, Karte. Ohne Karte und ohne Limit.
- **Automat** (alle in der Spielwelt): Kontostand und abheben, nur mit Bankkarte und PIN. Höchstens 20.000 $ pro Tag und Konto, eine neue Karte ändert daran nichts.
- **Bankkarte:** Item `bank_card` mit `meta { card, account, name }`. Die erste ist kostenlos, Ersatz kostet 100 $ und macht die alte sofort ungültig. Wer Karte und PIN hat, hebt vom Konto des Besitzers ab, auch wenn der offline ist.
- **PIN:** 3 falsche Versuche sperren die Karte. Eine neue PIN in der Filiale schaltet sie frei. Gespeichert wird nur ein Hash.
- **IBAN** (Kontonummer): 8 Ziffern, bekommt jeder Charakter von selbst. Überweisen klappt auch an Charaktere, die nicht im Spiel sind.
- **Geld** liegt nur in `rp_core`. Jede Buchung ist eine Transaktion. Die Gründe `Geldautomat: Abhebung` und `Überweisung an/von <Nummer>` nicht ändern: Daran hängen Tageslimit und Buchungsliste.
- Orte von Automaten kennt der Server nicht. Er prüft Karte, PIN und Limit.

## Server: `exports.rp_bank:<Name>(...)`

Alles wartet auf die Datenbank. Fehler kommen als `false, 'fehlercode'`.

| Funktion | Ergebnis |
|---|---|
| `GetAccount(characterId)` | `{characterId, number, name}` |
| `FindAccount(nummer)` | wie oben |
| `Transfer(characterId, nummer, betrag, zweck)` | true. Zweck höchstens 60 Bytes, darf fehlen. Ob der Spieler das darf, prüft das aufrufende Skript. |
| `RegisterCompanyAccount(nummer, name, empfang)` | Konto für Behörde oder Firma, Nummer 10000000 bis 19999999. Bei jeder Überweisung läuft `empfang({characterId, name, number, amount, purpose})`. Liefert es nicht `true`, bekommt der Absender sein Geld zurück (`company_unreachable`). Nach einem Neustart von rp_bank neu anmelden. Vorbild: `rp_emergency/server/payments.lua`. |
| `GetHistory(characterId, anzahl)` | neueste zuerst: `{id, delta, balance, time, text, purpose}`, `time` in Sekunden |
| `GetOverview(characterId, anzahl)` | `{name, number, balance, history}`, auch offline |
| `CheckPin(characterId, pin)` | true oder `no_card, wrong_pin, card_blocked, invalid_pin`. Zählt Fehlversuche wie am Automaten. |
| `GetCards(src)` | Karten, die der Spieler bei sich hat: `{id, name, number}` (wartet nicht) |
| `GetContactlessLimit()` | bis zu diesem Betrag geht es ohne PIN (100 $) |
| `PayByCard(src, itemId, pin, betrag, grund)` | true und Charakter-ID des Kontos. Prüft Karte, Sperre und PIN. `pin` darf bis zum Limit nil sein. Fehler: `no_card, card_invalid, card_blocked, pin_required, wrong_pin, invalid_pin, insufficient_funds, database_error`. Erstatten mit `Core.AddMoneyTo(charakterId, 'bank', ...)`. |

Löhne brauchen dieses Skript nicht, sie buchen mit `Core.RemoveMoney/AddMoney(src, 'bank', ...)`. An Charaktere, die offline sind: `Core.TransferBetween`.

Tests: `tests/rp_bank`.
