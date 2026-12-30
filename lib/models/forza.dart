import 'package:flutter/painting.dart';

import '../l10n/en_esercizi.dart';
import '../l10n/lingua.dart';

/// IL POTENZIAMENTO PER CHI CORRE
/// ==============================
///
/// Esercizi a corpo libero, a casa, scelti per la corsa: piedi e polpacci
/// (il soleo regge fino a otto volte il peso a ogni passo), forza su una
/// gamba (la corsa si fa su una gamba sola), catena dietro, anche, tenute per
/// i tendini, salti per l'elasticita', busto.
///
/// La ricerca dice che mescolare forza e salti rende di piu' di un metodo
/// solo, e che servono almeno dieci settimane: per questo la forza sta nel
/// piano tutte le settimane, e cambia con le fasi.

/// Le sette famiglie della libreria.
enum Famiglia { piedi, unaGamba, catena, anche, tenute, salti, busto }

extension FamigliaInfo on Famiglia {
  String get nome {
    switch (this) {
      case Famiglia.piedi:
        return tr('Piedi e polpacci');
      case Famiglia.unaGamba:
        return tr('Su una gamba');
      case Famiglia.catena:
        return tr('Catena dietro');
      case Famiglia.anche:
        return tr('Anche e fianchi');
      case Famiglia.tenute:
        return tr('Tenute');
      case Famiglia.salti:
        return tr('Salti');
      case Famiglia.busto:
        return tr('Busto');
    }
  }

  String get perche {
    switch (this) {
      case Famiglia.piedi:
        return tr('Il soleo regge fino a otto volte il peso a ogni passo.');
      case Famiglia.unaGamba:
        return tr('La corsa si fa su una gamba sola: qui si costruisce la forza vera.');
      case Famiglia.catena:
        return tr('Glutei e femorali spingono il passo.');
      case Famiglia.anche:
        return tr('Il bacino che non cede protegge ginocchia e schiena.');
      case Famiglia.tenute:
        return tr('Fermi in posizione: fanno bene ai tendini.');
      case Famiglia.salti:
        return tr('Dal livello 2, mai il giorno prima di ripetute o lungo.');
      case Famiglia.busto:
        return tr('Il busto fermo non spreca energia.');
    }
  }
}

/// Una posizione del corridore: i punti del corpo per nome.
///
/// Il sistema e' un riquadro 180 x 162 (y da -6 a 156) con il pavimento a
/// y = 150. I punti che una posa non ha (la gamba dietro, il gomito) li
/// ricava il disegno.
class Posa {
  const Posa(this.punti);

  final Map<String, Offset> punti;

  Offset? operator [](String nome) => punti[nome];

  /// La posa a meta' strada fra questa e [altra]: `t` = 0 e' questa, 1 e'
  /// l'altra. I punti che mancano in una delle due restano quelli che ci
  /// sono.
  Posa verso(Posa altra, double t) {
    final Map<String, Offset> out = <String, Offset>{};
    for (final String k in <String>{...punti.keys, ...altra.punti.keys}) {
      final Offset? a = punti[k];
      final Offset? b = altra.punti[k];
      if (a != null && b != null) {
        out[k] = Offset.lerp(a, b, t)!;
      } else {
        out[k] = (a ?? b)!;
      }
    }
    return Posa(out);
  }
}

/// Gli oggetti di casa che servono a un esercizio: si disegnano fermi.
class Oggetto {
  const Oggetto.sedia(this.x, this.y)
      : tipo = 'sedia',
        larghezza = 34,
        altezza = 0;

  const Oggetto.gradino(this.x, this.larghezza, this.altezza)
      : tipo = 'gradino',
        y = 0;

  const Oggetto.muro(this.x)
      : tipo = 'muro',
        y = 0,
        larghezza = 12,
        altezza = 130;

  const Oggetto.tappetino()
      : tipo = 'tappetino',
        x = 16,
        y = 148,
        larghezza = 148,
        altezza = 5;

  final String tipo;
  final double x;
  final double y;
  final double larghezza;
  final double altezza;
}

/// Un esercizio della libreria.
class Esercizio {
  const Esercizio({
    required this.id,
    required String nome,
    required this.famiglia,
    required String cosa,
    required String come,
    required this.livello,
    required this.serie,
    required this.quanti,
    required this.aTempo,
    required this.perLato,
    required this.statico,
    this.ritmo = 2.8,
    required this.verso,
    required this.lavoro,
    required this.oggetti,
    required this.a,
    required this.b,
  })  : _nome = nome,
        _cosa = cosa,
        _come = come;

  final String id;
  final String _nome;
  final String _cosa;
  final String _come;
  final Famiglia famiglia;

  /// Il testo inglese, cercato per id (vedi [eserciziInglesi]).
  (String, String, String)? get _inglese =>
      Lingua.inglese ? eserciziInglesi[id] : null;

  /// Il nome, nella lingua dell'app.
  String get nome => _inglese?.$1 ?? _nome;

  /// A cosa serve, in una riga.
  String get cosa => _inglese?.$2 ?? _cosa;

  /// Come si fa, in due righe.
  String get come => _inglese?.$3 ?? _come;

  /// 1 = da subito, 2 = su una gamba o salti piccoli, 3 = avanzato.
  final int livello;

  final int serie;

