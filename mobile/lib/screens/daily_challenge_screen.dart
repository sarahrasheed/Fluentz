//daily_challenge_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:table_calendar/table_calendar.dart';
import 'challenge_player_screen.dart';
import '../providers/daily_challenge_provider.dart';
import '../l10n/dc_strings.dart';

class DailyChallengeScreen extends StatefulWidget {
  const DailyChallengeScreen({super.key});

  @override
  State<DailyChallengeScreen> createState() => _DailyChallengeScreenState();
}

class _DailyChallengeScreenState extends State<DailyChallengeScreen>
    with SingleTickerProviderStateMixin {
  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();

  Timer? _timer;

  late final AnimationController _pulseCtrl;
  late final Animation<double> _pulse;

  bool get _isTodaySelected => isSameDay(_selectedDay, DateTime.now());

  DateTime _norm(DateTime d) => DateTime(d.year, d.month, d.day);

  // ✅ last 3 months range (avoid month-edge weirdness)
  DateTime get _firstDay => _norm(DateTime.now().subtract(const Duration(days: 90)));
  DateTime get _lastDay => _norm(DateTime.now()); // ✅ no future days

  @override
  void initState() {
    super.initState();

    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);

    // نبض خفيف جدًا (1.0 إلى 1.06)
    _pulse = Tween<double>(begin: 1.0, end: 1.06).animate(
      CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
    );

    Future.microtask(() => context.read<DailyChallengeProvider>().loadChallenge());

    // تحديث الوقت المتبقي كل ثانية (عرض فقط)
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
     if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulseCtrl.dispose();
    super.dispose();
  }

  Future<void> _openPlayer(BuildContext context) async {
    final provider = context.read<DailyChallengeProvider>();

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: provider, // ✅ نفس الـ provider (ما بنعمل واحد جديد)
          child: const ChallengePlayerScreen(),
        ),
      ),
    );

    if (!mounted) return;

    // ✅ بعد الرجوع من اللاعب اعمل reload
    await provider.loadChallenge();
  }


  @override
  Widget build(BuildContext context) {
    final p = context.watch<DailyChallengeProvider>();

    final s = DCStrings(p.uiLang);
    final isRtl = p.uiLang == "ar";

    return Directionality(
      textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.dailyChallengeTitle),
          actions: [
            IconButton(
              tooltip: s.refresh,
              onPressed: () => context.read<DailyChallengeProvider>().loadChallenge(),
              icon: const Icon(Icons.refresh),
            )
          ],
        ),
        body: p.isLoading
            ? const Center(child: CircularProgressIndicator())
            : p.challenge == null
            ? Center(child: Text(s.noChallengeData))
            : RefreshIndicator(
          onRefresh: () => context.read<DailyChallengeProvider>().loadChallenge(),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _buildCalendar(p),
              const SizedBox(height: 16),

              // ✅ Today Challenge = العنصر الأساسي
              _buildHeroTodayCard(context, p, s),

              const SizedBox(height: 12),
              if (!_isTodaySelected) _onlyTodayHint(s),
            ],
          ),
        ),
      ),
    );
  }

  // -------------------------
  // Calendar
  // -------------------------
  Widget _buildCalendar(DailyChallengeProvider p) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: TableCalendar(
          firstDay: _firstDay,
          lastDay: _lastDay,
          focusedDay: _focusedDay,
          startingDayOfWeek: StartingDayOfWeek.monday,
          calendarFormat: CalendarFormat.month,
          availableCalendarFormats: const {CalendarFormat.month: 'Month'},
          selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
          onDaySelected: (selectedDay, focusedDay) {
            // ✅ امنعي اختيار يوم مستقبلي لو صار
            if (_norm(selectedDay).isAfter(_lastDay)) return;

            setState(() {
              _selectedDay = selectedDay;
              _focusedDay = focusedDay;
            });
          },
          headerStyle: const HeaderStyle(
            titleCentered: true,
            formatButtonVisible: false,
          ),
          calendarStyle: CalendarStyle(
            outsideDaysVisible: false,
            todayDecoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.transparent,
              border: Border.all(color: Colors.blue, width: 1.6),
            ),
            selectedDecoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.transparent,
              border: Border.all(color: Colors.black87, width: 1.8),
            ),
            todayTextStyle: const TextStyle(fontWeight: FontWeight.w900),
            selectedTextStyle: const TextStyle(fontWeight: FontWeight.w900),
            defaultTextStyle: const TextStyle(fontWeight: FontWeight.w700),
            weekendTextStyle: const TextStyle(fontWeight: FontWeight.w700),
          ),
          calendarBuilders: CalendarBuilders(
            defaultBuilder: (context, day, focusedDay) => _dayCell(context, day, p),
            todayBuilder: (context, day, focusedDay) => _dayCell(context, day, p, isToday: true),
            selectedBuilder: (context, day, focusedDay) =>
                _dayCell(context, day, p, isSelected: true),
          ),
        ),
      ),
    );
  }

  Widget _dayCell(BuildContext context, DateTime day, DailyChallengeProvider p,
      {bool isToday = false, bool isSelected = false}) {
    final key = _norm(day);
    final info = p.calendarDays[key];

    final bool isActive = info?.status == "active";

    // 👇 ألوان الـ ring + fill
    Color? fill;
    Color? ring;

    switch (info?.status) {
      case "completed":
        ring = Colors.green;
        fill = Colors.green.withOpacity(0.12);
        break;
      case "missed":
        ring = Colors.red;
        fill = Colors.red.withOpacity(0.10);
        break;
      case "active":
      // ✅ active: الحدود + التعبئة نفس اللون
        ring = Colors.orange;
        fill = Colors.orange.withOpacity(0.14);
        break;
      default:
        ring = null;
        fill = null;
    }

    // ✅ أولوية الحدود: active > selected > today > status ring
    Color borderColor = Colors.transparent;
    double borderWidth = 0;

    if (isActive && ring != null) {
      borderColor = ring; // orange
      borderWidth = 2.2;
    } else if (isSelected) {
      borderColor = Theme.of(context).colorScheme.primary;
      borderWidth = 2.2;
    } else if (isToday) {
      borderColor = Colors.blue.withOpacity(0.7);
      borderWidth = 1.8;
    } else if (ring != null) {
      borderColor = ring;
      borderWidth = 1.6;
    }

    Widget cell(double scale, double pulseFactor) {
      final effectiveBorderWidth =
      isActive ? (borderWidth * (0.90 + 0.20 * pulseFactor)) : borderWidth;

      final effectiveBorderColor =
      isActive ? borderColor.withOpacity(0.75 + 0.25 * pulseFactor) : borderColor;

      return Transform.scale(
        scale: scale,
        child: Container(
          margin: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: fill,
            border: Border.all(
              color: effectiveBorderColor,
              width: effectiveBorderWidth,
            ),
          ),
          child: Center(
            child: Text(
              "${day.day}",
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: Colors.black87,
              ),
            ),
          ),
        ),
      );
    }

    // ✅ Pulse فقط لليوم active
    if (!isActive) {
      return cell(1.0, 0.0);
    }

    return AnimatedBuilder(
      animation: _pulse,
      builder: (_, __) {
        final scale = _pulse.value; // 1.0 -> 1.06
        final pulseFactor = (scale - 1.0) / 0.06; // 0..1
        return cell(scale, pulseFactor.clamp(0.0, 1.0));
      },
    );
  }

  // -------------------------
  // Hint (today only)
  // -------------------------
  Widget _onlyTodayHint(DCStrings s) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const Icon(Icons.info_outline),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                s.todayOnlyHint,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // -------------------------
  // UI helpers
  // -------------------------
  Widget _pill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: Colors.black.withOpacity(0.06),
      ),
      child: Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
    );
  }

  // -------------------------
  // Big card (main content)
  // -------------------------
  Widget _buildHeroTodayCard(BuildContext context, DailyChallengeProvider p, DCStrings s) {
    final ch = p.challenge!;
    final status = ch.status;
    final total = ch.questions.length;

    final answered = p.answeredCount;
    final timeLeft = p.timeLeftText();

    String title;
    String subtitle;
    IconData icon;

    switch (status) {
      case "active":
        title = s.todaysChallenge;
        subtitle = s.completeBeforeExpires;
        icon = Icons.local_fire_department;
        break;

      case "completed":
        title = s.completedTitle;
        subtitle = s.comeBackTomorrow;
        icon = Icons.check_circle;
        break;

      case "missed":
        title = s.missedTitle;
        subtitle = s.tryAgainTomorrow;
        icon = Icons.error;
        break;

      case "empty":
      default:
        title = s.noChallengeYet;
        subtitle = s.startChattingToGenerate;
        icon = Icons.chat_bubble_outline;
        break;
    }

    final canStart = status == "active" && _isTodaySelected;
    final progress = total == 0 ? 0.0 : (answered / total).clamp(0.0, 1.0);

    String statusLabel() {
      switch (status) {
        case "active":
          return s.statusActive;
        case "completed":
          return s.statusCompleted;
        case "missed":
          return s.statusMissed;
        default:
          return s.statusEmpty;
      }
    }

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(radius: 24, child: Icon(icon)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 4),
                      Text(subtitle, style: const TextStyle(fontSize: 13)),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(value: progress, minHeight: 10),
            ),

            const SizedBox(height: 12),

            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _pill("⏳ ${s.timeLeft}: $timeLeft"),
                _pill("✅ ${s.progress}: $answered / $total"),
                _pill(statusLabel()),
              ],
            ),

            const SizedBox(height: 14),

            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                onPressed: canStart ? () => _openPlayer(context) : null,
                child: Text(
                  status == "active"
                      ? (answered == 0 ? s.start : s.continueBtn)
                      : status == "completed"
                      ? s.done
                      : status == "missed"
                      ? s.missed
                      : s.locked,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
