import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppPreferences extends ChangeNotifier {
  AppPreferences._(
    this._prefs,
    this._themeMode,
    this._userId,
    this._favoriteIds,
  );

  static const _themeKey = 'holafood_theme_mode';
  static String _favoritesKeyFor(String userId) => 'holafood_favorites_$userId';

  final SharedPreferences? _prefs;
  ThemeMode _themeMode;
  String? _userId;
  final Set<String> _favoriteIds;

  ThemeMode get themeMode => _themeMode;
  Set<String> get favoriteIds =>
      _userId == null ? const {} : Set.unmodifiable(_favoriteIds);

  bool isFavorite(String id) => _userId != null && _favoriteIds.contains(id);

  static Future<AppPreferences> create({String? initialUserId}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawTheme = prefs.getString(_themeKey);
      final mode = switch (rawTheme) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
      final favs = initialUserId == null
          ? <String>{}
          : (prefs.getStringList(_favoritesKeyFor(initialUserId)) ?? const [])
                .toSet();
      return AppPreferences._(prefs, mode, initialUserId, favs);
    } catch (_) {
      return AppPreferences._(null, ThemeMode.system, initialUserId, <String>{});
    }
  }

  void setUser(String? userId) {
    if (_userId == userId) return;
    _userId = userId;
    _favoriteIds.clear();
    if (userId != null) {
      _favoriteIds.addAll(
        _prefs?.getStringList(_favoritesKeyFor(userId)) ?? const [],
      );
    }
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    final value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await _prefs?.setString(_themeKey, value);
  }

  Future<void> toggleFavorite(String id) async {
    final userId = _userId;
    if (userId == null) return;
    if (_favoriteIds.contains(id)) {
      _favoriteIds.remove(id);
    } else {
      _favoriteIds.add(id);
    }
    notifyListeners();
    await _prefs?.setStringList(
      _favoritesKeyFor(userId),
      _favoriteIds.toList(),
    );
  }
}
