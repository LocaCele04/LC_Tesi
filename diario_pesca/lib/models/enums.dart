/// Vincolo CHECK su Spot.difficolta
enum Difficolta {
  bassa,
  media,
  alta,
}

/// Vincolo CHECK su Pescata.fasciaOraria e Pianificazione.fasciaOraria
enum FasciaOraria {
  alba,
  mattina,
  pomeriggio,
  tramonto,
  sera,
  notte,
}

/// Vincolo CHECK su Pescata.voto: come si è pescato, cioè quanto le catture
/// fatte si avvicinano a quelle che la giornata permetteva senza errori
/// (non quante catture si sono fatte). Facoltativo; nell'ordine dal peggiore.
enum VotoPescata {
  male,
  normale,
  bene,
}

/// Vincolo CHECK su Pescata.sforzo: quanto si è pescato il tratto (quanta
/// parte se ne è battuta, o quanto tempo ci si è passato). Facoltativo.
/// [peso] è quanto vale la pescata come uscita nella stima delle
/// statistiche: una pescata in cui si sono fatte poche pozze non deve
/// abbassare la media dello spot come un tratto battuto tutto.
enum SforzoPescata {
  poco(1 / 4),
  parte(1 / 2),
  tutto(1);

  const SforzoPescata(this.peso);

  final double peso;
}

/// Vincolo CHECK su Spot.accessibilita
enum Accessibilita {
  accessibile,
  inaccessibile,
}

// Meteo, livello, trasparenza e fondo non sono enum: sono condizioni
// personalizzabili dall'utente (tabelle Condizione e ValoreCondizione).

/// Stato dei dati meteo di una pescata. Non è salvato: lo calcola il
/// `MeteoRepository` confrontando la pescata con l'ultima richiesta fatta.
enum StatoMeteo {
  /// Lo spot ha coordinate ma i dati non sono ancora stati scaricati, oppure
  /// la data della pescata o il punto dello spot sono cambiati.
  daScaricare,

  /// Dati scaricati e corrispondenti alla data e al punto attuali.
  scaricato,

  /// Lo spot non ha coordinate (o la pescata non ha più uno spot): non si
  /// può sapere dove chiedere il meteo.
  nonDisponibile,
}
