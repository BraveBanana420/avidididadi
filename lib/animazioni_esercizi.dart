import 'dart:io';

import 'package:flutter/material.dart';

import 'catalogo_nuovo.dart';

/// Animazioni WebP degli esercizi, al posto dei due fotogrammi alternati.
/// Il .webp va in assets/exercises/animated/ e qui la riga "id dell'esercizio:
/// nome del file". Solo quelle con licenza CC0; da dove viene ognuna è scritto
/// in docs/animazioni/FONTI.md. Quelle del kit 3D stanno in [avatarEsercizi].
const animazioniEsercizi = <String, String>{
  // Per ora vuota: tutte le animazioni vengono dal kit dell'avatar 3D.
};

/// Esercizi della mappa che hanno un'immagine ferma invece di un video: gli
/// allungamenti in cui si resta fermi.
const posizioniFerme = <String>{};

/// L'animazione di un esercizio fatta con il kit dell'avatar 3D (guida in
/// strumenti/avatar/ISTRUZIONI.md): [nome] è l'esercizio nel kit, [stile] il
/// disegno della figura. Nell'app c'è solo l'immagine ferma: il video e i dati
/// per girarla col dito si scaricano (scarica_animazioni.dart).
class AvatarEsercizio {
  final String nome;
  final String stile;
  const AvatarEsercizio(this.nome, this.stile);

  /// Il nome dell'animazione in animazioni_pacchetti.dart.
  String get chiave => '${nome}_$stile';

  /// Il primo fotogramma del video: si vede finché non parte. È un file del
  /// telefono se è arrivato con un catalogo più nuovo dell'app.
  String get fermo =>
      catalogoNuovo?.fermo(chiave) ?? '$cartellaAvatar$chiave.webp';

  /// I colori della figura: la mappa dei muscoli è diversa per ogni esercizio.
  String get pelle => stile == 'muscoli' ? '${nome}_muscoli' : stile;
}

/// Gli esercizi con l'animazione del kit: vince su [animazioniEsercizi].
Map<String, AvatarEsercizio> get avatarEsercizi {
  final n = catalogoNuovo;
  return n == null ? avatarNellApp : {...avatarNellApp, ...n.avatar};
}

/// L'immagine di [percorso]: compresa nell'app o scaricata.
ImageProvider immagineFerma(String percorso) => percorso.startsWith('assets/')
    ? AssetImage(percorso)
    : FileImage(File(percorso));

