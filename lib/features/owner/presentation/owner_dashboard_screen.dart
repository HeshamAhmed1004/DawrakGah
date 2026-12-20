import 'package:animated_flip_counter/animated_flip_counter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../queue/data/queue_repository.dart';
import '../../queue/domain/place.dart';
import '../../queue/domain/ticket.dart';
import 'place_home_screen.dart';

class OwnerDashboardScreen extends StatefulWidget {
  const OwnerDashboardScreen({super.key, required this.place});

  final Place place;

  @override
  State<OwnerDashboardScreen> createState() => _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends State<OwnerDashboardScreen> {
  final _repository = QueueRepository();
  bool _calling = false;

  Future<void> _callNext() async {
    setState(() => _calling = true);
    try {
      await _repository.callNext(widget.place.id);
    } on QueueException catch (e) {
      _showMessage(e.message);
    } catch (_) {
      _showMessage('حصلت مشكلة. اتأكد من النت وحاول تاني.');
    } finally {
      if (mounted) setState(() => _calling = false);
    }
  }

  Future<void> _setOpen(bool isOpen) async {
    try {
      await _repository.setQueueOpen(widget.place.id, isOpen);
    } catch (_) {
      _showMessage('حصلت مشكلة. اتأكد من النت وحاول تاني.');
    }
  }
  Future<void> _cancelWaiting(Ticket ticket) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إلغاء منتظر'),
        content: Text(
          'تلغي رقم ${ticket.number} (${ticket.customerName}) من الطابور؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('لا'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('أيوه، إلغاء'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await _repository.cancelTicket(widget.place.id, ticket.id);
    } on QueueException catch (e) {
      _showMessage(e.message);
    } catch (_) {
      _showMessage('حصلت مشكلة. اتأكد من النت وحاول تاني.');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Place?>(
      stream: _repository.watchPlace(widget.place.id),
      initialData: widget.place,
      builder: (context, placeSnapshot) {
        final place = placeSnapshot.data ?? widget.place;
        return Scaffold(
          appBar: AppBar(title: Text(place.name)),
          body: SafeArea(
            child: StreamBuilder<List<Ticket>>(
              stream: _repository.watchTickets(place.id),
              builder: (context, ticketsSnapshot) {
                if (ticketsSnapshot.connectionState ==
                        ConnectionState.waiting &&
                    !ticketsSnapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (ticketsSnapshot.hasError) {
                  return const Center(
                    child: Text('حصلت مشكلة في تحميل الطابور.'),
                  );
                }

                final tickets = ticketsSnapshot.data ?? const <Ticket>[];
                final currentList = tickets
                    .where((ticket) => ticket.status == 'current')
                    .toList();
                final current =
                    currentList.isEmpty ? null : currentList.first;
                final waiting = tickets
                    .where((ticket) => ticket.status == 'waiting')
                    .toList();

                return SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildCurrentCard(current),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _calling ||
                                (current == null && waiting.isEmpty)
                            ? null
                            : _callNext,
                        child: Text(
                          _calling
                              ? 'جاري النداء...'
                              : current == null
                                  ? 'نادي أول عميل'
                                  : waiting.isEmpty
                                      ? 'إنهاء العميل الحالي'
                                      : 'التالي',
                        ),
                      ),
                      const SizedBox(height: 16),
                      Card(
                        child: SwitchListTile(
                          title: Text(
                            place.isOpen ? 'الطابور مفتوح' : 'الطابور مقفول',
                          ),
                          subtitle: Text(
                            place.isOpen
                                ? 'العملاء يقدروا ينضموا من QR'
                                : 'مفيش انضمامات جديدة، واللي في الطابور يكمل',
                          ),
                          value: place.isOpen,
                          onChanged: _setOpen,
                        ),
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => PlaceHomeScreen(place: place),
                          ),
                        ),
                        icon: const Icon(Icons.qr_code_2),
                        label: Text('عرض QR وكود المكان: ${place.code}'),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'المنتظرين (${waiting.length})',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (waiting.isEmpty)
                        const Card(
                          child: Padding(
                            padding: EdgeInsets.all(20),
                            child: Text(
                              'مفيش حد منتظر دلوقتي. أول ما عميل ينضم من QR هيظهر هنا لحظيا.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 16, height: 1.5),
                            ),
                          ),
                        )
                      else
                        for (final ticket in waiting)
                          Card(
                            child: ListTile(
                              leading: CircleAvatar(
                                child: Text('${ticket.number}'),
                              ),
                              title: Text(ticket.customerName),
                              subtitle: const Text('منتظر'),
                              trailing: IconButton(
                                icon: const Icon(Icons.close),
                                tooltip: 'إلغاء من الطابور',
                                onPressed: () => _cancelWaiting(ticket),
                              ),
                            ),
                          ).animate().fadeIn(duration: 300.ms),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildCurrentCard(Ticket? current) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Text('العميل الحالي', style: TextStyle(fontSize: 18)),
            const SizedBox(height: 8),
            AnimatedFlipCounter(
              value: current?.number ?? 0,
              textStyle: TextStyle(
                fontSize: 80,
                fontWeight: FontWeight.bold,
                color: scheme.primary,
                height: 1,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              current == null
                  ? 'لسه ما ناديتش حد'
                  : current.customerName,
              style: const TextStyle(fontSize: 20),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 400.ms).scale(
          begin: const Offset(0.96, 0.96),
          curve: Curves.easeOut,
        );
  }
}