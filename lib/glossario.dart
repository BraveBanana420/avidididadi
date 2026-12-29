import 'l10n/app_localizations.dart';
import 'l10n/lingua.dart';

// Spiegazioni in parole semplici dei termini dell'allenamento, per chi non si
// è mai allenato: si leggono nella seduta, così si impara usando l'app.

Map<String, String> get spiegazioniSedute => {
  'lento': l10n.corsaRitmoTranquilloDevi,
  'lungo': l10n.corsaPiuLungaSettimana,
  'fartlek': l10n.giocoVelocitaAlterniTratti,
  'tempo run': l10n.corsaRitmoSostenutoMa,
  'ripetute': l10n.trattiBreviVelociPausa,
  'ritmo gara': l10n.blocchiAlRitmoVuoi,
  'allunghi': l10n.corsaFacileQualcheAccelerazione,
  'tecnica': l10n.nuotoCalmoEserciziMigliorare,
  'soglia': l10n.serieVascheRitmoSostenuto,
  'uscita': l10n.pedalataCostanteRitmoFacile,
  'uscita lunga': l10n.pedalataPiuLungaSettimana,
  'intervalli': l10n.trattiPedalataImpegnativaSalita,
  'passeggiata': l10n.spiegaPasseggiata,
  'passo svelto': l10n.spiegaPassoSvelto,
  'camminata lunga': l10n.spiegaCamminataLunga,
  'mobilità': l10n.movimentiLentiAllungamentiQuasi,
  'anche e gambe': l10n.mobilitaAncheCoscePolpacci,
  'schiena': l10n.mobilitaSchienaBustoUtile,
  'spalle e petto': l10n.mobilitaSpallePettoBraccia,
  'forza': l10n.eserciziMuscoliCorpoLibero,
};

/// Spiegazione del tipo di seduta (o dello sport), se c'è.
String? spiegaSeduta(String sport, String tipo) =>
    spiegazioniSedute[tipo.trim().toLowerCase()] ??
    (tipo.isEmpty ? spiegazioniSedute[sport.trim().toLowerCase()] : null);

/// Come si riconosce ogni zona di frequenza cardiaca, senza cardiofrequenzimetro.
Map<int, String> get sensazioniZone => sensazioniZoneIn(l10n);

/// Come [sensazioniZone], in una lingua scelta (per esempio quella della voce).
Map<int, String> sensazioniZoneIn(AppLocalizations l) => {
  1: l.moltoFacileComeCamminata,
  2: l.facileRiesciParlare,
  3: l.medioParliMaFatica,
  4: l.impegnativoSoloPocheParole,
  5: l.alMassimoSiRegge,
};

final _zona = RegExp(r'(?:zon[ae]|[ζΖ]ώνη) (\d)');

/// "intensità zona 2" diventa anche "facile: riesci a parlare".
String? sensazioneDi(String testo, [AppLocalizations? lingua]) {
  final m = _zona.firstMatch(testo);
  if (m == null) return null;
  return sensazioniZoneIn(lingua ?? l10n)[int.parse(m.group(1)!)];
}

/// Versione semplice dell'app (Profilo → Versione completa spenta): niente
/// zone, watt o test, l'intensità si dice con le sensazioni. La tiene
/// aggiornata AppState, come [temaScuroAttivo] per i colori.
bool versioneSemplice = false;

/// "zona 2" o "zona 1-2" (anche "zone 2-3") con il numero o i numeri.
final _zone = RegExp(r'(?:[Zz]on[ae]|[ζΖ]ώνη) (\d)(?:\s*[-–]\s*(\d))?');

/// Il testo dell'intensità senza zone: "zona 2" diventa "facile: riesci a
/// parlare". Con due zone ("zona 1-2") vale la più alta, il limite da non
/// passare. Il resto (passi al km, ripetizioni) resta com'è.
String senzaZone(String testo, [AppLocalizations? lingua]) {
  final sensazioni = sensazioniZoneIn(lingua ?? l10n);
  final out = testo.replaceAllMapped(_zone, (m) {
    final n = int.parse(m.group(2) ?? m.group(1)!);
    return sensazioni[n] ?? m.group(0)!;
  });
  if (out.isEmpty || out == testo) return out;
  return out[0].toUpperCase() + out.substring(1);
}

/// Parole che si incontrano nell'app, spiegate in breve.
Map<String, String> get glossario => {
  l10n.zoneFrequenzaCardiaca: l10n.cinqueFasceBattitiAl,
  l10n.fatica110: l10n.quantoTiSembrataDura,
  l10n.carico: l10n.quantoTiSeiAllenato,
  l10n.settimanaScarico: l10n.ogniQuattroSettimanePiu,
  l10n.glossarioRecupero: l10n.comeStaiOggiSonno,
  l10n.glossarioMobilita: l10n.movimentiLentiSciogliereArticolazioni,
  l10n.circuito: l10n.crcGlossarioCircuito,
  'AMRAP': l10n.crcGlossarioAmrap,
  'EMOM': l10n.crcGlossarioEmom,
  'HIIT': l10n.crcGlossarioHiit,
  'Tabata': l10n.crcGlossarioTabata,
  l10n.crcGlossarioRecuperoTitolo: l10n.crcGlossarioRecupero,
};
