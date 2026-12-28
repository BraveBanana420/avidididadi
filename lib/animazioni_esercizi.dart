import 'package:flutter/material.dart';

/// Animazioni WebP degli esercizi, al posto dei due fotogrammi alternati.
/// Si fanno solo con la ricetta unica (agents/animazione.mjs e
/// docs/animazioni/richieste.json): il suo comando "integra" copia il .webp in
/// assets/exercises/animated/ e aggiunge qui la riga "id dell'esercizio: nome
/// del file" (guida in docs/animazioni/README.md). Solo quelle fatte con gli
/// avatar del progetto e con licenza CC0; da dove viene ognuna è scritto in
/// docs/animazioni/FONTI.md.
const animazioniEsercizi = <String, String>{
  // Per ora vuota: tutte le animazioni vengono dal kit dell'avatar 3D.
};

/// Esercizi della mappa che hanno un'immagine ferma invece di un video: gli
/// allungamenti in cui si resta fermi ("tipo": "posizione" in richieste.json).
/// Anche questo elenco lo aggiorna "integra".
const posizioniFerme = <String>{};

/// L'animazione di un esercizio fatta con il kit dell'avatar 3D (guida in
/// strumenti/avatar/ISTRUZIONI.md): [nome] è l'esercizio nel kit, [stile] il
/// disegno della figura. Se [gira], oltre al video ha i dati per girarla col dito.
class AvatarEsercizio {
  final String nome;
  final String stile;

  /// Se la figura si può girare in 3D: solo a corpo libero. Con attrezzi e
  /// macchine la posizione è obbligata: niente freccia e niente dati 3D.
  final bool gira;
  const AvatarEsercizio(this.nome, this.stile, {this.gira = true});

  String get video => '$cartellaAvatar${nome}_$stile.mp4';

  /// Il primo fotogramma del video: si vede finché non parte.
  String get fermo => '$cartellaAvatar${nome}_$stile.webp';
  String get dati => '${cartellaAvatar}3d/dati/$nome.js';

  /// I colori della figura: la mappa dei muscoli è diversa per ogni esercizio.
  String get pelle => stile == 'muscoli'
      ? '${cartellaAvatar}3d/pelle/${nome}_muscoli.js'
      : '${cartellaAvatar}3d/pelle/$stile.js';
}

