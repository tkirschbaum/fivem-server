Config = {}

Config.Key = 'LMENU'          -- Alt, jeder Spieler kann sie in den Einstellungen ändern
Config.PersonReach = 3.0      -- so nah muss eine Person stehen, in Metern
Config.VehicleReach = 5.0

Config.Cash = { 50, 100, 500, 1000 } -- Beträge bei "Geld geben"

-- Papiere zum Vorzeigen. Wer eines nicht hat, sieht es nicht im Rad.
Config.Papers = {
    { item = 'id_card', label = 'Ausweis zeigen', icon = 'card' },
    { item = 'driver_license', label = 'Führerschein zeigen', icon = 'car' },
    { item = 'weapon_license', label = 'Waffenschein zeigen', icon = 'shield' },
}

-- loop: bleibt, bis man X drückt | move: man kann dabei laufen | scenario: fertige Bewegung des Spiels
Config.Animations = {
    { id = 'handsup', label = 'Hände hoch', icon = 'handsup', dict = 'missminuteman_1ig_2', clip = 'handsup_base', loop = true, move = true },
    { id = 'wave', label = 'Winken', icon = 'hand', dict = 'friends@frj@ig_1', clip = 'wave_a', move = true },
    { id = 'salute', label = 'Salutieren', icon = 'shield', dict = 'anim@mp_player_intuppersalute', clip = 'idle_a', move = true },
    { id = 'arms', label = 'Arme verschränken', icon = 'user', dict = 'amb@world_human_hang_out_street@female_arms_crossed@base', clip = 'base', loop = true, move = true },
    { id = 'lean', label = 'Anlehnen', icon = 'lean', scenario = 'WORLD_HUMAN_LEANING' },
    { id = 'sit', label = 'Hinsetzen', icon = 'sit', scenario = 'WORLD_HUMAN_PICNIC' },
    { id = 'cheer', label = 'Jubeln', icon = 'heart', scenario = 'WORLD_HUMAN_CHEERING' },
}
