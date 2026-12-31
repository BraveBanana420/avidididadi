"""Genera assets/esercizi.json: selezione in italiano di free-exercise-db.

Uso:  python tool/genera_esercizi.py percorso/exercises.json
Il file exercises.json si scarica da
https://raw.githubusercontent.com/yuhonas/free-exercise-db/main/dist/exercises.json
(free-exercise-db, licenza Unlicense).

Attrezzi: "" = corpo libero; "a+b" = servono entrambi; "a|b" = basta uno dei due gruppi.
"""
import json
import sys

# Muscoli di free-exercise-db -> muscoli della mappa (lib/muscoli_dati.dart).
MUSCOLI = {
    'abdominals': ['abs', 'obliques'], 'abductors': ['gluteal'], 'adductors': ['adductors'],
    'biceps': ['biceps'], 'calves': ['calves'], 'chest': ['chest'], 'forearms': ['forearm'],
    'glutes': ['gluteal'], 'hamstrings': ['hamstring'], 'lats': ['upper-back'],
    'lower back': ['lower-back'], 'middle back': ['upper-back'], 'neck': ['neck'],
    'quadriceps': ['quadriceps'], 'shoulders': ['deltoids'], 'traps': ['trapezius'],
    'triceps': ['triceps'],
}
LIVELLI = {'beginner': 'principiante', 'intermediate': 'intermedio', 'expert': 'avanzato'}
MOBILITA = {'mobilita', 'rullo'}

# (id, nome, attrezzi, schema, istruzioni)
E = [
    # --- Corpo libero
    ('Pushups', 'Piegamenti sulle braccia', '', 'spinta_orizzontale', [
        'Mani a terra poco più larghe delle spalle, corpo dritto dalla testa ai talloni.',
        'Scendi piegando i gomiti a circa 45° finché il petto sfiora il pavimento.',
        'Spingi per tornare su, senza far cedere il bacino.']),
    ('Incline_Push-Up', 'Piegamenti con mani rialzate', '', 'spinta_orizzontale', [
        'Appoggia le mani su un rialzo stabile (panca, sedia, gradino), alla larghezza delle spalle.',
        'Con il corpo dritto, scendi fino a sfiorare il bordo con il petto.',
        'Spingi per tornare su. Più il rialzo è alto, più l\'esercizio è facile.']),
    ('Push-Ups_With_Feet_Elevated', 'Piegamenti con piedi rialzati', '', 'spinta_orizzontale', [
        'Piedi su un rialzo, mani a terra poco più larghe delle spalle.',
        'Mantieni il corpo dritto e scendi fino a sfiorare il pavimento con il petto.',
        'Spingi per tornare su: lavorano di più la parte alta del petto e le spalle.']),
    ('Push-Ups_-_Close_Triceps_Position', 'Piegamenti a presa stretta', '', 'spinta_orizzontale', [
        'Mani sotto il petto, vicine tra loro.',
        'Scendi tenendo i gomiti stretti lungo il corpo.',
        'Spingi per tornare su: lavorano soprattutto i tricipiti.']),
    ('Push-Up_Wide', 'Piegamenti a presa larga', '', 'spinta_orizzontale', [
        'Mani molto più larghe delle spalle, corpo dritto.',
        'Scendi finché il petto sfiora il pavimento.',
        'Spingi per tornare su: lavora di più il petto.']),
    ('Push_Up_to_Side_Plank', 'Piegamento con plank laterale', '', 'spinta_orizzontale', [
        'Esegui un piegamento.',
        'Risalendo, ruota su un fianco e porta il braccio libero verso il soffitto.',
        'Torna in posizione di piegamento e ripeti ruotando dall\'altro lato.']),
    ('Bench_Dips', 'Dip su panca', '', 'braccia', [
        'Mani sul bordo di una panca o di una sedia stabile alle tue spalle, gambe distese davanti.',
        'Scendi piegando i gomiti fino a circa 90°, con la schiena vicina alla panca.',
        'Spingi con i tricipiti per tornare su. Piega le ginocchia per renderlo più facile.']),
    ('Dips_-_Triceps_Version', 'Dip alle parallele', 'parallele', 'spinta_verticale', [
        'Sostieniti sulle parallele a braccia tese, busto dritto.',
        'Scendi piegando i gomiti fino a circa 90°, tenendoli vicini al corpo.',
        'Spingi per tornare su a braccia tese.']),
    ('Pullups', 'Trazioni alla sbarra', 'sbarra', 'trazione_verticale', [
        'Afferra la sbarra con i palmi in avanti, poco più larghi delle spalle, e resta appeso a braccia tese.',
        'Tira portando il petto verso la sbarra finché il mento la supera.',
        'Scendi lentamente fino a braccia tese.']),
    ('Chin-Up', 'Trazioni a presa supina', 'sbarra', 'trazione_verticale', [
        'Afferra la sbarra con i palmi verso di te, alla larghezza delle spalle.',
        'Tira finché il mento supera la sbarra, gomiti vicini al corpo.',
        'Scendi lentamente: lavorano di più i bicipiti.']),
    ('Band_Assisted_Pull-Up', 'Trazioni assistite con elastico', 'sbarra+elastici', 'trazione_verticale', [
        'Aggancia un elastico alla sbarra e appoggia un piede o un ginocchio nell\'anello.',
        'Afferra la sbarra e tira finché il mento la supera: l\'elastico ti aiuta nella parte bassa.',
        'Scendi lentamente. Usa elastici più leggeri man mano che migliori.']),
    ('Scapular_Pull-Up', 'Trazioni scapolari', 'sbarra', 'trazione_verticale', [
        'Resta appeso alla sbarra a braccia tese, palmi in avanti.',
        'Senza piegare i gomiti, abbassa le spalle allontanandole dalle orecchie: il corpo sale di pochi centimetri.',
        'Fai una breve pausa e torna giù lentamente.']),
    ('Inverted_Row', 'Rematore inverso', 'sbarra', 'trazione_orizzontale', [
        'Posiziona una sbarra all\'altezza della vita e mettiti sotto, presa più larga delle spalle.',
        'Corpo dritto, talloni a terra, braccia tese.',
        'Tira il petto verso la sbarra stringendo le scapole, poi scendi lentamente.']),
    ('Suspended_Row', 'Rematore agli anelli o TRX', 'trx', 'trazione_orizzontale', [
        'Afferra le maniglie e inclinati all\'indietro con il corpo dritto e le braccia tese.',
        'Tira il petto verso le mani stringendo le scapole.',
        'Torna giù lentamente. Più sei inclinato, più è difficile.']),
    ('Suspended_Push-Up', 'Piegamenti agli anelli o TRX', 'trx', 'spinta_orizzontale', [
        'Regola le maniglie a pochi centimetri da terra e mettiti in posizione di piegamento con le mani sulle maniglie.',
        'Scendi controllando le maniglie, che non devono allargarsi.',
        'Spingi per tornare su.']),
    ('Bodyweight_Squat', 'Squat a corpo libero', '', 'squat', [
        'Piedi alla larghezza delle spalle, punte leggermente in fuori.',
        'Scendi spingendo indietro il bacino e piegando le ginocchia, petto alto e talloni a terra.',
        'Arriva almeno con le cosce parallele al pavimento e risali spingendo sui talloni.']),
    ('Freehand_Jump_Squat', 'Squat jump', '', 'pliometria', [
        'Parti in posizione di squat, piedi alla larghezza delle spalle.',
        'Spingi con forza e salta più in alto che puoi.',
        'Atterra morbido sulle punte e scendi subito nello squat successivo.']),
    ('Step-up_with_Knee_Raise', 'Step-up con ginocchio al petto', 'rialzo|panca', 'affondo', [
        'Di fronte a un box o a una panca, sali appoggiando un piede sopra.',
        'Distendi la gamba e porta il ginocchio dell\'altra gamba verso il petto.',
        'Scendi controllando il movimento e alterna le gambe.']),
    ('Butt_Lift_Bridge', 'Ponte glutei', '', 'cerniera', [
        'Sdraiato sulla schiena, ginocchia piegate e piedi a terra vicino ai glutei.',
        'Spingi sui talloni e solleva il bacino finché il corpo forma una linea dalle spalle alle ginocchia.',
        'Stringi i glutei in alto per un secondo e scendi lentamente.']),
    ('Single_Leg_Glute_Bridge', 'Ponte glutei su una gamba', '', 'cerniera', [
        'Sdraiato sulla schiena, un piede a terra e l\'altra gamba distesa in aria.',
        'Spingi sul tallone a terra e solleva il bacino.',
        'Scendi lentamente; completa le ripetizioni e cambia gamba.']),
    ('Glute_Kickback', 'Slanci posteriori a quattro zampe', '', 'cerniera', [
        'A quattro zampe, mani sotto le spalle e ginocchia sotto le anche.',
        'Spingi una gamba indietro e in alto, ginocchio piegato a 90°, finché la coscia è in linea con il busto.',
        'Torna giù lentamente senza inarcare la schiena, poi cambia gamba.']),
    ('Superman', 'Superman', '', 'core', [
        'A pancia in giù, braccia distese in avanti.',
        'Solleva insieme braccia, petto e gambe da terra.',
        'Tieni 2 secondi stringendo glutei e lombari, poi scendi lentamente.']),
    ('Plank', 'Plank', '', 'core', [
        'Avambracci a terra con i gomiti sotto le spalle, punte dei piedi a terra.',
        'Corpo dritto dalla testa ai talloni, addome e glutei contratti.',
        'Mantieni la posizione senza far scendere o salire il bacino.']),
    ('Side_Bridge', 'Plank laterale', '', 'core', [
        'Sul fianco, appoggiato sull\'avambraccio con il gomito sotto la spalla.',
        'Solleva il bacino finché il corpo è dritto dalla testa ai piedi.',
        'Mantieni la posizione, poi cambia lato.']),
    ('Dead_Bug', 'Dead bug', '', 'core', [
        'Sdraiato sulla schiena, braccia verso il soffitto e ginocchia piegate a 90° sopra le anche.',
        'Distendi un braccio dietro la testa e la gamba opposta in avanti, senza staccare la zona lombare da terra.',
        'Torna al centro e alterna i lati.']),
    ('Crunches', 'Crunch', '', 'core', [
        'Sdraiato sulla schiena, ginocchia piegate, mani ai lati della testa.',
        'Solleva le spalle da terra contraendo l\'addome, senza tirare il collo.',
        'Torna giù lentamente.']),
    ('Reverse_Crunch', 'Crunch inverso', '', 'core', [
        'Sdraiato sulla schiena, braccia lungo i fianchi, ginocchia piegate sopra le anche.',
        'Contrai l\'addome e porta le ginocchia verso il petto staccando il bacino da terra.',
        'Torna giù lentamente senza far cadere le gambe.']),
    ('Russian_Twist', 'Russian twist', '', 'core', [
        'Seduto con le ginocchia piegate, busto inclinato indietro e piedi sollevati (a terra per renderlo più facile).',
        'Ruota il busto da un lato portando le mani verso il pavimento.',
        'Ruota dall\'altro lato. Per aumentare la difficoltà tieni un disco o una palla medica.']),
    ('Air_Bike', 'Bicycle crunch', '', 'core', [
        'Sdraiato sulla schiena, mani ai lati della testa, spalle sollevate da terra.',
        'Porta un ginocchio verso il petto e avvicina il gomito opposto, distendendo l\'altra gamba.',
        'Alterna i lati con un movimento continuo, come pedalando.']),
    ('Flutter_Kicks', 'Sforbiciate', '', 'core', [
        'Sdraiato sulla schiena, mani sotto i glutei, gambe distese e sollevate di pochi centimetri.',
        'Muovi le gambe su e giù alternandole, con movimenti piccoli e rapidi.',
        'Tieni la zona lombare a contatto con il pavimento.']),
    ('Mountain_Climbers', 'Mountain climber', '', 'pliometria', [
        'Mettiti in posizione di piegamento a braccia tese.',
        'Porta un ginocchio verso il petto e riportalo indietro mentre porti avanti l\'altro.',
        'Alterna le gambe velocemente, senza alzare troppo il bacino.']),
    ('Star_Jump', 'Star jump', '', 'pliometria', [
        'Parti accosciato con le mani vicino alle ginocchia.',
        'Salta in alto aprendo braccia e gambe a stella.',
        'Atterra morbido richiudendo braccia e gambe e torna accosciato.']),
    ('Split_Jump', 'Affondi saltati', '', 'pliometria', [
        'Parti in posizione di affondo.',
        'Salta in alto e scambia le gambe in aria.',
        'Atterra morbido nell\'affondo opposto e ripeti.']),
    ('Knee_Tuck_Jump', 'Salti con ginocchia al petto', '', 'pliometria', [
        'In piedi, piedi alla larghezza delle spalle.',
        'Salta portando le ginocchia verso il petto.',
        'Atterra morbido sulle punte e ripeti subito.']),
    ('Front_Box_Jump', 'Box jump', 'rialzo', 'pliometria', [
        'Di fronte a un box stabile, piedi alla larghezza delle spalle.',
        'Piegati leggermente e salta sul box, atterrando con entrambi i piedi e le ginocchia morbide.',
        'Scendi con un passo, senza saltare all\'indietro.']),
    # --- Manubri
    ('Dumbbell_Bench_Press', 'Distensioni con manubri su panca', 'manubri+panca', 'spinta_orizzontale', [
        'Sdraiato sulla panca, manubri all\'altezza del petto, palmi in avanti.',
        'Spingi i manubri verso l\'alto fino a braccia tese.',
        'Scendi lentamente fino a sentire un leggero allungamento del petto.']),
    ('Dumbbell_Flyes', 'Croci con manubri', 'manubri+panca', 'spinta_orizzontale', [
        'Sdraiato sulla panca, manubri sopra il petto con i palmi uno di fronte all\'altro e i gomiti appena piegati.',
        'Apri le braccia ad arco finché senti allungare il petto.',
        'Richiudi lo stesso arco fino a sopra il petto.']),
    ('Dumbbell_Shoulder_Press', 'Lento avanti con manubri', 'manubri', 'spinta_verticale', [
        'In piedi o seduto, manubri all\'altezza delle spalle, palmi in avanti.',
        'Spingi i manubri sopra la testa fino a braccia tese.',
        'Scendi lentamente all\'altezza delle spalle.']),
    ('Arnold_Dumbbell_Press', 'Arnold press', 'manubri', 'spinta_verticale', [
        'In piedi o seduto, manubri davanti al petto con i palmi verso di te.',
        'Spingi verso l\'alto ruotando i polsi, finché i palmi guardano in avanti a braccia tese.',
        'Torna giù invertendo la rotazione.']),
    ('Side_Lateral_Raise', 'Alzate laterali', 'manubri', 'spalle', [
        'In piedi, manubri lungo i fianchi, gomiti leggermente piegati.',
        'Solleva le braccia di lato fino all\'altezza delle spalle.',
        'Scendi lentamente senza dondolare con il busto.']),
    ('Front_Dumbbell_Raise', 'Alzate frontali', 'manubri', 'spalle', [
        'In piedi, manubri davanti alle cosce, palmi verso il corpo.',
        'Solleva un braccio davanti a te fino all\'altezza delle spalle.',
        'Scendi lentamente e alterna le braccia.']),
    ('Reverse_Flyes', 'Alzate posteriori a busto flesso', 'manubri', 'spalle', [
        'Busto inclinato in avanti con la schiena dritta, manubri sotto il petto.',
        'Apri le braccia di lato fino all\'altezza delle spalle, stringendo le scapole.',
        'Scendi lentamente.']),
    ('One-Arm_Dumbbell_Row', 'Rematore con manubrio a un braccio', 'manubri', 'trazione_orizzontale', [
        'Una mano e un ginocchio su una panca o una sedia, schiena parallela al pavimento.',
        'Con l\'altra mano tira il manubrio verso il fianco, gomito vicino al corpo.',
        'Scendi lentamente a braccio teso, poi cambia lato.']),
    ('Bent_Over_Two-Dumbbell_Row', 'Rematore con due manubri', 'manubri', 'trazione_orizzontale', [
        'Ginocchia leggermente piegate, busto inclinato in avanti con la schiena dritta.',
        'Tira i manubri verso i fianchi stringendo le scapole.',
        'Scendi lentamente a braccia tese.']),
    ('Dumbbell_Bicep_Curl', 'Curl con manubri', 'manubri', 'braccia', [
        'In piedi, manubri lungo i fianchi con i palmi in avanti.',
        'Piega i gomiti portando i manubri verso le spalle, gomiti fermi lungo il corpo.',
        'Scendi lentamente.']),
    ('Hammer_Curls', 'Curl a martello', 'manubri', 'braccia', [
        'In piedi, manubri lungo i fianchi con i palmi rivolti verso il corpo.',
        'Piega i gomiti mantenendo i palmi uno di fronte all\'altro.',
        'Scendi lentamente.']),
    ('Tricep_Dumbbell_Kickback', 'Kickback per tricipiti', 'manubri', 'braccia', [
        'Busto inclinato in avanti, gomito piegato a 90° e braccio parallelo al busto.',
        'Distendi il gomito portando il manubrio indietro, senza muovere il braccio.',
        'Torna lentamente a 90°.']),
    ('Standing_Dumbbell_Triceps_Extension', 'French press in piedi con manubrio', 'manubri', 'braccia', [
        'In piedi, tieni un manubrio con due mani sopra la testa, braccia tese.',
        'Piega i gomiti portando il manubrio dietro la testa, gomiti verso l\'alto.',
        'Distendi le braccia per tornare su.']),
    ('Goblet_Squat', 'Goblet squat', 'kettlebell|manubri|dischi', 'squat', [
        'Tieni un kettlebell, un manubrio o un disco davanti al petto con due mani.',
        'Scendi nello squat con il petto alto e i gomiti tra le ginocchia.',
        'Risali spingendo sui talloni.']),
    ('Dumbbell_Squat', 'Squat con manubri', 'manubri', 'squat', [
        'In piedi, un manubrio per mano lungo i fianchi.',
        'Scendi nello squat con la schiena dritta, fino alle cosce parallele al pavimento.',
        'Risali spingendo sui talloni.']),
    ('Dumbbell_Lunges', 'Affondi con manubri', 'manubri', 'affondo', [
        'In piedi, un manubrio per mano lungo i fianchi.',
        'Fai un passo in avanti e scendi finché il ginocchio posteriore sfiora il pavimento.',
        'Spingi sulla gamba anteriore per tornare in piedi e alterna.']),
    ('Dumbbell_Rear_Lunge', 'Affondi indietro con manubri', 'manubri', 'affondo', [
        'In piedi, un manubrio per mano.',
        'Fai un passo indietro e scendi finché il ginocchio posteriore sfiora il pavimento.',
        'Torna in piedi spingendo sulla gamba anteriore e alterna.']),
    ('Split_Squat_with_Dumbbells', 'Split squat con manubri', 'manubri', 'affondo', [
        'Un piede avanti e uno indietro, un manubrio per mano.',
        'Scendi in verticale finché il ginocchio posteriore sfiora il pavimento.',
        'Risali e completa le ripetizioni prima di cambiare gamba.']),
    ('Dumbbell_Step_Ups', 'Step-up con manubri', 'manubri+rialzo|manubri+panca', 'affondo', [
        'Un manubrio per mano, di fronte a un box o a una panca.',
        'Sali appoggiando un piede sopra e distendi la gamba fino a stare in piedi sul rialzo.',
        'Scendi controllando il movimento e alterna le gambe.']),
    ('Stiff-Legged_Dumbbell_Deadlift', 'Stacco a gambe tese con manubri', 'manubri', 'cerniera', [
        'In piedi, manubri davanti alle cosce, ginocchia appena piegate.',
        'Spingi indietro il bacino e scendi con la schiena dritta finché senti allungare i femorali.',
        'Risali spingendo il bacino in avanti e stringendo i glutei.']),
    ('Dumbbell_Shrug', 'Scrollate con manubri', 'manubri', 'spalle', [
        'In piedi, manubri lungo i fianchi.',
        'Solleva le spalle verso le orecchie senza piegare i gomiti.',
        'Tieni un secondo e scendi lentamente.']),
    ('Standing_Dumbbell_Calf_Raise', 'Calf raise con manubri', 'manubri', 'polpacci', [
        'In piedi, un manubrio per mano; meglio con le punte su un gradino.',
        'Sali sulle punte il più in alto possibile.',
        'Scendi lentamente fino a sentire allungare i polpacci.']),
    ('Dumbbell_Side_Bend', 'Flessioni laterali con manubrio', 'manubri', 'core', [
        'In piedi, un manubrio in una mano lungo il fianco.',
        'Piegati di lato verso il manubrio, poi risali contraendo il fianco opposto.',
        'Completa le ripetizioni e cambia lato.']),
    # --- Kettlebell
    ('One-Arm_Kettlebell_Swings', 'Swing con kettlebell a un braccio', 'kettlebell', 'cerniera', [
        'Kettlebell tra i piedi, piedi poco più larghi delle spalle.',
        'Spingi indietro il bacino, porta il kettlebell tra le gambe, poi distendi le anche con forza.',
        'Il kettlebell sale fino al petto grazie alla spinta delle anche, non delle braccia.']),
    ('Kettlebell_One-Legged_Deadlift', 'Stacco su una gamba con peso', 'kettlebell|manubri', 'cerniera', [
        'In piedi su una gamba, kettlebell o manubrio nella mano opposta.',
        'Inclinati in avanti con la schiena dritta mentre l\'altra gamba si alza dietro di te.',
        'Torna in piedi stringendo il gluteo, poi cambia gamba.']),
    ('Kettlebell_Turkish_Get-Up_Squat_style', 'Turkish get-up', 'kettlebell|manubri', 'total_body', [
        'Sdraiato, kettlebell a braccio teso sopra di te, ginocchio dello stesso lato piegato.',
        'Senza mai piegare il braccio, sollevati sul gomito, poi sulla mano, porta la gamba sotto e alzati in piedi.',
        'Ripercorri i passaggi al contrario per tornare a terra. Inizia con un peso leggero.']),
    ('One-Arm_Kettlebell_Row', 'Rematore con kettlebell', 'kettlebell', 'trazione_orizzontale', [
        'Busto inclinato in avanti con la schiena dritta, kettlebell in una mano.',
        'Tira il kettlebell verso il fianco, gomito vicino al corpo.',
        'Scendi lentamente, poi cambia lato.']),
    ('One-Arm_Kettlebell_Military_Press_To_The_Side', 'Lento con kettlebell a un braccio', 'kettlebell', 'spinta_verticale', [
        'Porta il kettlebell alla spalla con un clean, palmo verso l\'interno.',
        'Spingilo sopra la testa fino a braccio teso, seguendolo con lo sguardo.',
        'Riportalo lentamente alla spalla, poi cambia lato.']),
    ('One-Arm_Kettlebell_Clean', 'Clean con kettlebell a un braccio', 'kettlebell', 'total_body', [
        'Kettlebell tra i piedi: piegati spingendo indietro il bacino e afferralo con una mano.',
        'Distendi gambe e anche con forza e porta il kettlebell alla spalla ruotando il polso.',
        'Riportalo a terra controllando, poi cambia lato.']),
    ('Kettlebell_Windmill', 'Windmill con kettlebell', 'kettlebell', 'core', [
        'Kettlebell sopra la testa a braccio teso, piedi più larghi delle spalle.',
        'Guardando il kettlebell, spingi il bacino di lato e scendi con la mano libera verso il piede opposto.',
        'Risali con il braccio sempre teso, poi cambia lato.']),
    ('Kettlebell_Thruster', 'Thruster con kettlebell', 'kettlebell', 'total_body', [
        'Kettlebell all\'altezza delle spalle (uno o due).',
        'Scendi nello squat con il petto alto.',
        'Risalendo con forza, spingi il kettlebell sopra la testa nello stesso movimento.']),
    ('Kettlebell_Sumo_High_Pull', 'Tirata alta sumo con kettlebell', 'kettlebell', 'total_body', [
        'Piedi molto larghi, kettlebell a terra tra i piedi, afferrato con due mani.',
        'Distendi gambe e anche e tira il kettlebell fino al petto, gomiti alti.',
        'Riabbassalo controllando.']),
    ('Kettlebell_Figure_8', 'Otto con kettlebell', 'kettlebell', 'core', [
        'Piedi larghi, busto inclinato con la schiena dritta, kettlebell in una mano.',
        'Passa il kettlebell all\'altra mano tra le gambe: la mano lo riceve da dietro.',
        'Continua disegnando un otto attorno alle gambe.']),
    # --- Bilanciere
    ('Barbell_Squat', 'Squat con bilanciere', 'bilanciere', 'squat', [
        'Bilanciere sulla parte alta della schiena (meglio partendo da un rack), piedi alla larghezza delle spalle.',
        'Scendi spingendo indietro il bacino, petto alto, fino alle cosce parallele al pavimento.',
        'Risali spingendo sui talloni.']),
    ('Barbell_Deadlift', 'Stacco da terra', 'bilanciere', 'cerniera', [
        'Bilanciere a terra sopra la metà del piede: afferralo appena fuori dalle gambe.',
        'Schiena dritta e petto alto, solleva distendendo insieme gambe e anche, con il bilanciere vicino alle gambe.',
        'Riportalo a terra con lo stesso percorso.']),
    ('Romanian_Deadlift', 'Stacco rumeno', 'bilanciere', 'cerniera', [
        'In piedi con il bilanciere davanti alle cosce, ginocchia appena piegate.',
        'Spingi indietro il bacino e scendi con la schiena dritta fino a metà tibia.',
        'Risali stringendo i glutei.']),
    ('Barbell_Bench_Press_-_Medium_Grip', 'Panca piana con bilanciere', 'bilanciere+panca', 'spinta_orizzontale', [
        'Sdraiato sulla panca, presa poco più larga delle spalle.',
        'Scendi con il bilanciere fino a sfiorare il petto, gomiti a circa 45°.',
        'Spingi fino a braccia tese. Con carichi alti fatti assistere.']),
    ('Bent_Over_Barbell_Row', 'Rematore con bilanciere', 'bilanciere', 'trazione_orizzontale', [
        'Ginocchia leggermente piegate, busto inclinato in avanti con la schiena dritta.',
        'Tira il bilanciere verso l\'addome stringendo le scapole.',
        'Scendi lentamente a braccia tese.']),
    ('Standing_Military_Press', 'Lento in piedi con bilanciere', 'bilanciere', 'spinta_verticale', [
        'In piedi, bilanciere all\'altezza delle spalle, presa poco più larga delle spalle.',
        'Spingi il bilanciere sopra la testa fino a braccia tese, addome contratto.',
        'Scendi lentamente alle spalle.']),
    ('Barbell_Curl', 'Curl con bilanciere', 'bilanciere', 'braccia', [
        'In piedi, bilanciere davanti alle cosce con i palmi in avanti.',
        'Piega i gomiti portando il bilanciere verso le spalle, gomiti fermi.',
        'Scendi lentamente.']),
    ('Barbell_Lunge', 'Affondi con bilanciere', 'bilanciere', 'affondo', [
        'Bilanciere sulla parte alta della schiena.',
        'Fai un passo in avanti e scendi finché il ginocchio posteriore sfiora il pavimento.',
        'Torna in piedi e alterna le gambe.']),
    # --- Dischi (anche senza bilanciere)
    ('Front_Plate_Raise', 'Alzata frontale con disco', 'dischi', 'spalle', [
        'In piedi, tieni un disco con due mani davanti alle cosce, braccia quasi tese.',
        'Solleva il disco davanti a te fino all\'altezza degli occhi.',
        'Scendi lentamente.']),
    ('Plate_Twist', 'Rotazioni del busto con disco', 'dischi', 'core', [
        'Seduto, busto inclinato indietro, gambe sollevate e leggermente piegate, disco davanti all\'addome.',
        'Ruota il busto portando il disco da un lato.',
        'Ruota dall\'altro lato con un movimento controllato.']),
    ('Weighted_Crunches', 'Crunch con sovraccarico', 'palla_medica|dischi|manubri', 'core', [
        'Sdraiato sulla schiena, ginocchia piegate, tieni un peso sul petto.',
        'Solleva le spalle da terra contraendo l\'addome.',
        'Torna giù lentamente.']),
    # --- Elastici
    ('Band_Pull_Apart', 'Pull apart con elastico', 'elastici', 'spalle', [
        'In piedi, tieni l\'elastico davanti a te a braccia tese, all\'altezza delle spalle.',
        'Apri le braccia tirando l\'elastico fino al petto, stringendo le scapole.',
        'Torna lentamente alla posizione iniziale.']),
    ('External_Rotation_with_Band', 'Extrarotazione con elastico', 'elastici', 'spalle', [
        'Fissa l\'elastico all\'altezza del gomito e mettiti di fianco.',
        'Con il gomito piegato a 90° e fermo contro il fianco, ruota l\'avambraccio verso l\'esterno.',
        'Torna lentamente, poi cambia lato. Utile per proteggere le spalle, anche nel nuoto.']),
    ('Lateral_Raise_-_With_Bands', 'Alzate laterali con elastico', 'elastici', 'spalle', [
        'In piedi sull\'elastico, impugnature ai lati delle cosce.',
        'Solleva le braccia di lato fino all\'altezza delle spalle, gomiti leggermente piegati.',
        'Scendi lentamente.']),
    ('Shoulder_Press_-_With_Bands', 'Lento avanti con elastico', 'elastici', 'spinta_verticale', [
        'In piedi sull\'elastico, impugnature all\'altezza delle spalle, palmi in avanti.',
        'Spingi sopra la testa fino a braccia tese.',
        'Scendi lentamente.']),
    ('Back_Flyes_-_With_Bands', 'Alzate posteriori con elastico', 'elastici', 'spalle', [
        'Fissa l\'elastico davanti a te all\'altezza delle spalle e afferralo a braccia tese.',
        'Apri le braccia di lato tenendole tese, stringendo le scapole.',
        'Torna lentamente.']),
    # --- Palla medica e fitball
    ('Overhead_Slam', 'Slam con palla medica', 'palla_medica', 'total_body', [
        'In piedi, palla medica tenuta con due mani.',
        'Portala sopra la testa distendendo tutto il corpo.',
        'Lanciala con forza a terra davanti a te e riprendila. Usa una palla che non rimbalza.']),
    ('Ball_Leg_Curl', 'Leg curl su fitball', 'fitball', 'cerniera', [
        'Sdraiato sulla schiena, talloni sulla fitball.',
        'Solleva il bacino e tira la palla verso i glutei piegando le ginocchia.',
        'Distendi lentamente le gambe tenendo il bacino sollevato.']),
    ('Exercise_Ball_Pull-In', 'Ginocchia al petto su fitball', 'fitball', 'core', [
        'In posizione di piegamento con le tibie appoggiate sulla fitball.',
        'Porta le ginocchia verso il petto facendo rotolare la palla.',
        'Distendi le gambe per tornare alla posizione iniziale.']),
    # --- Mobilità
    ('Worlds_Greatest_Stretch', 'World\'s greatest stretch', '', 'mobilita', [
        'Fai un affondo in avanti con il ginocchio posteriore vicino a terra e resta 10-20 secondi.',
        'Appoggia a terra la mano opposta alla gamba anteriore e ruota il busto verso la gamba anteriore, portando l\'altro braccio teso verso il soffitto.',
        'Infine distendi la gamba anteriore portando il bacino indietro per allungare i femorali, poi cambia lato.']),
    ('Cat_Stretch', 'Allungamento del gatto', '', 'mobilita', [
        'A quattro zampe, mani sotto le spalle e ginocchia sotto le anche.',
        'Porta dentro l\'addome e incurva la schiena verso l\'alto, lasciando cadere la testa.',
        'Tieni 15 secondi, poi rilassa.']),
    ('Childs_Pose', 'Posizione del bambino', '', 'mobilita', [
        'In ginocchio, siediti sui talloni.',
        'Piegati in avanti allungando le braccia a terra davanti a te, fronte verso il pavimento.',
        'Respira lentamente e resta 20-30 secondi.']),
    ('Kneeling_Hip_Flexor', 'Allungamento dei flessori dell\'anca', '', 'mobilita', [
        'In ginocchio su un tappetino, porta un piede avanti con il ginocchio a 90°.',
        'Sposta il peso in avanti finché senti allungare la parte anteriore dell\'anca della gamba dietro.',
        'Tieni 15-30 secondi, poi cambia lato.']),
    ('Seated_Floor_Hamstring_Stretch', 'Allungamento dei femorali da seduto', '', 'mobilita', [
        'Seduto, una gamba distesa e il piede dell\'altra contro l\'interno coscia.',
        'Piegati in avanti dalle anche verso la caviglia finché senti allungare il retro della coscia.',
        'Tieni 15-30 secondi, poi cambia lato.']),
    ('Calf_Stretch_Hands_Against_Wall', 'Allungamento dei polpacci al muro', '', 'mobilita', [
        'Mani al muro, un piede avanti e uno indietro.',
        'Tieni il tallone posteriore a terra e la gamba tesa, spingendo il bacino verso il muro.',
        'Tieni 15-30 secondi, poi cambia lato.']),
    ('Standing_Soleus_And_Achilles_Stretch', 'Allungamento di soleo e tendine d\'Achille', '', 'mobilita', [
        'In piedi, un piede avanti e uno indietro, entrambi i talloni a terra.',
        'Piega entrambe le ginocchia spostando il peso sulla gamba posteriore.',
        'Senti allungare la parte bassa del polpaccio: tieni 15-30 secondi e cambia lato.']),
    ('Runners_Stretch', 'Allungamento del corridore', '', 'mobilita', [
        'In piedi, porta un piede un passo avanti con il tallone a terra e la punta in su.',
        'Con le gambe tese, piegati dalle anche e porta le mani verso la punta del piede.',
        'Se non arrivi al piede, fermati dove senti tirare dietro la coscia: non piegare il ginocchio per arrivarci. Tieni 15-30 secondi, poi cambia lato.']),
    ('Hip_Circles_prone', 'Circonduzioni dell\'anca a quattro zampe', '', 'mobilita', [
        'A quattro zampe, solleva da terra un ginocchio piegato.',
        'Disegna con il ginocchio un cerchio ampio e lento.',
        'Fai le ripetizioni in entrambe le direzioni, poi cambia gamba.']),
    ('Pelvic_Tilt_Into_Bridge', 'Retroversione del bacino e ponte', '', 'mobilita', [
        'Sdraiato sulla schiena, piedi a terra con i talloni sotto le ginocchia.',
        'Solleva solo il coccige portando dentro l\'addome, per allungare la zona lombare.',
        'Poi solleva tutta la colonna, vertebra per vertebra, tranne il collo, e scendi lentamente.']),
    ('Spinal_Stretch', 'Torsione della colonna da seduto', '', 'mobilita', [
        'Seduto su una sedia con la schiena dritta, mani intrecciate dietro la testa.',
        'Ruota il busto da un lato il più possibile, poi dall\'altro.',
        'Ripeti 3 volte per lato con movimenti lenti.']),
    ('Upper_Back_Stretch', 'Allungamento della parte alta della schiena', '', 'mobilita', [
        'Intreccia le dita con i pollici verso il basso.',
        'Spingi le mani in avanti arrotondando le spalle.',
        'Tieni 15-20 secondi.']),
    ('Shoulder_Stretch', 'Allungamento della spalla', '', 'mobilita', [
        'Porta un braccio teso davanti al corpo, verso la spalla opposta.',
        'Con l\'altra mano tienilo vicino al petto.',
        'Tieni 15-20 secondi, poi cambia braccio.']),
    ('Triceps_Stretch', 'Allungamento dei tricipiti', '', 'mobilita', [
        'Porta una mano dietro la testa.',
        'Con l\'altra mano afferra il gomito e tiralo delicatamente.',
        'Tieni 10-20 secondi, poi cambia lato.']),
    ('Dynamic_Chest_Stretch', 'Apertura dinamica del petto', '', 'mobilita', [
        'In piedi, braccia tese davanti a te con le mani unite.',
        'Apri le braccia indietro più che puoi, tenendole tese, e richiudile.',
        'Ripeti 5-10 volte aumentando gradualmente la velocità.']),
    ('Arm_Circles', 'Circonduzioni delle braccia', '', 'mobilita', [
        'In piedi, braccia aperte di lato all\'altezza delle spalle.',
        'Disegna piccoli cerchi, allargandoli man mano.',
        'Ripeti nell\'altra direzione.']),
    ('Ankle_Circles', 'Circonduzioni delle caviglie', '', 'mobilita', [
        'Seduto o in piedi, solleva un piede da terra.',
        'Ruota lentamente la caviglia disegnando ampi cerchi.',
        'Ripeti nell\'altra direzione e cambia piede.']),
    # --- Rullo (automassaggio)
    ('Quadriceps-SMR', 'Rullo sui quadricipiti', 'rullo', 'rullo', [
        'A pancia in giù, appoggiato sugli avambracci, con il rullo sotto le cosce.',
        'Fai scorrere il rullo dall\'anca al ginocchio.',
        'Fermati 10-20 secondi sui punti più tesi.']),
    ('Calves-SMR', 'Rullo sui polpacci', 'rullo', 'rullo', [
        'Seduto, rullo sotto i polpacci e mani a terra dietro di te.',
        'Solleva il bacino e fai scorrere il rullo dalla caviglia al ginocchio.',
        'Per aumentare la pressione accavalla una gamba sull\'altra.']),
    ('Iliotibial_Tract-SMR', 'Rullo sulla bandelletta ileotibiale', 'rullo', 'rullo', [
        'Sul fianco, rullo sotto la parte esterna della coscia, appoggiato sull\'avambraccio.',
        'Fai scorrere il rullo dall\'anca al ginocchio.',
        'Usa l\'altra gamba a terra per regolare la pressione, poi cambia lato.']),
    ('Hamstring-SMR', 'Rullo sui femorali', 'rullo', 'rullo', [
        'Seduto, rullo sotto il retro delle cosce, mani a terra dietro di te.',
        'Solleva il bacino e fai scorrere il rullo dal gluteo al ginocchio.',
        'Fermati sui punti più tesi.']),
    ('Piriformis-SMR', 'Rullo sui glutei', 'rullo', 'rullo', [
        'Seduto sul rullo, accavalla una caviglia sul ginocchio opposto.',
        'Inclinati verso il lato della gamba accavallata e fai scorrere il rullo sul gluteo.',
        'Poi cambia lato.']),
    ('Rhomboids-SMR', 'Rullo sulla parte alta della schiena', 'rullo', 'rullo', [
        'Sdraiato sulla schiena, rullo sotto la parte alta della schiena e braccia incrociate davanti.',
        'Solleva il bacino e fai scorrere il rullo tra le scapole.',
        'Sposta il peso un po\' a destra e un po\' a sinistra.']),
    # --- Palestra: macchine e cavi
    ('Wide-Grip_Lat_Pulldown', 'Lat machine presa larga', 'lat_machine', 'trazione_verticale', [
        'Siediti con le cosce bloccate sotto i rulli e afferra la barra più larga delle spalle.',
        'Petto in fuori, tira la barra verso la parte alta del petto portando i gomiti giù e indietro.',
        'Risali lentamente fino a braccia tese, senza dondolare con il busto.']),
    ('Close-Grip_Front_Lat_Pulldown', 'Lat machine presa stretta', 'lat_machine', 'trazione_verticale', [
        'Afferra la barra con le mani alla larghezza delle spalle, palmi in avanti.',
        'Tira la barra verso il petto tenendo i gomiti vicini al corpo.',
        'Torna su lentamente fino a sentire i dorsali allungati.']),
    ('Underhand_Cable_Pulldowns', 'Lat machine presa inversa', 'lat_machine', 'trazione_verticale', [
        'Afferra la barra con i palmi verso di te, mani alla larghezza delle spalle.',
        'Tira fino al petto portando i gomiti verso i fianchi.',
        'Risali lentamente: lavorano anche i bicipiti.']),
    ('Straight-Arm_Pulldown', 'Pulldown a braccia tese', 'lat_machine|cavi', 'trazione_verticale', [
        'In piedi davanti al cavo alto, afferra la barra a braccia quasi tese.',
        'Con il busto leggermente inclinato in avanti, porta la barra verso le cosce senza piegare i gomiti.',
        'Torna su lentamente fino all\'altezza della testa.']),
    ('Seated_Cable_Rows', 'Pulley basso (rematore ai cavi)', 'pulley', 'trazione_orizzontale', [
        'Siediti con i piedi sulla pedana e le ginocchia leggermente piegate, schiena dritta.',
        'Tira la maniglia verso l\'ombelico portando i gomiti indietro e stringendo le scapole.',
        'Torna avanti lentamente a braccia tese, senza curvare la schiena.']),
    ('Seated_One-arm_Cable_Pulley_Rows', 'Pulley a un braccio', 'pulley|cavi', 'trazione_orizzontale', [
        'Seduto o in piedi, afferra la maniglia con una mano sola, busto fermo.',
        'Tira la maniglia verso il fianco portando il gomito indietro.',
        'Torna lentamente a braccio teso e ripeti con l\'altro braccio.']),
    ('Leverage_Iso_Row', 'Rematore alla macchina', 'rematore_macchina', 'trazione_orizzontale', [
        'Regola il sedile in modo che le maniglie siano all\'altezza del petto, petto contro il cuscino.',
        'Tira le maniglie verso di te portando i gomiti indietro e stringendo le scapole.',
        'Torna avanti lentamente fino a braccia tese.']),
    ('Leverage_High_Row', 'Rematore alto alla macchina', 'rematore_macchina', 'trazione_orizzontale', [
        'Siediti con le maniglie in alto davanti a te e le cosce bloccate.',
        'Tira le maniglie in basso e indietro, verso il petto, stringendo le scapole.',
        'Torna su lentamente controllando il peso.']),
    ('Face_Pull', 'Face pull ai cavi', 'cavi', 'spalle', [
        'Cavo all\'altezza del viso con la corda: afferrala con i pollici verso di te.',
        'Tira la corda verso la fronte aprendo le mani e portando i gomiti in alto e indietro.',
        'Torna lentamente: lavorano i deltoidi posteriori e la postura.']),
    ('Leverage_Chest_Press', 'Chest press', 'chest_press', 'spinta_orizzontale', [
        'Regola il sedile in modo che le maniglie siano all\'altezza del centro del petto.',
        'Spingi le maniglie in avanti fino a braccia quasi tese, senza staccare la schiena.',
        'Torna indietro lentamente fino a sentire il petto allungato.']),
    ('Leverage_Incline_Chest_Press', 'Chest press inclinata', 'chest_press', 'spinta_orizzontale', [
        'Siediti con la schiena appoggiata e le maniglie all\'altezza della parte alta del petto.',
        'Spingi in avanti e verso l\'alto fino a braccia quasi tese.',
        'Torna lentamente: lavora di più la parte alta del petto.']),
    ('Butterfly', 'Pectoral machine (butterfly)', 'pectoral', 'spinta_orizzontale', [
        'Siediti con la schiena appoggiata, braccia aperte sui cuscinetti o sulle maniglie.',
        'Chiudi le braccia davanti al petto stringendo i pettorali.',
        'Riapri lentamente fino a sentire il petto allungato, senza andare oltre.']),
    ('Reverse_Machine_Flyes', 'Pectoral inversa', 'pectoral', 'spalle', [
        'Siediti con il petto contro lo schienale e afferra le maniglie a braccia tese davanti.',
        'Apri le braccia all\'indietro stringendo le scapole.',
        'Torna lentamente: lavorano i deltoidi posteriori e la parte alta della schiena.']),
    ('Cable_Crossover', 'Croce ai cavi', 'cavi', 'spinta_orizzontale', [
        'Al centro tra i due cavi alti, una maniglia per mano, un piede avanti.',
        'Con i gomiti appena piegati, porta le mani una verso l\'altra davanti al petto.',
        'Riapri lentamente fino a sentire il petto allungato.']),
    ('Low_Cable_Crossover', 'Croce ai cavi dal basso', 'cavi', 'spinta_orizzontale', [
        'Cavi in basso, una maniglia per mano, busto dritto.',
        'Porta le mani in alto e davanti, all\'altezza del viso, con i gomiti appena piegati.',
        'Torna giù lentamente: lavora la parte alta del petto.']),
    ('Leverage_Shoulder_Press', 'Shoulder press alla macchina', 'shoulder_press', 'spinta_verticale', [
        'Regola il sedile in modo che le maniglie siano all\'altezza delle spalle.',
        'Spingi verso l\'alto fino a braccia quasi tese, schiena appoggiata.',
        'Torna giù lentamente fino all\'altezza delle orecchie.']),
    ('Standing_Low-Pulley_Deltoid_Raise', 'Alzata laterale al cavo', 'cavi', 'spalle', [
        'Di fianco al cavo basso, afferra la maniglia con la mano più lontana.',
        'Alza il braccio di lato fino all\'altezza della spalla, gomito appena piegato.',
        'Torna giù lentamente e ripeti dall\'altro lato.']),
    ('Triceps_Pushdown', 'Push down ai cavi', 'cavi|lat_machine', 'braccia', [
        'Davanti al cavo alto, afferra la barra con i palmi verso il basso, gomiti stretti ai fianchi.',
        'Spingi la barra in basso fino a braccia tese, muovendo solo gli avambracci.',
        'Risali lentamente fino a circa 90° ai gomiti.']),
    ('Triceps_Pushdown_-_Rope_Attachment', 'Push down con corda', 'cavi|lat_machine', 'braccia', [
        'Afferra la corda al cavo alto con i pollici in su, gomiti stretti ai fianchi.',
        'Spingi in basso e, alla fine, apri un po\' le mani verso l\'esterno.',
        'Risali lentamente senza muovere i gomiti.']),
    ('Cable_Rope_Overhead_Triceps_Extension', 'Tricipiti sopra la testa al cavo', 'cavi', 'braccia', [
        'Di spalle al cavo, corda dietro la testa, gomiti alti e vicini.',
        'Distendi le braccia in avanti e in alto senza muovere i gomiti.',
        'Torna lentamente con le mani dietro la testa.']),
    ('Standing_Biceps_Cable_Curl', 'Curl ai cavi', 'cavi|pulley', 'braccia', [
        'Davanti al cavo basso, afferra la barra con i palmi in su, gomiti ai fianchi.',
        'Piega i gomiti portando la barra verso le spalle.',
        'Torna giù lentamente senza dondolare.']),
    ('Cable_Hammer_Curls_-_Rope_Attachment', 'Curl a martello al cavo', 'cavi|pulley', 'braccia', [
        'Afferra la corda al cavo basso con i pollici in su, gomiti ai fianchi.',
        'Piega i gomiti portando le mani verso le spalle.',
        'Torna giù lentamente: lavorano bicipiti e avambracci.']),
    ('Cable_Crunch', 'Crunch al cavo in ginocchio', 'cavi|lat_machine', 'core', [
        'In ginocchio davanti al cavo alto, corda tenuta ai lati della testa.',
        'Arrotonda la schiena portando i gomiti verso le ginocchia, senza tirare con le braccia.',
        'Torna su lentamente.']),
    ('Pallof_Press', 'Pallof press', 'cavi|elastici', 'core', [
        'Di fianco al cavo (o all\'elastico) all\'altezza del petto, maniglia con due mani al petto.',
        'Spingi le mani in avanti a braccia tese senza farti ruotare dal cavo.',
        'Tieni un secondo, torna al petto e ripeti dall\'altro lato.']),
    ('Standing_Cable_Wood_Chop', 'Taglialegna al cavo', 'cavi', 'core', [
        'Di fianco al cavo alto, maniglia con due mani, piedi alla larghezza delle spalle.',
        'Porta le mani in diagonale verso il basso, ruotando il busto e le anche.',
        'Torna lentamente e ripeti dall\'altro lato.']),
    ('Leg_Press', 'Leg press', 'leg_press', 'squat', [
        'Siediti con la schiena appoggiata, piedi sulla pedana alla larghezza delle spalle.',
        'Togli le sicure e piega le ginocchia verso il petto senza staccare il bacino.',
        'Spingi fino a gambe quasi tese, senza bloccare le ginocchia.']),
    ('Calf_Press_On_The_Leg_Press_Machine', 'Polpacci alla leg press', 'leg_press', 'polpacci', [
        'Gambe tese, solo la punta dei piedi sul bordo basso della pedana.',
        'Spingi con le punte allontanando la pedana.',
        'Torna lentamente fino a sentire i polpacci allungati.']),
    ('Hack_Squat', 'Hack squat', 'hack_squat', 'squat', [
        'Schiena contro lo schienale, spalle sotto i cuscinetti, piedi alla larghezza delle spalle.',
        'Togli le sicure e scendi piegando le ginocchia fino a circa 90°.',
        'Spingi per tornare su senza bloccare le ginocchia.']),
    ('Smith_Machine_Squat', 'Squat al multipower', 'multipower', 'squat', [
        'Barra sulla parte alta della schiena, piedi un po\' avanti rispetto alla barra.',
        'Sgancia la barra e scendi come per sederti, schiena dritta.',
        'Spingi per tornare su e riaggancia la barra alla fine.']),
    ('Smith_Machine_Bench_Press', 'Panca piana al multipower', 'multipower+panca', 'spinta_orizzontale', [
        'Sdraiati sulla panca con la barra sopra il centro del petto.',
        'Sgancia la barra e scendi lentamente fino a sfiorare il petto.',
        'Spingi fino a braccia tese e riaggancia alla fine.']),
    ('Smith_Machine_Incline_Bench_Press', 'Panca inclinata al multipower', 'multipower+panca', 'spinta_orizzontale', [
        'Panca inclinata a circa 30°, barra sopra la parte alta del petto.',
        'Sgancia e scendi lentamente fino a sfiorare il petto.',
        'Spingi fino a braccia tese: lavora di più la parte alta del petto.']),
    ('Smith_Single-Leg_Split_Squat', 'Affondo al multipower', 'multipower', 'affondo', [
        'Barra sulla schiena, un piede avanti e uno indietro, come in un affondo.',
        'Scendi piegando entrambe le ginocchia, il busto resta dritto.',
        'Spingi con la gamba davanti per tornare su; poi cambia gamba.']),
    ('Smith_Machine_Stiff-Legged_Deadlift', 'Stacco a gambe tese al multipower', 'multipower', 'cerniera', [
        'In piedi con la barra davanti alle cosce, ginocchia appena piegate.',
        'Porta il bacino indietro e scendi con la barra lungo le gambe, schiena dritta.',
        'Torna su spingendo il bacino in avanti: lavorano femorali e glutei.']),
    ('Pull_Through', 'Pull through al cavo', 'cavi', 'cerniera', [
        'Di spalle al cavo basso, corda tra le gambe, piedi un po\' più larghi delle spalle.',
        'Porta il bacino indietro piegandoti in avanti con la schiena dritta.',
        'Torna su spingendo il bacino in avanti e stringendo i glutei.']),
    ('Leg_Extensions', 'Leg extension', 'leg_extension', 'isolamento_gambe', [
        'Siediti con la schiena appoggiata e il rullo sopra le caviglie.',
        'Distendi le gambe fino a quasi tese, stringendo i quadricipiti.',
        'Torna giù lentamente.']),
    ('Seated_Leg_Curl', 'Leg curl da seduto', 'leg_curl', 'isolamento_gambe', [
        'Siediti con il rullo dietro le caviglie e le cosce bloccate.',
        'Piega le ginocchia portando i talloni sotto il sedile.',
        'Torna lentamente a gambe tese.']),
    ('Lying_Leg_Curls', 'Leg curl sdraiato', 'leg_curl', 'isolamento_gambe', [
        'Sdraiati a pancia in giù con il rullo dietro le caviglie.',
        'Piega le ginocchia portando i talloni verso i glutei, bacino a contatto con la panca.',
        'Torna giù lentamente.']),
    ('Thigh_Adductor', 'Adduttori alla macchina', 'adduttori', 'isolamento_gambe', [
        'Siediti con le gambe aperte e i cuscinetti all\'interno delle ginocchia.',
        'Chiudi le gambe stringendo l\'interno coscia.',
        'Riapri lentamente.']),
    ('Thigh_Abductor', 'Abduttori alla macchina', 'adduttori', 'isolamento_gambe', [
        'Siediti con le gambe chiuse e i cuscinetti all\'esterno delle ginocchia.',
        'Apri le gambe spingendo verso l\'esterno.',
        'Richiudi lentamente: lavorano i glutei laterali.']),
    ('One-Legged_Cable_Kickback', 'Slanci del gluteo al cavo', 'cavi', 'isolamento_gambe', [
        'Cavigliera al cavo basso, di fronte alla macchina con le mani appoggiate.',
        'Porta la gamba indietro e in alto stringendo il gluteo, busto fermo.',
        'Torna lentamente e cambia gamba.']),
    ('Seated_Calf_Raise', 'Polpacci da seduto alla macchina', 'calf_machine', 'polpacci', [
        'Siediti con i cuscinetti sulle ginocchia e le punte dei piedi sulla pedana.',
        'Sali sulle punte il più possibile.',
        'Scendi lentamente fino a sentire i polpacci allungati.']),
    ('Standing_Calf_Raises', 'Polpacci in piedi alla macchina', 'calf_machine', 'polpacci', [
        'Spalle sotto i cuscinetti, punte dei piedi sul bordo della pedana.',
        'Sali sulle punte a gambe tese.',
        'Scendi lentamente sotto il livello della pedana.']),
]


