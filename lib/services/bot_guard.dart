import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';

/// Résultat de la résolution d'un challenge anti-bot.
class BotChallenge {
  const BotChallenge(this.cookie);

  /// Valeur à transmettre dans le cookie `__test`.
  final String cookie;
}

/// Contourne le challenge anti-bot « aes.js » imposé par l'hébergeur mutualisé.
class BotGuard {
  BotGuard._();

  /// User-Agent unique et cohérent utilisé pour le challenge et les requêtes API.
  /// Sur InfinityFree/ByetHost, le cookie __test est scellé avec le User-Agent exact.
  static const String userAgent =
      'Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/119.0.0.0 Mobile Safari/537.36';

  static const String _cookieKey = 'bot_guard_cookie';
  static const String _expiryKey = 'bot_guard_expiry';

  /// Le serveur accorde 6 h ; on renouvelle avec une marge de sécurité.
  static const Duration _cookieLifetime = Duration(hours: 6);
  static const Duration _safetyMargin = Duration(minutes: 30);

  static String? _cookie;
  static DateTime? _expiresAt;

  /// Vrai si l'hôte interrogé ne présente aucun challenge (repli local).
  static bool _hostWithoutChallenge = false;

  /// En-têtes à fusionner avec ceux de l'API pour franchir le contrôle anti-bot.
  static Future<Map<String, String>> headers() async {
    if (_isLocalBackend) {
      return const {};
    }

    final cookie = await _ensureCookie();

    return cookie == null ? const {} : {'Cookie': '__test=$cookie'};
  }

  /// Applique et persiste immédiatement un cookie calculé directement depuis une réponse de challenge.
  static Future<void> applySolvedCookie(String cookie) async {
    await _persist(cookie);
  }

  /// Indique si une réponse est la page de challenge (au lieu d'un JSON).
  static bool isChallengeResponse(http.Response response) {
    final contentType = response.headers['content-type'] ?? '';
    final body = response.body;
    return (contentType.contains('text/html') || response.statusCode == 200) &&
        (body.contains('aes.js') || (body.contains('toNumbers') && body.contains('slowAES')));
  }

  /// Le backend local (poste de développement, émulateur) n'est pas protégé.
  static bool get _isLocalBackend {
    final host = Uri.parse(ApiConfig.baseUrl).host;

    return host == 'localhost' || host == '127.0.0.1' || host == '10.0.2.2';
  }

  static Future<String?> _ensureCookie() async {
    if (_hostWithoutChallenge) {
      return null;
    }

    if (_hasValidCookie()) {
      return _cookie;
    }

    await _restore();

    if (_hasValidCookie()) {
      return _cookie;
    }

    return _solve();
  }

  static bool _hasValidCookie() {
    return _cookie != null &&
        _expiresAt != null &&
        DateTime.now().isBefore(_expiresAt!);
  }

  /// Restaure le cookie persisté lors d'un lancement précédent.
  static Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString(_cookieKey);
      final expiry = prefs.getInt(_expiryKey);

