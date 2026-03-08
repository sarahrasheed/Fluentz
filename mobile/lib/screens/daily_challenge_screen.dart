import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:table_calendar/table_calendar.dart';

import 'challenge_player_screen.dart';
import '../providers/daily_challenge_provider.dart';
import '../l10n/dc_strings.dart';
import '../theme/fluentz_colors.dart';
import '../widgets/background_blobs.dart';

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

  DateTime get _firstDay =>
      _norm(DateTime.now().subtract(const Duration(days: 90)));
  DateTime get _lastDay => _norm(DateTime.now());

  @override
  void initState() {
    super.initState();

    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);

    _pulse = Tween<double>(begin: 1.0, end: 1.06).animate(
      CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
    );

    Future.microtask(
      () => context.read<DailyChallengeProvider>().loadChallenge(),
    );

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
          value: provider,
          child: const ChallengePlayerScreen(),
        ),
      ),
    );

    if (!mounted) return;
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
        backgroundColor: FluentzColors.lightYellow,
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          title: Text(
            s.dailyChallengeTitle,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: FluentzColors.navy,
            ),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: _iconPillButton(
                tooltip: s.refresh,
                icon: Icons.refresh_rounded,
                onTap: () =>
                    context.read<DailyChallengeProvider>().loadChallenge(),
              ),
            ),
          ],
        ),
        body: Stack(
          children: [
            const BackgroundBlobs(),
            SafeArea(
              child: p.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : p.challenge == null
                      ? Center(
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 20),
                            padding: const EdgeInsets.all(18),
                            decoration: _cardDecoration(),
                            child: Text(
                              s.noChallengeData,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: FluentzColors.navy,
                              ),
                            ),
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: () =>
                              context.read<DailyChallengeProvider>().loadChallenge(),
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 22),
                            children: [
                              _buildCalendar(p),
                              const SizedBox(height: 16),
                              _buildHeroTodayCard(context, p, s),
                              const SizedBox(height: 14),
                              if (!_isTodaySelected) _onlyTodayHint(s),
                            ],
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  // -------------------------
  // Base card decoration
  // -------------------------
  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white.withOpacity(0.94),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.06),
          blurRadius: 20,
          offset: const Offset(0, 10),
        ),
      ],
    );
  }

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
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.95),
            shape: BoxShape.circle,
            border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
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

  // -------------------------
  // Calendar
  // -------------------------
  Widget _buildCalendar(DailyChallengeProvider p) {
    return Container(
      decoration: _cardDecoration(),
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
            if (_norm(selectedDay).isAfter(_lastDay)) return;

            setState(() {
              _selectedDay = selectedDay;
              _focusedDay = focusedDay;
            });
          },
          headerStyle: const HeaderStyle(
            titleCentered: true,
            formatButtonVisible: false,
            titleTextStyle: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 16,
              color: FluentzColors.navy,
            ),
            leftChevronIcon:
                Icon(Icons.chevron_left_rounded, color: FluentzColors.navy),
            rightChevronIcon:
                Icon(Icons.chevron_right_rounded, color: FluentzColors.navy),
          ),
          daysOfWeekStyle: DaysOfWeekStyle(
            weekdayStyle: TextStyle(
              color: FluentzColors.navy.withOpacity(0.75),
              fontWeight: FontWeight.w800,
            ),
            weekendStyle: TextStyle(
              color: FluentzColors.navy.withOpacity(0.75),
              fontWeight: FontWeight.w800,
            ),
          ),
          calendarStyle: const CalendarStyle(
            outsideDaysVisible: false,
          ),
          calendarBuilders: CalendarBuilders(
            defaultBuilder: (context, day, focusedDay) =>
                _dayCell(day, p),
            todayBuilder: (context, day, focusedDay) =>
                _dayCell(day, p, isToday: true),
            selectedBuilder: (context, day, focusedDay) =>
                _dayCell(day, p, isSelected: true),
          ),
        ),
      ),
    );
  }

  Widget _dayCell(
    DateTime day,
    DailyChallengeProvider p, {
    bool isToday = false,
    bool isSelected = false,
  }) {
    final key = _norm(day);
    final info = p.calendarDays[key];
    final bool isActive = info?.status == "active";

    Color? fill;
    Color? ring;

    switch (info?.status) {
      case "completed":
        ring = Colors.green;
        fill = Colors.green.withOpacity(0.10);
        break;
      case "missed":
        ring = Colors.red;
        fill = Colors.red.withOpacity(0.08);
        break;
      case "active":
        ring = FluentzColors.hotYellow;
        fill = FluentzColors.hotYellow.withOpacity(0.16);
        break;
      default:
        ring = null;
        fill = null;
    }

    Color borderColor = Colors.transparent;
    double borderWidth = 0;

    if (isActive && ring != null) {
      borderColor = ring;
      borderWidth = 2.2;
    } else if (isSelected) {
      borderColor = FluentzColors.lightBlue;
      borderWidth = 2.2;
    } else if (isToday) {
      borderColor = FluentzColors.navy.withOpacity(0.5);
      borderWidth = 1.6;
    } else if (ring != null) {
      borderColor = ring;
      borderWidth = 1.4;
    }

    Widget cell(double scale, double pulseFactor) {
      return Transform.scale(
        scale: scale,
        child: Container(
          margin: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: fill ?? FluentzColors.lightYellow.withOpacity(0.35),
            border: Border.all(
              color: isActive
                  ? borderColor.withOpacity(0.75 + 0.25 * pulseFactor)
                  : borderColor,
              width: isActive
                  ? borderWidth * (0.90 + 0.20 * pulseFactor)
                  : borderWidth,
            ),
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: FluentzColors.hotYellow.withOpacity(0.18),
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
                color: FluentzColors.navy.withOpacity(0.9),
              ),
            ),
          ),
        ),
      );
    }

    if (!isActive) return cell(1.0, 0.0);

    return AnimatedBuilder(
      animation: _pulse,
      builder: (_, __) {
        final scale = _pulse.value;
        final pulseFactor = (scale - 1.0) / 0.06;
        return cell(scale, pulseFactor.clamp(0.0, 1.0));
      },
    );
  }

  // -------------------------
  // Hint card
  // -------------------------
  Widget _onlyTodayHint(DCStrings s) {
    return Container(
      decoration: _cardDecoration(),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: FluentzColors.lightBlue.withOpacity(0.22),
              ),
              child: const Icon(
                Icons.info_outline_rounded,
                color: FluentzColors.navy,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                s.todayOnlyHint,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: FluentzColors.navy,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pill(String text, {Color? bg, Color? fg, IconData? icon}) {
    final background = bg ?? FluentzColors.lightYellow.withOpacity(0.45);
    final foreground = fg ?? FluentzColors.navy;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: background,
        border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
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
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------
  // Main challenge card
  // -------------------------
  Widget _buildHeroTodayCard(
    BuildContext context,
    DailyChallengeProvider p,
    DCStrings s,
  ) {
    final ch = p.challenge!;
    final status = ch.status;
    final total = ch.questions.length;
    final answered = p.answeredCount;
    final timeLeft = p.timeLeftText();

    String title;
    String subtitle;
    IconData icon;
    Color statusColor;
    Color iconBg;

    switch (status) {
      case "active":
        title = s.todaysChallenge;
        subtitle = s.completeBeforeExpires;
        icon = Icons.local_fire_department_rounded;
        statusColor = FluentzColors.hotYellow;
        iconBg = FluentzColors.hotYellow.withOpacity(0.22);
        break;
      case "completed":
        title = s.completedTitle;
        subtitle = s.comeBackTomorrow;
        icon = Icons.check_circle_rounded;
        statusColor = Colors.green;
        iconBg = Colors.green.withOpacity(0.16);
        break;
      case "missed":
        title = s.missedTitle;
        subtitle = s.tryAgainTomorrow;
        icon = Icons.error_rounded;
        statusColor = Colors.red;
        iconBg = Colors.red.withOpacity(0.14);
        break;
      case "empty":
      default:
        title = s.noChallengeYet;
        subtitle = s.startChattingToGenerate;
        icon = Icons.chat_bubble_outline_rounded;
        statusColor = FluentzColors.navy.withOpacity(0.5);
        iconBg = FluentzColors.lightYellow.withOpacity(0.5);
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
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withOpacity(0.96),
            statusColor.withOpacity(0.05),
          ],
        ),
        border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.07),
            blurRadius: 24,
            offset: const Offset(0, 12),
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
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(18),
                    border:
                        Border.all(color: FluentzColors.navy.withOpacity(0.06)),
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
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          color: FluentzColors.navy,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: FluentzColors.navy.withOpacity(0.68),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 10,
                backgroundColor: FluentzColors.lightYellow.withOpacity(0.5),
                valueColor: AlwaysStoppedAnimation<Color>(
                  status == "active" ? FluentzColors.navy : statusColor,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _pill(
                  "${s.timeLeft}: $timeLeft",
                  bg: FluentzColors.lightBlue.withOpacity(0.20),
                  fg: FluentzColors.navy,
                  icon: Icons.timer_outlined,
                ),
                _pill(
                  "${s.progress}: $answered / $total",
                  bg: const Color(0xFFEDE7F6),
                  fg: FluentzColors.navy,
                  icon: Icons.insights_outlined,
                ),
                _pill(
                  statusLabel(),
                  bg: statusColor.withOpacity(0.14),
                  fg: FluentzColors.navy,
                  icon: Icons.verified_outlined,
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: _gradientButton(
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
    required bool enabled,
    required String text,
    required VoidCallback? onTap,
  }) {
    final gradient = LinearGradient(
      colors: enabled
          ? [FluentzColors.navy, FluentzColors.lightBlue]
          : [
              FluentzColors.lightYellow.withOpacity(0.8),
              FluentzColors.lightYellow.withOpacity(0.8),
            ],
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
    );

    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(18),
      child: Ink(
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: FluentzColors.navy.withOpacity(0.08)),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: FluentzColors.navy.withOpacity(0.18),
                    blurRadius: 18,
                    offset: const Offset(0, 10),
                  ),
                ]
              : [],
        ),
        child: Center(
          child: Text(
            text,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              color: enabled ? Colors.white : FluentzColors.navy.withOpacity(0.45),
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }
}