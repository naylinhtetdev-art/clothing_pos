import 'package:shared_preferences/shared_preferences.dart';

class AccountStatusService {
  static const String _accountCreatedKey = 'account_created';

  // Account ရှိ/မရှိ စစ်မယ်
  Future<bool> hasAccount() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_accountCreatedKey) ?? false;
  }

  // Account Create လုပ်ပြီးရင် သိမ်းမယ်
  Future<void> setAccountCreated() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_accountCreatedKey, true);
  }
}