# Esercizi da fare prima su un lato e poi sull'altro (non alternati):
# la modalità allenamento li divide in lato destro e lato sinistro.
LATI = {
    'Single_Leg_Calf_Raise', 'Copenhagen_Plank', 'Pistol_Squat', 'Eccentric_Step_Down',
    'Knee_Side_Plank',
    'Weighted_Single_Leg_Hip_Raise',
    'Band_Reverse_Chop', 'Lying_Side_Stretch', 'Standing_Side_Stretch',
    'Kettlebell_Goblet_Split_Squat', 'Lunge_And_Reach', 'One_Hand_Push_Up', 'One_Leg_Jump',
    'Cow_Face_Arms', 'Dumbbell_Bulgarian_Split_Squat', 'Elevated_Split_Squat', 'Lying_Glute_Stretch',
    'Half_Moon_Pose', 'Shrimp_Squat',
    'Pigeon_Pose', 'Advanced_Quad_Stretch',
    'Side_Plank_Twist',
    'Triangle_Pose',
    'Extended_Side_Angle_Pose',
    'Band_Clamshell',
    'Band_Fire_Hydrant',
    'Band_Standing_Hip_Abduction',
    'Shoulder_Bridge_Leg_Raise',
    'Warrior_1',
    'Warrior_3',
    'Tree_Pose',
    'Bird_Dog',
    'Warrior_2',
    'Single_Leg_Glute_Bridge',
    'Glute_Kickback',
    'Side_Bridge',
    'One-Arm_Dumbbell_Row',
    'Split_Squat_with_Dumbbells',
    'Dumbbell_Side_Bend',
    'Kettlebell_One-Legged_Deadlift',
    'Kettlebell_Turkish_Get-Up_Squat_style',
    'One-Arm_Kettlebell_Row',
    'One-Arm_Kettlebell_Military_Press_To_The_Side',
    'One-Arm_Kettlebell_Clean',
    'Kettlebell_Windmill',
    'External_Rotation_with_Band',
    'Seated_One-arm_Cable_Pulley_Rows',
    'Standing_Low-Pulley_Deltoid_Raise',
    'Pallof_Press',
    'Standing_Cable_Wood_Chop',
    'Smith_Single-Leg_Split_Squat',
    'One-Legged_Cable_Kickback',
    'Worlds_Greatest_Stretch',
    'Kneeling_Hip_Flexor',
    'Seated_Floor_Hamstring_Stretch',
    'Calf_Stretch_Hands_Against_Wall',
    'Standing_Soleus_And_Achilles_Stretch',
    'On_Your_Side_Quad_Stretch',
    'Runners_Stretch',
    'Hip_Circles_prone',
    'Shoulder_Stretch',
    'Triceps_Stretch',
    'Ankle_Circles',
    'Iliotibial_Tract-SMR',
    'Piriformis-SMR',
}


def muscoli(lista):
    out = []
    for m in lista:
        for s in MUSCOLI[m]:
            if s not in out:
                out.append(s)
    return out


# Traduzioni già nel catalogo (nome greco, istruzioni in inglese e greco):
# sono scritte a partire dall'italiano, con le stesse frasi e unità metriche,
# e il generatore le conserva. Per un esercizio nuovo vanno aggiunte a mano.
TRADOTTI = ('nome_el', 'istruzioni_en', 'istruzioni_el')


# Nomi inglesi diversi da quelli di free-exercise-db: si fa anche con i manubri.
NOMI_EN = {'Kettlebell_One-Legged_Deadlift': 'Weighted One-Legged Deadlift'}

# Difficoltà da 1 a 10 degli esercizi di forza: decide quando l'app li propone.
# 1-2 li fa chiunque, 3-4 per chi comincia, 5-6 per chi si allena da qualche
# mese, 7-8 difficili, 9-10 per esperti. Con i pesi conta la tecnica e quanta
# forza serve per farlo bene: a quanto carico mettere pensa l'app.
# Ogni esercizio di forza nuovo va aggiunto qui, o il catalogo non si genera.
DIFFICOLTA = {id_: voto for voto, ids in {
    1: '''
        Butt_Lift_Bridge Leg_Extensions Lying_Leg_Curls Seated_Leg_Curl Thigh_Abductor
        Thigh_Adductor Band_Clamshell Butterfly Calf_Press_On_The_Leg_Press_Machine
        Seated_Calf_Raise Standing_Calf_Raises
        Bodyweight_Calf_Raise
        Assisted_Squat Assisted_Lunge
    ''',
    2: '''
        Bodyweight_Squat Wall_Sit Bodyweight_Reverse_Lunge Glute_Kickback Dead_Bug Bird_Dog
        Crunches High_Plank Superman Superman_Pull Jumping_Jack Skipping_Jump Incline_Push-Up
        Band_Fire_Hydrant Band_Standing_Hip_Abduction Leg_Press Leverage_Chest_Press
        Leverage_Incline_Chest_Press Leverage_High_Row Leverage_Iso_Row Seated_Cable_Rows
        Wide-Grip_Lat_Pulldown Underhand_Cable_Pulldowns Close-Grip_Front_Lat_Pulldown
        Reverse_Machine_Flyes Leverage_Shoulder_Press Hammer_Curls Dumbbell_Bicep_Curl
        Standing_Biceps_Cable_Curl Cable_Hammer_Curls_-_Rope_Attachment Triceps_Pushdown
        Triceps_Pushdown_-_Rope_Attachment Standing_Dumbbell_Calf_Raise Dumbbell_Shrug
        Band_Pull_Apart External_Rotation_with_Band Lateral_Raise_-_With_Bands
        Weighted_Hip_Raise Cable_Crunch Band_Squat Weighted_Crunches Dumbbell_Side_Bend
        Prone_Y_Raise Prone_T_Raise Prone_W_Raise Knee_Side_Plank
        Bodyweight_Good_Morning
        Wall_Tibialis_Raise
        Dead_Hang
    ''',
    3: '''
        Bodyweight_Forward_Lunge Reverse_Table Flutter_Kicks Plank Reverse_Crunch
        Lying_Toe_Reach High_Knees Barbell_Curl Goblet_Squat Dumbbell_Squat Hack_Squat
        Smith_Machine_Squat Smith_Machine_Bench_Press Smith_Machine_Incline_Bench_Press
        Dumbbell_Bench_Press Back_Flyes_-_With_Bands Side_Lateral_Raise Front_Dumbbell_Raise
        Front_Plate_Raise Reverse_Flyes Standing_Low-Pulley_Deltoid_Raise Face_Pull
        Shoulder_Press_-_With_Bands Banded_Bent_Over_Row One-Arm_Dumbbell_Row
        Straight-Arm_Pulldown Standing_Dumbbell_Triceps_Extension Tricep_Dumbbell_Kickback
        Cable_Rope_Overhead_Triceps_Extension Plate_Triceps_Extension Pallof_Press
        Kettlebell_Sumo_Deadlift Pull_Through One-Legged_Cable_Kickback
        Kettlebell_Around_The_World Band_Reverse_Chop Cable_Crossover Low_Cable_Crossover
        Weighted_Wall_Sit Split_Squat_with_Dumbbells Scapular_Pull-Up
        Knee_Pike_Push_Up Dolphin_Hold Knee_Push_Up
        Single_Leg_Calf_Raise
        Band_Lat_Pulldown
        Eccentric_Step_Down
    ''',
    4: '''
        Pushups Push-Up_Wide Bodyweight_Side_Lunge Lunge_Rotate Bench_Dips
        Single_Leg_Glute_Bridge Side_Bridge Air_Bike Sit_Ups Mountain_Climbers Star_Jump
        Goblet_Lunge Dumbbell_Rear_Lunge Dumbbell_Lunges Step-up_with_Knee_Raise
        Dumbbell_Step_Ups Smith_Single-Leg_Split_Squat Elevated_Split_Squat Dumbbell_Flyes
        Dumbbell_Shoulder_Press Bent_Over_Two-Dumbbell_Row One-Arm_Kettlebell_Row
        Seated_One-arm_Cable_Pulley_Rows Suspended_Row Inverted_Row
        Stiff-Legged_Dumbbell_Deadlift Smith_Machine_Stiff-Legged_Deadlift Ball_Leg_Curl
        Kettlebell_Halo Standing_Cable_Wood_Chop Overhead_Slam Plate_Twist Kettlebell_Figure_8
        Suspension_Glute_Bridge
        Incline_Pike_Push_Up
        Hip_Thrust
    ''',
    5: '''
        Push-Ups_With_Feet_Elevated Push_Up_to_Side_Plank Squat_Reverse_Lunge
        Shoulder_Bridge_Leg_Raise Table_Twist Lying_Leg_Raise Russian_Twist Plank_Shoulder_Taps
        Plank_Knee_To_Elbow Split_Jump Knee_Tuck_Jump Speed_Skater Freehand_Jump_Squat Frogger
        Stand_Up Barbell_Bench_Press_-_Medium_Grip Standing_Military_Press Bent_Over_Barbell_Row
        Barbell_Squat Kettlebell_Goblet_Split_Squat Arnold_Dumbbell_Press
        Weighted_Single_Leg_Hip_Raise Exercise_Ball_Pull-In Plate_Sit_Up Front_Box_Jump
        Suspended_Push-Up
        Dolphin_Push_Up
        Negative_Pull_Up
        Kettlebell_Swing
        Hanging_Knee_Raise
    ''',
    6: '''
        Push-Ups_-_Close_Triceps_Position Pike_Push_Up Cossack_Squat Sphinx_Push_Up
        Side_Plank_Twist Plank_Up_Down Hollow_Hold Sprawl Dumbbell_Bulgarian_Split_Squat
        Barbell_Lunge Romanian_Deadlift Kettlebell_One-Legged_Deadlift Band_Push_Up
        Band_Assisted_Pull-Up One-Arm_Kettlebell_Military_Press_To_The_Side Dumbbell_Cuban_Press
        Plate_Cocoon Kettlebell_Thruster One-Arm_Kettlebell_Swings
        Hindu_Push_Up
        Kettlebell_Russian_Twist
    ''',
    7: '''
        Spiderman_Push-Up Jackknife_Sit-Up Burpee One_Leg_Jump Barbell_Deadlift
        Dips_-_Triceps_Version Kettlebell_Sumo_High_Pull Kettlebell_Windmill
        One-Arm_Kettlebell_Clean Chin-Up
        Copenhagen_Plank
    ''',
    8: '''
        Hollow_Rocks Corkscrew_Reverse_Crunch Leg_Wipers Pullups
        Elevated_Pike_Push_Up
        Nordic_Curl
    ''',
    9: '''
        Archer_Push-Up Clapping_Pushup Wall_Handstand_Hold Shrimp_Squat Frogstand Knee_Jump
        Barbell_Clean
        Pistol_Squat
    ''',
    10: '''
        One_Hand_Push_Up Kettlebell_Turkish_Get-Up_Squat_style
        Wall_Handstand_Push_Up
    ''',
}.items() for id_ in ids.split()}