/// Gli esercizi con l'animazione del kit: vince su [animazioniEsercizi].
const avatarEsercizi = <String, AvatarEsercizio>{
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
  'Bodyweight_Walking_Lunge': AvatarEsercizio('affondi_camminati', 'muscoli'),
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
  'On_Your_Side_Quad_Stretch': AvatarEsercizio(
    'quadricipiti_fianco',
    'muscoli',
  ),
  'Runners_Stretch': AvatarEsercizio('allungamento_corridore', 'muscoli'),
  'Pelvic_Tilt_Into_Bridge': AvatarEsercizio('retroversione_ponte', 'muscoli'),
  'Spinal_Stretch': AvatarEsercizio('torsione_seduto', 'muscoli'),
  'Upper_Back_Stretch': AvatarEsercizio('alta_schiena', 'muscoli'),
  'Shoulder_Stretch': AvatarEsercizio('spalla', 'muscoli'),
  'Triceps_Stretch': AvatarEsercizio('tricipiti', 'muscoli'),
  'Dynamic_Chest_Stretch': AvatarEsercizio('apertura_petto', 'muscoli'),
  'Ankle_Circles': AvatarEsercizio('cerchi_caviglia', 'muscoli'),
  'Leg_Press': AvatarEsercizio('leg_press', 'muscoli', gira: false),
  'Wide-Grip_Lat_Pulldown': AvatarEsercizio(
    'lat_machine_larga',
    'muscoli',
    gira: false,
  ),
  'Leg_Extensions': AvatarEsercizio('leg_extension', 'muscoli', gira: false),
  'Leverage_Chest_Press': AvatarEsercizio(
    'chest_press',
    'muscoli',
    gira: false,
  ),
  'Barbell_Bench_Press_-_Medium_Grip': AvatarEsercizio(
    'panca_piana',
    'muscoli',
    gira: false,
  ),
  'Dumbbell_Bicep_Curl': AvatarEsercizio(
    'curl_manubri',
    'muscoli',
    gira: false,
  ),
  'Hammer_Curls': AvatarEsercizio('curl_martello', 'muscoli', gira: false),
  'Side_Lateral_Raise': AvatarEsercizio(
    'alzate_laterali',
    'muscoli',
    gira: false,
  ),
  'Front_Dumbbell_Raise': AvatarEsercizio(
    'alzate_frontali',
    'muscoli',
    gira: false,
  ),
  'Dumbbell_Shoulder_Press': AvatarEsercizio(
    'lento_manubri',
    'muscoli',
    gira: false,
  ),
  'Arnold_Dumbbell_Press': AvatarEsercizio(
    'arnold_press',
    'muscoli',
    gira: false,
  ),
  'Dumbbell_Shrug': AvatarEsercizio('scrollate', 'muscoli', gira: false),
  'Reverse_Flyes': AvatarEsercizio('croci_inverse', 'muscoli', gira: false),
  'Bent_Over_Two-Dumbbell_Row': AvatarEsercizio(
    'rematore_manubri',
    'muscoli',
    gira: false,
  ),
  'Tricep_Dumbbell_Kickback': AvatarEsercizio(
    'tricipiti_dietro',
    'muscoli',
    gira: false,
  ),
  'Standing_Dumbbell_Triceps_Extension': AvatarEsercizio(
    'tricipiti_sopra_testa',
    'muscoli',
    gira: false,
  ),
  'One-Arm_Dumbbell_Row': AvatarEsercizio(
    'rematore_un_braccio',
    'muscoli',
    gira: false,
  ),
  'Dumbbell_Bench_Press': AvatarEsercizio(
    'panca_manubri',
    'muscoli',
    gira: false,
  ),
  'Dumbbell_Flyes': AvatarEsercizio('croci_manubri', 'muscoli', gira: false),
  'Dumbbell_Squat': AvatarEsercizio('squat_manubri', 'muscoli', gira: false),
  'Stiff-Legged_Dumbbell_Deadlift': AvatarEsercizio(
    'stacco_gambe_tese_manubri',
    'muscoli',
    gira: false,
  ),
  'Dumbbell_Lunges': AvatarEsercizio('affondi_manubri', 'muscoli', gira: false),
  'Dumbbell_Rear_Lunge': AvatarEsercizio(
    'affondi_indietro',
    'muscoli',
    gira: false,
  ),
  'Split_Squat_with_Dumbbells': AvatarEsercizio(
    'split_squat',
    'muscoli',
    gira: false,
  ),
  'Standing_Dumbbell_Calf_Raise': AvatarEsercizio(
    'polpacci_manubri',
    'muscoli',
    gira: false,
  ),
  'Dumbbell_Side_Bend': AvatarEsercizio(
    'inclinazioni_laterali',
    'muscoli',
    gira: false,
  ),
  'Dumbbell_Step_Ups': AvatarEsercizio(
    'step_up_manubri',
    'muscoli',
    gira: false,
  ),
  'Barbell_Curl': AvatarEsercizio('curl_bilanciere', 'muscoli', gira: false),
  'Bent_Over_Barbell_Row': AvatarEsercizio(
    'rematore_bilanciere',
    'muscoli',
    gira: false,
  ),
  'Barbell_Squat': AvatarEsercizio('squat_bilanciere', 'muscoli', gira: false),
  'Barbell_Deadlift': AvatarEsercizio('stacco', 'muscoli', gira: false),
  'Romanian_Deadlift': AvatarEsercizio('stacco_rumeno', 'muscoli', gira: false),
  'Standing_Military_Press': AvatarEsercizio(
    'lento_avanti',
    'muscoli',
    gira: false,
  ),
  'Barbell_Lunge': AvatarEsercizio(
    'affondi_bilanciere',
    'muscoli',
    gira: false,
  ),
  'Plate_Twist': AvatarEsercizio('twist_disco', 'muscoli', gira: false),
  'Front_Plate_Raise': AvatarEsercizio('alzate_disco', 'muscoli', gira: false),
  'Smith_Single-Leg_Split_Squat': AvatarEsercizio(
    'split_squat_multipower',
    'muscoli',
    gira: false,
  ),
  'Smith_Machine_Squat': AvatarEsercizio(
    'squat_multipower',
    'muscoli',
    gira: false,
  ),
  'Smith_Machine_Stiff-Legged_Deadlift': AvatarEsercizio(
    'stacco_multipower',
    'muscoli',
    gira: false,
  ),
  'Smith_Machine_Bench_Press': AvatarEsercizio(
    'panca_multipower',
    'muscoli',
    gira: false,
  ),
  'Smith_Machine_Incline_Bench_Press': AvatarEsercizio(
    'panca_inclinata_multipower',
    'muscoli',
    gira: false,
  ),
  'Goblet_Squat': AvatarEsercizio('goblet_squat', 'muscoli', gira: false),
  'Kettlebell_One-Legged_Deadlift': AvatarEsercizio(
    'stacco_una_gamba',
    'muscoli',
    gira: false,
  ),
  'One-Arm_Kettlebell_Row': AvatarEsercizio(
    'rematore_kettlebell',
    'muscoli',
    gira: false,
  ),
  'One-Arm_Kettlebell_Military_Press_To_The_Side': AvatarEsercizio(
    'press_kettlebell',
    'muscoli',
    gira: false,
  ),
  'One-Arm_Kettlebell_Clean': AvatarEsercizio(
    'clean_kettlebell',
    'muscoli',
    gira: false,
  ),
  'Kettlebell_Windmill': AvatarEsercizio('mulino', 'muscoli', gira: false),
  'Kettlebell_Thruster': AvatarEsercizio(
    'thruster_kettlebell',
    'muscoli',
    gira: false,
  ),
  'Kettlebell_Sumo_High_Pull': AvatarEsercizio(
    'tirata_sumo',
    'muscoli',
    gira: false,
  ),
  'One-Arm_Kettlebell_Swings': AvatarEsercizio(
    'swing_un_braccio',
    'muscoli',
    gira: false,
  ),
  'Kettlebell_Figure_8': AvatarEsercizio(
    'otto_kettlebell',
    'muscoli',
    gira: false,
  ),
  'Kettlebell_Turkish_Get-Up_Squat_style': AvatarEsercizio(
    'alzata_turca',
    'muscoli',
    gira: false,
  ),
  'Pallof_Press': AvatarEsercizio('pallof_press', 'muscoli', gira: false),
  'Triceps_Pushdown': AvatarEsercizio('tricipiti_cavo', 'muscoli', gira: false),
  'Triceps_Pushdown_-_Rope_Attachment': AvatarEsercizio(
    'tricipiti_corda',
    'muscoli',
    gira: false,
  ),
  'Standing_Biceps_Cable_Curl': AvatarEsercizio(
    'curl_cavo',
    'muscoli',
    gira: false,
  ),
  'Cable_Hammer_Curls_-_Rope_Attachment': AvatarEsercizio(
    'curl_martello_cavo',
    'muscoli',
    gira: false,
  ),
  'Face_Pull': AvatarEsercizio('face_pull', 'muscoli', gira: false),
  'Cable_Crossover': AvatarEsercizio('croci_cavi_alti', 'muscoli', gira: false),
  'Low_Cable_Crossover': AvatarEsercizio(
    'croci_cavi_bassi',
    'muscoli',
    gira: false,
  ),
  'Standing_Low-Pulley_Deltoid_Raise': AvatarEsercizio(
    'alzata_laterale_cavo',
    'muscoli',
    gira: false,
  ),
  'Cable_Rope_Overhead_Triceps_Extension': AvatarEsercizio(
    'tricipiti_cavo_testa',
    'muscoli',
    gira: false,
  ),
  'Standing_Cable_Wood_Chop': AvatarEsercizio(
    'boscaiolo_cavo',
    'muscoli',
    gira: false,
  ),
  'Pull_Through': AvatarEsercizio('pull_through', 'muscoli', gira: false),
  'One-Legged_Cable_Kickback': AvatarEsercizio(
    'slancio_dietro_cavo',
    'muscoli',
    gira: false,
  ),
  'Straight-Arm_Pulldown': AvatarEsercizio(
    'pulldown_braccia_tese',
    'muscoli',
    gira: false,
  ),
  'Cable_Crunch': AvatarEsercizio('crunch_cavo', 'muscoli', gira: false),
  'Close-Grip_Front_Lat_Pulldown': AvatarEsercizio(
    'lat_machine_stretta',
    'muscoli',
    gira: false,
  ),
  'Underhand_Cable_Pulldowns': AvatarEsercizio(
    'lat_machine_supina',
    'muscoli',
    gira: false,
  ),
  'Seated_Cable_Rows': AvatarEsercizio('pulley', 'muscoli', gira: false),
  'Seated_One-arm_Cable_Pulley_Rows': AvatarEsercizio(
    'pulley_un_braccio',
    'muscoli',
    gira: false,
  ),
  'Thigh_Adductor': AvatarEsercizio(
    'adduttori_macchina',
    'muscoli',
    gira: false,
  ),
  'Thigh_Abductor': AvatarEsercizio(
    'abduttori_macchina',
    'muscoli',
    gira: false,
  ),
  'Seated_Calf_Raise': AvatarEsercizio(
    'polpacci_seduto',
    'muscoli',
    gira: false,
  ),
  'Standing_Calf_Raises': AvatarEsercizio(
    'polpacci_macchina',
    'muscoli',
    gira: false,
  ),
  'Leverage_Incline_Chest_Press': AvatarEsercizio(
    'chest_press_inclinata',
    'muscoli',
    gira: false,
  ),
  'Leverage_Shoulder_Press': AvatarEsercizio(
    'shoulder_press_macchina',
    'muscoli',
    gira: false,
  ),
  'Butterfly': AvatarEsercizio('pectoral_machine', 'muscoli', gira: false),
  'Reverse_Machine_Flyes': AvatarEsercizio(
    'reverse_fly_macchina',
    'muscoli',
    gira: false,
  ),
  'Leverage_Iso_Row': AvatarEsercizio(
    'rematore_macchina',
    'muscoli',
    gira: false,
  ),
  'Leverage_High_Row': AvatarEsercizio(
    'tirata_alta_macchina',
    'muscoli',
    gira: false,
  ),
  'Hack_Squat': AvatarEsercizio('hack_squat', 'muscoli', gira: false),
  'Seated_Leg_Curl': AvatarEsercizio('leg_curl_seduto', 'muscoli', gira: false),
  'Lying_Leg_Curls': AvatarEsercizio(
    'leg_curl_sdraiato',
    'muscoli',
    gira: false,
  ),
  'Calf_Press_On_The_Leg_Press_Machine': AvatarEsercizio(
    'polpacci_leg_press',
    'muscoli',
    gira: false,
  ),
  'Pullups': AvatarEsercizio('trazioni', 'muscoli', gira: false),
  'Chin-Up': AvatarEsercizio('trazioni_supine', 'muscoli', gira: false),
  'Scapular_Pull-Up': AvatarEsercizio(
    'trazioni_scapolari',
    'muscoli',
    gira: false,
  ),
  'Inverted_Row': AvatarEsercizio('rematore_inverso', 'muscoli', gira: false),
  'Dips_-_Triceps_Version': AvatarEsercizio(
    'dip_parallele',
    'muscoli',
    gira: false,
  ),
  'Suspended_Row': AvatarEsercizio('rematore_trx', 'muscoli', gira: false),
  'Suspended_Push-Up': AvatarEsercizio(
    'piegamenti_trx',
    'muscoli',
    gira: false,
  ),
  'Band_Assisted_Pull-Up': AvatarEsercizio(
    'trazioni_elastico',
    'muscoli',
    gira: false,
  ),
  'Band_Pull_Apart': AvatarEsercizio(
    'elastico_aperture',
    'muscoli',
    gira: false,
  ),
  'External_Rotation_with_Band': AvatarEsercizio(
    'rotazione_esterna',
    'muscoli',
    gira: false,
  ),
  'Lateral_Raise_-_With_Bands': AvatarEsercizio(
    'alzate_elastico',
    'muscoli',
    gira: false,
  ),
  'Shoulder_Press_-_With_Bands': AvatarEsercizio(
    'lento_elastico',
    'muscoli',
    gira: false,
  ),
  'Back_Flyes_-_With_Bands': AvatarEsercizio(
    'aperture_elastico_dietro',
    'muscoli',
    gira: false,
  ),
  'Ball_Leg_Curl': AvatarEsercizio('fitball_leg_curl', 'muscoli', gira: false),
  'Exercise_Ball_Pull-In': AvatarEsercizio(
    'fitball_ginocchia',
    'muscoli',
    gira: false,
  ),
  'Overhead_Slam': AvatarEsercizio('lancio_palla', 'muscoli', gira: false),
  'Weighted_Crunches': AvatarEsercizio('crunch_peso', 'muscoli', gira: false),
  'Step-up_with_Knee_Raise': AvatarEsercizio(
    'step_up_ginocchio',
    'muscoli',
    gira: false,
  ),
  'Front_Box_Jump': AvatarEsercizio('salto_box', 'muscoli', gira: false),
  'Quadriceps-SMR': AvatarEsercizio(
    'rullo_quadricipiti',
    'muscoli',
    gira: false,
  ),
  'Calves-SMR': AvatarEsercizio('rullo_polpacci', 'muscoli', gira: false),
  'Hamstring-SMR': AvatarEsercizio('rullo_femorali', 'muscoli', gira: false),
  'Iliotibial_Tract-SMR': AvatarEsercizio(
    'rullo_bandelletta',
    'muscoli',
    gira: false,
  ),
  'Piriformis-SMR': AvatarEsercizio('rullo_piriforme', 'muscoli', gira: false),
  'Rhomboids-SMR': AvatarEsercizio('rullo_schiena', 'muscoli', gira: false),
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
              : Image.asset(
                  sorgente,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  filterQuality: FilterQuality.medium,
                  cacheWidth: 640,
                  errorBuilder: errore,
                ),
        ),
      ),
    );
  }
}