/// Quelli compresi in questa versione dell'app.
const avatarNellApp = <String, AvatarEsercizio>{
  'Bodyweight_Squat': AvatarEsercizio('squat', 'muscoli'),
  'Arm_Circles': AvatarEsercizio('cerchi_braccia', 'muscoli'),
  'Crunches': AvatarEsercizio('crunch', 'muscoli'),
  'Reverse_Crunch': AvatarEsercizio('crunch_inverso', 'muscoli'),
  'Dead_Bug': AvatarEsercizio('dead_bug', 'muscoli'),
  'Cat_Stretch': AvatarEsercizio('gatto', 'muscoli'),
  'Mountain_Climbers': AvatarEsercizio('mountain_climber', 'muscoli'),
  'Pushups': AvatarEsercizio('piegamenti', 'muscoli'),
  'Push-Up_Wide': AvatarEsercizio('piegamenti_larghi', 'muscoli'),
  'Push-Ups_-_Close_Triceps_Position': AvatarEsercizio(
    'piegamenti_stretti',
    'muscoli',
  ),
  'Plank': AvatarEsercizio('plank', 'muscoli'),
  'High_Plank': AvatarEsercizio('plank_alto', 'muscoli'),
  'Sit_Ups': AvatarEsercizio('sit_up', 'muscoli'),
  'Lying_Leg_Raise': AvatarEsercizio('sollevamento_gambe', 'muscoli'),
  'Hollow_Hold': AvatarEsercizio('hollow', 'muscoli'),
  'Bird_Dog': AvatarEsercizio('bird_dog', 'muscoli'),
  'Wall_Sit': AvatarEsercizio('sedia_muro', 'muscoli'),
  'Jumping_Jack': AvatarEsercizio('jumping_jack', 'muscoli'),
  'Cobra_Pose': AvatarEsercizio('cobra', 'muscoli'),
  'Downward_Dog': AvatarEsercizio('cane_giu', 'muscoli'),
  'Chair_Pose': AvatarEsercizio('sedia_yoga', 'muscoli'),
  'Warrior_2': AvatarEsercizio('guerriero_2', 'muscoli'),
  'Hip_90_90': AvatarEsercizio('passaggi_90_90', 'muscoli'),
  'High_Knees': AvatarEsercizio('ginocchia_alte', 'muscoli'),
  'Deep_Squat_Hold': AvatarEsercizio('squat_profondo', 'muscoli'),
  'Forward_Fold': AvatarEsercizio('piegamento_avanti', 'muscoli'),
  'Plank_Shoulder_Taps': AvatarEsercizio('plank_tocchi_spalla', 'muscoli'),
  'Tree_Pose': AvatarEsercizio('albero', 'muscoli'),
  'Reverse_Table': AvatarEsercizio('tavolo_rovesciato', 'muscoli'),
  'Jackknife_Sit-Up': AvatarEsercizio('v_up', 'muscoli'),
  'Butterfly_Hold': AvatarEsercizio('farfalla', 'muscoli'),
  'Archer_Push-Up': AvatarEsercizio('piegamenti_arciere', 'muscoli'),
  'Butt_Lift_Bridge': AvatarEsercizio('ponte_glutei', 'muscoli'),
  'Single_Leg_Glute_Bridge': AvatarEsercizio('ponte_una_gamba', 'muscoli'),
  'Hip_Circles_prone': AvatarEsercizio('rotazione_anca', 'muscoli'),
  'Russian_Twist': AvatarEsercizio('russian_twist_corpo', 'muscoli'),
  'Flutter_Kicks': AvatarEsercizio('sforbiciate', 'muscoli'),
  'Glute_Kickback': AvatarEsercizio('slanci_glutei', 'muscoli'),
  'Freehand_Jump_Squat': AvatarEsercizio('squat_jump', 'muscoli'),
  'Superman': AvatarEsercizio('superman', 'muscoli'),
  'Incline_Push-Up': AvatarEsercizio('piegamenti_mani_rialzate', 'muscoli'),
  'Push-Ups_With_Feet_Elevated': AvatarEsercizio(
    'piegamenti_piedi_rialzati',
    'muscoli',
  ),
  'Push_Up_to_Side_Plank': AvatarEsercizio(
    'piegamento_plank_laterale',
    'muscoli',
  ),
  'Bench_Dips': AvatarEsercizio('dip_panca', 'muscoli'),
  'Side_Bridge': AvatarEsercizio('plank_laterale', 'muscoli'),
  'Air_Bike': AvatarEsercizio('bicycle_crunch', 'muscoli'),
  'Star_Jump': AvatarEsercizio('star_jump', 'muscoli'),
  'Split_Jump': AvatarEsercizio('affondi_saltati', 'muscoli'),
  'Knee_Tuck_Jump': AvatarEsercizio('salti_ginocchia', 'muscoli'),
  'Worlds_Greatest_Stretch': AvatarEsercizio('worlds_greatest', 'muscoli'),
  'Childs_Pose': AvatarEsercizio('posizione_bambino', 'muscoli'),
  'Kneeling_Hip_Flexor': AvatarEsercizio('flessori_anca', 'muscoli'),
  'Seated_Floor_Hamstring_Stretch': AvatarEsercizio(
    'femorali_seduto',
    'muscoli',
  ),
  'Calf_Stretch_Hands_Against_Wall': AvatarEsercizio(
    'polpacci_muro',
    'muscoli',
  ),
  'Standing_Soleus_And_Achilles_Stretch': AvatarEsercizio('soleo', 'muscoli'),
  'On_Your_Side_Quad_Stretch': AvatarEsercizio('quadricipiti_piedi', 'muscoli'),
  'Runners_Stretch': AvatarEsercizio('allungamento_corridore', 'muscoli'),
  'Pelvic_Tilt_Into_Bridge': AvatarEsercizio('retroversione_ponte', 'muscoli'),
  'Spinal_Stretch': AvatarEsercizio('torsione_seduto', 'muscoli'),
  'Upper_Back_Stretch': AvatarEsercizio('alta_schiena', 'muscoli'),
  'Shoulder_Stretch': AvatarEsercizio('spalla', 'muscoli'),
  'Triceps_Stretch': AvatarEsercizio('tricipiti', 'muscoli'),
  'Dynamic_Chest_Stretch': AvatarEsercizio('apertura_petto', 'muscoli'),
  'Ankle_Circles': AvatarEsercizio('cerchi_caviglia', 'muscoli'),
  'Leg_Press': AvatarEsercizio('leg_press', 'muscoli'),
  'Wide-Grip_Lat_Pulldown': AvatarEsercizio('lat_machine_larga', 'muscoli'),
  'Leg_Extensions': AvatarEsercizio('leg_extension', 'muscoli'),
  'Leverage_Chest_Press': AvatarEsercizio('chest_press', 'muscoli'),
  'Barbell_Bench_Press_-_Medium_Grip': AvatarEsercizio(
    'panca_piana',
    'muscoli',
  ),
  'Dumbbell_Bicep_Curl': AvatarEsercizio('curl_manubri', 'muscoli'),
  'Hammer_Curls': AvatarEsercizio('curl_martello', 'muscoli'),
  'Side_Lateral_Raise': AvatarEsercizio('alzate_laterali', 'muscoli'),
  'Front_Dumbbell_Raise': AvatarEsercizio('alzate_frontali', 'muscoli'),
  'Dumbbell_Shoulder_Press': AvatarEsercizio('lento_manubri', 'muscoli'),
  'Arnold_Dumbbell_Press': AvatarEsercizio('arnold_press', 'muscoli'),
  'Dumbbell_Shrug': AvatarEsercizio('scrollate', 'muscoli'),
  'Reverse_Flyes': AvatarEsercizio('croci_inverse', 'muscoli'),
  'Bent_Over_Two-Dumbbell_Row': AvatarEsercizio('rematore_manubri', 'muscoli'),
  'Tricep_Dumbbell_Kickback': AvatarEsercizio('tricipiti_dietro', 'muscoli'),
  'Standing_Dumbbell_Triceps_Extension': AvatarEsercizio(
    'tricipiti_sopra_testa',
    'muscoli',
  ),
  'One-Arm_Dumbbell_Row': AvatarEsercizio('rematore_un_braccio', 'muscoli'),
  'Dumbbell_Bench_Press': AvatarEsercizio('panca_manubri', 'muscoli'),
  'Dumbbell_Flyes': AvatarEsercizio('croci_manubri', 'muscoli'),
  'Dumbbell_Squat': AvatarEsercizio('squat_manubri', 'muscoli'),
  'Stiff-Legged_Dumbbell_Deadlift': AvatarEsercizio(
    'stacco_gambe_tese_manubri',
    'muscoli',
  ),
  'Dumbbell_Lunges': AvatarEsercizio('affondi_manubri', 'muscoli'),
  'Dumbbell_Rear_Lunge': AvatarEsercizio('affondi_indietro', 'muscoli'),
  'Split_Squat_with_Dumbbells': AvatarEsercizio('split_squat', 'muscoli'),
  'Standing_Dumbbell_Calf_Raise': AvatarEsercizio(
    'polpacci_manubri',
    'muscoli',
  ),
  'Dumbbell_Side_Bend': AvatarEsercizio('inclinazioni_laterali', 'muscoli'),
  'Dumbbell_Step_Ups': AvatarEsercizio('step_up_manubri', 'muscoli'),
  'Barbell_Curl': AvatarEsercizio('curl_bilanciere', 'muscoli'),
  'Bent_Over_Barbell_Row': AvatarEsercizio('rematore_bilanciere', 'muscoli'),
  'Barbell_Squat': AvatarEsercizio('squat_bilanciere', 'muscoli'),
  'Barbell_Deadlift': AvatarEsercizio('stacco', 'muscoli'),
  'Romanian_Deadlift': AvatarEsercizio('stacco_rumeno', 'muscoli'),
  'Standing_Military_Press': AvatarEsercizio('lento_avanti', 'muscoli'),
  'Barbell_Lunge': AvatarEsercizio('affondi_bilanciere', 'muscoli'),
  'Plate_Twist': AvatarEsercizio('twist_disco', 'muscoli'),
  'Front_Plate_Raise': AvatarEsercizio('alzate_disco', 'muscoli'),
  'Smith_Single-Leg_Split_Squat': AvatarEsercizio(
    'split_squat_multipower',
    'muscoli',
  ),
  'Smith_Machine_Squat': AvatarEsercizio('squat_multipower', 'muscoli'),
  'Smith_Machine_Stiff-Legged_Deadlift': AvatarEsercizio(
    'stacco_multipower',
    'muscoli',
  ),
  'Smith_Machine_Bench_Press': AvatarEsercizio('panca_multipower', 'muscoli'),
  'Smith_Machine_Incline_Bench_Press': AvatarEsercizio(
    'panca_inclinata_multipower',
    'muscoli',
  ),
  'Goblet_Squat': AvatarEsercizio('goblet_squat', 'muscoli'),
  'Kettlebell_One-Legged_Deadlift': AvatarEsercizio(
    'stacco_una_gamba',
    'muscoli',
  ),
  'One-Arm_Kettlebell_Row': AvatarEsercizio('rematore_kettlebell', 'muscoli'),
  'One-Arm_Kettlebell_Military_Press_To_The_Side': AvatarEsercizio(
    'press_kettlebell',
    'muscoli',
  ),
  'One-Arm_Kettlebell_Clean': AvatarEsercizio('clean_kettlebell', 'muscoli'),
  'Kettlebell_Windmill': AvatarEsercizio('mulino', 'muscoli'),
  'Kettlebell_Thruster': AvatarEsercizio('thruster_kettlebell', 'muscoli'),
  'Kettlebell_Sumo_High_Pull': AvatarEsercizio('tirata_sumo', 'muscoli'),
  'One-Arm_Kettlebell_Swings': AvatarEsercizio('swing_un_braccio', 'muscoli'),
  'Kettlebell_Figure_8': AvatarEsercizio('otto_kettlebell', 'muscoli'),
  'Kettlebell_Turkish_Get-Up_Squat_style': AvatarEsercizio(
    'alzata_turca',
    'muscoli',
  ),
  'Pallof_Press': AvatarEsercizio('pallof_press', 'muscoli'),
  'Triceps_Pushdown': AvatarEsercizio('tricipiti_cavo', 'muscoli'),
  'Triceps_Pushdown_-_Rope_Attachment': AvatarEsercizio(
    'tricipiti_corda',
    'muscoli',
  ),
  'Standing_Biceps_Cable_Curl': AvatarEsercizio('curl_cavo', 'muscoli'),
  'Cable_Hammer_Curls_-_Rope_Attachment': AvatarEsercizio(
    'curl_martello_cavo',
    'muscoli',
  ),
  'Face_Pull': AvatarEsercizio('face_pull', 'muscoli'),
  'Cable_Crossover': AvatarEsercizio('croci_cavi_alti', 'muscoli'),
  'Low_Cable_Crossover': AvatarEsercizio('croci_cavi_bassi', 'muscoli'),
  'Standing_Low-Pulley_Deltoid_Raise': AvatarEsercizio(
    'alzata_laterale_cavo',
    'muscoli',
  ),
  'Cable_Rope_Overhead_Triceps_Extension': AvatarEsercizio(
    'tricipiti_cavo_testa',
    'muscoli',
  ),
  'Standing_Cable_Wood_Chop': AvatarEsercizio('boscaiolo_cavo', 'muscoli'),
  'Pull_Through': AvatarEsercizio('pull_through', 'muscoli'),
  'One-Legged_Cable_Kickback': AvatarEsercizio(
    'slancio_dietro_cavo',
    'muscoli',
  ),
  'Straight-Arm_Pulldown': AvatarEsercizio('pulldown_braccia_tese', 'muscoli'),
  'Cable_Crunch': AvatarEsercizio('crunch_cavo', 'muscoli'),
  'Close-Grip_Front_Lat_Pulldown': AvatarEsercizio(
    'lat_machine_stretta',
    'muscoli',
  ),
  'Underhand_Cable_Pulldowns': AvatarEsercizio('lat_machine_supina', 'muscoli'),
  'Seated_Cable_Rows': AvatarEsercizio('pulley', 'muscoli'),
  'Seated_One-arm_Cable_Pulley_Rows': AvatarEsercizio(
    'pulley_un_braccio',
    'muscoli',
  ),
  'Thigh_Adductor': AvatarEsercizio('adduttori_macchina', 'muscoli'),
  'Thigh_Abductor': AvatarEsercizio('abduttori_macchina', 'muscoli'),
  'Seated_Calf_Raise': AvatarEsercizio('polpacci_seduto', 'muscoli'),
  'Standing_Calf_Raises': AvatarEsercizio('polpacci_macchina', 'muscoli'),
  'Leverage_Incline_Chest_Press': AvatarEsercizio(
    'chest_press_inclinata',
    'muscoli',
  ),
  'Leverage_Shoulder_Press': AvatarEsercizio(
    'shoulder_press_macchina',
    'muscoli',
  ),
  'Butterfly': AvatarEsercizio('pectoral_machine', 'muscoli'),
  'Reverse_Machine_Flyes': AvatarEsercizio('reverse_fly_macchina', 'muscoli'),
  'Leverage_Iso_Row': AvatarEsercizio('rematore_macchina', 'muscoli'),
  'Leverage_High_Row': AvatarEsercizio('tirata_alta_macchina', 'muscoli'),
  'Hack_Squat': AvatarEsercizio('hack_squat', 'muscoli'),
  'Seated_Leg_Curl': AvatarEsercizio('leg_curl_seduto', 'muscoli'),
  'Lying_Leg_Curls': AvatarEsercizio('leg_curl_sdraiato', 'muscoli'),
  'Calf_Press_On_The_Leg_Press_Machine': AvatarEsercizio(
    'polpacci_leg_press',
    'muscoli',
  ),
  'Pullups': AvatarEsercizio('trazioni', 'muscoli'),
  'Chin-Up': AvatarEsercizio('trazioni_supine', 'muscoli'),
  'Scapular_Pull-Up': AvatarEsercizio('trazioni_scapolari', 'muscoli'),
  'Inverted_Row': AvatarEsercizio('rematore_inverso', 'muscoli'),
  'Dips_-_Triceps_Version': AvatarEsercizio('dip_parallele', 'muscoli'),
  'Suspended_Row': AvatarEsercizio('rematore_trx', 'muscoli'),
  'Suspended_Push-Up': AvatarEsercizio('piegamenti_trx', 'muscoli'),
  'Band_Assisted_Pull-Up': AvatarEsercizio('trazioni_elastico', 'muscoli'),
  'Band_Pull_Apart': AvatarEsercizio('elastico_aperture', 'muscoli'),
  'External_Rotation_with_Band': AvatarEsercizio(
    'rotazione_esterna',
    'muscoli',
  ),
  'Lateral_Raise_-_With_Bands': AvatarEsercizio('alzate_elastico', 'muscoli'),
  'Shoulder_Press_-_With_Bands': AvatarEsercizio('lento_elastico', 'muscoli'),
  'Back_Flyes_-_With_Bands': AvatarEsercizio(
    'aperture_elastico_dietro',
    'muscoli',
  ),
  'Ball_Leg_Curl': AvatarEsercizio('fitball_leg_curl', 'muscoli'),
  'Exercise_Ball_Pull-In': AvatarEsercizio('fitball_ginocchia', 'muscoli'),
  'Overhead_Slam': AvatarEsercizio('lancio_palla', 'muscoli'),
  'Weighted_Crunches': AvatarEsercizio('crunch_peso', 'muscoli'),
  'Step-up_with_Knee_Raise': AvatarEsercizio('step_up_ginocchio', 'muscoli'),
  'Front_Box_Jump': AvatarEsercizio('salto_box', 'muscoli'),
  'Quadriceps-SMR': AvatarEsercizio('rullo_quadricipiti', 'muscoli'),
  'Calves-SMR': AvatarEsercizio('rullo_polpacci', 'muscoli'),
  'Hamstring-SMR': AvatarEsercizio('rullo_femorali', 'muscoli'),
  'Iliotibial_Tract-SMR': AvatarEsercizio('rullo_bandelletta', 'muscoli'),
  'Piriformis-SMR': AvatarEsercizio('rullo_piriforme', 'muscoli'),
  'Rhomboids-SMR': AvatarEsercizio('rullo_schiena', 'muscoli'),
  'Band_Clamshell': AvatarEsercizio('conchiglia', 'muscoli'),
  'Band_Fire_Hydrant': AvatarEsercizio('idrante', 'muscoli'),
  'Band_Standing_Hip_Abduction': AvatarEsercizio('abduzioni_piedi', 'muscoli'),
  'Skipping_Jump': AvatarEsercizio('saltelli_corda', 'muscoli'),
  'Shoulder_Bridge_Leg_Raise': AvatarEsercizio('ponte_gamba_sale', 'muscoli'),
  'Bodyweight_Reverse_Lunge': AvatarEsercizio(
    'affondi_indietro_libero',
    'muscoli',
  ),
  'Warrior_1': AvatarEsercizio('guerriero_1', 'muscoli'),
  'Warrior_3': AvatarEsercizio('guerriero_3', 'muscoli'),
  'Bodyweight_Forward_Lunge': AvatarEsercizio('affondi_avanti', 'muscoli'),
  'Bodyweight_Side_Lunge': AvatarEsercizio('affondi_laterali', 'muscoli'),
  'Hollow_Rocks': AvatarEsercizio('dondolio_hollow', 'muscoli'),
  'Spiderman_Push-Up': AvatarEsercizio('piegamenti_spiderman', 'muscoli'),
  'Camel_Pose': AvatarEsercizio('cammello', 'muscoli'),
  'Triangle_Pose': AvatarEsercizio('triangolo', 'muscoli'),
  'Extended_Side_Angle_Pose': AvatarEsercizio('angolo_laterale', 'muscoli'),
  'Happy_Baby_Pose': AvatarEsercizio('happy_baby', 'muscoli'),
  'Leg_Wipers': AvatarEsercizio('tergicristalli', 'muscoli'),
  'Corkscrew_Reverse_Crunch': AvatarEsercizio('crunch_cavatappi', 'muscoli'),
  'Plank_Knee_To_Elbow': AvatarEsercizio('plank_ginocchia_gomiti', 'muscoli'),
  'Lying_Toe_Reach': AvatarEsercizio('tocchi_punte', 'muscoli'),
  'Side_Plank_Twist': AvatarEsercizio('plank_laterale_torsione', 'muscoli'),
  'Weighted_Hip_Raise': AvatarEsercizio('ponte_peso', 'muscoli'),
  'Seated_Forward_Bend': AvatarEsercizio('avanti_seduto', 'muscoli'),
  'Relaxation_Pose': AvatarEsercizio('rilassamento', 'muscoli'),
  'Sprawl': AvatarEsercizio('sprawl', 'muscoli'),
  'Frogger': AvatarEsercizio('frogger', 'muscoli'),
  'Frogstand': AvatarEsercizio('rana_equilibrio', 'muscoli'),
  'Half_Moon_Pose': AvatarEsercizio('mezzaluna', 'muscoli'),
  'Plank_Up_Down': AvatarEsercizio('plank_alto_basso', 'muscoli'),
  'Shrimp_Squat': AvatarEsercizio('shrimp_squat', 'muscoli'),
  'Kettlebell_Sumo_Deadlift': AvatarEsercizio(
    'stacco_sumo_kettlebell',
    'muscoli',
  ),
  'Goblet_Lunge': AvatarEsercizio('affondi_goblet', 'muscoli'),
  'Suspension_Glute_Bridge': AvatarEsercizio('ponte_sospensione', 'muscoli'),
  'Table_Twist': AvatarEsercizio('tavolo_torsione', 'muscoli'),
  'Superman_Pull': AvatarEsercizio('superman_trazione', 'muscoli'),
  'Banded_Bent_Over_Row': AvatarEsercizio('rematore_elastico', 'muscoli'),
  'Standing_Hip_Circles': AvatarEsercizio('cerchi_anca_piedi', 'muscoli'),
  'Knee_Jump': AvatarEsercizio('salto_ginocchia_terra', 'muscoli'),
  'Incline_Pike_Push_Up': AvatarEsercizio(
    'piegamenti_v_mani_rialzate',
    'muscoli',
  ),
  'Dolphin_Push_Up': AvatarEsercizio('piegamenti_delfino', 'muscoli'),
  'Hindu_Push_Up': AvatarEsercizio('piegamenti_indu', 'muscoli'),
  'Elevated_Pike_Push_Up': AvatarEsercizio(
    'piegamenti_v_piedi_rialzati',
    'muscoli',
  ),
  'Wall_Handstand_Push_Up': AvatarEsercizio(
    'piegamenti_verticale_muro',
    'muscoli',
  ),
  'Knee_Pike_Push_Up': AvatarEsercizio('piegamenti_v_ginocchia', 'muscoli'),
  'Dolphin_Hold': AvatarEsercizio('delfino_tenuta', 'muscoli'),
  'Prone_Y_Raise': AvatarEsercizio('alzate_y', 'muscoli'),
  'Prone_T_Raise': AvatarEsercizio('alzate_t', 'muscoli'),
  'Prone_W_Raise': AvatarEsercizio('alzate_w', 'muscoli'),
  'Bodyweight_Calf_Raise': AvatarEsercizio('polpacci_libero', 'muscoli'),
  'Knee_Push_Up': AvatarEsercizio('piegamenti_ginocchia', 'muscoli'),
  'Knee_Side_Plank': AvatarEsercizio('plank_laterale_ginocchia', 'muscoli'),
  'Neck_Rolls': AvatarEsercizio('rotazioni_collo', 'muscoli'),
  'Assisted_Squat': AvatarEsercizio('squat_assistito', 'muscoli'),
  'Assisted_Lunge': AvatarEsercizio('affondi_assistiti', 'muscoli'),
  'Bodyweight_Good_Morning': AvatarEsercizio('good_morning_libero', 'muscoli'),
  'Weighted_Single_Leg_Hip_Raise': AvatarEsercizio(
    'ponte_gamba_disco',
    'muscoli',
  ),
  'Weighted_Wall_Sit': AvatarEsercizio('sedia_muro_disco', 'muscoli'),
  'Plate_Sit_Up': AvatarEsercizio('situp_disco', 'muscoli'),
  'Plate_Triceps_Extension': AvatarEsercizio('tricipiti_disco', 'muscoli'),
  'Band_Reverse_Chop': AvatarEsercizio('chop_elastico', 'muscoli'),
  'Scorpion': AvatarEsercizio('scorpione', 'muscoli'),
  'Lying_Side_Stretch': AvatarEsercizio('torsione_sdraiato', 'muscoli'),
  'Straddle_Side_Reach': AvatarEsercizio('divaricata_laterale', 'muscoli'),
  'Sphinx_Push_Up': AvatarEsercizio('piegamenti_sfinge', 'muscoli'),
  'Squat_Reverse_Lunge': AvatarEsercizio('squat_affondo', 'muscoli'),
  'Standing_Side_Stretch': AvatarEsercizio('inclinazione_piedi', 'muscoli'),
  'Stand_Up': AvatarEsercizio('alzarsi', 'muscoli'),
  'Wall_Handstand_Hold': AvatarEsercizio('verticale_muro', 'muscoli'),
  'Kettlebell_Goblet_Split_Squat': AvatarEsercizio(
    'split_squat_goblet',
    'muscoli',
  ),
  'Standing_Knee_Hug': AvatarEsercizio('ginocchio_petto', 'muscoli'),
  'Lunge_And_Reach': AvatarEsercizio('affondo_apertura', 'muscoli'),
  'Lunge_Rotate': AvatarEsercizio('affondo_torsione', 'muscoli'),
  'One_Hand_Push_Up': AvatarEsercizio('piegamenti_una_mano', 'muscoli'),
  'One_Leg_Jump': AvatarEsercizio('salto_una_gamba', 'muscoli'),
  'Pancake_Stretch': AvatarEsercizio('pancake', 'muscoli'),
  'Pike_Push_Up': AvatarEsercizio('piegamenti_v', 'muscoli'),
  'Plate_Cocoon': AvatarEsercizio('bozzolo_disco', 'muscoli'),
  'Band_Push_Up': AvatarEsercizio('piegamenti_elastico', 'muscoli'),
  'Band_Squat': AvatarEsercizio('squat_elastico', 'muscoli'),
  'Barbell_Clean': AvatarEsercizio('girata_bilanciere', 'muscoli'),
  'Cow_Face_Arms': AvatarEsercizio('braccia_muso_mucca', 'muscoli'),
  'Dumbbell_Bulgarian_Split_Squat': AvatarEsercizio(
    'bulgaro_manubri',
    'muscoli',
  ),
  'Down_Dog_to_Cobra': AvatarEsercizio('cane_cobra', 'muscoli'),
  'Dumbbell_Cuban_Press': AvatarEsercizio('cuban_press', 'muscoli'),
  'Elevated_Split_Squat': AvatarEsercizio('split_squat_rialzato', 'muscoli'),
  'Forearm_Stretch': AvatarEsercizio('allungamento_avambracci', 'muscoli'),
  'Lying_Glute_Stretch': AvatarEsercizio('allungamento_glutei', 'muscoli'),
  'Burpee': AvatarEsercizio('burpee', 'muscoli'),
  'Cossack_Squat': AvatarEsercizio('squat_cosacco', 'muscoli'),
  'Speed_Skater': AvatarEsercizio('pattinatore', 'muscoli'),
  'Clapping_Pushup': AvatarEsercizio('piegamenti_battuti', 'muscoli'),
  'Kettlebell_Halo': AvatarEsercizio('halo', 'muscoli'),
  'Kettlebell_Around_The_World': AvatarEsercizio('giro_kettlebell', 'muscoli'),
  'Pigeon_Pose': AvatarEsercizio('piccione', 'muscoli'),
  'Advanced_Quad_Stretch': AvatarEsercizio('quadricipite_avanzato', 'muscoli'),
  'Single_Leg_Calf_Raise': AvatarEsercizio('polpacci_una_gamba', 'muscoli'),
  'Wall_Tibialis_Raise': AvatarEsercizio('punte_al_muro', 'muscoli'),
  'Nordic_Curl': AvatarEsercizio('nordic_curl', 'muscoli'),
  'Copenhagen_Plank': AvatarEsercizio('copenhagen_plank', 'muscoli'),
  'Band_Lat_Pulldown': AvatarEsercizio('lat_elastico', 'muscoli'),
  'Negative_Pull_Up': AvatarEsercizio('trazioni_negative', 'muscoli'),
  'Hip_Thrust': AvatarEsercizio('hip_thrust', 'muscoli'),
  'Kettlebell_Swing': AvatarEsercizio('swing', 'muscoli'),
  'Pistol_Squat': AvatarEsercizio('pistol_squat', 'muscoli'),
  'Eccentric_Step_Down': AvatarEsercizio('discesa_gradino', 'muscoli'),
  'Hanging_Knee_Raise': AvatarEsercizio('ginocchia_sbarra', 'muscoli'),
  'Kettlebell_Russian_Twist': AvatarEsercizio('russian_twist', 'muscoli'),
  'Dead_Hang': AvatarEsercizio('sospensione_sbarra', 'muscoli'),
};