# Muscoli diversi da quelli di free-exercise-db, corretti a mano.
CORRETTI = {
    'Barbell_Deadlift': (['lower-back'], ['calves', 'forearm', 'gluteal', 'hamstring', 'upper-back', 'quadriceps', 'trapezius']),
}

# Esercizi che non vengono da free-exercise-db: testi nostri in tre lingue e
# animazione del kit (strumenti/avatar), senza foto.
# (id, (nome, inglese, greco), attrezzi, schema, livello, muscoli, secondari, istruzioni it, en, el)
NUOVI = [
    ('High_Plank', ('Plank a braccia tese', 'High Plank', 'Σανίδα με τεντωμένα χέρια'), '', 'core', 'principiante',
     ['abs', 'obliques'], ['deltoids', 'triceps'], [
        'Mani a terra sotto le spalle, braccia tese, punte dei piedi a terra.',
        'Spingi il pavimento lontano da te e tieni il corpo dritto dalla testa ai talloni.',
        'Stringi addome e glutei e respira con calma, senza far cadere il bacino.'], [
        'Hands on the floor under your shoulders, arms straight, toes on the floor.',
        'Push the floor away and keep your body straight from head to heels.',
        'Squeeze your abs and glutes and breathe calmly, without letting your hips sag.'], [
        'Χέρια στο πάτωμα κάτω από τους ώμους, τεντωμένα, μύτες των ποδιών στο πάτωμα.',
        'Σπρώξε το πάτωμα μακριά σου και κράτα το σώμα ίσιο από το κεφάλι ως τις φτέρνες.',
        'Σφίξε κοιλιά και γλουτούς και ανάπνεε ήρεμα, χωρίς να πέφτει η λεκάνη.']),
    ('Sit_Ups', ('Sit-up', 'Sit-Up', 'Κοιλιακοί sit-up'), '', 'core', 'principiante',
     ['abs', 'obliques'], ['quadriceps'], [
        'Sdraiato sulla schiena, ginocchia piegate, piedi a terra un po\' più larghi delle anche, braccia tese oltre la testa.',
        'Porta le braccia in avanti e sali: prima le spalle, poi la schiena, fino a toccare terra tra i piedi con le mani.',
        'Torna giù piano, una parte della schiena alla volta, e riporta le braccia oltre la testa.'], [
        'Lie on your back, knees bent, feet on the floor a little wider than your hips, arms straight overhead.',
        'Swing your arms forward and come up: shoulders first, then your back, until your hands touch the floor between your feet.',
        'Lower slowly, one part of your back at a time, and bring your arms back overhead.'], [
        'Ανάσκελα, γόνατα λυγισμένα, πέλματα στο πάτωμα λίγο πιο ανοιχτά από τους γοφούς, χέρια τεντωμένα πάνω από το κεφάλι.',
        'Φέρε τα χέρια μπροστά και ανέβα: πρώτα οι ώμοι, μετά η πλάτη, μέχρι οι παλάμες να αγγίξουν το πάτωμα ανάμεσα στα πόδια.',
        'Κατέβα αργά, ένα μέρος της πλάτης τη φορά, και φέρε ξανά τα χέρια πάνω από το κεφάλι.']),
    ('Lying_Leg_Raise', ('Sollevamento gambe a terra', 'Lying Leg Raise', 'Άρσεις ποδιών στο πάτωμα'), '', 'core', 'principiante',
     ['abs'], ['obliques', 'quadriceps'], [
        'Sdraiato sulla schiena, gambe tese e unite, mani a terra vicino ai fianchi.',
        'Tieni la zona lombare a contatto con il pavimento e alza le gambe fino alla verticale.',
        'Abbassale lentamente e fermati poco prima di toccare terra. Se la schiena si inarca, scendi meno.'], [
        'Lie on your back, legs straight and together, hands on the floor by your hips.',
        'Keep your lower back in contact with the floor and raise your legs until they are vertical.',
        'Lower them slowly and stop just before they touch the floor. If your back arches, go less low.'], [
        'Ανάσκελα, πόδια τεντωμένα και ενωμένα, χέρια στο πάτωμα δίπλα στους γοφούς.',
        'Κράτα τη μέση σε επαφή με το πάτωμα και σήκωσε τα πόδια μέχρι την κατακόρυφο.',
        'Κατέβασέ τα αργά και σταμάτα λίγο πριν ακουμπήσουν. Αν η μέση καμπυλώνει, κατέβα λιγότερο.']),
    ('Hollow_Hold', ('Hollow hold', 'Hollow Hold', 'Hollow hold'), '', 'core', 'intermedio',
     ['abs'], ['obliques', 'quadriceps'], [
        'Sdraiato sulla schiena, braccia tese oltre la testa e gambe tese e unite.',
        'Premi la zona lombare a terra e solleva insieme spalle, braccia e gambe di poco.',
        'Mantieni la posizione respirando. Se la schiena si stacca, alza di più le gambe o piega le ginocchia.'], [
        'Lie on your back, arms straight overhead, legs straight and together.',
        'Press your lower back into the floor and lift your shoulders, arms and legs slightly, all together.',
        'Hold while breathing. If your back comes off the floor, raise your legs higher or bend your knees.'], [
        'Ανάσκελα, χέρια τεντωμένα πάνω από το κεφάλι, πόδια τεντωμένα και ενωμένα.',
        'Πίεσε τη μέση στο πάτωμα και σήκωσε λίγο μαζί ώμους, χέρια και πόδια.',
        'Κράτα τη θέση αναπνέοντας. Αν η μέση ξεκολλάει, σήκωσε ψηλότερα τα πόδια ή λύγισε τα γόνατα.']),
    ('Bird_Dog', ('Bird dog', 'Bird Dog', 'Bird dog'), '', 'core', 'principiante',
     ['lower-back', 'gluteal'], ['abs', 'deltoids', 'hamstring'], [
        'A quattro zampe, mani sotto le spalle e ginocchia sotto le anche.',
        'Allunga il braccio destro in avanti e la gamba sinistra indietro, fino all\'altezza del busto.',
        'Avvicina gomito e ginocchio sotto la pancia, poi allungali di nuovo.',
        'Tieni il bacino fermo. Finite le ripetizioni, cambia lato.'], [
        'On all fours, hands under your shoulders and knees under your hips.',
        'Stretch your right arm forward and your left leg back, up to torso height.',
        'Bring elbow and knee together under your belly, then stretch them out again.',
        'Keep your hips still. After all the reps, switch sides.'], [
        'Στα τέσσερα, χέρια κάτω από τους ώμους και γόνατα κάτω από τους γοφούς.',
        'Τέντωσε το δεξί χέρι μπροστά και το αριστερό πόδι πίσω, ως το ύψος του κορμού.',
        'Φέρε κοντά αγκώνα και γόνατο κάτω από την κοιλιά και τέντωσέ τα ξανά.',
        'Κράτα τη λεκάνη σταθερή. Μετά τις επαναλήψεις, άλλαξε πλευρά.']),
    ('Archer_Push-Up', ('Piegamenti dell\'arciere', 'Archer Push-Up', 'Κάμψεις του τοξότη'), '', 'spinta_orizzontale', 'avanzato',
     ['chest'], ['deltoids', 'triceps'], [
        'In plank a braccia tese, con le mani molto più larghe delle spalle.',
        'Porta il peso verso una mano e scendi piegando quel gomito, mentre l\'altro braccio resta teso.',
        'Quando il petto è vicino alla mano, spingi per tornare al centro.',
        'Ripeti verso l\'altra mano, alternando. Il corpo resta dritto.'], [
        'In a high plank, with your hands much wider than your shoulders.',
        'Shift your weight towards one hand and lower yourself by bending that elbow, while the other arm stays straight.',
        'When your chest is close to your hand, push back to the centre.',
        'Repeat towards the other hand, alternating. Your body stays straight.'], [
        'Σε σανίδα με τεντωμένα χέρια, με τις παλάμες πολύ πιο ανοιχτά από τους ώμους.',
        'Φέρε το βάρος προς το ένα χέρι και κατέβα λυγίζοντας εκείνον τον αγκώνα, ενώ το άλλο χέρι μένει τεντωμένο.',
        'Όταν το στήθος είναι κοντά στο χέρι, σπρώξε για να γυρίσεις στο κέντρο.',
        'Επανάλαβε προς το άλλο χέρι, εναλλάξ. Το σώμα μένει ίσιο.']),
    ('Wall_Sit', ('Sedia al muro', 'Wall Sit', 'Κάθισμα στον τοίχο'), '', 'squat', 'principiante',
     ['quadriceps'], ['gluteal', 'hamstring'], [
        'Appoggia la schiena al muro e porta i piedi avanti, alla larghezza delle anche.',
        'Scivola giù fino ad avere le ginocchia a circa 90°, sopra le caviglie.',
        'Tieni schiena e testa contro il muro e respira. Le mani stanno appoggiate sulle ginocchia, senza spingere.'], [
        'Lean your back against the wall and step your feet forward, hip-width apart.',
        'Slide down until your knees are at about 90°, above your ankles.',
        'Keep your back and head against the wall and breathe. Rest your hands on your knees, without pushing.'], [
        'Ακούμπησε την πλάτη στον τοίχο και φέρε τα πόδια μπροστά, στο άνοιγμα των γοφών.',
        'Γλίστρησε κάτω μέχρι τα γόνατα να είναι περίπου στις 90°, πάνω από τους αστραγάλους.',
        'Κράτα πλάτη και κεφάλι στον τοίχο και ανάπνεε. Τα χέρια ακουμπούν στα γόνατα, χωρίς να σπρώχνουν.']),
    ('Jumping_Jack', ('Jumping jack', 'Jumping Jack', 'Jumping jack'), '', 'pliometria', 'principiante',
     ['deltoids', 'calves'], ['quadriceps', 'adductors', 'gluteal'], [
        'In piedi, gambe unite e mani dietro le orecchie, gomiti in fuori e un po\' in avanti.',
        'Con un saltello apri le gambe e, nello stesso momento, distendi le braccia di lato e portale in basso.',
        'Con un altro saltello chiudi le gambe e riporta le mani dietro le orecchie. Atterra morbido sulle punte e tieni un ritmo costante.'], [
        'Stand with your legs together and your hands behind your ears, elbows out and slightly forward.',
        'With a small jump, open your legs and, at the same time, stretch your arms out to the sides and bring them down.',
        'With another small jump, close your legs and bring your hands back behind your ears. Land softly on your toes and keep a steady rhythm.'], [
        'Όρθια στάση, πόδια ενωμένα και παλάμες πίσω από τα αυτιά, αγκώνες ανοιχτοί και λίγο μπροστά.',
        'Με ένα μικρό άλμα άνοιξε τα πόδια και, την ίδια στιγμή, τέντωσε τα χέρια στα πλάγια και κατέβασέ τα.',
        'Με άλλο ένα μικρό άλμα κλείσε τα πόδια και φέρε ξανά τις παλάμες πίσω από τα αυτιά. Προσγειώσου μαλακά στις μύτες και κράτα σταθερό ρυθμό.']),
    ('Cobra_Pose', ('Cobra', 'Cobra Pose', 'Στάση της κόμπρας'), '', 'mobilita', 'principiante',
     ['lower-back'], ['abs', 'chest'], [
        'A pancia in giù, gambe tese e mani a terra accanto al petto, gomiti vicini al corpo.',
        'Spingi leggermente con le mani e solleva il petto, lasciando il bacino a terra.',
        'Spalle lontane dalle orecchie, sguardo in avanti. Resta 20-30 secondi respirando, senza forzare la schiena.'], [
        'Lie face down, legs straight and hands on the floor beside your chest, elbows close to your body.',
        'Push lightly with your hands and lift your chest, leaving your hips on the floor.',
        'Shoulders away from your ears, eyes forward. Hold for 20-30 seconds while breathing, without forcing your back.'], [
        'Μπρούμυτα, πόδια τεντωμένα και χέρια στο πάτωμα δίπλα στο στήθος, αγκώνες κοντά στο σώμα.',
        'Σπρώξε ελαφρά με τα χέρια και σήκωσε το στήθος, αφήνοντας τη λεκάνη στο πάτωμα.',
        'Ώμοι μακριά από τα αυτιά, βλέμμα μπροστά. Μείνε 20-30 δευτερόλεπτα αναπνέοντας, χωρίς να ζορίζεις τη μέση.']),
    ('Downward_Dog', ('Cane a testa in giù', 'Downward-Facing Dog', 'Ο σκύλος που κοιτάζει κάτω'), '', 'mobilita', 'principiante',
     ['hamstring'], ['calves', 'deltoids', 'upper-back'], [
        'A quattro zampe, punta i piedi e solleva il bacino verso l\'alto e indietro, formando una V rovesciata.',
        'Spingi le mani a terra e allunga la schiena, con le orecchie in linea con le braccia.',
        'Avvicina i talloni al pavimento; se la schiena si incurva, tieni le ginocchia un po\' piegate. Resta 20-30 secondi.'], [
        'From all fours, tuck your toes and lift your hips up and back, forming an upside-down V.',
        'Push your hands into the floor and lengthen your back, with your ears in line with your arms.',
        'Bring your heels towards the floor; if your back rounds, keep your knees slightly bent. Hold for 20-30 seconds.'], [
        'Από τα τέσσερα, πάτησε στις μύτες και σήκωσε τη λεκάνη πάνω και πίσω, σχηματίζοντας ένα ανάποδο V.',
        'Σπρώξε τα χέρια στο πάτωμα και μάκρυνε την πλάτη, με τα αυτιά στην ευθεία των χεριών.',
        'Φέρε τις φτέρνες προς το πάτωμα· αν η πλάτη καμπουριάζει, κράτα τα γόνατα λίγο λυγισμένα. Μείνε 20-30 δευτερόλεπτα.']),
    ('Chair_Pose', ('Posizione della sedia', 'Chair Pose', 'Στάση της καρέκλας'), '', 'mobilita', 'principiante',
     ['quadriceps'], ['gluteal', 'deltoids', 'lower-back'], [
        'In piedi, piedi vicini o alla larghezza delle anche.',
        'Piega le ginocchia e porta indietro il bacino, come per sederti, mentre alzi le braccia tese sopra la testa.',
        'Peso sui talloni, schiena lunga e ginocchia in linea con i piedi. Resta 20-30 secondi respirando.'], [
        'Stand with your feet close together or hip-width apart.',
        'Bend your knees and move your hips back, as if to sit down, while raising your straight arms overhead.',
        'Weight on your heels, long back and knees in line with your feet. Hold for 20-30 seconds while breathing.'], [
        'Όρθια στάση, πόδια κοντά ή στο άνοιγμα των γοφών.',
        'Λύγισε τα γόνατα και φέρε τη λεκάνη πίσω, σαν να κάθεσαι, ενώ σηκώνεις τα τεντωμένα χέρια πάνω από το κεφάλι.',
        'Βάρος στις φτέρνες, μακριά πλάτη και γόνατα στην ευθεία των πελμάτων. Μείνε 20-30 δευτερόλεπτα αναπνέοντας.']),
    ('Warrior_2', ('Guerriero 2', 'Warrior 2', 'Πολεμιστής 2'), '', 'mobilita', 'principiante',
     ['quadriceps'], ['gluteal', 'adductors', 'deltoids'], [
        'In piedi a gambe molto larghe, piede destro girato in fuori e sinistro quasi dritto in avanti.',
        'Piega il ginocchio destro sopra la caviglia, con la gamba sinistra tesa.',
        'Apri le braccia all\'altezza delle spalle e guarda oltre la mano destra, con il busto dritto.',
        'Resta 20-30 secondi respirando, poi cambia lato.'], [
        'Stand with your legs very wide, right foot turned out and left foot almost straight ahead.',
        'Bend your right knee above your ankle, with your left leg straight.',
        'Open your arms at shoulder height and look past your right hand, with your torso upright.',
        'Hold for 20-30 seconds while breathing, then switch sides.'], [
        'Όρθια στάση με τα πόδια πολύ ανοιχτά, δεξί πέλμα γυρισμένο προς τα έξω και αριστερό σχεδόν ίσια μπροστά.',
        'Λύγισε το δεξί γόνατο πάνω από τον αστράγαλο, με το αριστερό πόδι τεντωμένο.',
        'Άνοιξε τα χέρια στο ύψος των ώμων και κοίτα πέρα από το δεξί χέρι, με τον κορμό όρθιο.',
        'Μείνε 20-30 δευτερόλεπτα αναπνέοντας και μετά άλλαξε πλευρά.']),
    ('Hip_90_90', ('Passaggi 90-90 per le anche', '90/90 Hip Switch', 'Εναλλαγές 90-90 για τους γοφούς'), '', 'mobilita', 'principiante',
     ['gluteal'], ['adductors', 'obliques'], [
        'Seduto, ginocchia piegate e piedi più larghi delle anche, busto dritto e braccia avanti.',
        'Lascia scendere insieme le due ginocchia verso destra, finché le gambe formano due angoli di circa 90°.',
        'Riportale in alto e scendi dall\'altra parte, con un movimento lento. Se serve, appoggia le mani dietro di te.'], [
        'Sit with your knees bent and your feet wider than your hips, torso upright and arms forward.',
        'Let both knees drop to the right together, until your legs form two angles of about 90°.',
        'Bring them back up and lower them to the other side, moving slowly. If you need to, rest your hands behind you.'], [
        'Σε καθιστή θέση, γόνατα λυγισμένα και πέλματα πιο ανοιχτά από τους γοφούς, κορμός όρθιος και χέρια μπροστά.',
        'Άφησε και τα δύο γόνατα να πέσουν μαζί προς τα δεξιά, μέχρι τα πόδια να σχηματίσουν δύο γωνίες περίπου 90°.',
        'Φέρε τα ξανά πάνω και κατέβα από την άλλη, με αργή κίνηση. Αν χρειάζεται, ακούμπησε τα χέρια πίσω σου.']),
    ('High_Knees', ('Ginocchia alte', 'High Knees', 'Ψηλά γόνατα'), '', 'pliometria', 'principiante',
     ['quadriceps'], ['calves', 'abs', 'gluteal'], [
        'In piedi, busto dritto e gomiti piegati a 90°.',
        'Corri sul posto portando un ginocchio alla volta fino all\'altezza dell\'anca, con il braccio opposto in avanti.',
        'Appoggia solo la punta dei piedi, leggero, e tieni un ritmo costante senza inclinarti indietro.'], [
        'Stand tall with your elbows bent at 90°.',
        'Run on the spot, bringing one knee at a time up to hip height, with the opposite arm forward.',
        'Land lightly on the balls of your feet and keep a steady rhythm, without leaning back.'], [
        'Όρθια στάση, ίσιος κορμός και αγκώνες λυγισμένοι στις 90°.',
        'Τρέξε επιτόπου φέρνοντας ένα γόνατο τη φορά στο ύψος του γοφού, με το αντίθετο χέρι μπροστά.',
        'Πάτα ελαφριά στις μύτες και κράτα σταθερό ρυθμό, χωρίς να γέρνεις πίσω.']),
    ('Deep_Squat_Hold', ('Squat profondo tenuto', 'Deep Squat Hold', 'Στατικό βαθύ κάθισμα'), '', 'mobilita', 'principiante',
     ['adductors', 'gluteal'], ['quadriceps', 'calves'], [
        'In piedi, piedi poco più larghi delle spalle e punte un po\' in fuori.',
        'Scendi in uno squat più basso che puoi, con i talloni a terra e le mani unite davanti al petto.',
        'Con i gomiti all\'interno delle ginocchia, aprile piano verso fuori. Petto alto: resta 20-30 secondi respirando.'], [
        'Stand with your feet slightly wider than your shoulders, toes turned out a little.',
        'Sink into a squat as low as you can, heels on the floor and hands together in front of your chest.',
        'With your elbows inside your knees, gently open them outwards. Chest up: hold for 20-30 seconds while breathing.'], [
        'Όρθια στάση, πέλματα λίγο πιο ανοιχτά από τους ώμους και μύτες ελαφρά προς τα έξω.',
        'Κατέβα σε κάθισμα όσο πιο χαμηλά μπορείς, με τις φτέρνες στο πάτωμα και τα χέρια ενωμένα μπροστά στο στήθος.',
        'Με τους αγκώνες μέσα από τα γόνατα, άνοιξέ τα απαλά προς τα έξω. Στήθος ψηλά: μείνε 20-30 δευτερόλεπτα αναπνέοντας.']),
    ('Forward_Fold', ('Piegamento in avanti', 'Forward Fold', 'Δίπλωση μπροστά'), '', 'mobilita', 'principiante',
     ['hamstring'], ['calves', 'lower-back', 'gluteal'], [
        'In piedi, piedi alla larghezza delle anche e ginocchia morbide.',
        'Porta il mento al petto e scendi srotolando la schiena, con le braccia che pendono verso terra.',
        'Lascia andare testa e collo e resta 20-30 secondi respirando. Se tira troppo, piega di più le ginocchia. Risali piano.'], [
        'Stand with your feet hip-width apart and your knees soft.',
        'Bring your chin to your chest and roll your back down, arms hanging towards the floor.',
        'Let your head and neck go and hold for 20-30 seconds while breathing. If it pulls too much, bend your knees more. Come up slowly.'], [
        'Όρθια στάση, πέλματα στο άνοιγμα των γοφών και γόνατα χαλαρά.',
        'Φέρε το πιγούνι στο στήθος και κατέβα ξετυλίγοντας την πλάτη, με τα χέρια να κρέμονται προς το πάτωμα.',
        'Χαλάρωσε κεφάλι και αυχένα και μείνε 20-30 δευτερόλεπτα αναπνέοντας. Αν τραβάει πολύ, λύγισε περισσότερο τα γόνατα. Ανέβα αργά.']),
    ('Plank_Shoulder_Taps', ('Plank con tocco delle spalle', 'Plank Shoulder Taps', 'Σανίδα με άγγιγμα ώμων'), '', 'core', 'intermedio',
     ['abs', 'obliques'], ['deltoids', 'triceps'], [
        'Plank a braccia tese, mani sotto le spalle e piedi un po\' più larghi delle anche.',
        'Stacca una mano e tocca la spalla opposta, poi rimettila a terra e cambia mano.',
        'Tieni il bacino fermo, senza dondolare. Se è difficile, allarga di più i piedi.'], [
        'High plank, hands under your shoulders and feet a little wider than your hips.',
        'Lift one hand and tap the opposite shoulder, then put it back down and switch hands.',
        'Keep your hips still, without rocking. If it is hard, set your feet wider.'], [
        'Σανίδα με τεντωμένα χέρια, παλάμες κάτω από τους ώμους και πέλματα λίγο πιο ανοιχτά από τους γοφούς.',
        'Σήκωσε το ένα χέρι και άγγιξε τον αντίθετο ώμο, μετά ακούμπησέ το ξανά κάτω και άλλαξε χέρι.',
        'Κράτα τη λεκάνη ακίνητη, χωρίς να ταλαντεύεται. Αν δυσκολεύεσαι, άνοιξε περισσότερο τα πόδια.']),
    ('Tree_Pose', ('Albero', 'Tree Pose', 'Στάση του δέντρου'), '', 'mobilita', 'principiante',
     ['gluteal', 'quadriceps'], ['adductors', 'calves', 'abs'], [
        'In piedi, porta il peso sulla gamba sinistra e fissa un punto davanti a te.',
        'Appoggia la pianta del piede destro all\'interno della coscia sinistra, o sul polpaccio, mai sul ginocchio.',
        'Alza le braccia e unisci i palmi sopra la testa. Resta 20-30 secondi respirando, poi cambia gamba.'], [
        'Stand and shift your weight onto your left leg, looking at a fixed point in front of you.',
        'Place the sole of your right foot on the inside of your left thigh, or on your calf, never on the knee.',
        'Raise your arms and join your palms overhead. Hold for 20-30 seconds while breathing, then switch legs.'], [
        'Όρθια στάση, φέρε το βάρος στο αριστερό πόδι και κοίτα ένα σταθερό σημείο μπροστά σου.',
        'Ακούμπησε το δεξί πέλμα στο εσωτερικό του αριστερού μηρού ή στη γάμπα, ποτέ στο γόνατο.',
        'Σήκωσε τα χέρια και ένωσε τις παλάμες πάνω από το κεφάλι. Μείνε 20-30 δευτερόλεπτα αναπνέοντας και μετά άλλαξε πόδι.']),
    ('Reverse_Table', ('Tavolo rovesciato', 'Reverse Table', 'Ανάποδο τραπέζι'), '', 'cerniera', 'principiante',
     ['gluteal'], ['triceps', 'deltoids', 'hamstring'], [
        'Seduto, piedi a terra alla larghezza delle anche e mani dietro il bacino, dita verso i piedi.',
        'Spingi con mani e talloni e alza il bacino, finché busto e cosce sono in linea.',
        'Stringi i glutei un momento in alto, poi scendi piano senza sederti del tutto.'], [
        'Sit with your feet on the floor hip-width apart and your hands behind your hips, fingers towards your feet.',
        'Push through your hands and heels and lift your hips, until your torso and thighs are in line.',
        'Squeeze your glutes for a moment at the top, then lower slowly without sitting all the way down.'], [
        'Σε καθιστή θέση, πέλματα στο πάτωμα στο άνοιγμα των γοφών και παλάμες πίσω από τη λεκάνη, δάχτυλα προς τα πόδια.',
        'Σπρώξε με παλάμες και φτέρνες και σήκωσε τη λεκάνη, μέχρι ο κορμός και οι μηροί να έρθουν σε ευθεία.',
        'Σφίξε για λίγο τους γλουτούς ψηλά και μετά κατέβα αργά, χωρίς να καθίσεις εντελώς.']),
    ('Jackknife_Sit-Up', ('V-up', 'Jackknives', 'V-up'), '', 'core', 'intermedio',
     ['abs'], ['quadriceps', 'obliques'], [
        'Sdraiato sulla schiena, gambe tese e unite, braccia tese oltre la testa.',
        'Alza insieme busto e gambe tese, finché le mani arrivano vicino ai piedi.',
        'Torna giù piano, senza lasciarti cadere. Se la schiena si inarca, piega un po\' le ginocchia.'], [
        'Lie on your back, legs straight and together, arms straight overhead.',
        'Lift your torso and straight legs together, until your hands come close to your feet.',
        'Lower slowly, without dropping. If your back arches, bend your knees a little.'], [
        'Ανάσκελα, πόδια τεντωμένα και ενωμένα, χέρια τεντωμένα πάνω από το κεφάλι.',
        'Σήκωσε μαζί τον κορμό και τα τεντωμένα πόδια, μέχρι τα χέρια να φτάσουν κοντά στα πέλματα.',
        'Κατέβα αργά, χωρίς να πέφτεις. Αν η μέση καμπυλώνει, λύγισε λίγο τα γόνατα.']),
    ('Butterfly_Hold', ('Farfalla', 'Butterfly Hold', 'Πεταλούδα'), '', 'mobilita', 'principiante',
     ['adductors'], ['gluteal'], [
        'Seduto a terra, unisci le piante dei piedi e lascia aprire le ginocchia di lato.',
        'Appoggia le mani sui piedi e allunga la schiena verso l\'alto.',
        'Inclinati appena in avanti dal bacino e resta 20-30 secondi respirando, senza spingere sulle ginocchia.'], [
        'Sit on the floor, bring the soles of your feet together and let your knees open out to the sides.',
        'Rest your hands on your feet and lengthen your back upwards.',
        'Lean slightly forward from your hips and hold for 20-30 seconds while breathing, without pushing on your knees.'], [
        'Κάθισε στο πάτωμα, ένωσε τα πέλματα και άφησε τα γόνατα να ανοίξουν στο πλάι.',
        'Ακούμπησε τα χέρια στα πέλματα και μάκρυνε την πλάτη προς τα πάνω.',
        'Γείρε ελαφρά μπροστά από τη λεκάνη και μείνε 20-30 δευτερόλεπτα αναπνέοντας, χωρίς να πιέζεις τα γόνατα.']),
    ('Band_Clamshell', ('Conchiglia con mini band', 'Band Clamshells', 'Κοχύλι με mini band'), 'mini_band', 'isolamento_gambe', 'principiante',
     ['gluteal'], [], [
        'Sdraiato sul fianco sinistro, ginocchia piegate, piedi uniti, mini band appena sopra le ginocchia.',
        "Tieni i piedi uniti e apri il ginocchio destro verso l'alto, senza far ruotare indietro il bacino.",
        "Fermati un attimo in alto, poi chiudi piano, resistendo all'elastico."], [
        'Lie on your left side, knees bent, feet together, mini band just above your knees.',
        'Keep your feet together and open your right knee upwards, without letting your hips roll back.',
        'Pause briefly at the top, then close slowly, resisting the band.'], [
        'Ξάπλωσε στο αριστερό πλευρό, γόνατα λυγισμένα, πέλματα ενωμένα, mini band λίγο πάνω από τα γόνατα.',
        'Κράτα τα πέλματα ενωμένα και άνοιξε το δεξί γόνατο προς τα πάνω, χωρίς να γυρίζει πίσω η λεκάνη.',
        'Σταμάτα για λίγο ψηλά και κλείσε αργά, αντιστεκόμενος στο λάστιχο.']),
    ('Band_Fire_Hydrant', ('Idrante con mini band', 'Band Fire Hydrants', 'Fire hydrant με mini band'), 'mini_band', 'isolamento_gambe', 'principiante',
     ['gluteal'], ['abs'], [
        'A quattro zampe, mani sotto le spalle e ginocchia sotto le anche, mini band appena sopra le ginocchia.',
        'Alza di lato il ginocchio destro, tenendolo piegato, senza ruotare il busto e con le braccia tese.',
        'Fermati un attimo in alto, poi torna giù piano.'], [
        'On all fours, hands under your shoulders and knees under your hips, mini band just above your knees.',
        'Lift your right knee out to the side, keeping it bent, without twisting your torso and with your arms straight.',
        'Pause briefly at the top, then lower slowly.'], [
        'Στα τέσσερα, χέρια κάτω από τους ώμους και γόνατα κάτω από τους γοφούς, mini band λίγο πάνω από τα γόνατα.',
        'Σήκωσε το δεξί γόνατο στο πλάι κρατώντας το λυγισμένο, χωρίς να στρίβεις τον κορμό και με τα χέρια τεντωμένα.',
        'Σταμάτα για λίγο ψηλά και κατέβα αργά.']),
    ('Band_Standing_Hip_Abduction', ('Abduzioni in piedi con mini band', 'Band Hip Abductions', 'Απαγωγές ισχίου με mini band'), 'mini_band', 'isolamento_gambe', 'principiante',
     ['gluteal'], [], [
        'In piedi sulla gamba sinistra, mini band appena sopra le ginocchia, mani unite davanti al petto.',
        'Apri di lato la gamba destra tesa, tenendo il busto dritto.',
        "Torna piano, senza appoggiare il peso sul piede destro. Se perdi l'equilibrio, tieniti a un muro."], [
        'Stand on your left leg, mini band just above your knees, hands together in front of your chest.',
        'Lift your straight right leg out to the side, keeping your torso upright.',
        'Return slowly, without putting weight on your right foot. If you lose your balance, hold on to a wall.'], [
        'Όρθιος στο αριστερό πόδι, mini band λίγο πάνω από τα γόνατα, χέρια ενωμένα μπροστά στο στήθος.',
        'Άνοιξε στο πλάι το δεξί πόδι τεντωμένο, κρατώντας τον κορμό ίσιο.',
        'Γύρισε αργά, χωρίς να ρίξεις βάρος στο δεξί πέλμα. Αν χάνεις την ισορροπία, στηρίξου σε έναν τοίχο.']),
    ('Skipping_Jump', ('Saltelli della corda', 'Skipping Jumps', 'Αναπηδήσεις σκοινάκι'), '', 'pliometria', 'principiante',
     ['calves'], ['quadriceps', 'deltoids'], [
        'In piedi, piedi vicini, gomiti lungo i fianchi, come se tenessi una corda per saltare.',
        'Rimbalza sulle punte con piccoli salti, tenendo le gambe tese, e fai girare i polsi.',
        "Atterra morbido sull'avampiede e riparti subito, senza appoggiare i talloni."], [
        'Stand with your feet close together and your elbows by your sides, as if holding a jump rope.',
        'Bounce on the balls of your feet with small jumps, keeping your legs straight, and circle your wrists.',
        'Land softly on the balls of your feet and go again right away, without touching your heels down.'], [
        'Όρθιος, πέλματα κοντά, αγκώνες στα πλευρά, σαν να κρατάς σκοινάκι.',
        'Αναπήδησε στις μύτες με μικρά άλματα, κρατώντας τα πόδια τεντωμένα, και γύρνα τους καρπούς.',
        'Προσγειώσου απαλά στο μπροστινό μέρος του πέλματος και ξεκίνα αμέσως πάλι, χωρίς να ακουμπούν οι φτέρνες.']),
    ('Shoulder_Bridge_Leg_Raise', ('Ponte con gamba che sale', 'Shoulder Bridge Leg Raises', 'Γέφυρα με άρση ποδιού'), '', 'cerniera', 'intermedio',
     ['gluteal'], ['hamstring'], [
        'Sdraiato sulla schiena, piede destro a terra vicino ai glutei, gamba sinistra tesa. Alza il bacino.',
        'Tieni il bacino fermo in alto e solleva la gamba sinistra tesa, finché punta verso il soffitto.',
        'Abbassala piano finché le cosce sono alla stessa altezza, senza far scendere o ruotare il bacino.'], [
        'Lie on your back, right foot on the floor near your glutes, left leg straight. Lift your hips.',
        'Keep your hips still and high and raise your straight left leg until it points at the ceiling.',
        'Lower it slowly until your thighs are level, without letting your hips drop or rotate.'], [
        'Ανάσκελα, δεξί πέλμα στο πάτωμα κοντά στους γλουτούς, αριστερό πόδι τεντωμένο. Σήκωσε τη λεκάνη.',
        'Κράτα τη λεκάνη ακίνητη ψηλά και σήκωσε το αριστερό πόδι τεντωμένο, μέχρι να δείχνει το ταβάνι.',
        'Κατέβασέ το αργά μέχρι οι μηροί να είναι στο ίδιο ύψος, χωρίς να πέφτει ή να στρίβει η λεκάνη.']),
    ('Bodyweight_Reverse_Lunge', ('Affondi indietro', 'Reverse Lunges', 'Προβολές προς τα πίσω'), '', 'affondo', 'principiante',
     ['quadriceps'], ['gluteal', 'hamstring', 'calves'], [
        'In piedi, piedi larghi quanto le anche, braccia lungo i fianchi.',
        'Fai un passo indietro e scendi finché il ginocchio dietro sfiora terra, con il busto dritto.',
        'Spingi sul tallone davanti per tornare in piedi e alterna le gambe a ogni ripetizione.'], [
        'Stand with your feet hip-width apart, arms by your sides.',
        'Step back and lower until your back knee almost touches the floor, keeping your torso upright.',
        'Push through your front heel to stand up and alternate legs with every rep.'], [
        'Όρθιος, πέλματα στο άνοιγμα των γοφών, χέρια στα πλευρά.',
        'Κάνε ένα βήμα πίσω και κατέβα μέχρι το πίσω γόνατο σχεδόν να αγγίξει το πάτωμα, με τον κορμό ίσιο.',
        'Σπρώξε με την μπροστινή φτέρνα για να σηκωθείς και άλλαζε πόδι σε κάθε επανάληψη.']),
    ('Warrior_1', ('Guerriero 1', 'Warrior 1', 'Πολεμιστής 1'), '', 'mobilita', 'principiante',
     ['quadriceps'], ['gluteal', 'deltoids'], [
        "Fai un passo lungo in avanti con il piede destro. Il piede dietro resta tutto a terra, girato un po' in fuori.",
        'Piega il ginocchio destro sopra la caviglia, tieni tesa la gamba dietro e porta le braccia in alto.',
        'Tieni il bacino rivolto in avanti e resta 20-30 secondi respirando.'], [
        'Take a long step forward with your right foot. Your back foot stays flat on the floor, turned out slightly.',
        'Bend your right knee over your ankle, keep your back leg straight and reach your arms up.',
        'Keep your hips facing forward and hold for 20-30 seconds while breathing.'], [
        'Κάνε ένα μεγάλο βήμα μπροστά με το δεξί πόδι. Το πίσω πέλμα μένει ολόκληρο στο πάτωμα, λίγο στραμμένο προς τα έξω.',
        'Λύγισε το δεξί γόνατο πάνω από τον αστράγαλο, κράτα τεντωμένο το πίσω πόδι και σήκωσε τα χέρια.',
        'Κράτα τη λεκάνη στραμμένη μπροστά και μείνε 20-30 δευτερόλεπτα αναπνέοντας.']),
    ('Warrior_3', ('Guerriero 3', 'Warrior 3', 'Πολεμιστής 3'), '', 'mobilita', 'intermedio',
     ['gluteal'], ['hamstring', 'lower-back', 'deltoids'], [
        'In piedi sulla gamba destra, braccia tese in alto.',
        'Inclina il busto in avanti dalle anche mentre la gamba sinistra tesa sale dietro.',
        "Fermati quando braccia, busto e gamba sono in linea. Tieni la gamba d'appoggio tesa e resta 15-30 secondi respirando."], [
        'Stand on your right leg, arms reaching straight up.',
        'Tilt your torso forward from your hips while your straight left leg rises behind you.',
        'Stop when your arms, torso and leg are in line. Keep your standing leg straight and hold for 15-30 seconds while breathing.'], [
        'Όρθιος στο δεξί πόδι, χέρια τεντωμένα ψηλά.',
        'Γείρε τον κορμό μπροστά από τους γοφούς, ενώ το αριστερό πόδι σηκώνεται πίσω τεντωμένο.',
        'Σταμάτα όταν χέρια, κορμός και πόδι είναι σε ευθεία. Κράτα το πόδι στήριξης τεντωμένο και μείνε 15-30 δευτερόλεπτα αναπνέοντας.']),
    # il codice resta quello del vecchio allungamento sul fianco: chi l'ha gia' in una scheda o nello storico trova questo
    ('On_Your_Side_Quad_Stretch', ('Allungamento dei quadricipiti in piedi', 'Standing Quad Stretch', 'Διάταση τετρακεφάλων όρθιος'), '', 'mobilita', 'principiante',
     ['quadriceps'], [], [
        'In piedi sulla gamba sinistra, vicino a un muro se ti serve un appoggio.',
        'Piega la gamba destra e afferra il piede dietro di te con la mano destra.',
        'Tieni le ginocchia vicine e spingi il bacino in avanti, senza inarcare la schiena. Resta 20-30 secondi e cambia lato.'], [
        'Stand on your left leg, near a wall if you need support.',
        'Bend your right leg and grab your foot behind you with your right hand.',
        'Keep your knees close together and push your hips forward, without arching your back. Hold for 20-30 seconds and switch sides.'], [
        'Όρθια στάση στο αριστερό πόδι, κοντά σε τοίχο αν χρειάζεσαι στήριγμα.',
        'Λύγισε το δεξί πόδι και πιάσε το πέλμα πίσω σου με το δεξί χέρι.',
        'Κράτα τα γόνατα κοντά και σπρώξε τη λεκάνη μπροστά, χωρίς να καμπυλώνεις τη μέση. Μείνε 20-30 δευτερόλεπτα και άλλαξε πλευρά.']),
    ('Bodyweight_Forward_Lunge', ('Affondi in avanti', 'Forward Lunges', 'Προβολές προς τα εμπρός'), '', 'affondo', 'principiante',
     ['quadriceps'], ['gluteal', 'hamstring', 'calves'], [
        'In piedi, piedi larghi quanto le anche, braccia lungo i fianchi.',
        "Fai un passo lungo in avanti e scendi finché il ginocchio dietro sfiora terra. Il braccio opposto alla gamba davanti va avanti, per l'equilibrio.",
        'Spingi sul piede davanti per tornare in piedi e alterna le gambe a ogni ripetizione.'], [
        'Stand with your feet hip-width apart, arms by your sides.',
        'Take a long step forward and lower until your back knee almost touches the floor. The arm opposite your front leg swings forward for balance.',
        'Push through your front foot to stand up and alternate legs with every rep.'], [
        'Όρθια στάση, πέλματα στο άνοιγμα των γοφών, χέρια στα πλευρά.',
        'Κάνε ένα μεγάλο βήμα μπροστά και κατέβα μέχρι το πίσω γόνατο σχεδόν να αγγίξει το πάτωμα. Το χέρι αντίθετα από το μπροστινό πόδι πάει μπροστά, για ισορροπία.',
        'Σπρώξε με το μπροστινό πέλμα για να σηκωθείς και άλλαζε πόδι σε κάθε επανάληψη.']),
    ('Bodyweight_Side_Lunge', ('Affondi laterali', 'Side Lunges', 'Πλάγιες προβολές'), '', 'affondo', 'principiante',
     ['quadriceps'], ['gluteal', 'adductors'], [
        'In piedi, piedi larghi quanto le anche, mani unite davanti al petto.',
        "Fai un passo largo di lato e siediti indietro su quella gamba. L'altra resta tesa, con tutto il piede a terra.",
        'Spingi sul piede della gamba piegata per tornare al centro e alterna le gambe a ogni ripetizione.'], [
        'Stand with your feet hip-width apart, hands together in front of your chest.',
        'Take a wide step to the side and sit back over that leg. Keep the other leg straight with the whole foot on the floor.',
        'Push through the foot of your bent leg to return to the centre and alternate legs with every rep.'], [
        'Όρθια στάση, πέλματα στο άνοιγμα των γοφών, χέρια ενωμένα μπροστά στο στήθος.',
        'Κάνε ένα μεγάλο βήμα στο πλάι και κάθισε προς τα πίσω πάνω σε αυτό το πόδι. Το άλλο μένει τεντωμένο, με όλο το πέλμα στο πάτωμα.',
        'Σπρώξε με το πέλμα του λυγισμένου ποδιού για να γυρίσεις στο κέντρο και άλλαζε πόδι σε κάθε επανάληψη.']),
    ('Hollow_Rocks', ('Dondolio in hollow', 'Hollow Body Rocks', 'Κούνιες hollow body'), '', 'core', 'avanzato',
     ['abs'], ['obliques', 'quadriceps'], [
        'Sdraiati sulla schiena, braccia tese oltre la testa e gambe tese. Solleva da terra spalle e gambe.',
        'Tieni la zona lombare arrotondata e il corpo rigido, come una barchetta.',
        'Dondola avanti e indietro senza cambiare la forma del corpo: il movimento non parte da braccia o gambe.'], [
        'Lie on your back with your arms straight overhead and your legs straight. Lift your shoulders and legs off the floor.',
        'Keep your lower back rounded and your body rigid, like a small boat.',
        'Rock back and forth without changing your body shape: the movement does not come from your arms or legs.'], [
        'Ξάπλωσε ανάσκελα, χέρια τεντωμένα πάνω από το κεφάλι και πόδια τεντωμένα. Σήκωσε ώμους και πόδια από το πάτωμα.',
        'Κράτα τη μέση στρογγυλεμένη και το σώμα άκαμπτο, σαν βαρκούλα.',
        'Κουνήσου μπρος πίσω χωρίς να αλλάζει το σχήμα του σώματος: η κίνηση δεν ξεκινά από τα χέρια ή τα πόδια.']),
    ('Spiderman_Push-Up', ('Piegamenti Spiderman', 'Spiderman Push-Ups', 'Κάμψεις Spiderman'), '', 'spinta_orizzontale', 'intermedio',
     ['chest'], ['triceps', 'deltoids', 'abs', 'obliques'], [
        "Parti in posizione di plank alto, mani un po' più larghe delle spalle.",
        'Mentre scendi, porta un ginocchio di lato verso il gomito, senza appoggiare il piede.',
        'Risali e riporta il piede a terra, poi alterna le gambe a ogni ripetizione.'], [
        'Start in a high plank, hands slightly wider than your shoulders.',
        'As you lower, bring one knee out to the side towards your elbow, keeping the foot off the floor.',
        'Push up and return your foot to the floor, then alternate legs with every rep.'], [
        'Ξεκίνα σε ψηλή σανίδα, παλάμες λίγο πιο ανοιχτά από τους ώμους.',
        'Καθώς κατεβαίνεις, φέρε το ένα γόνατο στο πλάι προς τον αγκώνα, χωρίς να ακουμπήσεις το πέλμα.',
        'Ανέβα και γύρνα το πέλμα στο πάτωμα, μετά άλλαζε πόδι σε κάθε επανάληψη.']),
    ('Camel_Pose', ('Cammello', 'Camel Pose', 'Στάση της καμήλας'), '', 'mobilita', 'intermedio',
     ['abs'], ['quadriceps', 'chest'], [
        'In ginocchio, ginocchia larghe quanto le anche e punte dei piedi puntate a terra.',
        "Apri il petto verso l'alto e inclinati indietro, portando le mani ai talloni una volta che ci arrivi senza sforzo.",
        'Tieni il bacino sopra le ginocchia e resta 20-30 secondi respirando. Se la schiena dà fastidio, scendi meno.'], [
        'Kneel with your knees hip-width apart and your toes tucked under.',
        'Open your chest upwards and lean back, bringing your hands to your heels when you can reach them without straining.',
        'Keep your hips over your knees and hold for 20-30 seconds while breathing. If your back feels uncomfortable, go less deep.'], [
        'Στα γόνατα, γόνατα στο άνοιγμα των γοφών και δάχτυλα των ποδιών πατημένα στο πάτωμα.',
        'Άνοιξε το στήθος προς τα πάνω και γείρε πίσω, φέρνοντας τα χέρια στις φτέρνες όταν τις φτάνεις χωρίς ζόρι.',
        'Κράτα τη λεκάνη πάνω από τα γόνατα και μείνε 20-30 δευτερόλεπτα αναπνέοντας. Αν ενοχλείται η μέση, κατέβα λιγότερο.']),
    ('Triangle_Pose', ('Triangolo', 'Triangle Pose', 'Στάση του τριγώνου'), '', 'mobilita', 'principiante',
     ['hamstring'], ['obliques', 'adductors'], [
        'Gambe larghe e tese, piede destro girato in fuori, braccia aperte di lato.',
        "Inclina il busto a destra dalle anche: la mano destra scende verso la caviglia e la sinistra sale verso l'alto.",
        'Tieni tese tutte e due le gambe e il petto aperto. Resta 20-30 secondi respirando, poi cambia lato.'], [
        'Stand with your legs wide and straight, right foot turned out, arms out to the sides.',
        'Tilt your torso to the right from your hips: your right hand goes down towards your ankle and your left hand reaches up.',
        'Keep both legs straight and your chest open. Hold for 20-30 seconds while breathing, then switch sides.'], [
        'Πόδια ανοιχτά και τεντωμένα, δεξί πέλμα στραμμένο προς τα έξω, χέρια ανοιχτά στο πλάι.',
        'Γείρε τον κορμό δεξιά από τους γοφούς: το δεξί χέρι κατεβαίνει προς τον αστράγαλο και το αριστερό ανεβαίνει ψηλά.',
        'Κράτα και τα δύο πόδια τεντωμένα και το στήθος ανοιχτό. Μείνε 20-30 δευτερόλεπτα αναπνέοντας, μετά άλλαξε πλευρά.']),
    ('Extended_Side_Angle_Pose', ('Angolo laterale esteso', 'Extended Side Angle Pose', 'Εκτεταμένη πλάγια γωνία'), '', 'mobilita', 'intermedio',
     ['quadriceps'], ['obliques', 'adductors', 'gluteal'], [
        'Gambe molto larghe, piede destro girato in fuori, braccia aperte di lato.',
        'Piega il ginocchio destro sopra la caviglia e porta la mano destra a terra, vicino al piede.',
        'Allunga il braccio sinistro sopra la testa, in linea con la gamba tesa. Resta 20-30 secondi respirando, poi cambia lato.'], [
        'Stand with your legs very wide, right foot turned out, arms out to the sides.',
        'Bend your right knee over your ankle and bring your right hand to the floor, next to your foot.',
        'Reach your left arm over your head, in line with your straight leg. Hold for 20-30 seconds while breathing, then switch sides.'], [
        'Πόδια πολύ ανοιχτά, δεξί πέλμα στραμμένο προς τα έξω, χέρια ανοιχτά στο πλάι.',
        'Λύγισε το δεξί γόνατο πάνω από τον αστράγαλο και φέρε το δεξί χέρι στο πάτωμα, δίπλα στο πέλμα.',
        'Τέντωσε το αριστερό χέρι πάνω από το κεφάλι, σε ευθεία με το τεντωμένο πόδι. Μείνε 20-30 δευτερόλεπτα αναπνέοντας, μετά άλλαξε πλευρά.']),
    ('Happy_Baby_Pose', ('Happy baby', 'Happy Baby Pose', 'Στάση του χαρούμενου μωρού'), '', 'mobilita', 'principiante',
     ['gluteal'], ['adductors', 'lower-back'], [
        'Sdraiati sulla schiena e porta le ginocchia verso le ascelle, larghe più del busto.',
        "Afferra le caviglie o i piedi dall'interno, con le piante rivolte verso l'alto.",
        'Tieni la schiena a terra e tira piano le ginocchia verso il pavimento. Resta 30-60 secondi respirando.'], [
        'Lie on your back and bring your knees towards your armpits, wider than your torso.',
        'Grab your ankles or feet from the inside, with your soles facing up.',
        'Keep your back on the floor and gently pull your knees towards the ground. Hold for 30-60 seconds while breathing.'], [
        'Ξάπλωσε ανάσκελα και φέρε τα γόνατα προς τις μασχάλες, πιο ανοιχτά από τον κορμό.',
        'Πιάσε τους αστραγάλους ή τα πέλματα από μέσα, με τις πατούσες προς τα πάνω.',
        'Κράτα την πλάτη στο πάτωμα και τράβα απαλά τα γόνατα προς το έδαφος. Μείνε 30-60 δευτερόλεπτα αναπνέοντας.']),
    ('Leg_Wipers', ('Tergicristalli', 'Leg Wipers', 'Υαλοκαθαριστήρες ποδιών'), '', 'core', 'avanzato',
     ['abs', 'obliques'], ['quadriceps'], [
        "Sdraiati sulla schiena, braccia aperte con avambracci e palmi a terra, gambe tese verso l'alto.",
        'Fai scendere le gambe unite da un lato, piano, finché la spalla opposta sta per staccarsi da terra.',
        "Riportale al centro con gli addominali e scendi dall'altro lato."], [
        'Lie on your back, arms out to the sides with forearms and palms on the floor, legs straight up.',
        'Slowly lower your legs together to one side, until your opposite shoulder is about to lift off the floor.',
        'Use your abs to bring them back to the centre and lower to the other side.'], [
        'Ξάπλωσε ανάσκελα, χέρια ανοιχτά με πήχεις και παλάμες στο πάτωμα, πόδια τεντωμένα προς τα πάνω.',
        'Κατέβασε αργά τα πόδια ενωμένα στη μία πλευρά, μέχρι ο αντίθετος ώμος να είναι έτοιμος να σηκωθεί από το πάτωμα.',
        'Φέρε τα πάλι στο κέντρο με τους κοιλιακούς και κατέβα από την άλλη πλευρά.']),
    ('Corkscrew_Reverse_Crunch', ('Crunch inverso a cavatappi', 'Corkscrew Reverse Crunches', 'Αντίστροφα ροκανίσματα με στροφή'), '', 'core', 'avanzato',
     ['abs', 'obliques'], ['quadriceps'], [
        "Sdraiati sulla schiena, gambe tese verso l'alto con le punte allungate, braccia un po' aperte con i palmi a terra.",
        'Spingi i piedi verso il soffitto e solleva bacino e schiena, girando il bacino da un lato come una vite. Le spalle restano a terra.',
        'Scendi piano riportando il bacino dritto e alterna il lato a ogni ripetizione.'], [
        'Lie on your back, legs straight up with toes pointed, arms slightly out to the sides with palms down.',
        'Push your feet towards the ceiling and lift your hips and back, turning your hips to one side like a screw. Your shoulders stay on the floor.',
        'Lower slowly, turning your hips straight again, and alternate sides with every rep.'], [
        'Ξάπλωσε ανάσκελα, πόδια τεντωμένα προς τα πάνω με τις μύτες τεντωμένες, χέρια λίγο ανοιχτά με τις παλάμες κάτω.',
        'Σπρώξε τα πέλματα προς το ταβάνι και σήκωσε λεκάνη και πλάτη, στρίβοντας τη λεκάνη προς τη μία πλευρά σαν βίδα. Οι ώμοι μένουν στο πάτωμα.',
        'Κατέβα αργά φέρνοντας τη λεκάνη πάλι ίσια και άλλαζε πλευρά σε κάθε επανάληψη.']),
    ('Plank_Knee_To_Elbow', ('Plank, ginocchia ai gomiti', 'Plank Knees-to-Elbows', 'Σανίδα, γόνατα στους αγκώνες'), '', 'core', 'intermedio',
     ['abs', 'obliques'], ['deltoids', 'quadriceps'], [
        'Parti in plank a braccia tese, mani sotto le spalle.',
        'Porta un ginocchio verso il gomito dello stesso lato, tenendo fermi spalle e bacino.',
        'Riporta il piede a terra e alterna le gambe a ogni ripetizione.'], [
        'Start in a high plank, hands under your shoulders.',
        'Bring one knee towards the elbow on the same side, keeping your shoulders and hips still.',
        'Return your foot to the floor and alternate legs with every rep.'], [
        'Ξεκίνα σε σανίδα με τεντωμένα χέρια, παλάμες κάτω από τους ώμους.',
        'Φέρε το ένα γόνατο προς τον αγκώνα της ίδιας πλευράς, κρατώντας ακίνητους τους ώμους και τη λεκάνη.',
        'Γύρνα το πέλμα στο πάτωμα και άλλαζε πόδι σε κάθε επανάληψη.']),
    ('Lying_Toe_Reach', ('Tocchi delle punte', 'Toe Reaches', 'Αγγίγματα δαχτύλων ποδιών'), '', 'core', 'principiante',
     ['abs'], ['obliques', 'quadriceps'], [
        "Sdraiati sulla schiena, gambe tese verso l'alto e braccia tese sopra il petto.",
        'Stacca le spalle da terra e allunga le mani verso le punte dei piedi.',
        'Scendi piano senza appoggiare la testa di colpo e ripeti.'], [
        'Lie on your back, legs straight up and arms straight above your chest.',
        'Lift your shoulders off the floor and reach your hands towards your toes.',
        'Lower slowly without dropping your head and repeat.'], [
        'Ξάπλωσε ανάσκελα, πόδια τεντωμένα προς τα πάνω και χέρια τεντωμένα πάνω από το στήθος.',
        'Σήκωσε τους ώμους από το πάτωμα και τέντωσε τα χέρια προς τις μύτες των ποδιών.',
        'Κατέβα αργά, χωρίς να αφήσεις απότομα το κεφάλι, και επανάλαβε.']),
    ('Side_Plank_Twist', ('Plank laterale con torsione', 'Side Plank Twists', 'Πλάγια σανίδα με στροφή'), '', 'core', 'intermedio',
     ['abs', 'obliques'], ['deltoids'], [
        "Parti in plank laterale sull'avambraccio destro, braccio sinistro teso verso l'alto.",
        'Gira piano il busto verso terra e passa la mano sinistra sotto il petto, tenendo alto il bacino.',
        'Riapri il busto e torna con il braccio in alto. Finite le ripetizioni, cambia lato.'], [
        'Start in a side plank on your right forearm, left arm reaching straight up.',
        'Slowly rotate your torso towards the floor and pass your left hand under your chest, keeping your hips high.',
        'Open your torso again and return your arm to the top. After all reps, switch sides.'], [
        'Ξεκίνα σε πλάγια σανίδα στον δεξί πήχη, αριστερό χέρι τεντωμένο ψηλά.',
        'Στρίψε αργά τον κορμό προς το πάτωμα και πέρασε το αριστερό χέρι κάτω από το στήθος, κρατώντας ψηλά τη λεκάνη.',
        'Άνοιξε πάλι τον κορμό και γύρνα το χέρι ψηλά. Μετά τις επαναλήψεις, άλλαξε πλευρά.']),
    ('Weighted_Hip_Raise', ('Ponte per glutei con peso', 'Weighted Hip Raises', 'Γέφυρα γλουτών με βάρος'), 'dischi', 'cerniera', 'principiante',
     ['gluteal'], ['hamstring'], [
        'Sdraiati sulla schiena, ginocchia piegate e piedi a terra. Appoggia il disco sul bacino e tienilo con le mani, gomiti bassi lungo i fianchi.',
        'Spingi sui talloni e solleva il bacino finché busto e cosce sono in linea.',
        'Stringi i glutei un secondo in alto, poi scendi piano.'], [
        'Lie on your back, knees bent and feet on the floor. Rest the plate on your hips and hold it with your hands, elbows low by your sides.',
        'Push through your heels and lift your hips until your torso and thighs are in line.',
        'Squeeze your glutes for a second at the top, then lower slowly.'], [
        'Ξάπλωσε ανάσκελα, γόνατα λυγισμένα και πέλματα στο πάτωμα. Ακούμπησε τον δίσκο στη λεκάνη και κράτα τον με τα χέρια, αγκώνες χαμηλά δίπλα στα πλευρά.',
        'Σπρώξε με τις φτέρνες και σήκωσε τη λεκάνη μέχρι ο κορμός και οι μηροί να είναι σε ευθεία.',
        'Σφίξε τους γλουτούς για ένα δευτερόλεπτο ψηλά και μετά κατέβα αργά.']),
    ('Seated_Forward_Bend', ('Piegamento in avanti da seduti', 'Seated Forward Bend', 'Καθιστή κάμψη εμπρός'), '', 'mobilita', 'principiante',
     ['hamstring'], ['lower-back', 'calves'], [
        "Siediti con le gambe tese in avanti e le punte dei piedi verso l'alto.",
        'Piegati dalle anche e allunga le mani verso i piedi, senza piegare le ginocchia. Se ci arrivi, afferrali da fuori.',
        'Fermati dove senti tirare dietro le cosce: non serve arrivare ai piedi. Resta 20-30 secondi respirando.'], [
        'Sit with your legs straight in front of you and your toes pointing up.',
        'Bend from your hips and reach your hands towards your feet, without bending your knees. If you can reach them, hold them from the outside.',
        "Stop where you feel the stretch behind your thighs: you don't need to reach your feet. Hold for 20-30 seconds while breathing."], [
        'Κάθισε με τα πόδια τεντωμένα μπροστά και τις μύτες των ποδιών προς τα πάνω.',
        'Σκύψε από τους γοφούς και τέντωσε τα χέρια προς τα πέλματα, χωρίς να λυγίσεις τα γόνατα. Αν τα φτάνεις, πιάσε τα από έξω.',
        'Σταμάτα εκεί που νιώθεις τέντωμα πίσω από τους μηρούς: δεν χρειάζεται να φτάσεις τα πέλματα. Μείνε 20-30 δευτερόλεπτα αναπνέοντας.']),
    ('Relaxation_Pose', ('Posizione di rilassamento', 'Relaxation Pose', 'Στάση χαλάρωσης'), '', 'mobilita', 'principiante',
     ['lower-back'], ['chest'], [
        "Sdraiati sulla schiena, gambe un po' aperte e braccia lontane dai fianchi, palmi verso l'alto.",
        'Lascia cadere i piedi in fuori e rilassa spalle, mani e viso.',
        'Respira piano dal naso e resta così da 1 a 5 minuti.'], [
        'Lie on your back, legs slightly apart and arms away from your sides, palms facing up.',
        'Let your feet fall outwards and relax your shoulders, hands and face.',
        'Breathe slowly through your nose and stay like this for 1 to 5 minutes.'], [
        'Ξάπλωσε ανάσκελα, πόδια λίγο ανοιχτά και χέρια μακριά από τα πλευρά, παλάμες προς τα πάνω.',
        'Άφησε τα πέλματα να πέσουν προς τα έξω και χαλάρωσε ώμους, χέρια και πρόσωπο.',
        'Ανάπνεε αργά από τη μύτη και μείνε έτσι από 1 έως 5 λεπτά.']),
    ('Burpee', ('Burpee', 'Burpees', 'Burpees'), '', 'pliometria', 'intermedio',
     ['quadriceps', 'chest'], ['gluteal', 'triceps', 'deltoids', 'abs'], [
        'In piedi, piegati in avanti e appoggia le mani a terra davanti ai piedi. Salta indietro con i piedi fino al plank.',
        'Scendi con il petto vicino a terra, poi spingi su il busto lasciando le cosce a terra.',
        'Riporta i piedi vicino alle mani con un salto, rialzati e salta in alto con le mani dietro la testa.'], [
        'From standing, bend forward and place your hands on the floor in front of your feet. Jump your feet back into a plank.',
        'Lower your chest close to the floor, then push your torso up while your thighs stay on the floor.',
        'Jump your feet back towards your hands, stand up and jump with your hands behind your head.'], [
        'Από όρθια στάση, σκύψε μπροστά και βάλε τις παλάμες στο πάτωμα μπροστά από τα πέλματα. Πήδα με τα πόδια πίσω σε σανίδα.',
        'Κατέβασε το στήθος κοντά στο πάτωμα, μετά σπρώξε τον κορμό πάνω αφήνοντας τους μηρούς στο πάτωμα.',
        'Φέρε με άλμα τα πόδια κοντά στα χέρια, σήκω και πήδα ψηλά με τα χέρια πίσω από το κεφάλι.']),
    ('Cossack_Squat', ('Squat cosacco', 'Cossack Squats', 'Κοζάκικο κάθισμα'), '', 'squat', 'intermedio',
     ['quadriceps', 'adductors'], ['gluteal', 'hamstring'], [
        "In piedi con i piedi molto larghi e le punte un po' in fuori.",
        "Piega una gamba e scendi da quel lato con il tallone a terra; l'altra gamba resta tesa, con la punta verso l'alto. Porta le braccia avanti per l'equilibrio.",
        'Spingi sul piede per tornare al centro e alterna i lati.'], [
        'Stand with your feet very wide and your toes slightly out.',
        'Bend one leg and lower to that side with your heel down; the other leg stays straight, toes pointing up. Reach your arms forward for balance.',
        'Push through your foot to return to the centre and alternate sides.'], [
        'Στάσου με τα πέλματα πολύ ανοιχτά και τις μύτες λίγο προς τα έξω.',
        'Λύγισε το ένα πόδι και κατέβα προς εκείνη την πλευρά με τη φτέρνα κάτω· το άλλο πόδι μένει τεντωμένο, με τη μύτη προς τα πάνω. Τέντωσε τα χέρια μπροστά για ισορροπία.',
        'Σπρώξε με το πέλμα για να γυρίσεις στο κέντρο και άλλαζε πλευρά.']),
    ('Speed_Skater', ('Salti del pattinatore', 'Speed Skaters', 'Άλματα του παγοδρόμου'), '', 'pliometria', 'intermedio',
     ['quadriceps', 'gluteal'], ['adductors', 'calves'], [
        "In piedi su una gamba, ginocchio un po' piegato e busto inclinato in avanti.",
        "Salta di lato e atterra morbido sull'altra gamba; il piede libero va dietro, senza appoggiarsi.",
        "Accompagna con le braccia come nella corsa e salta subito dall'altra parte."], [
        'Stand on one leg, knee slightly bent and torso leaning forward.',
        'Jump sideways and land softly on the other leg; the free foot goes behind you without touching the floor.',
        'Swing your arms as if running and jump straight back to the other side.'], [
        'Στάσου στο ένα πόδι, γόνατο λίγο λυγισμένο και κορμός σκυμμένος μπροστά.',
        'Πήδα στο πλάι και προσγειώσου μαλακά στο άλλο πόδι· το ελεύθερο πέλμα πάει πίσω, χωρίς να ακουμπήσει.',
        'Κούνα τα χέρια όπως στο τρέξιμο και πήδα αμέσως από την άλλη μεριά.']),
    ('Clapping_Pushup', ('Piegamenti con battuta di mani', 'Clapping Pushups', 'Κάμψεις με παλαμάκι'), '', 'spinta_orizzontale', 'avanzato',
     ['chest', 'triceps'], ['deltoids', 'abs'], [
        'Parti in plank a braccia tese, mani poco più larghe delle spalle e corpo in linea.',
        'Scendi con il petto vicino a terra, poi spingi forte fino a staccare le mani e battile sotto il petto.',
        'Riappoggia le mani e piega subito i gomiti per atterrare morbido.'], [
        'Start in a high plank, hands slightly wider than your shoulders and body in a straight line.',
        'Lower your chest close to the floor, then push hard until your hands leave the floor and clap them under your chest.',
        'Put your hands back down and bend your elbows right away to land softly.'], [
        'Ξεκίνα σε σανίδα με τεντωμένα χέρια, παλάμες λίγο πιο ανοιχτά από τους ώμους και σώμα σε ευθεία.',
        'Κατέβασε το στήθος κοντά στο πάτωμα, μετά σπρώξε δυνατά ώστε να σηκωθούν τα χέρια και χτύπα παλαμάκι κάτω από το στήθος.',
        'Ακούμπησε πάλι τις παλάμες και λύγισε αμέσως τους αγκώνες για μαλακή προσγείωση.']),
    ('Kettlebell_Halo', ('Halo con kettlebell', 'Halos', 'Halo με kettlebell'), 'kettlebell', 'spalle', 'principiante',
     ['deltoids'], ['triceps', 'trapezius', 'abs'], [
        'In piedi, tieni la kettlebell capovolta davanti al petto, con le mani ai lati del manico.',
        'Falla girare piano attorno alla testa: di lato si inclina indietro e dietro la nuca pende con il peso in basso. Tieni addome e glutei contratti.',
        'Torna davanti al petto raddrizzandola a testa in giù e alterna il verso a ogni giro.'], [
        'Stand holding the kettlebell upside down in front of your chest, hands on the sides of the handle.',
        'Slowly circle it around your head: at the side it tilts back, and behind your neck it hangs with the weight down. Keep your abs and glutes tight.',
        'Return to the front of your chest, turning it upside down again, and alternate direction with every circle.'], [
        'Όρθιος, κράτα το kettlebell ανάποδα μπροστά στο στήθος, με τα χέρια στα πλάγια της λαβής.',
        'Γύρισέ το αργά γύρω από το κεφάλι: στο πλάι γέρνει προς τα πίσω και πίσω από τον αυχένα κρέμεται με το βάρος κάτω. Κράτα σφιγμένους κοιλιακούς και γλουτούς.',
        'Γύρνα μπροστά στο στήθος, γυρίζοντάς το πάλι ανάποδα, και άλλαζε φορά σε κάθε κύκλο.']),
    ('Kettlebell_Around_The_World', ('Giro della kettlebell attorno al corpo', 'Around the Worlds', 'Κύκλος kettlebell γύρω από το σώμα'), 'kettlebell', 'core', 'principiante',
     ['obliques', 'abs'], ['deltoids', 'forearm', 'gluteal'], [
        'In piedi, piedi larghi come le spalle, kettlebell in una mano e braccia tese.',
        'Fai girare il peso attorno ai fianchi, passandolo di mano davanti e dietro.',
        'Tieni fermi busto e bacino. A metà serie inverti il verso.'], [
        'Stand with your feet shoulder-width apart, kettlebell in one hand and arms straight.',
        'Move the weight around your hips, passing it from hand to hand in front and behind you.',
        'Keep your torso and hips still. Halfway through the set, reverse direction.'], [
        'Στάσου με τα πέλματα στο άνοιγμα των ώμων, το kettlebell στο ένα χέρι και τα χέρια τεντωμένα.',
        'Γύρισε το βάρος γύρω από τους γοφούς, αλλάζοντας χέρι μπροστά και πίσω.',
        'Κράτα ακίνητους τον κορμό και τη λεκάνη. Στα μισά του σετ άλλαξε φορά.']),
    ('Pigeon_Pose', ('Posizione del piccione', 'Pigeon', 'Στάση του περιστεριού'), '', 'mobilita', 'intermedio',
     ['gluteal'], ['quadriceps', 'lower-back'], [
        'Da quattro appoggi, porta il ginocchio destro avanti e appoggia lo stinco di traverso; stendi la gamba sinistra dietro.',
        'Tieni il bacino dritto e le mani a terra davanti a te, poi scendi piano con il busto in avanti.',
        'Resta 30 secondi respirando, senza forzare il ginocchio, poi cambia lato.'], [
        'From all fours, bring your right knee forward and rest your shin across the floor; stretch your left leg out behind you.',
        'Keep your hips square and your hands on the floor in front of you, then slowly lower your torso forward.',
        'Hold for 30 seconds while breathing, without forcing your knee, then switch sides.'], [
        'Από τα τέσσερα, φέρε το δεξί γόνατο μπροστά και ακούμπησε την κνήμη λοξά στο πάτωμα· τέντωσε το αριστερό πόδι πίσω.',
        'Κράτα τη λεκάνη ίσια και τις παλάμες στο πάτωμα μπροστά σου, μετά κατέβασε αργά τον κορμό μπροστά.',
        'Μείνε 30 δευτερόλεπτα αναπνέοντας, χωρίς να πιέζεις το γόνατο, μετά άλλαξε πλευρά.']),
    ('Advanced_Quad_Stretch', ('Allungamento avanzato dei quadricipiti', 'Advanced Quad Stretch', 'Προχωρημένη διάταση τετρακεφάλων'), '', 'mobilita', 'avanzato',
     ['quadriceps'], ['obliques'], [
        'In affondo con il ginocchio destro a terra dietro, appoggia la mano destra a terra accanto al piede sinistro.',
        'Gira il busto verso sinistra, prendi il piede destro con la mano sinistra e tiralo verso il gluteo.',
        'Spingi piano il bacino in avanti e resta 20-30 secondi, poi cambia lato.'], [
        'From a lunge with your right knee on the floor behind you, place your right hand on the floor next to your left foot.',
        'Turn your torso to the left, grab your right foot with your left hand and pull it towards your glutes.',
        'Gently push your hips forward and hold for 20-30 seconds, then switch sides.'], [
        'Σε προβολή με το δεξί γόνατο στο πάτωμα πίσω, ακούμπησε τη δεξιά παλάμη στο πάτωμα δίπλα στο αριστερό πέλμα.',
        'Στρίψε τον κορμό προς τα αριστερά, πιάσε το δεξί πέλμα με το αριστερό χέρι και τράβα το προς τον γλουτό.',
        'Σπρώξε απαλά τη λεκάνη μπροστά και μείνε 20-30 δευτερόλεπτα, μετά άλλαξε πλευρά.']),
    ('Sprawl', ('Sprawl', 'Sprawls', 'Sprawls'), '', 'pliometria', 'intermedio',
     ['quadriceps', 'abs'], ['deltoids', 'gluteal', 'chest'], [
        'In piedi, piegati in avanti dal bacino con le ginocchia appena flesse e appoggia le mani a terra, con le braccia tese.',
        "Salta indietro con i piedi fino al plank, senza accucciarti, con l'addome contratto.",
        'Riporta i piedi vicino alle mani con un salto, tenendo il bacino alto, e torna in piedi.'], [
        'From standing, bend forward from your hips with your knees slightly bent and place your hands on the floor, arms straight.',
        'Without squatting down, jump your feet back into a plank with your abs tight.',
        'Jump your feet back towards your hands, keeping your hips high, and stand up.'], [
        'Από όρθια στάση, σκύψε μπροστά από τη λεκάνη με τα γόνατα ελαφρά λυγισμένα και βάλε τις παλάμες στο πάτωμα, με τεντωμένα χέρια.',
        'Χωρίς να καθίσεις χαμηλά, πήγαινε με άλμα τα πόδια πίσω σε σανίδα, με σφιγμένους κοιλιακούς.',
        'Φέρε με άλμα τα πόδια κοντά στα χέρια, κρατώντας τη λεκάνη ψηλά, και σήκω όρθιος.']),
    ('Frogger', ('Frogger', 'Froggers', 'Froggers'), '', 'pliometria', 'intermedio',
     ['quadriceps', 'abs'], ['gluteal', 'adductors', 'deltoids'], [
        'Parti in plank a braccia tese, con le mani sotto le spalle.',
        'Salta in avanti e atterra in uno squat profondo, con i piedi fuori dalle mani e i talloni a terra. Tieni le mani appoggiate e il petto alto.',
        'Salta indietro in plank senza far cadere il bacino e ripeti.'], [
        'Start in a high plank with your hands under your shoulders.',
        'Jump forward and land in a deep squat, feet outside your hands and heels down. Keep your hands on the floor and your chest up.',
        'Jump back into a plank without letting your hips drop, and repeat.'], [
        'Ξεκίνα σε σανίδα με τεντωμένα χέρια, παλάμες κάτω από τους ώμους.',
        'Πήδα μπροστά και προσγειώσου σε βαθύ κάθισμα, με τα πέλματα έξω από τα χέρια και τις φτέρνες κάτω. Κράτα τις παλάμες στο πάτωμα και το στήθος ψηλά.',
        'Πήδα πίσω σε σανίδα χωρίς να πέσει η λεκάνη και επανάλαβε.']),
    ('Frogstand', ('Corvo', 'Crow Pose', 'Στάση του κορακιού'), '', 'spalle', 'avanzato',
     ['deltoids', 'triceps'], ['abs', 'chest', 'forearm'], [
        'Accovacciati, mani a terra larghe come le spalle e dita aperte. Piega i gomiti e appoggia le ginocchia sulla parte alta delle braccia.',
        'Sposta piano il peso in avanti sulle mani finché i piedi si staccano da terra.',
        "Resta in equilibrio 10-30 secondi, premendo con le dita e guardando un po' davanti alle mani, poi riappoggia i piedi piano."], [
        'Crouch down, hands on the floor shoulder-width apart and fingers spread. Bend your elbows and rest your knees on your upper arms.',
        'Slowly shift your weight forward onto your hands until your feet leave the floor.',
        'Balance for 10-30 seconds, pressing through your fingers and looking slightly ahead of your hands, then gently lower your feet.'], [
        'Κάθισε βαθιά, παλάμες στο πάτωμα στο άνοιγμα των ώμων και δάχτυλα ανοιχτά. Λύγισε τους αγκώνες και ακούμπησε τα γόνατα στο πάνω μέρος των χεριών.',
        'Μετέφερε αργά το βάρος μπροστά στις παλάμες μέχρι να σηκωθούν τα πέλματα από το πάτωμα.',
        'Κράτα ισορροπία 10-30 δευτερόλεπτα, πιέζοντας με τα δάχτυλα και κοιτώντας λίγο μπροστά από τα χέρια, μετά κατέβασε απαλά τα πόδια.']),
    ('Half_Moon_Pose', ('Mezzaluna', 'Half Moon Pose', 'Στάση του μισοφέγγαρου'), '', 'mobilita', 'intermedio',
     ['gluteal', 'obliques'], ['hamstring', 'adductors', 'deltoids'], [
        'Piegati sulla gamba destra e appoggia le dita della mano destra a terra, davanti al piede, con il braccio teso. Metti la mano sinistra sul fianco.',
        "Stendi la gamba destra e solleva la sinistra, aprendo il bacino e il petto di lato. Quando sei in equilibrio, porta il braccio sinistro verso l'alto.",
        'Resta 20-30 secondi respirando, torna giù piano e cambia lato.'], [
        'Bend over your right leg and place the fingertips of your right hand on the floor in front of your foot, arm straight. Put your left hand on your hip.',
        "Straighten your right leg and lift the left one, opening your hips and chest to the side. Once you're balanced, reach your left arm up.",
        'Hold for 20-30 seconds while breathing, lower slowly and switch sides.'], [
        'Σκύψε πάνω από το δεξί πόδι και ακούμπησε τα δάχτυλα του δεξιού χεριού στο πάτωμα, μπροστά από το πέλμα, με τεντωμένο χέρι. Βάλε το αριστερό χέρι στη μέση.',
        'Τέντωσε το δεξί πόδι και σήκωσε το αριστερό, ανοίγοντας τη λεκάνη και το στήθος στο πλάι. Όταν βρεις ισορροπία, τέντωσε το αριστερό χέρι προς τα πάνω.',
        'Μείνε 20-30 δευτερόλεπτα αναπνέοντας, κατέβα αργά και άλλαξε πλευρά.']),
    ('Plank_Up_Down', ('Plank alto e basso', 'Plank Switches', 'Σανίδα πάνω-κάτω'), '', 'core', 'intermedio',
     ['abs', 'obliques'], ['deltoids', 'triceps', 'chest'], [
        "Parti in plank a braccia tese, mani sotto le spalle e piedi un po' divaricati.",
        'Scendi sugli avambracci, un braccio alla volta, poi torna su appoggiando una mano alla volta.',
        'Tieni il bacino più fermo che puoi e alterna il braccio che comincia.'], [
        'Start in a high plank, hands under your shoulders and feet slightly apart.',
        'Lower onto your forearms, one arm at a time, then push back up one hand at a time.',
        'Keep your hips as still as you can and alternate the arm that starts.'], [
        'Ξεκίνα σε σανίδα με τεντωμένα χέρια, παλάμες κάτω από τους ώμους και πόδια λίγο ανοιχτά.',
        'Κατέβα στους πήχεις, ένα χέρι τη φορά, και ανέβα πάλι ακουμπώντας μία παλάμη τη φορά.',
        'Κράτα τη λεκάνη όσο πιο ακίνητη μπορείς και άλλαζε το χέρι που ξεκινά.']),
    ('Shrimp_Squat', ('Shrimp squat', 'Shrimp Squats', 'Shrimp squat'), '', 'squat', 'avanzato',
     ['quadriceps', 'gluteal'], ['hamstring', 'adductors', 'calves'], [
        'In piedi sulla gamba destra, con il ginocchio sinistro piegato e il piede dietro di te.',
        "Scendi piano piegando la gamba destra, con le braccia in avanti per l'equilibrio, finché il ginocchio sinistro sfiora terra. Tieni il tallone destro a terra.",
        'Spingi sul piede destro per tornare su. Finite le ripetizioni, cambia gamba.'], [
        'Stand on your right leg with your left knee bent and your foot behind you.',
        'Slowly bend your right leg, reaching your arms forward for balance, until your left knee lightly touches the floor. Keep your right heel down.',
        'Push through your right foot to come back up. When you finish the reps, switch legs.'], [
        'Στάσου στο δεξί πόδι, με το αριστερό γόνατο λυγισμένο και το πέλμα πίσω σου.',
        'Λύγισε αργά το δεξί πόδι, με τα χέρια μπροστά για ισορροπία, μέχρι το αριστερό γόνατο να αγγίξει ελαφρά το πάτωμα. Κράτα τη δεξιά φτέρνα κάτω.',
        'Σπρώξε με το δεξί πέλμα για να ανέβεις. Όταν τελειώσεις τις επαναλήψεις, άλλαξε πόδι.']),
    ('Kettlebell_Sumo_Deadlift', ('Stacco sumo con peso', 'Weighted Sumo Deadlifts', 'Σούμο άρση θανάτου με βάρος'), 'kettlebell|manubri', 'cerniera', 'principiante',
     ['gluteal', 'quadriceps'], ['adductors', 'hamstring', 'lower-back', 'forearm'], [
        'Piedi molto larghi e punte in fuori, con la kettlebell o un manubrio in verticale a terra tra i piedi. Scendi con la schiena dritta e prendi il peso con due mani.',
        'Spingi con i piedi e sali finché sei in piedi, con le braccia tese e il peso vicino al corpo. Stringi i glutei.',
        'Scendi piano spingendo il bacino indietro, fino a sfiorare terra con il peso.'], [
        'Feet very wide, toes turned out, with the kettlebell or an upright dumbbell on the floor between your feet. Lower down with a straight back and grab the weight with both hands.',
        'Push through your feet and stand up, arms straight and the weight close to your body. Squeeze your glutes.',
        'Lower slowly, pushing your hips back, until the weight lightly touches the floor.'], [
        'Πέλματα πολύ ανοιχτά και μύτες προς τα έξω, με το kettlebell ή έναν όρθιο αλτήρα στο πάτωμα ανάμεσα στα πόδια. Κατέβα με ίσια πλάτη και πιάσε το βάρος με τα δύο χέρια.',
        'Σπρώξε με τα πέλματα και σήκω όρθιος, με τεντωμένα χέρια και το βάρος κοντά στο σώμα. Σφίξε τους γλουτούς.',
        'Κατέβα αργά σπρώχνοντας τη λεκάνη πίσω, μέχρι το βάρος να αγγίξει ελαφρά το πάτωμα.']),
    ('Goblet_Lunge', ('Affondi goblet', 'Goblet Lunges', 'Προβολές goblet'), 'manubri|kettlebell', 'affondo', 'principiante',
     ['quadriceps'], ['calves', 'gluteal', 'hamstring', 'deltoids', 'biceps'], [
        'In piedi, tieni un manubrio in verticale vicino al petto, con le mani sotto il disco in alto e i gomiti bassi.',
        'Fai un passo lungo in avanti e scendi finché il ginocchio dietro sfiora terra. Tieni il busto dritto.',
        'Spingi con il piede davanti per tornare in piedi e alterna le gambe.'], [
        'Stand holding a dumbbell upright close to your chest, hands under the top end and elbows down.',
        'Take a long step forward and lower until your back knee nearly touches the floor. Keep your torso upright.',
        'Push through your front foot to stand back up and alternate legs.'], [
        'Όρθιος, κράτα έναν αλτήρα κάθετα κοντά στο στήθος, με τα χέρια κάτω από τον πάνω δίσκο και τους αγκώνες χαμηλά.',
        'Κάνε ένα μεγάλο βήμα μπροστά και κατέβα μέχρι το πίσω γόνατο σχεδόν να αγγίξει το πάτωμα. Κράτα τον κορμό ίσιο.',
        'Σπρώξε με το μπροστινό πέλμα για να σηκωθείς και άλλαζε πόδια.']),
    ('Band_Push_Up', ('Piegamenti con elastico', 'Banded Push-Ups', 'Κάμψεις με λάστιχο'), 'elastici', 'spinta_orizzontale', 'intermedio',
     ['chest'], ['deltoids', 'triceps'], [
        "Passa l'elastico dietro la schiena, all'altezza delle scapole, e blocca un capo sotto ogni mano. Mettiti in plank a braccia tese.",
        'Scendi piegando i gomiti a circa 45 gradi dal busto, con il corpo dritto dalla testa ai talloni.',
        "Spingi contro la resistenza dell'elastico fino a stendere le braccia."], [
        'Run the band across your upper back and hold one end under each hand. Get into a high plank.',
        'Lower yourself with your elbows at about 45 degrees from your torso, keeping your body straight from head to heels.',
        'Push against the band until your arms are straight.'], [
        'Πέρασε το λάστιχο πίσω από την πλάτη, στο ύψος των ωμοπλατών, και κράτα κάθε άκρη κάτω από μία παλάμη. Πάρε θέση σανίδας με τεντωμένα χέρια.',
        'Κατέβα με τους αγκώνες περίπου 45 μοίρες από τον κορμό και το σώμα ίσιο από το κεφάλι ως τις φτέρνες.',
        'Σπρώξε κόντρα στο λάστιχο μέχρι να τεντώσουν τα χέρια.']),
    ('Band_Squat', ('Squat con elastico', 'Banded Squats', 'Καθίσματα με λάστιχο'), 'elastici', 'squat', 'principiante',
     ['quadriceps'], ['gluteal', 'hamstring', 'adductors', 'deltoids'], [
        "Metti i piedi sull'elastico, larghi come le spalle. Tieni i capi all'altezza delle spalle, con i gomiti vicini al busto.",
        'Scendi portando indietro il bacino finché le cosce sono parallele a terra. Tieni il petto alto e i talloni a terra.',
        "Spingi con i piedi e torna in piedi contro la resistenza dell'elastico."], [
        'Stand on the band with your feet shoulder-width apart. Hold the ends at shoulder height, elbows close to your torso.',
        'Sit your hips back and lower until your thighs are parallel to the floor. Keep your chest up and your heels down.',
        'Push through your feet and stand up against the band.'], [
        'Πάτησε πάνω στο λάστιχο με τα πέλματα στο άνοιγμα των ώμων. Κράτα τις άκρες στο ύψος των ώμων, με τους αγκώνες κοντά στον κορμό.',
        'Πήγαινε τη λεκάνη πίσω και κατέβα μέχρι οι μηροί να γίνουν παράλληλοι με το πάτωμα. Κράτα το στήθος ψηλά και τις φτέρνες κάτω.',
        'Σπρώξε με τα πέλματα και σήκω κόντρα στο λάστιχο.']),
    ('Barbell_Clean', ('Girata con bilanciere', 'Clean', 'Κλιν με μπάρα'), 'bilanciere', 'total_body', 'avanzato',
     ['quadriceps', 'gluteal'], ['hamstring', 'lower-back', 'trapezius', 'deltoids', 'forearm'], [
        "Piedi larghi come il bacino, bilanciere vicino agli stinchi. Afferralo un po' più largo delle gambe, con la schiena dritta e le braccia tese.",
        'Solleva il bilanciere vicino al corpo. Superate le ginocchia, stendi con forza anche, ginocchia e caviglie.',
        'Tira i gomiti in alto, poi passali subito sotto la sbarra e ricevila sulle spalle in squat, con i gomiti avanti.',
        'Alzati in piedi, poi riporta giù il bilanciere con controllo. Impara il gesto con poco peso.'], [
        'Feet hip-width apart, barbell close to your shins. Grip it slightly wider than your legs, back straight and arms straight.',
        'Lift the bar close to your body. Once it passes your knees, powerfully extend your hips, knees and ankles.',
        'Pull your elbows up, then quickly whip them under the bar and catch it on your shoulders in a squat, elbows forward.',
        'Stand up, then lower the bar with control. Learn the movement with a light weight.'], [
        'Πέλματα στο άνοιγμα της λεκάνης, μπάρα κοντά στις κνήμες. Πιάσε την λίγο πιο ανοιχτά από τα πόδια, με ίσια πλάτη και τεντωμένα χέρια.',
        'Σήκωσε την μπάρα κοντά στο σώμα. Μόλις περάσει τα γόνατα, τέντωσε με δύναμη ισχία, γόνατα και αστραγάλους.',
        'Τράβα τους αγκώνες ψηλά, πέρασέ τους αμέσως κάτω από την μπάρα και υποδέξου την στους ώμους σε κάθισμα, με τους αγκώνες μπροστά.',
        'Σήκω όρθιος και κατέβασε την μπάρα με έλεγχο. Μάθε την κίνηση με λίγο βάρος.']),
    ('Cow_Face_Arms', ('Braccia a muso di mucca', 'Cow Face Arms', 'Χέρια σε στάση της αγελάδας'), '', 'mobilita', 'principiante',
     ['triceps', 'deltoids'], ['upper-back', 'chest'], [
        "In piedi, alza il braccio destro e piega il gomito, portando la mano dietro la schiena dall'alto.",
        "Porta la mano sinistra dietro la schiena dal basso, con il palmo verso l'esterno, e aggancia le dita dell'altra mano. Se non ci arrivi, usa un asciugamano.",
        'Resta 20-30 secondi con il busto dritto, respirando con calma, poi cambia lato.'], [
        'Standing, raise your right arm and bend the elbow, bringing your hand down behind your back.',
        "Bring your left hand up behind your back, palm facing out, and hook the fingers of the other hand. If you can't reach, use a towel.",
        'Hold for 20-30 seconds with your torso upright, breathing calmly, then switch sides.'], [
        'Όρθιος, σήκωσε το δεξί χέρι και λύγισε τον αγκώνα, φέρνοντας την παλάμη πίσω από την πλάτη από πάνω.',
        'Φέρε το αριστερό χέρι πίσω από την πλάτη από κάτω, με την παλάμη προς τα έξω, και πιάσε τα δάχτυλα του άλλου χεριού. Αν δεν φτάνεις, χρησιμοποίησε μια πετσέτα.',
        'Κράτα 20-30 δευτερόλεπτα με ίσιο κορμό, αναπνέοντας ήρεμα, μετά άλλαξε πλευρά.']),
    ('Dumbbell_Bulgarian_Split_Squat', ('Squat bulgaro con manubri', 'Double Dumbbell Bulgarian Split Squats', 'Βουλγαρικά καθίσματα με αλτήρες'), 'manubri+panca|manubri+rialzo', 'affondo', 'intermedio',
     ['quadriceps', 'gluteal'], ['hamstring', 'adductors', 'forearm'], [
        "In piedi davanti a una panca, un manubrio per mano. Appoggia il collo del piede dietro sulla panca e porta avanti l'altro piede.",
        'Scendi in verticale finché la coscia davanti è parallela a terra. Il ginocchio segue la punta del piede.',
        'Spingi con tutto il piede davanti per risalire. Finisci le ripetizioni, poi cambia gamba.'], [
        'Stand in front of a bench with a dumbbell in each hand. Rest the top of your back foot on the bench and step the other foot forward.',
        'Lower straight down until your front thigh is parallel to the floor. Your knee follows your toes.',
        'Push through your whole front foot to stand back up. Finish your reps, then switch legs.'], [
        'Στάσου μπροστά σε έναν πάγκο με έναν αλτήρα σε κάθε χέρι. Ακούμπησε το πάνω μέρος του πίσω πέλματος στον πάγκο και φέρε το άλλο πόδι μπροστά.',
        'Κατέβα κάθετα μέχρι ο μπροστινός μηρός να γίνει παράλληλος με το πάτωμα. Το γόνατο ακολουθεί τα δάχτυλα του ποδιού.',
        'Σπρώξε με όλο το μπροστινό πέλμα για να σηκωθείς. Τελείωσε τις επαναλήψεις και άλλαξε πόδι.']),
    ('Down_Dog_to_Cobra', ('Dal cane al cobra', 'Down Dog to Cobra', 'Από τον σκύλο στην κόμπρα'), '', 'mobilita', 'principiante',
     ['deltoids', 'abs'], ['lower-back', 'hamstring', 'chest', 'triceps'], [
        'Parti dal cane a testa in giù: mani e piedi a terra, bacino in alto, braccia e schiena in linea.',
        'Porta le spalle sopra le mani passando dal plank, poi abbassa piano il bacino e apri il petto in avanti, con le braccia tese.',
        'Spingi con le mani, riporta il bacino in alto e ripeti seguendo il respiro.'], [
        'Start in downward dog: hands and feet on the floor, hips high, arms and back in one line.',
        'Bring your shoulders over your hands through a plank, then slowly lower your hips and open your chest forward, arms straight.',
        'Push through your hands, lift your hips back up and repeat, following your breath.'], [
        'Ξεκίνα από τον σκύλο που κοιτάει κάτω: χέρια και πέλματα στο πάτωμα, λεκάνη ψηλά, χέρια και πλάτη σε μία ευθεία.',
        'Φέρε τους ώμους πάνω από τις παλάμες περνώντας από τη σανίδα, μετά κατέβασε αργά τη λεκάνη και άνοιξε το στήθος μπροστά, με τεντωμένα χέρια.',
        'Σπρώξε με τις παλάμες, σήκωσε ξανά τη λεκάνη και επανάλαβε ακολουθώντας την αναπνοή.']),
    ('Dumbbell_Cuban_Press', ('Cuban press con manubri', 'Dumbbell Cuban Press', 'Κουβανέζικη πίεση με αλτήρες'), 'manubri', 'spalle', 'intermedio',
     ['deltoids'], ['trapezius', 'upper-back', 'triceps'], [
        "In piedi, due manubri leggeri davanti alle cosce. Porta i gomiti in alto e in fuori, fino all'altezza delle spalle.",
        "Tieni fermi i gomiti e ruota gli avambracci verso l'alto, finché i manubri sono sopra i gomiti.",
        'Spingi i manubri sopra la testa, poi torna indietro passando dalle stesse posizioni, con calma.'], [
        'Stand with two light dumbbells in front of your thighs. Lift your elbows up and out to shoulder height.',
        'Keep your elbows still and rotate your forearms up until the dumbbells are above your elbows.',
        'Press the dumbbells overhead, then slowly return through the same positions.'], [
        'Όρθιος, δύο ελαφριοί αλτήρες μπροστά στους μηρούς. Σήκωσε τους αγκώνες προς τα πάνω και έξω, ως το ύψος των ώμων.',
        'Κράτα σταθερούς τους αγκώνες και στρίψε τους πήχεις προς τα πάνω, μέχρι οι αλτήρες να βρεθούν πάνω από τους αγκώνες.',
        'Σπρώξε τους αλτήρες πάνω από το κεφάλι και γύρνα αργά από τις ίδιες θέσεις.']),
    ('Elevated_Split_Squat', ('Split squat con piede rialzato', 'Elevated Split Squats', 'Προβολή με το πίσω πόδι ψηλά'), 'panca|rialzo', 'affondo', 'principiante',
     ['quadriceps', 'gluteal'], ['hamstring', 'adductors'], [
        "Appoggia il collo del piede dietro su una panca e porta avanti l'altro piede. Mani unite davanti al petto.",
        'Scendi in verticale finché la coscia davanti è parallela a terra, con il busto quasi dritto.',
        'Spingi con il piede davanti per risalire. Finisci le ripetizioni, poi cambia gamba.'], [
        'Rest the top of your back foot on a bench and step the other foot forward. Hands together in front of your chest.',
        'Lower straight down until your front thigh is parallel to the floor, torso almost upright.',
        'Push through your front foot to stand back up. Finish your reps, then switch legs.'], [
        'Ακούμπησε το πάνω μέρος του πίσω πέλματος σε έναν πάγκο και φέρε το άλλο πόδι μπροστά. Χέρια ενωμένα μπροστά στο στήθος.',
        'Κατέβα κάθετα μέχρι ο μπροστινός μηρός να γίνει παράλληλος με το πάτωμα, με τον κορμό σχεδόν ίσιο.',
        'Σπρώξε με το μπροστινό πέλμα για να σηκωθείς. Τελείωσε τις επαναλήψεις και άλλαξε πόδι.']),
    ('Forearm_Stretch', ('Allungamento degli avambracci', 'Forearm Stretch', 'Διάταση πήχεων'), '', 'mobilita', 'principiante',
     ['forearm'], ['biceps'], [
        'A quattro zampe, gira le mani con le dita verso le ginocchia e i palmi a terra.',
        'Con le braccia tese, porta piano il bacino indietro finché senti tirare gli avambracci. Tieni i palmi appoggiati.',
        'Resta qualche secondo, torna avanti e ripeti senza forzare i polsi.'], [
        'On all fours, turn your hands so your fingers point towards your knees, palms on the floor.',
        'Keeping your arms straight, slowly move your hips back until you feel a stretch in your forearms. Keep your palms down.',
        'Hold for a few seconds, come forward and repeat without forcing your wrists.'], [
        'Στα τέσσερα, γύρισε τα χέρια με τα δάχτυλα προς τα γόνατα και τις παλάμες στο πάτωμα.',
        'Με τεντωμένα χέρια, πήγαινε αργά τη λεκάνη πίσω μέχρι να νιώσεις διάταση στους πήχεις. Κράτα τις παλάμες κάτω.',
        'Μείνε λίγα δευτερόλεπτα, γύρνα μπροστά και επανάλαβε χωρίς να πιέζεις τους καρπούς.']),
    ('Lying_Glute_Stretch', ('Allungamento dei glutei', 'Glute Stretch', 'Διάταση γλουτών'), '', 'mobilita', 'principiante',
     ['gluteal'], ['hamstring'], [
        'Sdraiati sulla schiena e appoggia la caviglia destra sulla coscia sinistra, vicino al ginocchio.',
        'Prendi la coscia sinistra da dietro con tutte e due le mani. Tieni le braccia distese e lascia la gamba rilassata: bastano le braccia a tenerla in trazione.',
        'Testa e schiena restano a terra. Resta 20-30 secondi respirando, poi cambia lato.'], [
        'Lie on your back and rest your right ankle on your left thigh, near the knee.',
        'Hold the back of your left thigh with both hands. Keep your arms straight and your leg relaxed: your arms alone hold the stretch.',
        'Keep your head and back on the floor. Hold for 20-30 seconds while breathing, then switch sides.'], [
        'Ξάπλωσε ανάσκελα και ακούμπησε τον δεξιό αστράγαλο στον αριστερό μηρό, κοντά στο γόνατο.',
        'Πιάσε τον αριστερό μηρό από πίσω με τα δύο χέρια. Κράτα τα χέρια τεντωμένα και το πόδι χαλαρό: αρκούν τα χέρια για να κρατήσουν τη διάταση.',
        'Το κεφάλι και η πλάτη μένουν στο πάτωμα. Κράτα 20-30 δευτερόλεπτα αναπνέοντας, μετά άλλαξε πλευρά.']),
    ('Wall_Handstand_Hold', ('Verticale al muro', 'Handstand Hold', 'Κατακόρυφο στον τοίχο'), '', 'spinta_verticale', 'avanzato',
     ['deltoids'], ['triceps', 'abs', 'trapezius', 'forearm'], [
        'Metti le mani a terra a circa una spanna dal muro, larghe come le spalle, e slancia le gambe fino ad appoggiare i talloni al muro.',
        'Stendi le braccia e spingi le spalle verso le orecchie. Addome e glutei stretti, corpo in linea.',
        'Resta così respirando. Quando le spalle cedono, scendi una gamba alla volta.'], [
        "Place your hands on the floor about a hand's length from the wall, shoulder-width apart, and kick up until your heels rest on the wall.",
        'Straighten your arms and push your shoulders towards your ears. Brace your abs and glutes, body in line.',
        'Hold while breathing. When your shoulders give in, come down one leg at a time.'], [
        'Βάλε τις παλάμες στο πάτωμα περίπου μια πιθαμή από τον τοίχο, στο άνοιγμα των ώμων, και δώσε ώθηση στα πόδια μέχρι οι φτέρνες να ακουμπήσουν στον τοίχο.',
        'Τέντωσε τα χέρια και σπρώξε τους ώμους προς τα αυτιά. Σφίξε κοιλιά και γλουτούς, με το σώμα σε ευθεία.',
        'Κράτα τη θέση αναπνέοντας. Όταν κουραστούν οι ώμοι, κατέβα με ένα πόδι τη φορά.']),
    ('Kettlebell_Goblet_Split_Squat', ('Split squat goblet con kettlebell', 'Kettlebell Goblet Split Squats', 'Προβολή goblet με kettlebell και το πίσω πόδι ψηλά'), 'kettlebell+panca|kettlebell+rialzo', 'affondo', 'intermedio',
     ['quadriceps', 'gluteal'], ['hamstring', 'adductors', 'deltoids', 'biceps'], [
        "Tieni la kettlebell davanti al petto con due mani. Appoggia il collo del piede dietro sulla panca e porta avanti l'altro piede.",
        'Scendi in verticale finché la coscia davanti è parallela a terra, con il petto alto e il peso vicino al corpo.',
        'Spingi con tutto il piede davanti per risalire. Finisci le ripetizioni, poi cambia gamba.'], [
        'Hold the kettlebell in front of your chest with both hands. Rest the top of your back foot on the bench and step the other foot forward.',
        'Lower straight down until your front thigh is parallel to the floor, chest up and the weight close to your body.',
        'Push through your whole front foot to stand back up. Finish your reps, then switch legs.'], [
        'Κράτα το kettlebell μπροστά στο στήθος με τα δύο χέρια. Ακούμπησε το πάνω μέρος του πίσω πέλματος στον πάγκο και φέρε το άλλο πόδι μπροστά.',
        'Κατέβα κάθετα μέχρι ο μπροστινός μηρός να γίνει παράλληλος με το πάτωμα, με το στήθος ψηλά και το βάρος κοντά στο σώμα.',
        'Σπρώξε με όλο το μπροστινό πέλμα για να σηκωθείς. Τελείωσε τις επαναλήψεις και άλλαξε πόδι.']),
    ('Standing_Knee_Hug', ('Ginocchio al petto in piedi', 'Knee Lifts', 'Γόνατο στο στήθος όρθιος'), '', 'mobilita', 'principiante',
     ['gluteal'], ['quadriceps', 'abs', 'hamstring'], [
        'In piedi, solleva un ginocchio e prendilo con le mani appena sotto, sullo stinco.',
        "Tira il ginocchio verso il petto per un attimo. Tieni il busto dritto e la gamba d'appoggio tesa.",
        'Riporta il piede a terra con controllo e ripeti alternando le gambe.'], [
        'Standing, lift one knee and hold it with both hands just below, on the shin.',
        'Pull the knee towards your chest for a moment. Keep your torso upright and your standing leg straight.',
        'Lower the foot with control and repeat, alternating legs.'], [
        'Όρθιος, σήκωσε το ένα γόνατο και πιάσε το με τα δύο χέρια λίγο πιο κάτω, στην κνήμη.',
        'Τράβα το γόνατο προς το στήθος για μια στιγμή. Κράτα τον κορμό ίσιο και το πόδι στήριξης τεντωμένο.',
        'Κατέβασε το πέλμα με έλεγχο και επανάλαβε εναλλάξ.']),
    ('Lunge_And_Reach', ('Affondo con apertura', 'Lunge and Reach', 'Προβολή με άνοιγμα χεριού'), '', 'mobilita', 'principiante',
     ['gluteal', 'obliques'], ['hamstring', 'quadriceps', 'deltoids', 'upper-back'], [
        "Mettiti in affondo profondo: piede destro avanti, gamba sinistra tesa dietro, mano sinistra a terra all'interno del piede.",
        'Piega il braccio destro e porta il gomito a terra, accanto al piede davanti.',
        'Alza il gomito ruotando il busto verso la gamba davanti, con la mano vicino al petto, poi stendi il braccio verso il soffitto. Segui la mano con lo sguardo.',
        'Ripiega il braccio e torna giù con il gomito, senza fermarti. Finisci le ripetizioni, poi cambia lato.'], [
        'Get into a deep lunge: right foot forward, left leg straight behind you, left hand on the floor inside your foot.',
        'Bend your right arm and bring the elbow to the floor, next to your front foot.',
        'Lift the elbow as you rotate your torso towards your front leg, hand close to your chest, then extend the arm to the ceiling. Follow your hand with your eyes.',
        'Fold the arm and bring the elbow back down without pausing. Finish your reps, then switch sides.'], [
        'Πάρε θέση βαθιάς προβολής: δεξί πέλμα μπροστά, αριστερό πόδι τεντωμένο πίσω, αριστερή παλάμη στο πάτωμα από τη μέσα πλευρά του πέλματος.',
        'Λύγισε το δεξί χέρι και φέρε τον αγκώνα στο πάτωμα, δίπλα στο μπροστινό πέλμα.',
        'Σήκωσε τον αγκώνα στρέφοντας τον κορμό προς το μπροστινό πόδι, με την παλάμη κοντά στο στήθος, και μετά τέντωσε το χέρι προς το ταβάνι. Ακολούθησε το χέρι με το βλέμμα.',
        'Δίπλωσε το χέρι και κατέβασε ξανά τον αγκώνα χωρίς παύση. Τελείωσε τις επαναλήψεις και άλλαξε πλευρά.']),
    ('Lunge_Rotate', ('Affondi con torsione', 'Lunge Rotate', 'Προβολές με στροφή κορμού'), '', 'affondo', 'principiante',
     ['quadriceps', 'obliques'], ['gluteal', 'hamstring', 'abs'], [
        'In piedi, unisci le mani davanti al petto con i gomiti aperti.',
        'Fai un passo avanti e scendi finché il ginocchio dietro sfiora il pavimento.',
        'Ruota il busto verso la gamba davanti: i gomiti restano aperti e il bacino guarda in avanti.',
        'Torna al centro, spingi con il piede davanti per rialzarti e alterna le gambe.'], [
        'Standing, bring your hands together in front of your chest with your elbows wide.',
        'Step forward and lower until your back knee almost touches the floor.',
        'Rotate your torso towards your front leg: keep your elbows wide and your hips facing forward.',
        'Return to the centre, push through your front foot to stand up and alternate legs.'], [
        'Όρθιος, ένωσε τα χέρια μπροστά στο στήθος με τους αγκώνες ανοιχτούς.',
        'Κάνε ένα βήμα μπροστά και κατέβα μέχρι το πίσω γόνατο σχεδόν να αγγίξει το πάτωμα.',
        'Στρέψε τον κορμό προς το μπροστινό πόδι: οι αγκώνες μένουν ανοιχτοί και η λεκάνη κοιτάει μπροστά.',
        'Γύρνα στο κέντρο, σπρώξε με το μπροστινό πέλμα για να σηκωθείς και συνέχισε εναλλάξ.']),
    ('One_Hand_Push_Up', ('Piegamenti su una mano', 'One-Handed Push-Ups', 'Κάμψεις με ένα χέρι'), '', 'spinta_orizzontale', 'avanzato',
     ['chest', 'triceps'], ['deltoids', 'abs', 'obliques'], [
        "In plank con i piedi ben larghi, metti una mano a terra sotto il petto e porta l'altra dietro la schiena.",
        'Scendi con il gomito vicino al busto, tenendo spalle e bacino paralleli al pavimento.',
        'Spingi fino a stendere il braccio. Finisci le ripetizioni, poi cambia braccio. Se è troppo difficile, appoggia la mano su un rialzo.'], [
        'In a plank with your feet wide apart, place one hand on the floor under your chest and the other behind your back.',
        'Lower yourself with your elbow close to your torso, keeping shoulders and hips parallel to the floor.',
        'Push until your arm is straight. Finish your reps, then switch arms. If it is too hard, place your hand on a raised surface.'], [
        'Σε σανίδα με τα πόδια ανοιχτά, βάλε τη μία παλάμη στο πάτωμα κάτω από το στήθος και το άλλο χέρι πίσω από την πλάτη.',
        'Κατέβα με τον αγκώνα κοντά στον κορμό, κρατώντας ώμους και λεκάνη παράλληλα με το πάτωμα.',
        'Σπρώξε μέχρι να τεντώσει το χέρι. Τελείωσε τις επαναλήψεις και άλλαξε χέρι. Αν είναι πολύ δύσκολο, στήριξε την παλάμη σε ψηλότερη επιφάνεια.']),
    ('One_Leg_Jump', ('Salti su una gamba', 'One-Legged Jumps', 'Άλματα στο ένα πόδι'), '', 'pliometria', 'intermedio',
     ['quadriceps', 'calves'], ['gluteal', 'abs', 'hamstring'], [
        "In equilibrio su una gamba, piega un po' il ginocchio e porta indietro le braccia.",
        "Salta spingendo con il piede a terra: l'altro ginocchio sale all'altezza del bacino e le braccia danno slancio.",
        'Atterra morbido sullo stesso piede, con il ginocchio in linea con la punta. Finisci le ripetizioni, poi cambia gamba.'], [
        'Balancing on one leg, bend the knee slightly and swing your arms back.',
        'Jump by pushing off that foot: drive the other knee up to hip height and use your arms for momentum.',
        'Land softly on the same foot, knee in line with your toes. Finish your reps, then switch legs.'], [
        'Σε ισορροπία στο ένα πόδι, λύγισε λίγο το γόνατο και φέρε τα χέρια πίσω.',
        'Πήδα σπρώχνοντας με αυτό το πέλμα: το άλλο γόνατο ανεβαίνει στο ύψος της λεκάνης και τα χέρια δίνουν ώθηση.',
        'Προσγειώσου μαλακά στο ίδιο πόδι, με το γόνατο στην ευθεία των δαχτύλων. Τελείωσε τις επαναλήψεις και άλλαξε πόδι.']),
    ('Pancake_Stretch', ('Pancake', 'Pancake Stretch', 'Διάταση pancake'), '', 'mobilita', 'intermedio',
     ['adductors', 'hamstring'], ['lower-back'], [
        "Siediti a terra con le gambe tese e ben divaricate, punte dei piedi verso l'alto e mani davanti a te.",
        'Piegati in avanti dalle anche facendo scivolare le mani sul pavimento. Allunga la schiena invece di incurvarla.',
        "Fermati dove senti tirare all'interno delle cosce e resta 20-30 secondi respirando."], [
        'Sit on the floor with your legs straight and wide apart, toes pointing up and hands in front of you.',
        'Fold forward from your hips, sliding your hands along the floor. Lengthen your back instead of rounding it.',
        'Stop where you feel the stretch in your inner thighs and hold for 20-30 seconds while breathing.'], [
        'Κάθισε στο πάτωμα με τα πόδια τεντωμένα και ανοιχτά, τα δάχτυλα προς τα πάνω και τα χέρια μπροστά σου.',
        'Σκύψε μπροστά από τα ισχία γλιστρώντας τις παλάμες στο πάτωμα. Μάκρυνε την πλάτη αντί να την καμπουριάζεις.',
        'Σταμάτα εκεί που νιώθεις διάταση στο εσωτερικό των μηρών και κράτα 20-30 δευτερόλεπτα αναπνέοντας.']),
    ('Pike_Push_Up', ('Piegamenti a V rovesciata', 'Pike Push-Ups', 'Κάμψεις pike'), '', 'spinta_verticale', 'intermedio',
     ['deltoids'], ['triceps', 'chest', 'abs'], [
        'Dal plank cammina con i piedi verso le mani e alza il bacino, formando una V rovesciata.',
        'Piega i gomiti e porta la testa verso il pavimento, poco davanti alle mani. Il bacino resta alto.',
        'Spingi con le spalle fino a stendere le braccia.'], [
        'From a plank, walk your feet towards your hands and lift your hips into an inverted V.',
        'Bend your elbows and lower your head towards the floor, just in front of your hands. Keep your hips high.',
        'Push with your shoulders until your arms are straight.'], [
        'Από τη σανίδα, περπάτησε με τα πόδια προς τα χέρια και σήκωσε τη λεκάνη, σχηματίζοντας ανάποδο V.',
        'Λύγισε τους αγκώνες και φέρε το κεφάλι προς το πάτωμα, λίγο μπροστά από τις παλάμες. Η λεκάνη μένει ψηλά.',
        'Σπρώξε με τους ώμους μέχρι να τεντώσουν τα χέρια.']),
    ('Plate_Cocoon', ('Bozzolo con disco', 'Plate Cocoons', 'Κουκούλι με δίσκο'), 'dischi', 'core', 'intermedio',
     ['abs'], ['quadriceps', 'obliques', 'deltoids'], [
        'Sdraiati sulla schiena con le gambe tese appena sollevate e il disco tenuto con due mani oltre la testa.',
        'Porta insieme le ginocchia verso il petto e il disco sopra le ginocchia. La schiena resta sempre a terra.',
        'Torna a distenderti con controllo, senza appoggiare i piedi e senza inarcare la schiena.'], [
        'Lie on your back with your legs straight and slightly lifted, holding the plate with both hands beyond your head.',
        'Bring your knees towards your chest and the plate over your knees at the same time. Keep your back on the floor.',
        'Stretch out again with control, without resting your feet or arching your back.'], [
        'Ξάπλωσε ανάσκελα με τα πόδια τεντωμένα και ελαφρώς σηκωμένα, κρατώντας τον δίσκο με τα δύο χέρια πίσω από το κεφάλι.',
        'Φέρε μαζί τα γόνατα προς το στήθος και τον δίσκο πάνω από τα γόνατα. Η πλάτη μένει πάντα στο πάτωμα.',
        'Τεντώσου ξανά με έλεγχο, χωρίς να ακουμπήσεις τα πόδια και χωρίς να λυγίσεις την πλάτη σε τόξο.']),
    ('Plate_Sit_Up', ('Sit-up con disco', 'Plate Sit-Ups', 'Κοιλιακοί sit-up με δίσκο'), 'dischi', 'core', 'intermedio',
     ['abs'], ['obliques', 'deltoids', 'quadriceps'], [
        'Sdraiati sulla schiena con le ginocchia piegate e i piedi a terra. Tieni il disco con due mani, a braccia tese verso il soffitto.',
        "Stacca prima le spalle e poi la schiena, fino a sederti. Il disco resta sempre puntato verso l'alto.",
        'Torna giù con controllo, una vertebra alla volta, senza piegare le braccia.'], [
        'Lie on your back with your knees bent and feet on the floor. Hold the plate with both hands, arms straight towards the ceiling.',
        'Peel your shoulders and then your back off the floor until you are sitting up. Keep the plate pointing at the ceiling.',
        'Lower back down with control, one vertebra at a time, without bending your arms.'], [
        'Ξάπλωσε ανάσκελα με τα γόνατα λυγισμένα και τα πέλματα στο πάτωμα. Κράτα τον δίσκο με τα δύο χέρια, τεντωμένα προς το ταβάνι.',
        'Σήκωσε πρώτα τους ώμους και μετά την πλάτη, μέχρι να καθίσεις. Ο δίσκος μένει πάντα προς τα πάνω.',
        'Κατέβα με έλεγχο, έναν σπόνδυλο τη φορά, χωρίς να λυγίσεις τα χέρια.']),
    ('Plate_Triceps_Extension', ('Estensioni dei tricipiti con disco', 'Plate Triceps Extensions', 'Εκτάσεις τρικεφάλων με δίσκο'), 'dischi', 'braccia', 'principiante',
     ['triceps'], ['deltoids'], [
        'In piedi, tieni il disco ai lati con due mani sopra la testa, a braccia tese.',
        'Piega i gomiti e fai scendere il disco dietro la nuca. I gomiti restano fermi e puntati in alto.',
        'Stendi le braccia e riporta il disco sopra la testa, senza inarcare la schiena.'], [
        'Stand tall and hold the plate by its sides with both hands overhead, arms straight.',
        'Bend your elbows and lower the plate behind your head. Keep your elbows still and pointing up.',
        'Straighten your arms to bring the plate back overhead, without arching your back.'], [
        'Όρθιος, κράτα τον δίσκο από τα πλάγια με τα δύο χέρια πάνω από το κεφάλι, με τα χέρια τεντωμένα.',
        'Λύγισε τους αγκώνες και κατέβασε τον δίσκο πίσω από το κεφάλι. Οι αγκώνες μένουν σταθεροί και κοιτούν ψηλά.',
        'Τέντωσε τα χέρια και φέρε ξανά τον δίσκο πάνω από το κεφάλι, χωρίς να λυγίσεις την πλάτη σε τόξο.']),
    ('Band_Reverse_Chop', ('Taglialegna dal basso con elastico', 'Band Reverse Chops', 'Αντίστροφο ξυλοκόπημα με λάστιχο'), 'elastici', 'core', 'principiante',
     ['obliques', 'abs'], ['deltoids', 'gluteal'], [
        "Blocca l'elastico sotto il piede destro e afferra l'altro capo con due mani, accanto al ginocchio destro. Ginocchia un po' piegate.",
        'Con le braccia tese porta le mani in diagonale fino in alto a sinistra. Il busto ruota e il tallone destro si alza e gira.',
        "Torna giù lentamente, frenando l'elastico. Finisci le ripetizioni, poi cambia lato."], [
        'Pin the band under your right foot and hold the other end with both hands next to your right knee. Bend your knees slightly.',
        'With straight arms, bring your hands diagonally up to the left. Rotate your torso and let your right heel lift and turn.',
        'Lower slowly, resisting the band. Finish your reps, then switch sides.'], [
        'Πάτησε το λάστιχο με το δεξί πόδι και πιάσε την άλλη άκρη με τα δύο χέρια, δίπλα στο δεξί γόνατο. Τα γόνατα λίγο λυγισμένα.',
        'Με τα χέρια τεντωμένα, φέρε τις παλάμες διαγώνια ψηλά αριστερά. Ο κορμός στρίβει και η δεξιά φτέρνα σηκώνεται και γυρίζει.',
        'Κατέβα αργά, φρενάροντας το λάστιχο. Τελείωσε τις επαναλήψεις και άλλαξε πλευρά.']),
    ('Scorpion', ('Scorpione', 'Scorpions', 'Σκορπιός'), '', 'mobilita', 'intermedio',
     ['quadriceps', 'lower-back'], ['gluteal', 'obliques', 'chest'], [
        'Sdraiati a pancia in giù con le braccia aperte a T e i palmi a terra.',
        'Solleva una gamba, piega il ginocchio e ruota il bacino sul fianco, finché il piede tocca terra dalla parte opposta, vicino alla mano. Le braccia restano tese e ferme.',
        "Torna al centro con calma e ripeti dall'altra parte, alternando."], [
        'Lie face down with your arms out in a T and your palms on the floor.',
        'Lift one leg, bend the knee and roll your hips onto their side until your foot touches the floor on the opposite side, near your hand. Keep your arms straight and still.',
        'Return to the centre slowly and repeat on the other side, alternating.'], [
        'Ξάπλωσε μπρούμυτα με τα χέρια ανοιχτά σε σχήμα Τ και τις παλάμες στο πάτωμα.',
        'Σήκωσε το ένα πόδι, λύγισε το γόνατο και στρίψε τη λεκάνη στο πλάι, μέχρι το πέλμα να ακουμπήσει στο πάτωμα στην αντίθετη πλευρά, κοντά στο χέρι. Τα χέρια μένουν τεντωμένα και ακίνητα.',
        'Γύρισε ήρεμα στο κέντρο και επανάλαβε από την άλλη πλευρά, εναλλάξ.']),
    ('Lying_Side_Stretch', ('Torsione da sdraiati', 'Side Stretch', 'Στροφή κορμού ξαπλωτός'), '', 'mobilita', 'principiante',
     ['gluteal', 'lower-back'], ['obliques'], [
        'Sdraiati sulla schiena con la gamba sinistra tesa e il braccio destro aperto di lato.',
        'Piega il ginocchio destro e portalo verso terra a sinistra, accompagnandolo con la mano sinistra. Lo sguardo va a destra.',
        'Tieni 20-30 secondi respirando, con le spalle rilassate a terra, poi cambia lato.'], [
        'Lie on your back with your left leg straight and your right arm out to the side.',
        'Bend your right knee and guide it towards the floor on your left with your left hand. Look to the right.',
        'Hold for 20-30 seconds while breathing, shoulders relaxed on the floor, then switch sides.'], [
        'Ξάπλωσε ανάσκελα με το αριστερό πόδι τεντωμένο και το δεξί χέρι ανοιχτό στο πλάι.',
        'Λύγισε το δεξί γόνατο και φέρε το προς το πάτωμα αριστερά, οδηγώντας το με το αριστερό χέρι. Κοίτα δεξιά.',
        'Κράτα 20-30 δευτερόλεπτα αναπνέοντας, με τους ώμους χαλαρούς στο πάτωμα, και άλλαξε πλευρά.']),
    ('Straddle_Side_Reach', ('Allungamento laterale a gambe divaricate', 'Side-to-Side Straddle Reaches', 'Πλάγια διάταση με ανοιχτά πόδια'), '', 'mobilita', 'intermedio',
     ['adductors', 'obliques'], ['hamstring', 'upper-back'], [
        'Siediti a terra con le gambe tese e larghe e le mani sulle cosce.',
        "Piegati di lato verso una gamba e passa il braccio opposto sopra la testa, verso l'alluce. L'altra mano scivola fino alla caviglia, a braccio teso.",
        "Torna al centro e ripeti dall'altra parte, alternando con movimenti lenti."], [
        'Sit on the floor with your legs straight and wide apart, hands on your thighs.',
        'Lean sideways towards one leg and reach the opposite arm over your head towards your big toe. The other hand slides down to your ankle, arm straight.',
        'Return to the centre and repeat on the other side, alternating with slow movements.'], [
        'Κάθισε στο πάτωμα με τα πόδια τεντωμένα και ανοιχτά και τις παλάμες στους μηρούς.',
        'Γείρε στο πλάι προς το ένα πόδι και πέρασε το αντίθετο χέρι πάνω από το κεφάλι, προς το μεγάλο δάχτυλο. Το άλλο χέρι γλιστρά μέχρι τον αστράγαλο, τεντωμένο.',
        'Γύρισε στο κέντρο και επανάλαβε από την άλλη πλευρά, εναλλάξ με αργές κινήσεις.']),
    ('Sphinx_Push_Up', ('Piegamenti sfinge', 'Sphinx Push-Ups', 'Κάμψεις σφίγγας'), '', 'braccia', 'intermedio',
     ['triceps'], ['chest', 'deltoids', 'abs'], [
        'Mettiti in plank sugli avambracci, con i palmi a terra e i gomiti sotto le spalle.',
        'Spingi con le mani e stendi le braccia: i due gomiti si alzano insieme e il corpo resta dritto.',
        'Torna giù piano finché gli avambracci toccano terra, senza lasciarti cadere.'], [
        'Get into a forearm plank with your palms on the floor and your elbows under your shoulders.',
        'Push through your hands and straighten your arms: both elbows lift together and your body stays straight.',
        'Lower slowly until your forearms touch the floor, without dropping.'], [
        'Πάρε θέση σανίδας στους πήχεις, με τις παλάμες στο πάτωμα και τους αγκώνες κάτω από τους ώμους.',
        'Σπρώξε με τις παλάμες και τέντωσε τα χέρια: οι δύο αγκώνες σηκώνονται μαζί και το σώμα μένει ίσιο.',
        'Κατέβα αργά μέχρι οι πήχεις να ακουμπήσουν στο πάτωμα, χωρίς να πέσεις.']),
    ('Squat_Reverse_Lunge', ('Squat e affondo indietro', 'Squat Reverse Lunges', 'Κάθισμα και προβολή πίσω'), '', 'affondo', 'intermedio',
     ['quadriceps', 'gluteal'], ['hamstring', 'calves'], [
        'In piedi, piedi larghi quanto le anche. Fai uno squat e torna su.',
        'Fai un passo indietro con una gamba e scendi in affondo, con il ginocchio dietro vicino a terra.',
        "Torna in piedi, fai un altro squat e poi l'affondo con l'altra gamba. Continua così, alternando."], [
        'Stand with your feet hip-width apart. Do one squat and stand back up.',
        'Step back with one leg and lower into a lunge, back knee close to the floor.',
        'Stand up, do another squat, then lunge with the other leg. Keep alternating.'], [
        'Όρθιος, με τα πέλματα στο άνοιγμα των γοφών. Κάνε ένα κάθισμα και σήκω.',
        'Κάνε ένα βήμα πίσω με το ένα πόδι και κατέβα σε προβολή, με το πίσω γόνατο κοντά στο πάτωμα.',
        'Σήκω, κάνε άλλο ένα κάθισμα και μετά προβολή με το άλλο πόδι. Συνέχισε εναλλάξ.']),
    ('Standing_Side_Stretch', ('Allungamento laterale in piedi', 'Standing Side Stretch', 'Πλάγια διάταση όρθιος'), '', 'mobilita', 'principiante',
     ['obliques', 'upper-back'], ['deltoids'], [
        'In piedi, piedi uniti. Unisci le mani sopra la testa con le braccia tese.',
        "Inclina il busto a destra e sposta un po' le anche a sinistra. Non piegarti in avanti.",
        'Tieni 20-30 secondi respirando, torna al centro e cambia lato.'], [
        'Stand with your feet together. Join your hands overhead with your arms straight.',
        'Lean your torso to the right and shift your hips slightly to the left. Do not bend forward.',
        'Hold for 20-30 seconds while breathing, return to the centre and switch sides.'], [
        'Όρθιος, με τα πέλματα ενωμένα. Ένωσε τις παλάμες πάνω από το κεφάλι με τα χέρια τεντωμένα.',
        'Γείρε τον κορμό δεξιά και μετακίνησε λίγο τους γοφούς αριστερά. Μη σκύβεις μπροστά.',
        'Κράτα 20-30 δευτερόλεπτα αναπνέοντας, γύρισε στο κέντρο και άλλαξε πλευρά.']),
    ('Stand_Up', ('Alzarsi da terra senza mani', 'Standups', 'Σήκωμα από το πάτωμα χωρίς χέρια'), '', 'total_body', 'intermedio',
     ['quadriceps', 'abs'], ['gluteal', 'hamstring'], [
        'Sdraiati sulla schiena con le ginocchia piegate, i piedi vicini ai glutei e le braccia oltre la testa.',
        'Slancia le braccia in avanti, siediti e porta il peso sui piedi, fino allo squat profondo.',
        'Spingi sui talloni e alzati in piedi senza usare le mani. Poi torna giù con controllo.'], [
        'Lie on your back with your knees bent, feet close to your glutes and arms beyond your head.',
        'Swing your arms forward, sit up and shift your weight onto your feet into a deep squat.',
        'Push through your heels and stand up without using your hands. Then lower back down with control.'], [
        'Ξάπλωσε ανάσκελα με τα γόνατα λυγισμένα, τα πέλματα κοντά στους γλουτούς και τα χέρια πίσω από το κεφάλι.',
        'Φέρε τα χέρια μπροστά με φόρα, κάθισε και πέρασε το βάρος στα πέλματα, μέχρι το βαθύ κάθισμα.',
        'Σπρώξε με τις φτέρνες και σήκω όρθιος χωρίς να χρησιμοποιήσεις τα χέρια. Μετά κατέβα με έλεγχο.']),
    ('Suspension_Glute_Bridge', ('Ponte glutei in sospensione', 'Suspension Glute Bridges', 'Γέφυρα γλουτών σε ιμάντες'), 'trx', 'cerniera', 'intermedio',
     ['gluteal'], ['hamstring', 'abs'], [
        'Sdraiati sulla schiena sotto il TRX, con i talloni nelle maniglie, le ginocchia piegate e le braccia a terra lungo i fianchi.',
        'Premi i talloni nelle maniglie e solleva il bacino finché busto e cosce sono in linea. Tieni ferme le cinghie.',
        'Stringi i glutei un secondo in alto, poi scendi piano.'], [
        'Lie on your back under the suspension trainer, heels in the foot loops, knees bent and arms on the floor by your sides.',
        'Press your heels into the loops and lift your hips until your torso and thighs are in line. Keep the straps still.',
        'Squeeze your glutes for a second at the top, then lower slowly.'], [
        'Ξάπλωσε ανάσκελα κάτω από τους ιμάντες, με τις φτέρνες στις θηλιές, τα γόνατα λυγισμένα και τα χέρια στο πάτωμα δίπλα στο σώμα.',
        'Πίεσε τις φτέρνες στις θηλιές και σήκωσε τη λεκάνη μέχρι ο κορμός και οι μηροί να είναι σε ευθεία. Κράτα τους ιμάντες ακίνητους.',
        'Σφίξε τους γλουτούς ένα δευτερόλεπτο ψηλά και κατέβα αργά.']),
    ('Table_Twist', ('Tavolo rovesciato con torsione', 'Table Twists', 'Ανάποδο τραπέζι με στροφή'), '', 'cerniera', 'intermedio',
     ['gluteal'], ['obliques', 'deltoids', 'triceps'], [
        'Seduto, piedi a terra alla larghezza delle anche e mani dietro il bacino, dita verso i piedi.',
        "Alza il bacino e intanto stacca una mano: il braccio passa davanti e va oltre la testa, verso il lato opposto. Il busto ruota, l'altro braccio resta teso a terra.",
        "Riporta la mano a terra mentre scendi, poi alterna le braccia a ogni ripetizione."], [
        'Sit with your feet on the floor hip-width apart and your hands behind your hips, fingers towards your feet.',
        'Lift your hips and take one hand off the floor: the arm travels up in front of you and past your head towards the opposite side. Your torso rotates while the other arm stays straight on the floor.',
        'Bring your hand back to the floor as you lower and repeat with the other arm, alternating.'], [
        'Σε καθιστή θέση, πέλματα στο πάτωμα στο άνοιγμα των γοφών και παλάμες πίσω από τη λεκάνη, δάχτυλα προς τα πόδια.',
        'Σήκωσε τη λεκάνη και ταυτόχρονα το ένα χέρι: περνά μπροστά και πάνω από το κεφάλι, προς την αντίθετη πλευρά. Ο κορμός στρίβει, ενώ το άλλο χέρι μένει τεντωμένο στο πάτωμα.',
        'Φέρε ξανά την παλάμη στο πάτωμα καθώς κατεβαίνεις και επανάλαβε με το άλλο χέρι, εναλλάξ.']),
    ('Weighted_Single_Leg_Hip_Raise', ('Ponte su una gamba con peso', 'Weighted Single Leg Hip Raises', 'Γέφυρα στο ένα πόδι με βάρος'), 'dischi', 'cerniera', 'intermedio',
     ['gluteal'], ['hamstring'], [
        'Sdraiati sulla schiena con il piede destro a terra e la gamba sinistra tesa in alto. Appoggia il disco sul bacino e tienilo con le mani.',
        'Spingi sul tallone destro e solleva il bacino, senza farlo ruotare, finché busto e coscia sono in linea.',
        'Scendi piano. Finisci le ripetizioni, poi cambia gamba.'], [
        'Lie on your back with your right foot on the floor and your left leg straight and raised. Rest the plate on your hips and hold it with your hands.',
        'Push through your right heel and lift your hips, without letting them rotate, until your torso and thigh are in line.',
        'Lower slowly. Finish your reps, then switch legs.'], [
        'Ξάπλωσε ανάσκελα με το δεξί πέλμα στο πάτωμα και το αριστερό πόδι τεντωμένο ψηλά. Ακούμπησε τον δίσκο στη λεκάνη και κράτα τον με τα χέρια.',
        'Σπρώξε με τη δεξιά φτέρνα και σήκωσε τη λεκάνη, χωρίς να στρίψει, μέχρι ο κορμός και ο μηρός να είναι σε ευθεία.',
        'Κατέβα αργά. Τελείωσε τις επαναλήψεις και άλλαξε πόδι.']),
    ('Weighted_Wall_Sit', ('Sedia al muro con peso', 'Weighted Wall Sit', 'Κάθισμα στον τοίχο με βάρος'), 'dischi', 'squat', 'intermedio',
     ['quadriceps'], ['gluteal', 'hamstring'], [
        'Appoggia la schiena al muro, porta i piedi avanti e scivola giù finché le ginocchia sono a circa 90°.',
        'Appoggia il disco sulle cosce e tienilo ai lati con le mani, così non scivola.',
        'Tieni la posizione respirando, con schiena e testa contro il muro. Alla fine togli prima il disco, poi rialzati.'], [
        'Lean your back against the wall, step your feet forward and slide down until your knees are at about 90°.',
        'Rest the plate on your thighs and hold its sides with your hands so it does not slip.',
        'Hold the position while breathing, back and head against the wall. When you finish, put the plate down first, then stand up.'], [
        'Ακούμπησε την πλάτη στον τοίχο, φέρε τα πόδια μπροστά και γλίστρησε κάτω μέχρι τα γόνατα να είναι περίπου στις 90°.',
        'Ακούμπησε τον δίσκο στους μηρούς και κράτα τον από τα πλάγια με τα χέρια, για να μη γλιστρήσει.',
        'Κράτα τη θέση αναπνέοντας, με πλάτη και κεφάλι στον τοίχο. Στο τέλος άφησε πρώτα τον δίσκο και μετά σήκω.']),
    ('Superman_Pull', ('Superman con trazione', 'Supermen', 'Superman με έλξη'), '', 'core', 'principiante',
     ['lower-back', 'upper-back'], ['gluteal', 'hamstring', 'deltoids', 'trapezius'], [
        'A pancia in giù, solleva petto e gambe e guarda il pavimento. Tieni le braccia tese in avanti, con le mani vicine e i palmi verso terra.',
        'Senza appoggiarti, apri le braccia di lato e portale verso i fianchi: intanto i palmi girano piano e in modo graduale.',
        "Piega i gomiti e porta le mani sopra i glutei, con i palmi verso l'alto. Torna in avanti con lo stesso giro, tenendo petto e gambe sollevati."], [
        'Lie face down, lift your chest and legs and look at the floor. Keep your arms straight in front of you, hands close together and palms facing the floor.',
        'Without resting on the floor, sweep your arms out to the side and down towards your hips, turning your palms gradually as you go.',
        'Bend your elbows and bring your hands above your glutes, palms facing up. Return along the same path, keeping your chest and legs lifted.'], [
        'Μπρούμυτα, σήκωσε στήθος και πόδια και κοίτα το πάτωμα. Κράτα τα χέρια τεντωμένα μπροστά, με τις παλάμες κοντά και προς το πάτωμα.',
        'Χωρίς να ακουμπήσεις κάτω, άνοιξε τα χέρια στο πλάι και φέρε τα προς τους γοφούς, γυρίζοντας σταδιακά τις παλάμες.',
        'Λύγισε τους αγκώνες και φέρε τα χέρια πάνω από τους γλουτούς, με τις παλάμες προς τα πάνω. Γύρνα μπροστά από την ίδια διαδρομή, με στήθος και πόδια σηκωμένα.']),
    ('Banded_Bent_Over_Row', ('Rematore con elastico', 'Banded Bent Rows', 'Κωπηλατική με λάστιχο'), 'elastici', 'trazione_orizzontale', 'principiante',
     ['upper-back'], ['biceps', 'deltoids', 'trapezius'], [
        "Metti i piedi sull'elastico alla larghezza delle anche e prendi un capo per mano. Piega un po' le ginocchia e inclina il busto in avanti, con la schiena dritta.",
        'Tira le mani verso la vita tenendo i gomiti vicini al corpo e stringi le scapole.',
        "Torna piano a braccia tese, senza farti tirare dall'elastico."], [
        'Stand on the band with your feet hip-width apart and hold one end in each hand. Bend your knees slightly and lean your torso forward with a straight back.',
        'Pull your hands towards your waist, keeping your elbows close to your body, and squeeze your shoulder blades.',
        'Return slowly until your arms are straight, without letting the band pull you.'], [
        'Πάτησε το λάστιχο με τα πέλματα στο άνοιγμα των γοφών και κράτα μία άκρη σε κάθε χέρι. Λύγισε λίγο τα γόνατα και γείρε τον κορμό μπροστά, με ίσια πλάτη.',
        'Τράβα τα χέρια προς τη μέση με τους αγκώνες κοντά στο σώμα και σφίξε τις ωμοπλάτες.',
        'Γύρνα αργά μέχρι να τεντώσουν τα χέρια, χωρίς να σε τραβήξει το λάστιχο.']),
    ('Standing_Hip_Circles', ("Circonduzioni dell'anca in piedi", 'Hip Circles', 'Κύκλοι ισχίου όρθιος'), '', 'mobilita', 'principiante',
     ['gluteal'], ['quadriceps', 'adductors'], [
        "In piedi, unisci le mani davanti al petto e solleva un ginocchio davanti a te fino all'altezza dell'anca.",
        "Apri bene il ginocchio di lato, comincia ad abbassarlo tenendolo aperto e poi riportalo piano in avanti fino a posare il piede. Il busto e la gamba d'appoggio restano fermi.",
        'Ripeti alternando le gambe, senza fretta.'], [
        'Standing, clasp your hands in front of your chest and lift one knee in front of you to hip height.',
        'Open the knee wide to the side, start lowering it while it stays open, then ease it back to the front as your foot lands. Keep your torso and standing leg still.',
        'Repeat, alternating legs, without rushing.'], [
        'Όρθιος, ένωσε τα χέρια μπροστά στο στήθος και σήκωσε το ένα γόνατο μπροστά σου μέχρι το ύψος του γοφού.',
        "Άνοιξε καλά το γόνατο στο πλάι, άρχισε να το κατεβάζεις ανοιχτό και μετά φέρ' το σιγά σιγά μπροστά μέχρι να πατήσει το πέλμα. Ο κορμός και το πόδι στήριξης μένουν ακίνητα.",
        'Επανάλαβε εναλλάξ, χωρίς βιασύνη.']),
    ('Knee_Jump', ('Salti dalle ginocchia', 'Knee Jumps', 'Άλματα από τα γόνατα'), '', 'pliometria', 'avanzato',
     ['quadriceps', 'gluteal'], ['hamstring', 'calves', 'abs'], [
        'In ginocchio su una superficie morbida, siediti sui talloni e porta le braccia indietro.',
        'Slancia le braccia in avanti, spingi forte con le anche e salta: raccogli le ginocchia e porta i piedi sotto di te.',
        'Atterra morbido in accosciata, su tutta la pianta dei piedi. Poi torna giù un ginocchio alla volta.'], [
        'Kneel on a soft surface, sit back on your heels and swing your arms behind you.',
        'Swing your arms forward, drive your hips hard and jump: tuck your knees and bring your feet under you.',
        'Land softly in a squat with your whole foot on the floor. Then go back down one knee at a time.'], [
        'Γονάτισε σε μαλακή επιφάνεια, κάθισε στις φτέρνες και φέρε τα χέρια πίσω.',
        'Δώσε φόρα με τα χέρια μπροστά, σπρώξε δυνατά με τους γοφούς και πήδα: μάζεψε τα γόνατα και φέρε τα πέλματα κάτω από το σώμα.',
        'Προσγειώσου απαλά σε βαθύ κάθισμα, με όλο το πέλμα στο πάτωμα. Μετά κατέβα ένα γόνατο τη φορά.']),
    ('Incline_Pike_Push_Up', ('Piegamenti a V rovesciata con mani rialzate', 'Incline Pike Push-Ups', 'Κάμψεις pike με χέρια ψηλά'), '', 'spinta_verticale', 'principiante',
     ['deltoids'], ['triceps', 'chest', 'abs'], [
        'Appoggia le mani su una panca, un divano o una sedia ben stabile, larghe come le spalle. Cammina con i piedi verso il rialzo e alza il bacino, formando una V rovesciata.',
        'Piega i gomiti e porta la testa verso il bordo del rialzo. Il bacino resta alto.',
        'Spingi con le spalle fino a stendere le braccia. Se usi una sedia, mettila contro il muro perché non scivoli.'], [
        'Place your hands shoulder-width apart on a bench, a sofa or a very stable chair. Walk your feet towards it and lift your hips into an inverted V.',
        'Bend your elbows and lower your head towards the edge of the surface. Keep your hips high.',
        'Push with your shoulders until your arms are straight. If you use a chair, set it against a wall so it cannot slide.'], [
        'Ακούμπησε τις παλάμες, στο άνοιγμα των ώμων, σε πάγκο, καναπέ ή πολύ σταθερή καρέκλα. Περπάτησε με τα πόδια προς τα εκεί και σήκωσε τη λεκάνη, σχηματίζοντας ανάποδο V.',
        'Λύγισε τους αγκώνες και φέρε το κεφάλι προς την άκρη της επιφάνειας. Η λεκάνη μένει ψηλά.',
        "Σπρώξε με τους ώμους μέχρι να τεντώσουν τα χέρια. Αν χρησιμοποιείς καρέκλα, βάλ' την κόντρα στον τοίχο για να μη γλιστρήσει."]),
    ('Dolphin_Push_Up', ('Piegamenti del delfino', 'Dolphin Push-Ups', 'Κάμψεις δελφινιού'), '', 'spinta_verticale', 'intermedio',
     ['deltoids'], ['triceps', 'abs'], [
        'Appoggia gli avambracci a terra, paralleli e larghi come le spalle. Tieni le gambe tese e alza il bacino, formando una V rovesciata.',
        'Scivola in avanti e abbassa il bacino fino al plank sugli avambracci, con le spalle poco oltre i gomiti.',
        'Spingi a terra con gli avambracci e riporta il bacino in alto e indietro. I gomiti restano fermi.'], [
        'Rest your forearms on the floor, parallel and shoulder-width apart. Keep your legs straight and lift your hips into an inverted V.',
        'Glide forward and lower your hips into a forearm plank, with your shoulders just past your elbows.',
        'Press your forearms into the floor and send your hips back up. Keep your elbows still.'], [
        'Ακούμπησε τους πήχεις στο πάτωμα, παράλληλους και στο άνοιγμα των ώμων. Κράτα τα πόδια τεντωμένα και σήκωσε τη λεκάνη, σχηματίζοντας ανάποδο V.',
        'Γλίστρησε μπροστά και κατέβασε τη λεκάνη μέχρι τη σανίδα στους πήχεις, με τους ώμους λίγο μπροστά από τους αγκώνες.',
        'Σπρώξε το πάτωμα με τους πήχεις και φέρε ξανά τη λεκάνη ψηλά και πίσω. Οι αγκώνες μένουν ακίνητοι.']),
    ('Hindu_Push_Up', ('Piegamenti indù', 'Hindu Push-Ups', 'Ινδικές κάμψεις'), '', 'spinta_verticale', 'intermedio',
     ['deltoids', 'chest'], ['triceps', 'abs', 'lower-back'], [
        'Parti dalla V rovesciata: mani a terra larghe come le spalle, braccia e gambe tese, bacino alto.',
        'Piega i gomiti e fai scivolare il petto in avanti tra le mani, vicino a terra. Poi stendi le braccia e solleva il petto nel cobra.',
        'A braccia tese spingi il bacino in alto e indietro e torna alla V. Se la schiena dà fastidio, solleva meno il petto.'], [
        'Start in an inverted V: hands on the floor shoulder-width apart, arms and legs straight, hips high.',
        'Bend your elbows and glide your chest forward between your hands, close to the floor. Then straighten your arms and lift your chest into a cobra.',
        'With straight arms, push your hips up and back to return to the V. If your back feels uncomfortable, lift your chest less.'], [
        'Ξεκίνα από το ανάποδο V: παλάμες στο πάτωμα στο άνοιγμα των ώμων, χέρια και πόδια τεντωμένα, λεκάνη ψηλά.',
        'Λύγισε τους αγκώνες και γλίστρησε το στήθος μπροστά ανάμεσα στις παλάμες, κοντά στο πάτωμα. Μετά τέντωσε τα χέρια και σήκωσε το στήθος στην κόμπρα.',
        'Με τα χέρια τεντωμένα, σπρώξε τη λεκάνη ψηλά και πίσω και γύρνα στο V. Αν σε ενοχλεί η μέση, σήκωσε λιγότερο το στήθος.']),
    ('Elevated_Pike_Push_Up', ('Piegamenti a V rovesciata con piedi rialzati', 'Elevated Pike Push-Ups', 'Κάμψεις pike με πόδια ψηλά'), '', 'spinta_verticale', 'intermedio',
     ['deltoids'], ['triceps', 'chest', 'abs'], [
        'Metti le punte dei piedi su una panca o una sedia ben stabile e le mani a terra, larghe come le spalle. Avvicina le mani e alza il bacino sopra le spalle.',
        'Piega i gomiti e porta piano la testa verso il pavimento, poco davanti alle mani.',
        'Spingi con le spalle fino a stendere le braccia. Se usi una sedia, mettila contro il muro perché non scivoli.'], [
        'Place your toes on a bench or a very stable chair and your hands on the floor, shoulder-width apart. Walk your hands in and lift your hips above your shoulders.',
        'Bend your elbows and slowly lower your head towards the floor, just in front of your hands.',
        'Push with your shoulders until your arms are straight. If you use a chair, set it against a wall so it cannot slide.'], [
        'Βάλε τις μύτες των ποδιών σε πάγκο ή πολύ σταθερή καρέκλα και τις παλάμες στο πάτωμα, στο άνοιγμα των ώμων. Φέρε τις παλάμες πιο κοντά και σήκωσε τη λεκάνη πάνω από τους ώμους.',
        'Λύγισε τους αγκώνες και φέρε αργά το κεφάλι προς το πάτωμα, λίγο μπροστά από τις παλάμες.',
        "Σπρώξε με τους ώμους μέχρι να τεντώσουν τα χέρια. Αν χρησιμοποιείς καρέκλα, βάλ' την κόντρα στον τοίχο για να μη γλιστρήσει."]),
    ('Wall_Handstand_Push_Up', ('Piegamenti in verticale al muro', 'Wall Handstand Push-Ups', 'Κάμψεις σε κατακόρυφο στον τοίχο'), '', 'spinta_verticale', 'avanzato',
     ['deltoids'], ['triceps', 'trapezius', 'abs'], [
        'Metti le mani a terra a circa una spanna dal muro, larghe come le spalle, e slancia le gambe fino ad appoggiare i talloni al muro. Addome e glutei stretti.',
        'Piega i gomiti e scendi piano, finché la testa sfiora terra. Non lasciarti cadere.',
        'Spingi forte fino a stendere le braccia: i talloni scorrono sul muro. Fermati prima di essere senza forze e scendi una gamba alla volta.'], [
        "Place your hands on the floor about a hand's length from the wall, shoulder-width apart, and kick up until your heels rest on the wall. Brace your abs and glutes.",
        'Bend your elbows and lower yourself slowly until your head almost touches the floor. Do not let yourself drop.',
        'Push hard until your arms are straight, letting your heels slide along the wall. Stop before you run out of strength and come down one leg at a time.'], [
        'Βάλε τις παλάμες στο πάτωμα περίπου μια πιθαμή από τον τοίχο, στο άνοιγμα των ώμων, και δώσε ώθηση στα πόδια μέχρι οι φτέρνες να ακουμπήσουν στον τοίχο. Σφίξε κοιλιά και γλουτούς.',
        'Λύγισε τους αγκώνες και κατέβα αργά, μέχρι το κεφάλι να αγγίξει σχεδόν το πάτωμα. Μην αφεθείς να πέσεις.',
        'Σπρώξε δυνατά μέχρι να τεντώσουν τα χέρια: οι φτέρνες γλιστρούν στον τοίχο. Σταμάτα πριν εξαντληθείς και κατέβα με ένα πόδι τη φορά.']),
    ('Knee_Pike_Push_Up', ('Piegamenti a V dalle ginocchia', 'Kneeling Pike Push-Ups', 'Κάμψεις pike στα γόνατα'), '', 'spinta_verticale', 'principiante',
     ['deltoids'], ['triceps', 'chest', 'abs'], [
        "Mettiti a quattro zampe, con le mani a terra un po' più avanti delle spalle. Tieni le braccia tese e il bacino sopra le ginocchia.",
        'Piega i gomiti e porta piano la testa verso il pavimento, tra le mani. Il bacino resta alto.',
        'Spingi con le spalle fino a stendere le braccia. Le ginocchia restano a terra.'], [
        'Get on all fours with your hands on the floor a little in front of your shoulders. Keep your arms straight and your hips above your knees.',
        'Bend your elbows and slowly lower your head towards the floor, between your hands. Keep your hips high.',
        'Push with your shoulders until your arms are straight. Keep your knees on the floor.'], [
        'Στήσου στα τέσσερα, με τις παλάμες στο πάτωμα λίγο πιο μπροστά από τους ώμους. Κράτα τα χέρια τεντωμένα και τη λεκάνη πάνω από τα γόνατα.',
        'Λύγισε τους αγκώνες και φέρε αργά το κεφάλι προς το πάτωμα, ανάμεσα στις παλάμες. Η λεκάνη μένει ψηλά.',
        'Σπρώξε με τους ώμους μέχρι να τεντώσουν τα χέρια. Τα γόνατα μένουν στο πάτωμα.']),
    ('Dolphin_Hold', ('Tenuta del delfino', 'Dolphin Hold', 'Στάση δελφινιού'), '', 'spinta_verticale', 'principiante',
     ['deltoids'], ['abs', 'triceps'], [
        'Appoggia gli avambracci a terra, paralleli e larghi come le spalle.',
        "Alza il bacino, formando una V rovesciata. Se le gambe tirano, piega un po' le ginocchia.",
        'Resta fermo: spingi a terra con gli avambracci e respira piano.'], [
        'Rest your forearms on the floor, parallel and shoulder-width apart.',
        'Lift your hips into an inverted V. If your legs feel tight, bend your knees a little.',
        'Hold still, press your forearms into the floor and breathe slowly.'], [
        'Ακούμπησε τους πήχεις στο πάτωμα, παράλληλους και στο άνοιγμα των ώμων.',
        'Σήκωσε τη λεκάνη, σχηματίζοντας ανάποδο V. Αν τραβάνε τα πόδια, λύγισε λίγο τα γόνατα.',
        'Μείνε ακίνητος, σπρώξε το πάτωμα με τους πήχεις και ανάπνεε αργά.']),
    ('Prone_Y_Raise', ('Alzate a Y a pancia in giù', 'Prone Y Raises', 'Άρσεις Y μπρούμυτα'), '', 'spalle', 'principiante',
     ['trapezius', 'deltoids'], ['upper-back', 'lower-back'], [
        "A pancia in giù, stendi le braccia in avanti e un po' larghe, come una Y. I pollici guardano in su.",
        'Solleva piano le braccia senza piegare i gomiti. Guarda il pavimento e tieni il collo rilassato.',
        'Fermati un attimo in alto e scendi lentamente.'], [
        'Lie face down and stretch your arms forward and slightly out, like a Y. Point your thumbs up.',
        'Slowly lift your arms without bending your elbows. Look at the floor and keep your neck relaxed.',
        'Pause for a moment at the top and lower slowly.'], [
        'Μπρούμυτα, τέντωσε τα χέρια μπροστά και λίγο ανοιχτά, σαν Y. Οι αντίχειρες κοιτούν πάνω.',
        'Σήκωσε αργά τα χέρια χωρίς να λυγίσεις τους αγκώνες. Κοίτα το πάτωμα και κράτα τον αυχένα χαλαρό.',
        'Σταμάτα για λίγο ψηλά και κατέβα αργά.']),
    ('Prone_T_Raise', ('Alzate a T a pancia in giù', 'Prone T Raises', 'Άρσεις T μπρούμυτα'), '', 'spalle', 'principiante',
     ['trapezius', 'upper-back'], ['deltoids', 'lower-back'], [
        "A pancia in giù, stendi le braccia di lato all'altezza delle spalle, come una T. I pollici guardano in su.",
        'Solleva piano le braccia avvicinando le scapole. Guarda il pavimento e tieni il collo rilassato.',
        'Fermati un attimo in alto e scendi lentamente.'], [
        'Lie face down and stretch your arms out to the side at shoulder height, like a T. Point your thumbs up.',
        'Slowly lift your arms, squeezing your shoulder blades together. Look at the floor and keep your neck relaxed.',
        'Pause for a moment at the top and lower slowly.'], [
        'Μπρούμυτα, τέντωσε τα χέρια στο πλάι στο ύψος των ώμων, σαν T. Οι αντίχειρες κοιτούν πάνω.',
        'Σήκωσε αργά τα χέρια πλησιάζοντας τις ωμοπλάτες. Κοίτα το πάτωμα και κράτα τον αυχένα χαλαρό.',
        'Σταμάτα για λίγο ψηλά και κατέβα αργά.']),
    ('Prone_W_Raise', ('Alzate a W a pancia in giù', 'Prone W Raises', 'Άρσεις W μπρούμυτα'), '', 'spalle', 'principiante',
     ['trapezius', 'upper-back'], ['deltoids', 'lower-back'], [
        'A pancia in giù, piega i gomiti e tieni le mani ai lati della testa, come una W. Mani e gomiti sono poco sopra il pavimento.',
        'Solleva gomiti e mani insieme avvicinando le scapole. Guarda il pavimento e tieni il collo rilassato.',
        'Fermati un attimo in alto e scendi lentamente.'], [
        'Lie face down, bend your elbows and keep your hands on either side of your head, like a W. Your hands and elbows hover just above the floor.',
        'Lift your elbows and hands together, squeezing your shoulder blades. Look at the floor and keep your neck relaxed.',
        'Pause for a moment at the top and lower slowly.'], [
        'Μπρούμυτα, λύγισε τους αγκώνες και κράτα τις παλάμες δεξιά και αριστερά από το κεφάλι, σαν W. Παλάμες και αγκώνες είναι λίγο πάνω από το πάτωμα.',
        'Σήκωσε μαζί αγκώνες και παλάμες πλησιάζοντας τις ωμοπλάτες. Κοίτα το πάτωμα και κράτα τον αυχένα χαλαρό.',
        'Σταμάτα για λίγο ψηλά και κατέβα αργά.']),
    ('Bodyweight_Calf_Raise', ('Calf raise a corpo libero', 'Bodyweight Calf Raises', 'Ανυψώσεις γαστροκνημίων χωρίς βάρη'), '', 'polpacci', 'principiante',
     ['calves'], [], [
        "In piedi, piedi larghi come le anche e braccia lungo i fianchi. Se perdi l'equilibrio, appoggia una mano al muro.",
        'Sali piano sulle punte, il più in alto possibile, e fermati un attimo.',
        'Scendi lentamente fino a riappoggiare i talloni.'], [
        'Stand with your feet hip-width apart and your arms at your sides. If you lose your balance, rest a hand on a wall.',
        'Slowly rise onto your toes, as high as you can, and pause for a moment.',
        'Lower slowly until your heels are back on the floor.'], [
        'Όρθιος, πόδια στο άνοιγμα των γοφών και χέρια στο πλάι του σώματος. Αν χάνεις την ισορροπία, ακούμπησε το ένα χέρι στον τοίχο.',
        'Ανέβα αργά στις μύτες, όσο πιο ψηλά μπορείς, και σταμάτα για λίγο.',
        'Κατέβα αργά μέχρι να ακουμπήσουν ξανά οι φτέρνες.']),
    ('Knee_Push_Up', ('Piegamenti sulle ginocchia', 'Knee Push-Ups', 'Κάμψεις στα γόνατα'), '', 'spinta_orizzontale', 'principiante',
     ['chest'], ['deltoids', 'triceps', 'abs'], [
        'Mani a terra poco più larghe delle spalle e ginocchia appoggiate. Il corpo è dritto dalla testa alle ginocchia.',
        'Scendi piegando i gomiti a circa 45°, finché il petto è vicino al pavimento.',
        'Spingi fino a stendere le braccia. Le ginocchia restano a terra e il bacino non cede.'], [
        'Place your hands on the floor slightly wider than your shoulders and rest on your knees. Keep your body straight from head to knees.',
        'Lower yourself by bending your elbows to about 45° until your chest is close to the floor.',
        "Push until your arms are straight. Keep your knees on the floor and don't let your hips sag."], [
        'Παλάμες στο πάτωμα λίγο πιο ανοιχτά από τους ώμους και γόνατα στο έδαφος. Το σώμα είναι ίσιο από το κεφάλι ως τα γόνατα.',
        'Κατέβα λυγίζοντας τους αγκώνες περίπου στις 45°, μέχρι το στήθος να φτάσει κοντά στο πάτωμα.',
        'Σπρώξε μέχρι να τεντώσουν τα χέρια. Τα γόνατα μένουν κάτω και η λεκάνη δεν πέφτει.']),
    ('Knee_Side_Plank', ('Plank laterale sulle ginocchia', 'Kneeling Side Plank', 'Πλάγια σανίδα στα γόνατα'), '', 'core', 'principiante',
     ['abs', 'obliques'], ['deltoids'], [
        "Sul fianco, appoggiato sull'avambraccio con il gomito sotto la spalla. Piega le ginocchia e tieni i piedi indietro.",
        'Solleva il bacino finché il corpo è dritto dalla testa alle ginocchia.',
        'Mantieni la posizione, poi cambia lato.'], [
        'On your side, resting on your forearm with the elbow under the shoulder. Bend your knees and keep your feet behind you.',
        'Lift your hips until your body is straight from head to knees.',
        'Hold the position, then switch sides.'], [
        'Στο πλάι, στηριγμένος στον πήχη με τον αγκώνα κάτω από τον ώμο. Λύγισε τα γόνατα και κράτα τα πέλματα πίσω.',
        'Σήκωσε τη λεκάνη μέχρι το σώμα να είναι ίσιο από το κεφάλι ως τα γόνατα.',
        'Κράτα τη θέση, μετά άλλαξε πλευρά.']),
    ('Neck_Rolls', ('Rotazioni del collo', 'Neck Rolls', 'Κύκλοι του αυχένα'), '', 'mobilita', 'principiante',
     ['neck'], ['trapezius'], [
        'In piedi, piedi larghi come le anche, braccia lungo i fianchi e spalle rilassate. Porta piano il mento verso il petto.',
        "Disegna un cerchio lento con la testa: orecchio verso la spalla destra, testa indietro, orecchio verso la spalla sinistra e di nuovo giù. Poi rifai il giro nell'altro verso.",
        'Alterna i due versi senza forzare e senza alzare le spalle. Se la testa indietro dà fastidio o fa girare la testa, fai solo mezzo giro davanti.'], [
        'Stand with your feet hip-width apart, arms at your sides and shoulders relaxed. Slowly bring your chin towards your chest.',
        'Draw a slow circle with your head: ear towards your right shoulder, head back, ear towards your left shoulder and down again. Then circle the other way.',
        'Alternate directions without forcing and without lifting your shoulders. If tilting your head back feels uncomfortable or makes you dizzy, do only the front half of the circle.'], [
        'Όρθιος, πόδια στο άνοιγμα των γοφών, χέρια στο πλάι του σώματος και ώμοι χαλαροί. Φέρε αργά το πηγούνι προς το στήθος.',
        'Σχημάτισε έναν αργό κύκλο με το κεφάλι: αυτί προς τον δεξιό ώμο, κεφάλι πίσω, αυτί προς τον αριστερό ώμο και ξανά κάτω. Μετά κάνε τον κύκλο προς την άλλη κατεύθυνση.',
        'Άλλαζε κατεύθυνση χωρίς να πιέζεις και χωρίς να σηκώνεις τους ώμους. Αν το κεφάλι πίσω σε ενοχλεί ή σου φέρνει ζάλη, κάνε μόνο τον μισό κύκλο μπροστά.']),
    ('Assisted_Squat', ('Squat assistito', 'Assisted Squats', 'Υποβοηθούμενα καθίσματα'), '', 'squat', 'principiante',
     ['quadriceps'], ['gluteal', 'hamstring'], [
        'In piedi, piedi larghi come le spalle e punte appena in fuori. Appoggia le mani sulle cosce.',
        'Scendi portando il bacino indietro, con i talloni a terra e la schiena dritta. Le mani restano sulle cosce e reggono parte del peso.',
        'Risali spingendo con le gambe e aiutandoti con le mani. Più spingi con le mani, più è facile.'], [
        'Stand with your feet shoulder-width apart, toes slightly out. Rest your hands on your thighs.',
        'Lower yourself by moving your hips back, heels on the floor and back straight. Keep your hands on your thighs to take some of the weight.',
        'Stand up by pushing with your legs and helping with your hands. The more you push with your hands, the easier it gets.'], [
        'Όρθια στάση, πόδια στο άνοιγμα των ώμων και μύτες ελαφρώς προς τα έξω. Ακούμπησε τα χέρια στους μηρούς.',
        'Κατέβα πηγαίνοντας τη λεκάνη πίσω, με τις φτέρνες στο πάτωμα και την πλάτη ίσια. Τα χέρια μένουν στους μηρούς και κρατούν μέρος του βάρους.',
        'Ανέβα σπρώχνοντας με τα πόδια και βοηθώντας με τα χέρια. Όσο περισσότερο σπρώχνεις με τα χέρια, τόσο πιο εύκολο γίνεται.']),
    ('Assisted_Lunge', ('Affondi assistiti', 'Assisted Lunges', 'Υποβοηθούμενες προβολές'), '', 'affondo', 'principiante',
     ['quadriceps'], ['gluteal', 'hamstring', 'calves'], [
        'In piedi, piedi larghi come le anche e mani sulle cosce. Fai un passo lungo in avanti.',
        'Scendi piano e porta tutte e due le mani sulla coscia davanti, finché il ginocchio dietro tocca terra con delicatezza. Il busto resta dritto.',
        'Spingi con il piede davanti e con le mani per tornare in piedi. Alterna le gambe a ogni ripetizione.'], [
        'Stand with your feet hip-width apart and your hands on your thighs. Take a long step forward.',
        'Lower slowly and bring both hands onto your front thigh, until your back knee gently touches the floor. Keep your torso upright.',
        'Push with your front foot and your hands to stand back up. Alternate legs with every rep.'], [
        'Όρθια στάση, πόδια στο άνοιγμα των γοφών και χέρια στους μηρούς. Κάνε ένα μεγάλο βήμα μπροστά.',
        'Κατέβα αργά και φέρε και τα δύο χέρια στον μπροστινό μηρό, μέχρι το πίσω γόνατο να ακουμπήσει απαλά στο πάτωμα. Ο κορμός μένει όρθιος.',
        'Σπρώξε με το μπροστινό πόδι και με τα χέρια για να σηκωθείς. Άλλαζε πόδι σε κάθε επανάληψη.']),
    ('Bodyweight_Good_Morning', ('Good morning a corpo libero', 'Bodyweight Good Mornings', 'Good morning με βάρος σώματος'), '', 'cerniera', 'principiante',
     ['hamstring'], ['gluteal', 'lower-back', 'adductors'], [
        'In piedi, gambe larghe e ginocchia appena morbide. Tendi le braccia in alto, vicino alle orecchie.',
        'Porta il bacino indietro e piega il busto in avanti, con la schiena dritta e le braccia in linea. Fermati quando il busto è quasi orizzontale o quando senti tirare dietro le cosce.',
        'Risali stringendo i glutei, senza inarcare la schiena. Se è troppo, tieni le mani sui fianchi.'], [
        'Stand with your legs wide and your knees slightly soft. Reach your arms overhead, close to your ears.',
        'Move your hips back and bend your torso forward, back straight and arms in line with it. Stop when your torso is almost horizontal or when you feel a stretch behind your thighs.',
        "Come back up by squeezing your glutes, without arching your back. If it's too hard, keep your hands on your hips."], [
        'Όρθια στάση, πόδια ανοιχτά και γόνατα ελάχιστα λυγισμένα. Τέντωσε τα χέρια ψηλά, κοντά στα αυτιά.',
        'Πήγαινε τη λεκάνη πίσω και λύγισε τον κορμό μπροστά, με ίσια πλάτη και τα χέρια στην ίδια ευθεία. Σταμάτα όταν ο κορμός είναι σχεδόν οριζόντιος ή όταν νιώσεις τέντωμα πίσω στους μηρούς.',
        'Ανέβα σφίγγοντας τους γλουτούς, χωρίς να καμπυλώνεις την πλάτη. Αν είναι δύσκολο, κράτα τα χέρια στη μέση.']),
    ('Single_Leg_Calf_Raise', ('Polpacci su una gamba', 'Single-Leg Calf Raise', 'Άρσεις γάμπας στο ένα πόδι'), '', 'polpacci', 'principiante',
     ['calves'], [], [
        "In piedi sulla gamba destra, ginocchio teso ma non bloccato. Piega l'altra gamba dietro di te.",
        'Sali sulla punta più in alto che puoi e fermati un attimo.',
        "Scendi piano fino a riappoggiare il tallone. Se perdi l'equilibrio, tocca il muro con un dito. Finite le ripetizioni, cambia gamba."], [
        'Stand on your right leg, knee straight but not locked. Bend your other leg behind you.',
        'Rise onto your toes as high as you can and pause for a moment.',
        'Lower slowly until your heel is back on the floor. If you lose your balance, touch a wall with one finger. After all the reps, switch legs.'], [
        'Στάσου στο δεξί πόδι, με το γόνατο τεντωμένο αλλά όχι κλειδωμένο. Λύγισε το άλλο πόδι πίσω σου.',
        'Ανέβα στη μύτη όσο πιο ψηλά μπορείς και σταμάτα για μια στιγμή.',
        'Κατέβα αργά μέχρι να ακουμπήσει ξανά η φτέρνα. Αν χάνεις την ισορροπία, άγγιξε τον τοίχο με ένα δάχτυλο. Μετά τις επαναλήψεις, άλλαξε πόδι.']),
    ('Wall_Tibialis_Raise', ('Alzate delle punte al muro', 'Wall Tibialis Raise', 'Άρσεις μύτης στον τοίχο'), '', 'polpacci', 'principiante',
     ['tibialis'], [], [
        'Appoggia la schiena e i glutei al muro, con le gambe tese e i piedi circa due spanne più avanti.',
        'Tieni i talloni a terra e tira le punte dei piedi verso di te, più in alto che puoi.',
        'Abbassa le punte piano. Se è troppo facile, porta i piedi più lontano dal muro.'], [
        'Lean your back and glutes against a wall, legs straight and feet about 35-40 cm in front of it.',
        'Keep your heels on the floor and pull your toes up towards you as high as you can.',
        "Lower your toes slowly. If it's too easy, move your feet further from the wall."], [
        'Ακούμπησε την πλάτη και τους γλουτούς στον τοίχο, με τα πόδια τεντωμένα και τα πέλματα περίπου 35-40 εκατοστά πιο μπροστά.',
        'Κράτα τις φτέρνες στο πάτωμα και τράβα τις μύτες προς το μέρος σου όσο πιο ψηλά μπορείς.',
        'Κατέβασε τις μύτες αργά. Αν είναι πολύ εύκολο, πήγαινε τα πέλματα πιο μακριά από τον τοίχο.']),
    ('Nordic_Curl', ('Nordic curl', 'Nordic Curl', 'Nordic curl'), '', 'cerniera', 'avanzato',
     ['hamstring'], ['gluteal', 'calves', 'lower-back'], [
        'In ginocchio su qualcosa di morbido, con le caviglie bloccate sotto un mobile pesante e stabile o tenute da un compagno.',
        'Tieni il corpo dritto dalle ginocchia alla testa e lasciati scendere in avanti più piano che puoi.',
        'Quando non riesci più a frenare, appoggia le mani a terra. Poi spingi con le mani e tira con i femorali per tornare su.'], [
        'Kneel on something soft, with your ankles locked under a heavy, stable piece of furniture or held by a partner.',
        'Keep your body straight from knees to head and lower yourself forward as slowly as you can.',
        "When you can't hold back any longer, put your hands on the floor. Then push with your hands and pull with your hamstrings to come back up."], [
        'Γονάτισε σε κάτι μαλακό, με τους αστραγάλους σταθεροποιημένους κάτω από ένα βαρύ και σταθερό έπιπλο ή με τη βοήθεια κάποιου που τους κρατά.',
        'Κράτα το σώμα ίσιο από τα γόνατα ως το κεφάλι και κατέβα μπροστά όσο πιο αργά μπορείς.',
        'Όταν δεν μπορείς πια να φρενάρεις, ακούμπησε τα χέρια στο πάτωμα. Μετά σπρώξε με τα χέρια και τράβα με τους οπίσθιους μηριαίους για να ανέβεις.']),
    ('Copenhagen_Plank', ('Copenhagen plank', 'Copenhagen Plank', 'Copenhagen plank'), 'panca|rialzo', 'core', 'intermedio',
     ['adductors', 'obliques'], ['abs', 'gluteal'], [
        "Sdraiati sul fianco destro, con l'avambraccio a terra sotto la spalla e la caviglia sinistra appoggiata su una panca o una sedia stabile.",
        "Premi la gamba di sopra sulla panca e solleva il bacino finché il corpo è dritto. L'altra gamba resta sollevata sotto la panca.",
        'Tieni la posizione respirando, poi cambia lato. Se è troppo, appoggia il ginocchio sulla panca invece della caviglia.'], [
        'Lie on your right side, forearm on the floor under your shoulder and your left ankle resting on a bench or a stable chair.',
        'Press your top leg into the bench and lift your hips until your body is straight. Keep your other leg lifted under the bench.',
        "Hold while breathing, then switch sides. If it's too hard, rest your knee on the bench instead of your ankle."], [
        'Ξάπλωσε στο δεξί πλευρό, με τον πήχη στο πάτωμα κάτω από τον ώμο και τον αριστερό αστράγαλο πάνω σε πάγκο ή σε σταθερή καρέκλα.',
        'Πίεσε το πάνω πόδι στον πάγκο και σήκωσε τη λεκάνη μέχρι το σώμα να είναι ίσιο. Το άλλο πόδι μένει σηκωμένο κάτω από τον πάγκο.',
        'Κράτα τη θέση αναπνέοντας και μετά άλλαξε πλευρά. Αν είναι δύσκολο, ακούμπησε στον πάγκο το γόνατο αντί για τον αστράγαλο.']),
    ('Band_Lat_Pulldown', ('Lat pulldown con elastico', 'Band Lat Pulldown', 'Έλξεις με λάστιχο από ψηλά'), 'elastici', 'trazione_verticale', 'principiante',
     ['upper-back'], ['biceps', 'deltoids'], [
        "Fissa l'elastico in alto, per esempio con un fermo da porta. Mettiti in ginocchio lì davanti, con le braccia tese verso l'alto.",
        "Abbassa le spalle e tira le mani ai lati del petto, portando i gomiti in basso e un po' indietro.",
        'Torna su piano, finché le braccia sono di nuovo distese. Prima di tirare, controlla che il fissaggio sia saldo.'], [
        'Fix the band up high, for example with a door anchor. Kneel in front of it with your arms stretched up.',
        'Lower your shoulders and pull your hands to the sides of your chest, bringing your elbows down and slightly back.',
        'Return slowly until your arms are straight again. Before you pull, check that the anchor is secure.'], [
        'Στερέωσε το λάστιχο ψηλά, για παράδειγμα με στήριγμα πόρτας. Γονάτισε μπροστά του με τα χέρια τεντωμένα προς τα πάνω.',
        'Χαμήλωσε τους ώμους και τράβα τα χέρια στα πλάγια του στήθους, φέρνοντας τους αγκώνες κάτω και λίγο πίσω.',
        'Γύρισε πάνω αργά, μέχρι τα χέρια να τεντωθούν ξανά. Πριν τραβήξεις, έλεγξε ότι το στήριγμα είναι σταθερό.']),
    ('Negative_Pull_Up', ('Trazioni negative', 'Negative Pull-Up', 'Αρνητικές έλξεις'), 'sbarra', 'trazione_verticale', 'intermedio',
     ['upper-back'], ['biceps', 'forearm'], [
        'Metti uno sgabello stabile sotto la sbarra. Impugnala con i palmi in avanti e sali con una spinta delle gambe, finché il mento è sopra la sbarra.',
        'Stacca i piedi e scendi più piano che puoi, in 3-5 secondi, fino a distendere le braccia.',
        'Riappoggia i piedi sullo sgabello e torna su con le gambe: la fatica è solo nella discesa.'], [
        'Place a stable stool under the bar. Grip the bar with your palms facing forward and push up with your legs until your chin is above it.',
        'Take your feet off and lower yourself as slowly as you can, over 3-5 seconds, until your arms are straight.',
        'Put your feet back on the stool and use your legs to get back up: only the way down is hard work.'], [
        'Βάλε ένα σταθερό σκαμνί κάτω από το μονόζυγο. Πιάσε τη μπάρα με τις παλάμες μπροστά και ανέβα σπρώχνοντας με τα πόδια, μέχρι το πηγούνι να περάσει τη μπάρα.',
        'Σήκωσε τα πέλματα και κατέβα όσο πιο αργά μπορείς, σε 3-5 δευτερόλεπτα, μέχρι να τεντωθούν τα χέρια.',
        'Πάτησε ξανά στο σκαμνί και ανέβα με τα πόδια: η προσπάθεια είναι μόνο στην κάθοδο.']),
    ('Hip_Thrust', ('Hip thrust con bilanciere', 'Barbell Hip Thrust', 'Hip thrust με μπάρα'), 'bilanciere+panca', 'cerniera', 'intermedio',
     ['gluteal'], ['hamstring', 'quadriceps'], [
        "Siediti a terra con la parte alta della schiena contro una panca ben ferma e il bilanciere sul bacino, con un'imbottitura sotto.",
        'Piedi a terra larghi come le anche. Spingi sui talloni e solleva il bacino finché busto e cosce sono in linea.',
        'Stringi i glutei un attimo senza inarcare la schiena, poi scendi piano.'], [
        "Sit on the floor with your upper back against a bench that can't move and the barbell over your hips, with padding under it.",
        'Feet on the floor, hip-width apart. Push through your heels and lift your hips until your torso and thighs are in line.',
        'Squeeze your glutes for a moment without arching your back, then lower slowly.'], [
        'Κάθισε στο πάτωμα με το πάνω μέρος της πλάτης σε έναν καλά σταθεροποιημένο πάγκο και τη μπάρα πάνω στη λεκάνη, με μαξιλαράκι από κάτω.',
        'Πέλματα στο πάτωμα στο άνοιγμα των γοφών. Σπρώξε με τις φτέρνες και σήκωσε τη λεκάνη μέχρι ο κορμός και οι μηροί να είναι σε ευθεία.',
        'Σφίξε τους γλουτούς για μια στιγμή χωρίς να καμπυλώνεις τη μέση και κατέβα αργά.']),
    ('Kettlebell_Swing', ('Swing con kettlebell a due mani', 'Two-Handed Kettlebell Swing', 'Αιωρήσεις kettlebell με δύο χέρια'), 'kettlebell', 'cerniera', 'intermedio',
     ['gluteal', 'hamstring'], ['lower-back', 'abs', 'quadriceps', 'upper-back', 'forearm'], [
        "In piedi, gambe un po' più larghe delle spalle. Tieni la kettlebell con due mani, porta il bacino indietro e falla passare tra le gambe con la schiena dritta.",
        'Spingi il bacino in avanti con decisione: è questa spinta a far salire la kettlebell, non le braccia, che restano tese.',
        "Arrivata all'altezza delle spalle, lasciala tornare giù da sola e accompagnala di nuovo tra le gambe."], [
        'Stand with your feet slightly wider than your shoulders. Hold the kettlebell with both hands, push your hips back and let it pass between your legs with your back straight.',
        'Drive your hips forward firmly: this push lifts the kettlebell, not your arms, which stay straight.',
        'When it reaches shoulder height, let it drop back on its own and guide it between your legs again.'], [
        'Όρθια στάση, πόδια λίγο πιο ανοιχτά από τους ώμους. Κράτα το kettlebell με δύο χέρια, πήγαινε τη λεκάνη πίσω και πέρασέ το ανάμεσα στα πόδια με ίσια πλάτη.',
        'Σπρώξε τη λεκάνη μπροστά με δύναμη: αυτή η ώθηση ανεβάζει το kettlebell, όχι τα χέρια, που μένουν τεντωμένα.',
        'Όταν φτάσει στο ύψος των ώμων, άφησέ το να κατέβει μόνο του και οδήγησέ το ξανά ανάμεσα στα πόδια.']),
    ('Pistol_Squat', ('Pistol squat', 'Pistol Squat', 'Pistol squat'), '', 'squat', 'avanzato',
     ['quadriceps', 'gluteal'], ['hamstring', 'adductors', 'calves'], [
        "In piedi sulla gamba destra, con l'altra tesa in avanti e sollevata da terra.",
        "Porta il bacino indietro e scendi piano più in basso che puoi. Tendi le braccia in avanti per l'equilibrio e tieni il tallone a terra.",
        "Spingi sul tallone per risalire, senza appoggiare l'altro piede. Finite le ripetizioni, cambia gamba."], [
        'Stand on your right leg, with the other one straight in front of you and off the floor.',
        'Move your hips back and lower slowly as far as you can. Stretch your arms forward for balance and keep your heel on the floor.',
        'Push through your heel to come back up, without putting your other foot down. After all the reps, switch legs.'], [
        'Στάσου στο δεξί πόδι, με το άλλο τεντωμένο μπροστά και σηκωμένο από το πάτωμα.',
        'Πήγαινε τη λεκάνη πίσω και κατέβα αργά όσο πιο χαμηλά μπορείς. Τέντωσε τα χέρια μπροστά για ισορροπία και κράτα τη φτέρνα στο πάτωμα.',
        'Σπρώξε με τη φτέρνα για να ανέβεις, χωρίς να πατήσεις το άλλο πέλμα. Μετά τις επαναλήψεις, άλλαξε πόδι.']),
    ('Eccentric_Step_Down', ('Discesa lenta dal gradino', 'Slow Step-Down', 'Αργή κάθοδος από σκαλοπάτι'), 'rialzo', 'affondo', 'principiante',
     ['quadriceps'], ['gluteal', 'hamstring', 'calves'], [
        "In piedi su un gradino basso e stabile, con il peso sulla gamba destra e l'altro piede nel vuoto, davanti al gradino.",
        'Piega il ginocchio destro e scendi in 3 secondi, finché il tallone sinistro sfiora terra. Il ginocchio resta in linea con la punta del piede.',
        'Risali spingendo solo con la gamba destra. Finite le ripetizioni, cambia gamba.'], [
        'Stand on a low, stable step with your weight on your right leg and your other foot off the front edge.',
        'Bend your right knee and lower yourself over 3 seconds, until your left heel lightly touches the floor. Keep your knee in line with your toes.',
        'Come back up by pushing only with your right leg. After all the reps, switch legs.'], [
        'Στάσου σε ένα χαμηλό και σταθερό σκαλοπάτι, με το βάρος στο δεξί πόδι και το άλλο πέλμα στον αέρα, μπροστά από το σκαλοπάτι.',
        'Λύγισε το δεξί γόνατο και κατέβα σε 3 δευτερόλεπτα, μέχρι η αριστερή φτέρνα να αγγίξει ελαφρά το πάτωμα. Το γόνατο μένει στην ευθεία των δαχτύλων.',
        'Ανέβα σπρώχνοντας μόνο με το δεξί πόδι. Μετά τις επαναλήψεις, άλλαξε πόδι.']),
    ('Hanging_Knee_Raise', ('Ginocchia al petto alla sbarra', 'Hanging Knee Raise', 'Άρσεις γονάτων στο μονόζυγο'), 'sbarra', 'core', 'intermedio',
     ['abs'], ['obliques', 'quadriceps', 'forearm'], [
        'Appenditi alla sbarra a braccia tese, con le spalle lontane dalle orecchie.',
        'Porta le ginocchia verso il petto e arrotola il bacino in avanti, senza darti slancio.',
        'Scendi piano finché le gambe sono distese. Se dondoli, fermati un attimo prima di ripartire.'], [
        'Hang from the bar with straight arms and your shoulders away from your ears.',
        'Bring your knees towards your chest and curl your pelvis up, without swinging.',
        'Lower slowly until your legs are straight. If you start to swing, pause for a moment before the next rep.'], [
        'Κρεμάσου από το μονόζυγο με τεντωμένα χέρια και τους ώμους μακριά από τα αυτιά.',
        'Φέρε τα γόνατα προς το στήθος και γύρισε τη λεκάνη προς τα πάνω, χωρίς φόρα.',
        'Κατέβα αργά μέχρι να τεντωθούν τα πόδια. Αν αιωρείσαι, σταμάτα για μια στιγμή πριν ξεκινήσεις ξανά.']),
    ('Dead_Hang', ('Sospensione alla sbarra', 'Dead Hang', 'Κρέμασμα στο μονόζυγο'), 'sbarra', 'braccia', 'principiante',
     ['forearm'], ['upper-back', 'deltoids', 'trapezius'], [
        'Impugna la sbarra con i palmi in avanti, mani poco più larghe delle spalle, e stacca i piedi da terra.',
        "Resta appeso a braccia tese, con le spalle un po' abbassate e la presa salda.",
        'Respira con calma. Prima che la presa ceda, riappoggia i piedi senza saltare giù.'], [
        'Grip the bar with your palms facing forward, hands slightly wider than your shoulders, and lift your feet off the floor.',
        'Hang with straight arms, your shoulders slightly lowered and a firm grip.',
        'Breathe calmly. Before your grip gives out, put your feet back down without jumping off.'], [
        'Πιάσε τη μπάρα με τις παλάμες μπροστά, τα χέρια λίγο πιο ανοιχτά από τους ώμους, και σήκωσε τα πέλματα από το πάτωμα.',
        'Μείνε κρεμασμένος με τεντωμένα χέρια, τους ώμους λίγο χαμηλωμένους και σταθερή λαβή.',
        'Ανάπνεε ήρεμα. Πριν χαλαρώσει η λαβή, πάτησε ξανά κάτω χωρίς να πηδήξεις.']),
    ('Kettlebell_Russian_Twist', ('Russian twist con kettlebell', 'Kettlebell Russian Twist', 'Ρωσικές στροφές με kettlebell'), 'kettlebell', 'core', 'intermedio',
     ['obliques', 'abs'], ['quadriceps', 'forearm'], [
        'Seduto, ginocchia piegate e busto inclinato indietro con la schiena dritta. Tieni la kettlebell ai lati della maniglia, davanti al petto.',
        'Ruota il busto e porta la kettlebell verso un fianco. Si muovono le spalle, non solo le braccia.',
        'Torna al centro e ruota dall\'altra parte, con calma. Se la schiena si incurva, usa meno peso o appoggia i talloni.'], [
        'Sit with your knees bent and lean your torso back, keeping your back straight. Hold the kettlebell by the sides of its handle, in front of your chest.',
        'Rotate your torso and bring the kettlebell towards one hip. Your shoulders should turn, not just your arms.',
        'Return to the centre and rotate to the other side, without rushing. If your back rounds, use less weight or rest your heels on the floor.'], [
        'Σε καθιστή θέση, γόνατα λυγισμένα και κορμός γερμένος πίσω με ίσια πλάτη. Κράτα το kettlebell από τα πλάγια της λαβής, μπροστά στο στήθος.',
        'Στρίψε τον κορμό και φέρε το kettlebell προς τον έναν γοφό. Στρίβουν οι ώμοι, όχι μόνο τα χέρια.',
        'Γύρισε στο κέντρο και στρίψε από την άλλη πλευρά, χωρίς βιασύνη. Αν η πλάτη καμπυλώνει, βάλε λιγότερο βάρος ή ακούμπησε τις φτέρνες στο πάτωμα.']),
]


