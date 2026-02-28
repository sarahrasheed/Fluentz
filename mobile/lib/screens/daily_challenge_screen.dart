// daily_challenge_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:table_calendar/table_calendar.dart';

import 'challenge_player_screen.dart';
import '../providers/daily_challenge_provider.dart';
import '../l10n/dc_strings.dart';

// ✅ عدّل المسار حسب مكان ملف الألوان عندك
import '../theme/fluentz_colors.dart';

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
  DateTime get _firstDay =>
      _norm(DateTime.now().subtract(const Duration(days: 90)));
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

    Future.microtask(
            () => context.read<DailyChallengeProvider>().loadChallenge());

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
        backgroundColor: FluentzColors.bgMain,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Text(
            s.dailyChallengeTitle,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: FluentzColors.textPrimary,
            ),
          ),
          actions: [
            _iconPillButton(
              tooltip: s.refresh,
              icon: Icons.refresh,
              onTap: () =>
                  context.read<DailyChallengeProvider>().loadChallenge(),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: p.isLoading
            ? const Center(child: CircularProgressIndicator())
            : p.challenge == null
            ? Center(
          child: Text(
            s.noChallengeData,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: FluentzColors.textSecondary,
            ),
          ),
        )
            : RefreshIndicator(
          onRefresh: () =>
              context.read<DailyChallengeProvider>().loadChallenge(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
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
  // Premium small UI bits
  // -------------------------
  Widget _iconPillButton({
    required String tooltip,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: FluentzColors.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: FluentzColors.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.06),
                blurRadius: 14,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Icon(icon, color: FluentzColors.navy, size: 20),
        ),
      ),
    );
  }

  BoxDecoration _premiumCardDecoration() {
    return BoxDecoration(
      color: FluentzColors.surface,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: FluentzColors.border),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.07),
          blurRadius: 24,
          offset: const Offset(0, 12),
        ),
      ],
    );
  }

  // -------------------------
  // Calendar
  // -------------------------
  Widget _buildCalendar(DailyChallengeProvider p) {
    return Container(
      decoration: _premiumCardDecoration(),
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
          headerStyle: HeaderStyle(
            titleCentered: true,
            formatButtonVisible: false,
            titleTextStyle: const TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 16,
              color: FluentzColors.textPrimary,
            ),
            leftChevronIcon:
            const Icon(Icons.chevron_left, color: FluentzColors.navy),
            rightChevronIcon:
            const Icon(Icons.chevron_right, color: FluentzColors.navy),
          ),
          daysOfWeekStyle: const DaysOfWeekStyle(
            weekdayStyle: TextStyle(
              color: FluentzColors.textSecondary,
              fontWeight: FontWeight.w800,
            ),
            weekendStyle: TextStyle(
              color: FluentzColors.textSecondary,
              fontWeight: FontWeight.w800,
            ),
          ),
          calendarStyle: const CalendarStyle(
            outsideDaysVisible: false,
          ),
          calendarBuilders: CalendarBuilders(
            defaultBuilder: (context, day, focusedDay) =>
                _dayCell(context, day, p),
            todayBuilder: (context, day, focusedDay) =>
                _dayCell(context, day, p, isToday: true),
            selectedBuilder: (context, day, focusedDay) =>
                _dayCell(context, day, p, isSelected: true),
          ),
        ),
      ),
    );
  }

  Widget _dayCell(
      BuildContext context,
      DateTime day,
      DailyChallengeProvider p, {
        bool isToday = false,
        bool isSelected = false,
      }) {
    final key = _norm(day);
    final info = p.calendarDays[key];

    final bool isActive = info?.status == "active";

    // 👇 ألوان الـ ring + fill من Palette تبعكم
    Color? fill;
    Color? ring;

    switch (info?.status) {
      case "completed":
        ring = FluentzColors.success;
        fill = FluentzColors.success.withOpacity(0.12);
        break;
      case "missed":
        ring = FluentzColors.error;
        fill = FluentzColors.error.withOpacity(0.10);
        break;
      case "active":
        ring = FluentzColors.warning;
        fill = FluentzColors.warning.withOpacity(0.14);
        break;
      default:
        ring = null;
        fill = null;
    }

    // ✅ أولوية الحدود: active > selected > today > status ring
    Color borderColor = Colors.transparent;
    double borderWidth = 0;

    if (isActive && ring != null) {
      borderColor = ring;
      borderWidth = 2.2;
    } else if (isSelected) {
      borderColor = FluentzColors.accent;
      borderWidth = 2.2;
    } else if (isToday) {
      borderColor = FluentzColors.info.withOpacity(0.8);
      borderWidth = 1.8;
    } else if (ring != null) {
      borderColor = ring;
      borderWidth = 1.6;
    }

    Widget cell(double scale, double pulseFactor) {
      final effectiveBorderWidth =
      isActive ? (borderWidth * (0.90 + 0.20 * pulseFactor)) : borderWidth;

      final effectiveBorderColor = isActive
          ? borderColor.withOpacity(0.75 + 0.25 * pulseFactor)
          : borderColor;

      final textColor = _norm(day).isAfter(_lastDay)
          ? FluentzColors.textSecondary
          : FluentzColors.textPrimary;

      return Transform.scale(
        scale: scale,
        child: Container(
          margin: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: fill ?? FluentzColors.surfaceAlt,
            border: Border.all(
              color: effectiveBorderColor,
              width: effectiveBorderWidth,
            ),
            boxShadow: isActive
                ? [
              BoxShadow(
                color: FluentzColors.warning.withOpacity(0.20),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ]
                : [],
          ),
          child: Center(
            child: Text(
              "${day.day}",
              style: TextStyle(
                fontWeight: FontWeight.w900,
                color: textColor,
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
    return Container(
      decoration: BoxDecoration(
        color: FluentzColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: FluentzColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: FluentzColors.lightBlue.withOpacity(0.25),
              ),
              child: const Icon(Icons.info_outline,
                  color: FluentzColors.navy, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                s.todayOnlyHint,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: FluentzColors.textPrimary,
                ),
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
  Widget _pill(String text, {Color? bg, Color? fg, IconData? icon}) {
    final background = bg ?? FluentzColors.surfaceAlt;
    final foreground = fg ?? FluentzColors.textPrimary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: background,
        border: Border.all(color: FluentzColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: foreground),
            const SizedBox(width: 6),
          ],
          Text(
            text,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: foreground),
          ),
        ],
      ),
    );
  }

  // -------------------------
  // Big card (main content)
  // -------------------------
  Widget _buildHeroTodayCard(
      BuildContext context, DailyChallengeProvider p, DCStrings s) {
    final ch = p.challenge!;
    final status = ch.status;
    final total = ch.questions.length;

    final answered = p.answeredCount;
    final timeLeft = p.timeLeftText();

    String title;
    String subtitle;
    IconData icon;

    // ✅ status palette
    Color statusColor;
    Color iconBg;

    switch (status) {
      case "active":
        title = s.todaysChallenge;
        subtitle = s.completeBeforeExpires;
        icon = Icons.local_fire_department;
        statusColor = FluentzColors.warning;
        iconBg = FluentzColors.hotYellow.withOpacity(0.25);
        break;

      case "completed":
        title = s.completedTitle;
        subtitle = s.comeBackTomorrow;
        icon = Icons.check_circle;
        statusColor = FluentzColors.success;
        iconBg = FluentzColors.success.withOpacity(0.18);
        break;

      case "missed":
        title = s.missedTitle;
        subtitle = s.tryAgainTomorrow;
        icon = Icons.error;
        statusColor = FluentzColors.error;
        iconBg = FluentzColors.pink.withOpacity(0.18);
        break;

      case "empty":
      default:
        title = s.noChallengeYet;
        subtitle = s.startChattingToGenerate;
        icon = Icons.chat_bubble_outline;
        statusColor = FluentzColors.textSecondary;
        iconBg = FluentzColors.surfaceAlt;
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

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            FluentzColors.surface,
            statusColor.withOpacity(0.06),
          ],
        ),
        border: Border.all(color: FluentzColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 26,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: FluentzColors.border),
                  ),
                  child: Icon(icon, color: FluentzColors.navy),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: FluentzColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: FluentzColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // ✅ Premium progress bar
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 10,
                backgroundColor: FluentzColors.surfaceAlt,
                valueColor: AlwaysStoppedAnimation<Color>(
                  status == "active" ? FluentzColors.accent : statusColor,
                ),
              ),
            ),

            const SizedBox(height: 12),

            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _pill("⏳ ${s.timeLeft}: $timeLeft",
                    bg: FluentzColors.lightBlue.withOpacity(0.22),
                    fg: FluentzColors.navy,
                    icon: Icons.timer_outlined),
                _pill("✅ ${s.progress}: $answered / $total",
                    bg: FluentzColors.purple.withOpacity(0.22),
                    fg: FluentzColors.navy,
                    icon: Icons.insights_outlined),
                _pill(statusLabel(),
                    bg: statusColor.withOpacity(0.14),
                    fg: FluentzColors.navy,
                    icon: Icons.verified_outlined),
              ],
            ),

            const SizedBox(height: 14),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: _gradientButton(
                context: context,
                enabled: canStart,
                text: status == "active"
                    ? (answered == 0 ? s.start : s.continueBtn)
                    : status == "completed"
                    ? s.done
                    : status == "missed"
                    ? s.missed
                    : s.locked,
                onTap: canStart ? () => _openPlayer(context) : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _gradientButton({
    required BuildContext context,
    required bool enabled,
    required String text,
    required VoidCallback? onTap,
  }) {
    final grad = LinearGradient(
      colors: enabled
          ? [FluentzColors.accent, FluentzColors.navy]
          : [FluentzColors.surfaceAlt, FluentzColors.surfaceAlt],
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
    );

    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(18),
      child: Ink(
        decoration: BoxDecoration(
          gradient: grad,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: FluentzColors.border),
          boxShadow: enabled
              ? [
            BoxShadow(
              color: FluentzColors.accent.withOpacity(0.25),
              blurRadius: 22,
              offset: const Offset(0, 12),
            )
          ]
              : [],
        ),
        child: Center(
          child: Text(
            text,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              color: enabled ? Colors.white : FluentzColors.textSecondary,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }
}