      if (stored != null && expiry != null) {
        _cookie = stored;
        _expiresAt = DateTime.fromMillisecondsSinceEpoch(expiry);
      }
    } catch (_) {
      // Stockage indisponible : le cookie sera simplement recalculé.
    }
  }

  static Future<void> _persist(String cookie) async {
    _cookie = cookie;
    _expiresAt = DateTime.now().add(_cookieLifetime - _safetyMargin);

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cookieKey, cookie);
      await prefs.setInt(_expiryKey, _expiresAt!.millisecondsSinceEpoch);
    } catch (_) {
      // Sans persistance, le cookie reste valable pour la session courante.
    }
  }

  /// Récupère une page de challenge et la résout.
  /// Force un renouvellement immédiat du cookie
  static Future<String?> solveFresh() async {
    _hostWithoutChallenge = false;
    _cookie = null;
    _expiresAt = null;
    return _solve();
  }

  static Future<String?> _solve() async {
    try {
      final response = await http
          .get(
            Uri.parse(ApiConfig.hostRoot),
            headers: const {
              'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
              'User-Agent': userAgent,
            },
          )
          .timeout(const Duration(seconds: 30));

      final challenge = solveChallenge(response.body);

      if (challenge == null) {
        // Hôte sans protection : inutile de sonder à chaque requête.
        _hostWithoutChallenge = true;
        return null;
      }

      await _persist(challenge.cookie);

      return challenge.cookie;
    } catch (_) {
      return null;
    }
  }

  /// Extrait le triplet du challenge puis renvoie le cookie `__test` attendu.
  static BotChallenge? solveChallenge(String page) {
    if (!page.contains('aes.js') && !page.contains('slowAES')) {
      return null;
    }

    final matches =
        RegExp(r'toNumbers\("([0-9a-f]+)"\)').allMatches(page).toList();

    if (matches.length < 3) {
      return null;
    }

    final key = _fromHex(matches[0].group(1)!);
    final iv = _fromHex(matches[1].group(1)!);
    final cipher = _fromHex(matches[2].group(1)!);

    return BotChallenge(_toHex(_aesCbcDecrypt(cipher, key, iv)));
  }

  // ─── AES-128-CBC (déchiffrement sans remplissage) ──────────────────────────

  static List<int> _aesCbcDecrypt(
    List<int> cipher,
    List<int> key,
    List<int> iv,
  ) {
    final roundKeys = _expandKey(key);
    final output = <int>[];
    var previous = iv;

    for (var offset = 0; offset + 16 <= cipher.length; offset += 16) {
      final block = cipher.sublist(offset, offset + 16);
      final plain = _decryptBlock(block, roundKeys);

      for (var i = 0; i < 16; i++) {
        output.add(plain[i] ^ previous[i]);
      }

      previous = block;
    }

    return output;
  }

  static List<int> _decryptBlock(List<int> input, List<int> roundKeys) {
    final state = List<int>.from(input);

    _addRoundKey(state, roundKeys, 10);

    for (var round = 9; round >= 1; round--) {
      _invShiftRows(state);
      _invSubBytes(state);
      _addRoundKey(state, roundKeys, round);
      _invMixColumns(state);
    }

    _invShiftRows(state);
    _invSubBytes(state);
    _addRoundKey(state, roundKeys, 0);

    return state;
  }

  /// Expansion de clé AES-128 : 11 clés de tour de 16 octets.
  static List<int> _expandKey(List<int> key) {
    final words = <List<int>>[
      for (var i = 0; i < 4; i++) key.sublist(i * 4, i * 4 + 4),
    ];

    for (var i = 4; i < 44; i++) {
      var temp = List<int>.from(words[i - 1]);

      if (i % 4 == 0) {
        temp = [temp[1], temp[2], temp[3], temp[0]];

        for (var j = 0; j < 4; j++) {
          temp[j] = _sbox[temp[j]];
        }

        temp[0] ^= _rcon[i ~/ 4 - 1];
      }

      final previous = words[i - 4];
      words.add([for (var j = 0; j < 4; j++) previous[j] ^ temp[j]]);
    }

    return [for (final word in words) ...word];
  }

  static void _addRoundKey(List<int> state, List<int> roundKeys, int round) {
    for (var i = 0; i < 16; i++) {
      state[i] ^= roundKeys[round * 16 + i];
    }
  }

  static void _invSubBytes(List<int> state) {
    for (var i = 0; i < 16; i++) {
      state[i] = _invSbox[state[i]];
    }
  }

  /// L'état est stocké en ordre colonne-major : `state[ligne + 4 * colonne]`.
  static void _invShiftRows(List<int> state) {
    for (var row = 1; row < 4; row++) {
      final values = [
        state[row],
        state[row + 4],
        state[row + 8],
        state[row + 12],
      ];

      for (var column = 0; column < 4; column++) {
        state[row + 4 * ((column + row) % 4)] = values[column];
      }
    }
  }

  static void _invMixColumns(List<int> state) {
    for (var column = 0; column < 4; column++) {
      final a0 = state[4 * column];
      final a1 = state[4 * column + 1];
      final a2 = state[4 * column + 2];
      final a3 = state[4 * column + 3];

      state[4 * column] =
          _gmul(a0, 14) ^ _gmul(a1, 11) ^ _gmul(a2, 13) ^ _gmul(a3, 9);
      state[4 * column + 1] =
          _gmul(a0, 9) ^ _gmul(a1, 14) ^ _gmul(a2, 11) ^ _gmul(a3, 13);
      state[4 * column + 2] =
          _gmul(a0, 13) ^ _gmul(a1, 9) ^ _gmul(a2, 14) ^ _gmul(a3, 11);
      state[4 * column + 3] =
          _gmul(a0, 11) ^ _gmul(a1, 13) ^ _gmul(a2, 9) ^ _gmul(a3, 14);
    }
  }

  /// Multiplication dans le corps de Galois GF(2^8), polynôme 0x11b.
  static int _gmul(int a, int b) {
    var result = 0;
    var left = a & 0xff;
    var right = b & 0xff;

    for (var i = 0; i < 8; i++) {
      if ((right & 1) != 0) {
        result ^= left;
      }

      final carry = left & 0x80;
      left = (left << 1) & 0xff;

      if (carry != 0) {
        left ^= 0x1b;
      }

      right >>= 1;
    }

    return result & 0xff;
  }

  static int _inverse(int value) {
    for (var candidate = 1; candidate < 256; candidate++) {
      if (_gmul(value, candidate) == 1) {
        return candidate;
      }
    }

    return 0;
  }

  /// Table S calculée à l'exécution : inverse multiplicatif + transformation affine.
  static List<int> _buildSbox() {
    final sbox = List<int>.filled(256, 0);

    for (var value = 0; value < 256; value++) {
      final inverse = _inverse(value);
      var transformed = inverse;
      var rotated = inverse;

      for (var bit = 0; bit < 4; bit++) {
        rotated = ((rotated << 1) | (rotated >> 7)) & 0xff;
        transformed ^= rotated;
      }

      sbox[value] = (transformed ^ 0x63) & 0xff;
    }

    return sbox;
  }

  static List<int> _buildInvSbox(List<int> sbox) {
    final inverse = List<int>.filled(256, 0);

    for (var value = 0; value < 256; value++) {
      inverse[sbox[value]] = value;
    }

    return inverse;
  }

  static final List<int> _sbox = _buildSbox();
  static final List<int> _invSbox = _buildInvSbox(_sbox);

  static const List<int> _rcon = [
    0x01, 0x02, 0x04, 0x08, 0x10, 0x20, 0x40, 0x80, 0x1b, 0x36,
  ];

  // ─── Utilitaires hexadécimaux ─────────────────────────────────────────────

  static List<int> _fromHex(String hex) {
    return [
      for (var i = 0; i + 1 < hex.length; i += 2)
        int.parse(hex.substring(i, i + 2), radix: 16),
    ];
  }

  static String _toHex(List<int> bytes) {
    return bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  }
}