  /// Ripetizioni, oppure secondi se [aTempo].
  final int quanti;
  final bool aTempo;

  /// Le ripetizioni sono per gamba (o per lato): si fanno due volte.
  final bool perLato;

  /// Tenuta: il corridore resta fermo in posizione.
  final bool statico;

  /// Secondi per ripetizione nella seduta guidata (i salti vanno veloci).
  final double ritmo;

  /// 1 = la testa guarda a destra, -1 a sinistra.
  final int verso;

  /// I tratti del corpo che lavorano: hanno l'alone viola.
  final List<(String, String)> lavoro;

  final List<Oggetto> oggetti;

  /// Partenza e arrivo del movimento.
  final Posa a;
  final Posa b;

  /// "3 × 12", "3 × 40 s", "3 × 8 per gamba".
  String get dose {
    final String base = '$serie × $quanti${aTempo ? ' s' : ''}';
    if (!perLato) return base;
    return famiglia == Famiglia.anche || famiglia == Famiglia.busto
        ? tr('{dose} per lato', <String, Object?>{'dose': base})
        : tr('{dose} per gamba', <String, Object?>{'dose': base});
  }

  /// Quanto dura una serie, in secondi.
  int get secondiSerie {
    final int una = aTempo ? quanti : (quanti * ritmo).round();
    return perLato ? una * 2 : una;
  }
}

/// I tre tipi di seduta.
enum TipoForza { forza, molla, stabilita }

extension TipoForzaInfo on TipoForza {
  String get nome {
    switch (this) {
      case TipoForza.forza:
        return tr('Forza');
      case TipoForza.molla:
        return tr('Molla');
      case TipoForza.stabilita:
        return tr('Stabilità');
    }
  }

  String get descrizione {
    switch (this) {
      case TipoForza.forza:
        return tr('Gambe e glutei, su una gamba: la forza che regge i chilometri.');
      case TipoForza.molla:
        return tr('Piedi, tendini e salti: la spinta elastica del passo.');
      case TipoForza.stabilita:
        return tr('Anche, fianchi e busto: il corpo che non cede quando sei stanco.');
    }
  }

  String get storageKey => name;

  static TipoForza fromStorage(String? s) {
    for (final TipoForza t in TipoForza.values) {
      if (t.name == s) return t;
    }
    return TipoForza.forza;
  }
}

/// Un esercizio dentro una seduta, con le sue serie e il recupero.
class BloccoForza {
  const BloccoForza({
    required this.esercizio,
    required this.serie,
    required this.recuperoSecondi,
  });

  final Esercizio esercizio;
  final int serie;
  final int recuperoSecondi;

  int get secondiTotali =>
      serie * esercizio.secondiSerie + (serie - 1) * recuperoSecondi;
}

/// Una seduta di forza pronta da fare.
class SedutaForza {
  const SedutaForza({
    required this.tipo,
    required this.livello,
    required this.blocchi,
    this.riscaldamentoSecondi = 180,
    this.cambioSecondi = 45,
    this.corta = false,
  });

  final TipoForza tipo;
  final int livello;
  final List<BloccoForza> blocchi;
  final int riscaldamentoSecondi;

  /// Il recupero fra un esercizio e il successivo.
  final int cambioSecondi;

  /// Versione corta: nello specifico e verso la gara si mantiene, non si
  /// accumula.
  final bool corta;

  String get titolo => tr('Forza per correre · {nome}', <String, Object?>{'nome': tipo.nome});

  int get secondiTotali {
    int s = riscaldamentoSecondi;
    for (final BloccoForza b in blocchi) {
      s += b.secondiTotali;
    }
    s += (blocchi.length - 1).clamp(0, 99) * cambioSecondi;
    return s;
  }

  int get minuti => (secondiTotali / 60).round();
}

/// Una seduta di forza fatta: resta nell'archivio.
class ForzaFatta {
  const ForzaFatta({
    required this.data,
    required this.tipo,
    required this.livello,
    required this.secondi,
    this.fatica,
  });

  final DateTime data;
  final TipoForza tipo;
  final int livello;
  final int secondi;

  /// Da 1 a 10, se l'hai detto alla fine.
  final int? fatica;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'data': data.toIso8601String(),
        'tipo': tipo.storageKey,
        'livello': livello,
        'secondi': secondi,
        if (fatica != null) 'fatica': fatica,
      };

  static ForzaFatta? fromJson(Map<String, dynamic> j) {
    final DateTime? d = DateTime.tryParse(j['data'] as String? ?? '');
    if (d == null) return null;
    return ForzaFatta(
      data: d,
      tipo: TipoForzaInfo.fromStorage(j['tipo'] as String?),
      livello: ((j['livello'] as num?)?.toInt() ?? 1).clamp(1, 3),
      secondi: (j['secondi'] as num?)?.toInt() ?? 0,
      fatica: (j['fatica'] as num?)?.toInt(),
    );
  }
}

/// Un posto per la forza nella settimana del piano.
class SlotForza {
  const SlotForza({
    required this.data,
    required this.tipo,
    required this.livello,
    required this.corta,
    required this.dopoUnaCorsa,
  });

  final DateTime data;
  final TipoForza tipo;
  final int livello;
  final bool corta;

  /// `true` se quel giorno c'e' anche una corsa: la forza va dopo.
  final bool dopoUnaCorsa;
}
