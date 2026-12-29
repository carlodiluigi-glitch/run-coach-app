import 'package:flutter_test/flutter_test.dart';
import 'package:run_coach_app/l10n/lingua.dart';
import 'package:run_coach_app/services/records_service.dart';
import 'package:run_coach_app/utils/formatters.dart';

/// Lo Storico in due lingue: i nomi salvati delle corse, i mesi, le date
/// e le etichette delle distanze seguono la lingua di adesso.
void main() {
  tearDown(() => Lingua.imposta(inglese: false));

  test('il nome salvato di una corsa segue la lingua di adesso', () {
    Lingua.imposta(inglese: true);
    expect(Lingua.nomeSalvato('Corsa libera'), 'Free run');
    expect(Lingua.nomeSalvato('Un nome inventato'), 'Un nome inventato');
    Lingua.imposta(inglese: false);
    expect(Lingua.nomeSalvato('Free run'), 'Corsa libera');
    expect(Lingua.nomeSalvato('Corsa libera'), 'Corsa libera');
  });

  test('mesi e date in inglese', () {
    expect(nomeMese(8), 'agosto');
    expect(nomeMeseCorto(8), 'ago');
    expect(formatDateLong(DateTime(2026, 8, 28)), 'venerdi 28 agosto 2026');
    Lingua.imposta(inglese: true);
    expect(nomeMese(8), 'August');
    expect(nomeMeseCorto(5), 'May');
    expect(formatDateLong(DateTime(2026, 8, 28)), 'Friday, August 28, 2026');
    expect(
      formatRelativeDay(DateTime(2026, 8, 25), now: DateTime(2026, 8, 28)),
      '3 days ago',
    );
  });

  test('mezza e maratona cambiano nome, i chilometri no', () {
    final RecordDistance mezza =
        kRecordDistances.firstWhere((RecordDistance d) => d.key == 'half');
    final RecordDistance cinque =
        kRecordDistances.firstWhere((RecordDistance d) => d.key == '5k');
    expect(mezza.label, 'Mezza maratona');
    Lingua.imposta(inglese: true);
    expect(mezza.label, 'Half marathon');
    expect(cinque.label, '5 km');
  });
}
