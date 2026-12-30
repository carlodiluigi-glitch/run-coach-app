import 'package:flutter_test/flutter_test.dart';
import 'package:run_coach_app/data/esercizi_forza.dart';
import 'package:run_coach_app/l10n/en_esercizi.dart';
import 'package:run_coach_app/l10n/lingua.dart';
import 'package:run_coach_app/models/forza.dart';

/// Gli esercizi della Forza in due lingue: ogni esercizio ha il suo
/// inglese, e nome, "a cosa serve" e "come si fa" seguono la lingua.
void main() {
  tearDown(() => Lingua.imposta(inglese: false));

  test('ogni esercizio ha nome, scopo e spiegazione in inglese', () {
    for (final Esercizio e in eserciziForza) {
      final (String, String, String)? en = eserciziInglesi[e.id];
      expect(en, isNotNull, reason: 'manca l\'inglese di ${e.id}');
      expect(en!.$1, isNotEmpty, reason: e.id);
      expect(en.$2, isNotEmpty, reason: e.id);
      expect(en.$3, isNotEmpty, reason: e.id);
    }
  });

  test('il testo segue la lingua dell\'app', () {
    final Esercizio ponte =
        eserciziForza.firstWhere((Esercizio e) => e.id == 'ponte');
    expect(ponte.nome, 'Ponte glutei');
    Lingua.imposta(inglese: true);
    expect(ponte.nome, 'Glute bridge');
    expect(ponte.come, startsWith('Lying on your back'));
    expect(TipoForza.molla.nome, 'Spring');
  });
}
