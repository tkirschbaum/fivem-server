# rp_voice

Sprechen im Spiel und am Telefon. Nutzt den Sprachchat, der in FiveM eingebaut ist. Niemand braucht TeamSpeak oder ein Plugin.

## Einrichten

In der `server.cfg` nach `rp_core`: `ensure rp_voice`. Die nötigen Voice-Einstellungen setzt das Skript selbst.
Jeder Spieler braucht unter `Einstellungen > Sprachchat` einen aktiven Sprachchat und das richtige Mikrofon.

## Regeln

- `F2` (änderbar) schaltet zwischen Flüstern, Normal und Rufen um, im Rad wählt man direkt. `GetModes()` liefert die Reichweiten (`label`, `active`). `rp_hud` zeigt die Reichweite, das Mikrofon wird beim Sprechen grün.
- Im Gespräch hören sich die Teilnehmer überall. Wer daneben steht, hört nur die Person neben sich.
- Stehen Gesprächspartner näher als 4 m beieinander, klingt die Stimme normal.
- Reichweiten und Lautstärke: `shared/config.lua`.

## Server: `exports.rp_voice:<Name>(...)`

| Funktion | Ergebnis |
|---|---|
| `StartCall({src, src, ...})` | Gesprächs-ID. Jeder ist in höchstens einem Gespräch, ein altes verlässt er dabei. |
| `JoinCall(id, src)` | true |
| `LeaveCall(src)` | true. Ein leeres Gespräch endet von selbst. |
| `EndCall(id)` | true |
| `GetCall(src)` | ID oder false |

Gespräche enden, wenn das Skript stoppt, das sie gestartet hat. Anrufe immer über `rp_phone` führen, diese Funktionen sind für Funk und Ähnliches gedacht.
Funk mit Sprechtaste gibt es noch nicht: Im Gespräch wird immer übertragen.

## Client

- `exports.rp_voice:GetState()`: `{label, talking}`, Event `rp_voice:client:changed` mit denselben Werten
- `exports.rp_voice:SetCallMuted(true/false)`: stumm für das Gespräch, nicht für die Umgebung

Technik: Mumble in FiveM. Laut FiveM-Dokumentation wird es nur in der Ausgabe für GTA V Enhanced abgelöst. Dann ist nur dieses Skript anzupassen.
