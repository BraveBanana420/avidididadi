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
/// disegno della figura. Se [gira], oltre alla WebP ha i dati per girarla col dito.
class AvatarEsercizio {
  final String nome;
  final String stile;

  /// Se la figura si può girare in 3D: solo a corpo libero. Con attrezzi e
  /// macchine la posizione è obbligata: niente freccia e niente dati 3D.
  final bool gira;
  const AvatarEsercizio(this.nome, this.stile, {this.gira = true});

  String get webp => '$cartellaAvatar${nome}_$stile.webp';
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
};

/// Cartella delle animazioni del kit negli asset dell'app.
const cartellaAvatar = 'assets/avatar/';

/// Lo sfondo delle animazioni del kit: chiaro con qualsiasi tema.
const sfondoAvatar = Color(0xFFE8E8EB);

/// Cartella delle animazioni negli asset dell'app.
const cartellaAnimazioni = 'assets/exercises/animated/';

/// In futuro le animazioni potranno arrivare da un server (es. una VPS):
/// basterà mettere qui l'indirizzo https della cartella. Vuoto = solo asset.
const baseAnimazioniRemote = '';

/// Da dove prendere l'animazione di un esercizio: asset locale o, se c'è
/// una base remota, il suo indirizzo. Null se l'esercizio non ne ha una.
String? animazioneDi(String idEsercizio) {
  final avatar = avatarEsercizi[idEsercizio];
  if (avatar != null) return avatar.webp;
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
