import 'package:flutter_test/flutter_test.dart';
import 'package:run_coach_app/screens/primo_avvio_screen.dart';

void main() {
  group('il tempo scritto a mano nel primo avvio', () {
    test('minuti e secondi', () {
      expect(leggiTempoGara('47:10'), 47 * 60 + 10);
      expect(leggiTempoGara(' 22.41 '), 22 * 60 + 41);
    });

    test('ore, minuti e secondi', () {
      expect(leggiTempoGara('1:46:20'), 3600 + 46 * 60 + 20);
    });

    test('quello che non si legge resta vuoto', () {
      expect(leggiTempoGara(''), isNull);
      expect(leggiTempoGara('47'), isNull);
      expect(leggiTempoGara('47:75'), isNull);
      expect(leggiTempoGara('1:75:00'), isNull);
      expect(leggiTempoGara('ab:cd'), isNull);
      expect(leggiTempoGara('0:00'), isNull);
    });
  });
}
