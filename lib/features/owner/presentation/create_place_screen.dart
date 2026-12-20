import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../queue/data/place_repository.dart';
import '../../queue/domain/place.dart';

class CreatePlaceScreen extends StatefulWidget {
  const CreatePlaceScreen({super.key, required this.onCreated});

  final ValueChanged<Place> onCreated;

  @override
  State<CreatePlaceScreen> createState() => _CreatePlaceScreenState();
}

class _CreatePlaceScreenState extends State<CreatePlaceScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  String _type = 'barber';
  int _avgMinutes = 15;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final place = await PlaceRepository().createPlace(
        name: _nameController.text,
        type: _type,
        avgMinutes: _avgMinutes,
      );
      widget.onCreated(place);
    } catch (e) {
      debugPrint('CREATE PLACE ERROR: $e');
      if (mounted) {
        setState(() => _error = 'حصلت مشكلة في الحفظ. اتأكد من النت وحاول تاني.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 24),
                Center(
                  child: CircleAvatar(
                    radius: 36,
                    backgroundColor: scheme.primaryContainer,
                    child: Icon(Icons.storefront,
                        size: 36, color: scheme.primary),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'دورك جه',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'أنشئ مكانك مرة واحدة، وخد كود وQR يخلي عملاءك ينضموا للطابور من موبايلهم من غير تحميل تطبيق.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, height: 1.5),
                ),
                const SizedBox(height: 28),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: _nameController,
                          decoration: const InputDecoration(
                            labelText: 'اسم المكان',
                            hintText: 'مثال: صالون النور',
                            prefixIcon: Icon(Icons.badge_outlined),
                            border: OutlineInputBorder(),
                          ),
                          validator: (value) =>
                              (value == null || value.trim().isEmpty)
                                  ? 'اكتب اسم المكان'
                                  : null,
                        ),
                        const SizedBox(height: 16),
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(
                              value: 'barber',
                              label: Text('حلاق'),
                              icon: Icon(Icons.content_cut),
                            ),
                            ButtonSegment(
                              value: 'clinic',
                              label: Text('عيادة'),
                              icon: Icon(Icons.medical_services_outlined),
                            ),
                          ],
                          selected: {_type},
                          onSelectionChanged: (selection) =>
                              setState(() => _type = selection.first),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            const Expanded(
                                child: Text('متوسط مدة العميل بالدقائق')),
                            IconButton(
                              onPressed: _avgMinutes > 5
                                  ? () => setState(() => _avgMinutes -= 5)
                                  : null,
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                            Text('$_avgMinutes',
                                style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold)),
                            IconButton(
                              onPressed: () =>
                                  setState(() => _avgMinutes += 5),
                              icon: const Icon(Icons.add_circle_outline),
                            ),
                          ],
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 12),
                          Text(_error!,
                              style: TextStyle(color: scheme.error)),
                        ],
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: _saving ? null : _save,
                          child: Text(
                              _saving ? 'جاري الحفظ...' : 'إنشاء المكان'),
                        ),
                      ],
                    ),
                  ),
                ).animate().fadeIn(duration: 400.ms).slideY(begin: 0.08),
              ],
            ),
          ),
        ),
      ),
    );
  }
}