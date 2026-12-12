import 'package:flutter/material.dart';
import '../services/expense_store.dart';
import '../services/firebase_sync_service.dart';
import '../theme/app_theme.dart';

class AuthScreen extends StatefulWidget {
  final ExpenseStore store;
  final FirebaseSyncService sync;
  final VoidCallback onAuthenticated;
  final VoidCallback onContinueOffline;

  const AuthScreen({
    super.key,
    required this.store,
    required this.sync,
    required this.onAuthenticated,
    required this.onContinueOffline,
  });

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isRegister = false;
  bool _createNewHouse = true;
  bool _loading = false;
  String? _error;

  final _nameCtrl = TextEditingController(text: 'แอ้');
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _houseIdCtrl = TextEditingController(text: 'baan-maeow-uan');
  final _houseNameCtrl = TextEditingController(text: 'บ้านแมวอ้วน');

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _houseIdCtrl.dispose();
    _houseNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final email = _emailCtrl.text.trim();
      final pass = _passwordCtrl.text;
      final houseId = _houseIdCtrl.text.trim().toLowerCase();

      if (email.isEmpty || pass.length < 6 || houseId.isEmpty) {
        throw Exception('กรุณากรอกอีเมล รหัสผ่าน (อย่างน้อย 6 ตัว) และรหัสบ้าน');
      }

      final cred = _isRegister
          ? await widget.sync.signUp(email: email, password: pass)
          : await widget.sync.signIn(email: email, password: pass);

      final uid = cred.user?.uid;
      if (uid == null) throw Exception('ไม่สามารถยืนยันตัวตนได้');

      await widget.store.attachFirebase(
        sync: widget.sync,
        householdId: houseId,
        householdName: _houseNameCtrl.text.trim().isEmpty
            ? 'บ้านแมวอ้วน'
            : _houseNameCtrl.text.trim(),
        uid: uid,
        userName: _nameCtrl.text.trim().isEmpty ? 'สมาชิก' : _nameCtrl.text.trim(),
        email: email,
        createIfMissing: _createNewHouse,
      );

      if (mounted) widget.onAuthenticated();
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Image.asset(
                          'assets/images/logo.png',
                          width: 84,
                          height: 84,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'บ้านแมวอ้วน',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Text(
                      'เข้าสู่ระบบเพื่อซิงค์ข้อมูลระหว่าง Android & Mac',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 18),
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: false, label: Text('เข้าสู่ระบบ')),
                        ButtonSegment(value: true, label: Text('สมัครสมาชิกใหม่')),
                      ],
                      selected: {_isRegister},
                      onSelectionChanged: (v) =>
                          setState(() => _isRegister = v.first),
                    ),
                    const SizedBox(height: 14),
                    if (_isRegister) ...[
                      TextField(
                        controller: _nameCtrl,
                        decoration:
                            const InputDecoration(labelText: 'ชื่อเรียก (เช่น แอ้ / แน๊ท)'),
                      ),
                      const SizedBox(height: 10),
                    ],
                    TextField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(labelText: 'อีเมล'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _passwordCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                          labelText: 'รหัสผ่าน (6 ตัวอักษรขึ้นไป)'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _houseIdCtrl,
                      decoration: const InputDecoration(
                        labelText: 'รหัสกลุ่มบ้าน (ใช้รหัสเดียวกันทั้ง 2 เครื่อง)',
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'สร้างบ้านใหม่ถ้ายังไม่มีรหัสนี้',
                        style: TextStyle(fontSize: 13),
                      ),
                      value: _createNewHouse,
                      onChanged: (v) => setState(() => _createNewHouse = v),
                    ),
                    if (_createNewHouse) ...[
                      TextField(
                        controller: _houseNameCtrl,
                        decoration:
                            const InputDecoration(labelText: 'ชื่อบ้าน'),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (_error != null) ...[
                      Text(
                        _error!,
                        style: const TextStyle(
                          color: AppTheme.expenseRed,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    FilledButton(
                      onPressed: _loading ? null : _submit,
                      child: _loading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(_isRegister ? 'สมัครและเข้าใช้งาน' : 'เข้าสู่ระบบ'),
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: _loading ? null : widget.onContinueOffline,
                      child: const Text('ทดลองใช้งานแบบออฟไลน์ (ไม่ซิงค์)'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
