import 'package:animated_flip_counter/animated_flip_counter.dart';
import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../queue/data/queue_repository.dart';
import '../../queue/domain/place.dart';
import '../../queue/domain/ticket.dart';

class CustomerWaitingScreen extends StatefulWidget {
  const CustomerWaitingScreen({
    super.key,
    required this.place,
    required this.ticket,
    required this.onRejoin,
  });

  final Place place;
  final Ticket ticket;

  /// شاشة الانضمام هي اللي تمسح التذكرة المحفوظة وترجع
  /// لنموذج الاسم، لأن الحفظ مسؤوليتها هي من يوم 3.
  final VoidCallback onRejoin;

  @override
  State<CustomerWaitingScreen> createState() =>
      _CustomerWaitingScreenState();
}

class _CustomerWaitingScreenState extends State<CustomerWaitingScreen> {
  final _repository = QueueRepository();
  final _confetti = ConfettiController(
    duration: const Duration(seconds: 2),
  );

  bool _celebrated = false;
  bool _alertedNear = false;
  bool _cancelling = false;
  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  Future<void> _cancel() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إلغاء التذكرة'),
        content: const Text(
          'لو لغيت، هتخسر مكانك في الطابور. متأكد؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('لا، خليك مكاني'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('أيوه، إلغاء'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _cancelling = true);
    try {
      await _repository.cancelTicket(widget.place.id, widget.ticket.id);
      // ما بنغيرش الشاشة بنفسنا: الحالة هتوصل من Firestore
      // لحظيا وتتحول الشاشة لـ«اتلغت» لوحدها.
    } on QueueException catch (e) {
      _showMessage(e.message);
    } catch (_) {
      _showMessage('حصلت مشكلة. اتأكد من النت وحاول تاني.');
    } finally {
      if (mounted) setState(() => _cancelling = false);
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
    final scheme = Theme.of(context).colorScheme;

    return StreamBuilder<Place?>(
      stream: _repository.watchPlace(widget.place.id),
      initialData: widget.place,
      builder: (context, placeSnapshot) {
        final livePlace = placeSnapshot.data ?? widget.place;
        return StreamBuilder<List<Ticket>>(
          stream: _repository.watchTickets(widget.place.id),
          builder: (context, ticketsSnapshot) {
            if (ticketsSnapshot.connectionState ==
                    ConnectionState.waiting &&
                !ticketsSnapshot.hasData) {
              return const Card(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(
                    child: CircularProgressIndicator(),
                  ),
                ),
              );
            }
            if (ticketsSnapshot.hasError) {
              return const Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'حصلت مشكلة في تحديث الطابور. اتأكد من النت، وسيب الصفحة مفتوحة، هتحاول توصل تاني لوحدها.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, height: 1.5),
                  ),
                ),
              );
            }

            final tickets =
                ticketsSnapshot.data ?? const <Ticket>[];

            Ticket? myTicket;
            for (final item in tickets) {
              if (item.id == widget.ticket.id) {
                myTicket = item;
                break;
              }
            }
            final mine = myTicket ?? widget.ticket;

            final ahead = tickets.where((item) {
              if (item.id == mine.id) return false;
              if (item.status == 'current') return true;
              return item.status == 'waiting' &&
                  item.number < mine.number;
            }).length;

            final avgMinutes = livePlace.avgMinutes > 0
                ? livePlace.avgMinutes
                : 15;
            final estimatedMinutes = ahead * avgMinutes;

            // الاحتفال مرة واحدة عند التحول لـcurrent،
            // مش مع كل إعادة بناء للشاشة.
            if (mine.status == 'current' && !_celebrated) {
              _celebrated = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  _confetti.play();
                  HapticFeedback.vibrate();
                }
              });
            }
            
            // اهتزاز مرة واحدة لما الدور يقرب، مش مع كل تحديث.
            if (mine.status == 'waiting' &&
                ahead <= 2 &&
                !_alertedNear) {
              _alertedNear = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                HapticFeedback.heavyImpact();
              });
            }

            return Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topCenter,
              children: [
                _buildCard(
                  scheme: scheme,
                  place: livePlace,
                  mine: mine,
                  ahead: ahead,
                  estimatedMinutes: estimatedMinutes,
                ),
                ConfettiWidget(
                  confettiController: _confetti,
                  blastDirectionality:
                      BlastDirectionality.explosive,
                  shouldLoop: false,
                  numberOfParticles: 24,
                  gravity: 0.25,
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildCard({
    required ColorScheme scheme,
    required Place place,
    required Ticket mine,
    required int ahead,
    required int estimatedMinutes,
  }) {
    final isCurrent = mine.status == 'current';
    final isDone = mine.status == 'done';
    final isCancelled = mine.status == 'cancelled';
    final isWaiting = mine.status == 'waiting';
    final isFinished = isDone || isCancelled;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Text(
              isCurrent
                  ? 'دورك جه يا ${mine.customerName}'
                  : isDone
                      ? 'خلصنا يا ${mine.customerName}، شكرا ليك'
                      : isCancelled
                          ? 'تذكرتك اتلغت يا ${mine.customerName}'
                          : 'رقمك في طابور ${place.name} يا ${mine.customerName}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, height: 1.5),
            ),
            const SizedBox(height: 12),
            Text(
              '${mine.number}',
              style: TextStyle(
                fontSize: 96,
                fontWeight: FontWeight.bold,
                color: scheme.primary,
                height: 1,
              ),
            ),
            const SizedBox(height: 16),
            if (isWaiting && ahead <= 2) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.notifications_active,
                      color: scheme.onPrimaryContainer,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      ahead == 0
                          ? 'أنت التالي، خليك جاهز.'
                          : 'قرب دورك، خليك قريب من المكان.',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ],
                ),
              )
                  .animate(onPlay: (controller) => controller.repeat())
                  .scale(
                    begin: const Offset(1, 1),
                    end: const Offset(1.03, 1.03),
                    duration: 700.ms,
                    curve: Curves.easeInOut,
                  )
                  .then()
                  .scale(
                    begin: const Offset(1.03, 1.03),
                    end: const Offset(1, 1),
                    duration: 700.ms,
                    curve: Curves.easeInOut,
                  ),
              const SizedBox(height: 16),
            ],
            if (isWaiting) ...[
              const Text(
                'قدامك',
                style: TextStyle(fontSize: 16),
              ),
              AnimatedFlipCounter(
                value: ahead,
                textStyle: TextStyle(
                  fontSize: 48,
                  fontWeight: FontWeight.bold,
                  color: scheme.primary,
                  height: 1,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                ahead == 0
                    ? 'أنت التالي، خليك قريب.'
                    : ahead <= 2
                        ? 'قرب دورك، خليك قريب من المكان.'
                        : 'الوقت المتوقع حوالي $estimatedMinutes دقيقة.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, height: 1.5),
              ),
              if (ahead > 0 && ahead <= 2) ...[
                const SizedBox(height: 4),
                Text(
                  'الوقت المتوقع حوالي $estimatedMinutes دقيقة.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16, height: 1.5),
                ),
              ],
              const SizedBox(height: 20),
              OutlinedButton(
                onPressed: _cancelling ? null : _cancel,
                style: OutlinedButton.styleFrom(
                  foregroundColor: scheme.error,
                ),
                child: Text(
                  _cancelling ? 'جاري الإلغاء...' : 'إلغاء تذكرتي',
                ),
              ),
            ] else if (isCurrent) ...[
              const Text(
                'اتفضل، صاحب المكان ناداك.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, height: 1.5),
              ),
            ] else if (isFinished) ...[
              FilledButton(
                onPressed: widget.onRejoin,
                child: const Text('انضم من جديد'),
              ),
            ],
            if (!place.isOpen && (isWaiting || isCurrent)) ...[
              const SizedBox(height: 16),
              const Text(
                'الطابور اتقفل لانضمامات جديدة، بس مكانك محفوظ.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, height: 1.5),
              ),
            ],
            const SizedBox(height: 12),
            const Text(
              'خلي الصفحة دي مفتوحة، وهنحدث رقمك لوحدنا.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, height: 1.5),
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