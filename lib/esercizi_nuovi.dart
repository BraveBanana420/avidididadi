import 'csv.dart';
import 'esercizi.dart';
import 'models.dart';

// L'etichetta "Nuovo" nel catalogo: un esercizio ce l'ha dal giorno in cui
// arriva sul telefono, per [giorniNuovo] giorni o finché non lo si apre.

const giorniNuovo = 30;
const fileEserciziVisti = 'esercizi_visti.csv';
const eserciziVistiHeader = ['id', 'nuovo_dal'];

/// Gli esercizi conosciuti: id e da quando è nuovo (null = non lo è più).
typedef EserciziVisti = Map<String, DateTime?>;

EserciziVisti? eserciziVistiDa(Tabella? t) => t == null
    ? null
    : {
        for (final r in t.righe)
          if (t.v(r, 'id').isNotEmpty)
            t.v(r, 'id'): DateTime.tryParse(t.v(r, 'nuovo_dal')),
      };

List<List<String>> eserciziVistiRighe(EserciziVisti v) => [
  for (final MapEntry(:key, :value) in v.entries)
    [key, value == null ? '' : isoData(value)],
];

/// Aggiunge a [prima] gli esercizi appena arrivati. Senza [prima] (la versione
/// dell'app che introduce l'etichetta) sono nuovi quelli segnati nel catalogo,
/// ma non per chi installa l'app adesso: per lui è tutto nuovo.
EserciziVisti aggiornaVisti(
  EserciziVisti? prima,
  Iterable<Esercizio> catalogo,
  DateTime oggi, {
  required bool primaVolta,
}) => {
  ...?prima,
  for (final e in catalogo)
    if (prima == null || !prima.containsKey(e.id))
      e.id: primaVolta || (prima == null && !e.aggiunto)
          ? null
          : soloData(oggi),
};

/// Se [id] ha ancora l'etichetta.
bool eNuovo(EserciziVisti visti, String id, DateTime oggi) {
  final dal = visti[id];
  return dal != null && soloData(oggi).difference(dal).inDays < giorniNuovo;
}
