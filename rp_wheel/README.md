# rp_wheel 1.1.0

Das Rad für alle Spieler. **Alt** öffnet und schließt es, man kann dabei weiterlaufen. Die Mitte oder Rechtsklick geht zurück, Esc schließt. Ausgegraute Felder zeigen in der Mitte, warum sie gerade nicht gehen.

Braucht rp_inventory 1.13.0 und rp_voice 1.1.0. In der server.cfg steht `ensure rp_wheel` vor `ensure rp_emergency`. Papiere, Geldbeträge und Gesten stehen in `shared/config.lua`.

## Was jeder hat
- **Person** (jemand steht bis 3 m neben dir): Papiere zeigen, Geld geben, Gegenstand geben.
- **Fahrzeug:** auf- und abschließen, Kofferraum, Türen und Hauben, drinnen auch Motor und Platz wechseln.
- **Ich:** Gesten (X beendet sie), Inventar, Handy, Sprachreichweite.
- **Job:** kommt vom Skript des Berufs: Polizei und Rettungsdienst (`job`, rp_emergency), freie Berufe (`work`, rp_jobs).

## Eigene Kategorie (Client)
```lua
local function register()
    exports.rp_wheel:Register('job', {
        label = 'Job', icon = 'badge', order = 40,
        -- context = { person = Server-ID oder false, vehicle = Netz-ID oder false, entity, seated, driving }
        entries = function(context)
            if not meinBeruf then return false end                       -- Kategorie ausblenden
            if not imDienst then return false, 'Du bist nicht im Dienst' end -- ausgrauen mit Grund
            return {
                { id = 'heal', label = 'Versorgen', icon = 'heart', off = not context.person and 'Niemand steht neben dir' or nil },
                { id = 'mehr', label = 'Mehr', icon = 'next', entries = { { id = 'x', label = 'Unterpunkt' } } },
            }
        end,
        select = function(id, context) end, -- das Rad ist dann schon zu
    })
end
AddEventHandler('rp_wheel:client:ready', register) -- auch nach einem Neustart des Rads
CreateThread(function() Wait(1000) if GetResourceState('rp_wheel') == 'started' then register() end end)
```
`entries` läuft viermal in der Sekunde, solange das Rad offen ist: nicht darin warten. Immer `false` statt `nil` liefern. Ids dürfen sich innerhalb einer Kategorie nicht wiederholen. Jede Kategorie-Id gibt es einmal; `job` und `work` sind vergeben, ein neuer Beruf braucht eine eigene Id mit dem Text „Job“ und liefert `false`, solange man ihn nicht hat. Das Rad fragt nur: Ob jemand etwas darf, prüft der Server des jeweiligen Skripts.

Weitere Exports: `IsOpen()`, `Close()`, `SetBlocked(true/false)` (zum Beispiel bei Handschellen). Symbole: alle aus `rp_ui` und die in `web/app.js`.
