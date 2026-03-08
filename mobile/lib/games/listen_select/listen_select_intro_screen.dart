import 'package:flutter/material.dart';
import 'package:mobile/theme/fluentz_colors.dart';
import 'listen_select_play_screen.dart';

class ListenSelectIntroScreen extends StatelessWidget {
  final String userId;

  const ListenSelectIntroScreen({
    super.key,
    required this.userId,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FluentzColors.lightYellow,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        foregroundColor: FluentzColors.navy,
        title: const Text(
          'Listen & Select',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
      ),
      body: Stack(
        children: [
          const _SoftBackgroundDecor(),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
              children: [
                _HeroCard(userId: userId),
                const SizedBox(height: 14),
                const _HowToPlayCard(),
                const SizedBox(height: 18),
                _StartButton(userId: userId),
                const SizedBox(height: 12),
                Center(
                  child: Text(
                    'Tip: Use headphones for the best experience 🎧',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: FluentzColors.navy.withOpacity(0.62),
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  final String userId;

  const _HeroCard({required this.userId});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: FluentzColors.navy.withOpacity(0.08),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 22,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 82,
            height: 82,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                colors: [
                  FluentzColors.lightBlue.withOpacity(0.95),
                  FluentzColors.accent.withOpacity(0.95),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: FluentzColors.lightBlue.withOpacity(0.24),
                  blurRadius: 18,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: const Icon(
              Icons.headphones_rounded,
              size: 40,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Listen & Select',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: FluentzColors.navy,
              fontSize: 22,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Listen carefully and choose the correct sentence. Improve your listening skills with quick, focused practice rounds.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: FluentzColors.navy.withOpacity(0.68),
              fontSize: 13.5,
              height: 1.4,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: const [
              _Badge(
                icon: Icons.timer_outlined,
                text: '5 questions',
                tone: _BadgeTone.info,
              ),
              _Badge(
                icon: Icons.repeat_rounded,
                text: '3 attempts',
                tone: _BadgeTone.purple,
              ),
              _Badge(
                icon: Icons.stars_rounded,
                text: 'Earn points',
                tone: _BadgeTone.gold,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HowToPlayCard extends StatelessWidget {
  const _HowToPlayCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: FluentzColors.navy.withOpacity(0.08),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          leading: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: FluentzColors.hotYellow.withOpacity(0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.info_outline_rounded,
              color: FluentzColors.navy,
            ),
          ),
          title: const Text(
            'How to play',
            style: TextStyle(
              color: FluentzColors.navy,
              fontWeight: FontWeight.w900,
              fontSize: 15.5,
            ),
          ),
          subtitle: Text(
            'Simple and quick',
            style: TextStyle(
              color: FluentzColors.navy.withOpacity(0.58),
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
            ),
          ),
          children: const [
            _TipRow(
              text: 'Tap play to hear the audio.',
              icon: Icons.play_circle_outline_rounded,
            ),
            SizedBox(height: 10),
            _TipRow(
              text: 'Choose the option that matches what you heard.',
              icon: Icons.radio_button_checked_rounded,
            ),
            SizedBox(height: 10),
            _TipRow(
              text: 'Submit before your attempts run out.',
              icon: Icons.check_circle_outline_rounded,
            ),
          ],
        ),
      ),
    );
  }
}

class _StartButton extends StatelessWidget {
  final String userId;

  const _StartButton({required this.userId});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => ListenSelectPlayScreen(userId: userId),
            ),
          );
        },
        child: Ink(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [FluentzColors.accent, FluentzColors.navy],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: FluentzColors.accent.withOpacity(0.24),
                blurRadius: 22,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.play_arrow_rounded, color: Colors.white),
              SizedBox(width: 8),
              Text(
                'Start Game',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 14.5,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SoftBackgroundDecor extends StatelessWidget {
  const _SoftBackgroundDecor();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            top: -40,
            right: -35,
            child: _Bubble(
              size: 160,
              color: FluentzColors.hotYellow.withOpacity(0.16),
            ),
          ),
          Positioned(
            bottom: -55,
            left: -45,
            child: _Bubble(
              size: 210,
              color: FluentzColors.lightBlue.withOpacity(0.14),
            ),
          ),
          Positioned(
            top: 250,
            left: -30,
            child: _Bubble(
              size: 120,
              color: FluentzColors.purple.withOpacity(0.10),
            ),
          ),
        ],
      ),
    );
  }
}

class _TipRow extends StatelessWidget {
  final String text;
  final IconData icon;

  const _TipRow({
    required this.text,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: FluentzColors.lightBlue.withOpacity(0.14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            icon,
            size: 18,
            color: FluentzColors.lightBlue,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: FluentzColors.navy,
              fontWeight: FontWeight.w700,
              height: 1.25,
            ),
          ),
        ),
      ],
    );
  }
}

enum _BadgeTone { info, gold, purple }

class _Badge extends StatelessWidget {
  final IconData icon;
  final String text;
  final _BadgeTone tone;

  const _Badge({
    required this.icon,
    required this.text,
    required this.tone,
  });

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;

    switch (tone) {
      case _BadgeTone.gold:
        bg = FluentzColors.hotYellow.withOpacity(0.20);
        fg = FluentzColors.navy;
        break;
      case _BadgeTone.purple:
        bg = FluentzColors.purple.withOpacity(0.16);
        fg = FluentzColors.purple;
        break;
      case _BadgeTone.info:
        bg = FluentzColors.lightBlue.withOpacity(0.16);
        fg = FluentzColors.lightBlue;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withOpacity(0.14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              color: fg == FluentzColors.navy ? FluentzColors.navy : fg,
              fontWeight: FontWeight.w900,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final double size;
  final Color color;

  const _Bubble({
    required this.size,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
      ),
    );
  }
}