def main():
    db = {e['id']: e for e in json.load(open(sys.argv[1], encoding='utf-8'))}
    try:
        prima = {e['id']: e for e in json.load(open('assets/esercizi.json', encoding='utf-8'))}
    except FileNotFoundError:
        prima = {}
    out = []
    visti = set()
    for id_, nome, attrezzi, schema, istruzioni in E:
        if id_ in visti:
            sys.exit('doppione: ' + id_)
        visti.add(id_)
        e = db[id_]
        primari = muscoli(e['primaryMuscles'])
        secondari = [m for m in muscoli(e['secondaryMuscles']) if m not in primari]
        primari, secondari = CORRETTI.get(id_, (primari, secondari))
        out.append({
            'id': id_,
            'nome': nome,
            'nome_en': NOMI_EN.get(id_, e['name']),
            'nome_el': prima.get(id_, {}).get('nome_el', ''),
            'tipo': 'mobilita' if schema in MOBILITA else 'forza',
            'schema': schema,
            'livello': LIVELLI[e['level']],
            **({'difficolta': DIFFICOLTA[id_]} if id_ in DIFFICOLTA else {}),
            **({'lati': True} if id_ in LATI else {}),
            'attrezzi': [g.split('+') for g in attrezzi.split('|')] if attrezzi else [],
            'muscoli': primari,
            'muscoli_secondari': secondari,
            'istruzioni': istruzioni,
            'istruzioni_en': prima.get(id_, {}).get('istruzioni_en', []),
            'istruzioni_el': prima.get(id_, {}).get('istruzioni_el', []),
            'immagini': e['images'],
        })
    for id_, nomi, attrezzi, schema, livello, primari, secondari, it, en, el in NUOVI:
        if id_ in visti:
            sys.exit('doppione: ' + id_)
        visti.add(id_)
        out.append({
            'id': id_, 'nome': nomi[0], 'nome_en': nomi[1], 'nome_el': nomi[2],
            'tipo': 'mobilita' if schema in MOBILITA else 'forza',
            'schema': schema, 'livello': livello,
            **({'difficolta': DIFFICOLTA[id_]} if id_ in DIFFICOLTA else {}),
            **({'lati': True} if id_ in LATI else {}),
            'attrezzi': [g.split('+') for g in attrezzi.split('|')] if attrezzi else [],
            'muscoli': primari, 'muscoli_secondari': secondari,
            'istruzioni': it, 'istruzioni_en': en, 'istruzioni_el': el,
            'immagini': [], 'nuovo': True,
        })
    sconosciuti = LATI - visti
    if sconosciuti:
        sys.exit('LATI con id sconosciuti: ' + ', '.join(sorted(sconosciuti)))
    senza_voto = [o['id'] for o in out if o['tipo'] == 'forza' and o['id'] not in DIFFICOLTA]
    if senza_voto:
        sys.exit('Manca la difficoltà da 1 a 10 (DIFFICOLTA) di: ' + ', '.join(senza_voto))
    di_troppo = set(DIFFICOLTA) - {o['id'] for o in out if o['tipo'] == 'forza'}
    if di_troppo:
        sys.exit('DIFFICOLTA con id sconosciuti: ' + ', '.join(sorted(di_troppo)))
    mancanti = [o['id'] for o in out if not all(o[k] for k in TRADOTTI)]
    if mancanti:
        print('Da tradurre (nome greco, istruzioni in inglese e greco):', ', '.join(mancanti))
    json.dump(out, open('assets/esercizi.json', 'w', encoding='utf-8'),
              ensure_ascii=False, indent=1)
    print(len(out), 'esercizi:', sum(e['tipo'] == 'forza' for e in out), 'forza,',
          sum(e['tipo'] == 'mobilita' for e in out), 'mobilità')


main()
