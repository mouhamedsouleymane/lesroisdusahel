import 'package:flutter_test/flutter_test.dart';
import 'package:lesroisdusahel/services/bot_guard.dart';

String challengePage(String key, String iv, String cipher) {
  return '<html><body><script type="text/javascript" src="/aes.js" ></script>'
      '<script>var a=toNumbers("$key"),b=toNumbers("$iv"),'
      'c=toNumbers("$cipher");'
      'document.cookie="__test="+toHex(slowAES.decrypt(c,2,a,b));</script>'
      '</body></html>';
}

void main() {
  group('BotGuard.solveChallenge', () {
    test('résout le vecteur réel du serveur byethost24 / InfinityFree', () {
      final challenge = BotGuard.solveChallenge(challengePage(
        'f655ba9d09a112d4968c63579db590b4',
        '98344c2eee86c3994890592585b49f80',
        '59f10c7dc942c917ec1dbb2983981575',
      ));

      expect(challenge, isNotNull);
      expect(challenge!.cookie, '9579926df48dc201c3f02234be925761');
    });

    test('respecte le vecteur de référence AES-128 (FIPS-197 C.1)', () {
      final challenge = BotGuard.solveChallenge(challengePage(
        '000102030405060708090a0b0c0d0e0f',
        '00000000000000000000000000000000',
        '69c4e0d86a7b0430d8cdb78070b4c55a',
      ));

      expect(challenge, isNotNull);
      expect(challenge!.cookie, '00112233445566778899aabbccddeeff');
    });

    test('ignore une réponse dépourvue de challenge', () {
      expect(BotGuard.solveChallenge('{"data":[]}'), isNull);
      expect(BotGuard.solveChallenge('<html>Bonjour</html>'), isNull);
    });

    test('ignore un challenge incomplet', () {
      expect(
        BotGuard.solveChallenge(
          '<html><script src="/aes.js"></script>'
          'var a=toNumbers("f655ba9d09a112d4968c63579db590b4");</html>',
        ),
        isNull,
      );
    });
  });
}