/// Cartella delle animazioni del kit negli asset dell'app.
const cartellaAvatar = 'assets/avatar/';

/// Lo sfondo delle animazioni del kit: chiaro con qualsiasi tema.
const sfondoAvatar = Color(0xFFDBDCDF);

/// Cartella delle animazioni negli asset dell'app.
const cartellaAnimazioni = 'assets/exercises/animated/';

/// In futuro le animazioni potranno arrivare da un server (es. una VPS):
/// basterà mettere qui l'indirizzo https della cartella. Vuoto = solo asset.
const baseAnimazioniRemote = '';

/// Da dove prendere l'animazione di un esercizio: asset locale o, se c'è
/// una base remota, il suo indirizzo. Null se l'esercizio non ne ha una.
String? animazioneDi(String idEsercizio) {
  final avatar = avatarEsercizi[idEsercizio];
  if (avatar != null) return avatar.fermo;
  final file = animazioniEsercizi[idEsercizio];
  if (file == null) return null;
  return baseAnimazioniRemote.isEmpty
      ? '$cartellaAnimazioni$file'
      : '$baseAnimazioniRemote$file';
}

/// Lo sfondo dei video: un grigio chiaro, anche nel tema scuro.
const sfondoAnimazioni = Color(0xFFD9D9DB);

/// Il WebP animato di un esercizio in un riquadro 2:1 con angoli arrotondati.
/// Si decodifica alla larghezza del file (640 px) e solo quando è sullo
/// schermo, cioè nel dettaglio dell'esercizio.
class AnimazioneWebp extends StatelessWidget {
  final String sorgente;
  const AnimazioneWebp(this.sorgente, {super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget errore(BuildContext c, Object e, StackTrace? s) => Center(
      child: Icon(Icons.broken_image_rounded, color: scheme.onSurfaceVariant),
    );
    return AspectRatio(
      aspectRatio: 2,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: sfondoAnimazioni,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(13),
          child: sorgente.startsWith('https://')
              ? Image.network(
                  sorgente,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  filterQuality: FilterQuality.medium,
                  cacheWidth: 640,
                  errorBuilder: errore,
                )
              : Image(
                  image: ResizeImage(immagineFerma(sorgente), width: 640),
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: errore,
                ),
        ),
      ),
    );
  }
}
