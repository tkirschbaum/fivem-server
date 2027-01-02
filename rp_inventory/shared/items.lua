-- Alle Items des Servers. Neue Items hier eintragen, Bild dazu in web/icons.js.
--
-- label, description, weight (Gramm)
-- stack      so viele passen auf einen Platz (Standard 1)
-- size       small    passt in die Hosentasche
--            handgun  passt in die Hosentasche, dort höchstens Config.PocketHandguns
--            large    braucht einen Rucksack oder eine Dufflebag
--            long     braucht eine Dufflebag
--            hands    trägt man in den Händen, höchstens Config.HandItems, passt in keine Tasche
-- bagFirst   neue kommen zuerst in die Tasche, erst dann in die Hosentasche
-- belt       passt in den Waffengurt
-- document   passt ins Portemonnaie
-- key        passt an den Schlüsselbund
-- bucket     passt in den Kübel, neue kommen zuerst dorthin
-- personal   bleibt beim Tod erhalten
-- fixed      verlässt den Besitzer nie
-- equip      Platz am Körper: hat, glasses, top, legs, shoes, vest, bag, belt
-- slots      Item hat eigene Plätze (Taschen). holds = erlaubte Größen
-- weapon     Waffe von GTA. clip = Magazin, ammo = passendes Munitions-Item
-- use        Benutzen: label, time (ms), hunger, thirst, heal, uses (so oft benutzbar), needs (Item, das dabei sein muss), anim
--            external = true: ein anderes Skript macht das, Server-Event rp_inventory:server:use (src, item)
Items = {
    -- Persönliches
    wallet = { label = 'Portemonnaie', description = 'Für Bargeld, Ausweis und Karten. Gehört dir und bleibt bei dir.', weight = 100, size = 'small', slots = 3, personal = true, fixed = true },
    phone = { label = 'Smartphone', description = 'Nummer, Kontakte und Nachrichten sind auf dem Gerät gespeichert.', weight = 200, size = 'small', personal = true, use = { label = 'Öffnen', external = true } },
    keys = { label = 'Schlüssel', description = 'Hängt am Schlüsselbund. Wer ihn hat, kann das Fahrzeug aufschließen und fahren.', weight = 50, size = 'small', key = true, personal = true },
    home_key = { label = 'Hausschlüssel', description = 'Hängt am Schlüsselbund. Wer ihn hat, kommt hinein.', weight = 50, size = 'small', key = true, personal = true },
    id_card = { label = 'Ausweis', description = 'Dein Personalausweis. Beim Vorzeigen sehen ihn alle direkt neben dir.', weight = 5, size = 'small', document = true, personal = true, use = { label = 'Vorzeigen' } },
    driver_license = { label = 'Führerschein', description = 'Beim Vorzeigen sehen ihn alle direkt neben dir.', weight = 5, size = 'small', document = true, personal = true, use = { label = 'Vorzeigen' } },
    weapon_license = { label = 'Waffenschein', description = 'Erlaubt den Kauf von Schusswaffen. Gilt nur für die Person, die darauf steht. Beim Vorzeigen sehen ihn alle direkt neben dir.', weight = 5, size = 'small', document = true, personal = true, use = { label = 'Vorzeigen' } },
    bank_card = { label = 'Bankkarte', description = 'Für jeden Geldautomaten. Du brauchst dazu die PIN.', weight = 5, size = 'small', document = true, personal = true },
    cash = { label = 'Bargeld', description = 'Loses Bargeld. Im Portemonnaie ist es sicherer.', weight = 0, stack = 1000000, size = 'small', use = { label = 'Einstecken' } },

    -- Kleinzeug
    cigarettes = { label = 'Zigaretten', description = 'Redwood. Zum Anzünden brauchst du ein Feuerzeug.', weight = 25, size = 'small', use = { label = 'Rauchen', uses = 20, needs = 'lighter', scenario = 'WORLD_HUMAN_SMOKING', time = 15000 } },
    papers = { label = 'Papes', description = 'Lange Blättchen zum Drehen.', weight = 10, stack = 5, size = 'small' },
    dirty_money = { label = 'Schwarzgeld', description = 'Scheine, die in keinem Laden und auf keiner Bank jemand haben will.', weight = 0, stack = 1000000, size = 'small' },
    -- Labore und Schwarzhändler, siehe rp_gangs
    hack_device = { label = 'Hack-Gerät', description = 'Selbst gebaut. Öffnet Türen mit Tastenfeld, wenn man schnell genug ist.', weight = 400, size = 'small' },
    chemicals = { label = 'Chemikalien', description = 'Ein Kanister ohne Etikett. Besser nicht daran riechen.', weight = 2000, stack = 5, size = 'large' },
    coca_leaves = { label = 'Kokablätter', description = 'Frisch vom Strauch gepflückt.', weight = 200, stack = 20, size = 'large' },
    counterfeit_paper = { label = 'Blankopapier', description = 'Fühlt sich fast an wie echte Scheine.', weight = 300, stack = 10, size = 'large' },
    counterfeit_ink = { label = 'Druckfarbe', description = 'Grün und Schwarz, zwei kleine Flaschen.', weight = 250, stack = 10, size = 'small' },
    card_blanks = { label = 'Blankokarten', description = 'Weiße Karten für Dokumente aller Art.', weight = 50, stack = 20, size = 'small' },
    weed_bag = { label = 'Weed', description = 'Ein Tütchen, fertig abgepackt.', weight = 30, stack = 20, size = 'small' },
    -- Anbau, siehe rp_weed. Die Gießkanne trägt meta.water
    weed_seed = { label = 'Hanfsamen', description = 'Ein Samen, eine Pflanze. Braucht einen Topf, Erde und Wasser.', weight = 2, stack = 50, size = 'small' },
    plant_pot = { label = 'Blumentopf', description = 'Lässt sich überall aufstellen und immer wieder bepflanzen.', weight = 500, stack = 10, size = 'large', use = { label = 'Aufstellen', external = true } },
    soil = { label = 'Blumenerde', description = 'Ein kleiner Sack, reicht für eine Pflanze.', weight = 1000, stack = 10, size = 'large' },
    watering_can = { label = 'Gießkanne', description = 'Beim Benutzen wird sie gefüllt: im Haus am Hahn, draußen am Wasser oder aus einer Flasche.', weight = 800, size = 'large', use = { label = 'Füllen', external = true } },
    weed_bud = { label = 'Hanfblüten', description = 'Frisch geerntet. Mit Tütchen lassen sie sich abpacken.', weight = 15, stack = 50, size = 'small', bagFirst = true, use = { label = 'Abpacken', external = true } },
    zip_bag = { label = 'Tütchen', description = 'Kleine Plastiktüten mit Verschluss.', weight = 1, stack = 100, size = 'small' },
    -- graded: meta.quality 1 gestreckt, 2 gut, 3 rein. Gleiche Güte stapelt sich, siehe rp_gangs
    meth_bag = { label = 'Meth', description = 'Blaue Kristalle in einem Tütchen.', weight = 30, stack = 20, size = 'small', graded = true },
    meth_tray = { label = 'Methplatte', description = 'Auf dem Blech ausgekühlt und hart wie Glas. Muss noch zerschlagen werden.', weight = 1500, size = 'large', graded = true },
    meth_crystal = { label = 'Methkristalle', description = 'Grob zerschlagen, noch nicht abgewogen.', weight = 30, stack = 50, size = 'small', bagFirst = true, graded = true },
    coca_paste = { label = 'Kokapaste', description = 'Zäh und scharf riechend. Muss auf einem Blech trocknen.', weight = 400, stack = 10, size = 'large' },
    coke_powder = { label = 'Kokapulver', description = 'Fein und trocken, bereit für die Presse.', weight = 300, stack = 10, size = 'large' },
    drying_tray = { label = 'Blech', description = 'Ein tiefes Blech zum Trocknen und Auskühlen. Lässt sich immer wieder verwenden.', weight = 600, stack = 5, size = 'large' },
    tape = { label = 'Paketklebeband', description = 'Eine Rolle, reicht für ein Paket.', weight = 100, stack = 10, size = 'small', bagFirst = true },
    scissors = { label = 'Schere', description = 'Schneidet Säcke auf und Blüten ab.', weight = 120, size = 'small' },
    mallet = { label = 'Holzhammer', description = 'Zerschlägt, was hart und spröde ist.', weight = 900, size = 'large' },
    gas_mask = { label = 'Gasmaske', description = 'Wer sie dabeihat, setzt sie im Methlabor von selbst auf.', weight = 700, size = 'large' },
    coke_brick = { label = 'Koks', description = 'Ein gepresster Block, in Folie und Klebeband gewickelt.', weight = 1000, stack = 5, size = 'large' },
    counterfeit_money = { label = 'Falschgeld', description = 'Ein Bündel gefälschter Scheine. Im Laden fällt das sofort auf.', weight = 100, stack = 10, size = 'small' },
    fake_passport = { label = 'Gefälschter Pass', description = 'Noch ohne Namen. Hehler zahlen gut dafür.', weight = 40, stack = 10, size = 'small' },
    lockpick = { label = 'Dietrich', description = 'Öffnet einfache Schlösser, wenn man ein ruhiges Händchen hat. Bricht gern ab.', weight = 30, stack = 5, size = 'small' },
    lighter = { label = 'Feuerzeug', description = 'Macht Feuer.', weight = 20, size = 'small' },
    snack = { label = 'Schokoriegel', description = 'Ein Meteorite. Passt in jede Tasche.', weight = 50, stack = 5, size = 'small', use = { label = 'Essen', hunger = 12, time = 3000, anim = 'eat', prop = 'prop_choc_meto' } },
    bandage = { label = 'Verband', description = 'Hilft bei kleinen Wunden.', weight = 50, stack = 5, size = 'small', use = { label = 'Anlegen', heal = 25, time = 5000, anim = 'heal' } },

    -- Getränke passen in Hosentasche und Tasche
    water = { label = 'Wasser', description = 'Eine Flasche stilles Wasser.', weight = 500, stack = 5, size = 'small', bagFirst = true, use = { label = 'Trinken', thirst = 40, time = 4000, anim = 'drink', prop = 'prop_ld_flow_bottle' } },
    ecola = { label = 'eCola', description = 'Süß, kalt und klebrig.', weight = 350, stack = 5, size = 'small', bagFirst = true, use = { label = 'Trinken', thirst = 30, time = 4000, anim = 'drink', prop = 'prop_ecola_can' } },

    -- Größeres
    sandwich = { label = 'Sandwich', description = 'Mit Käse, Salat und Tomate.', weight = 250, stack = 5, size = 'large', use = { label = 'Essen', hunger = 35, time = 5000, anim = 'eat', prop = 'prop_sandwich_01' } },
    medkit = { label = 'Verbandskasten', description = 'Versorgt auch schwere Wunden.', weight = 1500, size = 'large', use = { label = 'Benutzen', heal = 100, time = 10000, anim = 'heal' } },
    forceps = { label = 'Pinzette', description = 'Aus Edelstahl. Der Rettungsdienst holt damit Kugeln heraus.', weight = 60, size = 'small' },
    suture_kit = { label = 'Nahtset', description = 'Nadel, Faden und Schere, steril verpackt. Für den Rettungsdienst.', weight = 80, stack = 5, size = 'small' },
    splint = { label = 'Schiene', description = 'Hält einen gebrochenen Arm oder ein Bein ruhig. Für den Rettungsdienst.', weight = 300, stack = 5, size = 'large' },
    burn_gel = { label = 'Brandsalbe', description = 'Kühlt Verbrennungen. Für den Rettungsdienst.', weight = 100, stack = 5, size = 'small' },
    painkillers = { label = 'Schmerztabletten', description = 'Danach spürst du eine Weile nichts. Ein Bruch heilt davon nicht.', weight = 30, stack = 5, size = 'small', use = { label = 'Nehmen', external = true } },
    medical_bill = { label = 'Krankenhausrechnung', description = 'Hier stehen IBAN und Verwendungszweck für die Überweisung.', weight = 5, size = 'small', document = true, personal = true, use = { label = 'Ansehen', external = true } },
    police_ticket = { label = 'Strafzettel', description = 'Hier stehen IBAN und Verwendungszweck für die Überweisung. Nach Ablauf der Frist sucht dich die Polizei.', weight = 5, size = 'small', document = true, personal = true, use = { label = 'Ansehen', external = true } },
    handcuffs = { label = 'Handschellen', description = 'Aus Stahl. Benutzen kann sie nur die Polizei im Dienst.', weight = 300, size = 'small', belt = true },
    ducttape = { label = 'Klebeband', description = 'Hält fast alles.', weight = 200, stack = 5, size = 'large' },

    -- Werkzeug und Fundstücke, siehe rp_gathering
    pickaxe = { label = 'Spitzhacke', description = 'Damit baust du im Steinbruch Erze ab.', weight = 3000, size = 'large' },
    coal = { label = 'Kohle', description = 'Brennt lange. Der Erzankauf in der Gießerei nimmt sie.', weight = 700, stack = 10, size = 'large', bucket = true },
    iron_ore = { label = 'Eisenerz', description = 'Schwer und rostrot. Der Erzankauf in der Gießerei nimmt es.', weight = 700, stack = 10, size = 'large', bucket = true },
    copper_ore = { label = 'Kupfererz', description = 'Mit grünem Belag. Der Erzankauf in der Gießerei nimmt es.', weight = 700, stack = 10, size = 'large', bucket = true },
    silver_ore = { label = 'Silbererz', description = 'Feine Silberadern im Gestein. Nicht ganz häufig.', weight = 700, stack = 10, size = 'large', bucket = true },
    gold_ore = { label = 'Golderz', description = 'Echtes Gold im Quarz. Selten.', weight = 700, stack = 10, size = 'large', bucket = true },
    raw_emerald = { label = 'Rohsmaragd', description = 'Ungeschliffen und noch im Gestein. Sehr selten.', weight = 700, stack = 10, size = 'large', bucket = true },
    raw_diamond = { label = 'Rohdiamant', description = 'Der seltenste Fund im Steinbruch.', weight = 700, stack = 10, size = 'large', bucket = true },

    -- In den Händen
    bucket = { label = 'Kübel', description = 'Für Kohle, Erze und Edelsteine. Du trägst ihn in den Händen, samt Inhalt.', weight = 800, size = 'hands', slots = 10, model = 'prop_bucket_01a' },
    parcel = { label = 'Paket', description = 'Gehört zu einer Liefertour und muss an die richtige Haustür. Du trägst es in den Händen.', weight = 4000, size = 'hands', model = 'prop_cs_cardbox_01' },

    -- Taschen und Ausrüstung
    backpack = { label = 'Rucksack', description = 'Für alles, was nicht in die Hosentasche passt. Langwaffen passen nicht hinein.', weight = 1200, size = 'large', equip = 'bag', slots = 20, holds = { small = true, handgun = true, large = true }, model = 'prop_michael_backpack' },
    dufflebag = { label = 'Dufflebag', description = 'Größer als ein Rucksack. Hier passen auch Langwaffen hinein.', weight = 1500, size = 'large', equip = 'bag', slots = 30, holds = { small = true, handgun = true, large = true, long = true }, model = 'prop_cs_heist_bag_02' },
    weapon_belt = { label = 'Waffengurt', description = 'Für Pistole, Magazine und Werkzeug.', weight = 600, size = 'large', equip = 'belt', slots = 6 },
    vest = { label = 'Schutzweste', description = 'Fängt Treffer ab, bis sie verbraucht ist.', weight = 3000, size = 'large', equip = 'vest' },

    -- Kleidung. Welche es genau ist, steht im einzelnen Item (meta).
    hat = { label = 'Kopfbedeckung', description = 'Zum Anziehen.', weight = 150, size = 'large', equip = 'hat', clothing = true },
    glasses = { label = 'Brille', description = 'Zum Anziehen.', weight = 40, size = 'small', equip = 'glasses', clothing = true },
    top = { label = 'Oberteil', description = 'Zum Anziehen.', weight = 400, size = 'large', equip = 'top', clothing = true },
    legs = { label = 'Hose', description = 'Zum Anziehen.', weight = 600, size = 'large', equip = 'legs', clothing = true },
    shoes = { label = 'Schuhe', description = 'Zum Anziehen.', weight = 800, size = 'large', equip = 'shoes', clothing = true },

    -- Waffen
    weapon_pistol = { label = 'Pistole', description = 'Kaliber 9 mm.', weight = 1100, size = 'handgun', belt = true, weapon = 'WEAPON_PISTOL', clip = 12, ammo = 'ammo_9mm' },
    weapon_combatpistol = { label = 'Kampfpistole', description = 'Kaliber 9 mm.', weight = 900, size = 'handgun', belt = true, weapon = 'WEAPON_COMBATPISTOL', clip = 12, ammo = 'ammo_9mm' },
    weapon_stungun = { label = 'Taser', description = 'Setzt jemanden kurz außer Gefecht.', weight = 400, size = 'handgun', belt = true, weapon = 'WEAPON_STUNGUN' },
    weapon_knife = { label = 'Messer', description = 'Scharf.', weight = 300, size = 'small', belt = true, weapon = 'WEAPON_KNIFE' },
    weapon_flashlight = { label = 'Taschenlampe', description = 'Macht Licht im Dunkeln.', weight = 300, size = 'small', belt = true, weapon = 'WEAPON_FLASHLIGHT' },
    weapon_bat = { label = 'Baseballschläger', description = 'Aus Holz.', weight = 1100, size = 'long', weapon = 'WEAPON_BAT' },
    weapon_smg = { label = 'Maschinenpistole', description = 'Kaliber 9 mm.', weight = 3000, size = 'long', weapon = 'WEAPON_SMG', clip = 30, ammo = 'ammo_9mm' },
    weapon_pumpshotgun = { label = 'Schrotflinte', description = 'Kaliber 12.', weight = 3400, size = 'long', weapon = 'WEAPON_PUMPSHOTGUN', clip = 8, ammo = 'ammo_shotgun' },
    weapon_carbinerifle = { label = 'Karabiner', description = 'Kaliber 5,56 mm.', weight = 3100, size = 'long', weapon = 'WEAPON_CARBINERIFLE', clip = 30, ammo = 'ammo_rifle' },
    weapon_assaultrifle = { label = 'Sturmgewehr', description = 'Nimmt dieselbe Munition wie der Karabiner.', weight = 4300, size = 'long', weapon = 'WEAPON_ASSAULTRIFLE', clip = 30, ammo = 'ammo_rifle' },
    ammo_9mm = { label = '9-mm-Munition', description = 'Für Pistolen und Maschinenpistole.', weight = 8, stack = 60, size = 'small', belt = true },
    ammo_shotgun = { label = 'Schrotpatronen', description = 'Für die Schrotflinte.', weight = 40, stack = 24, size = 'small', belt = true },
    ammo_rifle = { label = 'Gewehrmunition', description = 'Für Karabiner und Sturmgewehr.', weight = 12, stack = 60, size = 'small', belt = true },
}
