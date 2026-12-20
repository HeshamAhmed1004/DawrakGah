import 'package:dawrak_gah/features/customer/presentation/customer_waiting_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../queue/data/queue_repository.dart';
import '../../queue/domain/place.dart';
import '../../queue/domain/ticket.dart';

class CustomerJoinScreen extends StatefulWidget {
  const CustomerJoinScreen({super.key, required this.code});

  final String code;

  @override
  State<CustomerJoinScreen> createState() => _CustomerJoinScreenState();
}

class _CustomerJoinScreenState extends State<CustomerJoinScreen> {
  final _repository = QueueRepository();
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();

  Place? _place;
  Ticket? _ticket;
  bool _loading = true;
  bool _joining = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final place = await _repository.findPlaceByCode(widget.code);
      if (!mounted) return;
      if (place == null) {
        setState(() {
          _loading = false;
          _error = 'الكود ده مش موجود. اتأكد إنك مسحت QR الصح.';
        });
        return;
      }

      // If the customer already joined from this browser, show his
      // ticket instead of creating a new one on every page refresh.
      final prefs = await SharedPreferences.getInstance();
      Ticket? savedTicket;
      if (prefs.getString('customerCode') == widget.code.toUpperCase()) {
        final number = prefs.getInt('customerTicketNumber');
        final ticketId = prefs.getString('customerTicketId');
        final name = prefs.getString('customerName') ?? '';
        if (number != null && ticketId != null) {
          savedTicket = Ticket(
            id: ticketId,
            placeId: place.id,
            number: number,
            customerName: name,
            status: 'waiting',
          );
        }
      }

      if (!mounted) return;
      setState(() {
        _place = place;
        _ticket = savedTicket;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'حصلت مشكلة في التحميل. اتأكد من النت وحاول تاني.';
      });
    }
  }

  Future<void> _join() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _joining = true;
      _error = null;
    });
    try {
      final result = await _repository.joinQueue(
        code: widget.code,
        customerName: _nameController.text,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('customerCode', widget.code.toUpperCase());
      await prefs.setString('customerTicketId', result.ticket.id);
      await prefs.setInt('customerTicketNumber', result.ticket.number);
      await prefs.setString('customerName', result.ticket.customerName);
      if (!mounted) return;
      setState(() {
        _place = result.place;
        _ticket = result.ticket;
      });
    } on QueueException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'حصلت مشكلة. اتأكد من النت وحاول تاني.');
      }
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  /// مسح التذكرة القديمة من المتصفح والرجوع لنموذج الاسم.
  Future<void> _clearSavedTicket() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('customerCode');
    await prefs.remove('customerTicketId');
    await prefs.remove('customerTicketNumber');
    await prefs.remove('customerName');
    if (!mounted) return;
    setState(() {
      _ticket = null;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 24),
              const Text(
                'دورك جه',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 24),
              if (_loading)
                const Center(child: CircularProgressIndicator())
              else if (_ticket != null && _place != null)
                CustomerWaitingScreen(
                  place: _place!,
                  ticket: _ticket!,
                  onRejoin: _clearSavedTicket,
                )
              else
                _buildJoinCard(scheme),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildJoinCard(ColorScheme scheme) {
    final place = _place;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                place == null
                    ? 'الانضمام للطابور'
                    : 'أهلا بيك في ${place.name}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'اكتب اسمك وخد رقمك في الطابور، من غير تحميل أي تطبيق.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, height: 1.5),
              ),
              const SizedBox(height: 20),
              if (place != null && !place.isOpen) ...[
                const Text(
                  'الطابور مقفول دلوقتي. اسأل صاحب المكان إمتى هيفتح.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16),
                ),
              ] else if (place != null) ...[
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'اسمك',
                    hintText: 'مثال: أحمد',
                    prefixIcon: Icon(Icons.person_outline),
                    border: OutlineInputBorder(),
                  ),
                  validator:
                      (value) =>
                          (value == null || value.trim().isEmpty)
                              ? 'اكتب اسمك'
                              : null,
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: TextStyle(color: scheme.error)),
                ],
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _joining ? null : _join,
                  child: Text(_joining ? 'جاري الانضمام...' : 'خد رقمي'),
                ),
              ] else ...[
                if (_error != null)
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.error, fontSize: 16),
                  ),
                const SizedBox(height: 16),
                FilledButton(onPressed: _load, child: const Text('حاول تاني')),
              ],
            ],
          ),
        ),
      ),
    ).animate().fadeIn(duration: 400.ms).slideY(begin: 0.08);
  }
}
