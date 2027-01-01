-- Was das Spiel selbst anzeigt: eigene Elemente ausblenden und Platz für das HUD messen
Screen = {}

-- GTA zeigt unten rechts eigene Namen, dort liegen jetzt Tacho und Straße.
-- 3, 4: Geld | 6, 8: Fahrzeugname, Klasse | 7, 9: Gebiet, Straße | 13: Geldänderung
local COMPONENTS = { 3, 4, 6, 7, 8, 9, 13 }

local MAP_BOTTOM = 0.002 -- Unterkante der Karte laut frontend.xml des Spiels
local RIGHT, BOTTOM = string.byte('R'), string.byte('B')

local minimap

-- Ränder als Anteil des Bildschirms. Berücksichtigt Seitenverhältnis und Sicherheitsabstand der Spieloptionen.
function Screen.layout()
    SetScriptGfxAlign(RIGHT, BOTTOM)
    local right, bottom = GetScriptGfxPosition(0.0, MAP_BOTTOM)
    ResetScriptGfxAlign()
    return 1.0 - right, 1.0 - bottom
end

-- Einmal vor hideNative. Ohne das kurze Umschalten übernimmt die Karte die Änderung nicht sauber.
function Screen.prepare()
    minimap = RequestScaleformMovie('minimap')
    SetRadarBigmapEnabled(true, false)
    Wait(0)
    SetRadarBigmapEnabled(false, false)
end

-- Jedes Bild aufrufen
function Screen.hideNative()
    for _, id in ipairs(COMPONENTS) do HideHudComponentThisFrame(id) end
    if HasScaleformMovieLoaded(minimap) then
        -- Typ 3 (Golf) hat keine Balken für Leben und Rüstung unter der Karte.
        BeginScaleformMovieMethod(minimap, 'SETUP_HEALTH_ARMOUR')
        ScaleformMovieMethodAddParamInt(3)
        EndScaleformMovieMethod()
    end
end
