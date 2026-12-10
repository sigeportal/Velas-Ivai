import 'package:pdv_portal/Interfaces/Local_Storage.Interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocalStorageService implements ILocalStorage {
  @override
  Future delete(String key) async {
    var shared = await SharedPreferences.getInstance();
    await shared.remove(key);
  }

  @override
  Future get(String key) async {
    var shared = await SharedPreferences.getInstance();
    return shared.get(key);
  }

  @override
  Future put(String key, value) async {
    var shared = await SharedPreferences.getInstance();
    if (value is bool) {
      await shared.setBool(key, value);
      return;
    }
    if (value is String) {
      await shared.setString(key, value);
      return;
    }
    if (value is double) {
      await shared.setDouble(key, value);
      return;
    }
    if (value is int) {
      await shared.setInt(key, value);
      return;
    }

    if (value == null) {
      await shared.remove(key);
    }
  }
}
