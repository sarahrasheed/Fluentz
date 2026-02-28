import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/fluentz_colors.dart';
import '../widgets/background_blobs.dart';
import 'scenario_details_screen.dart';


class ScenariosScreen extends StatefulWidget {
  const ScenariosScreen({super.key});

  @override
  State<ScenariosScreen> createState() => _ScenariosScreenState();
}

class _ScenariosScreenState extends State<ScenariosScreen> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _loadScenarios();
  }

  Future<List<Map<String, dynamic>>> _loadScenarios() async {
    final raw = await rootBundle.loadString("assets/scenarios/scenarios.json");
    final decoded = jsonDecode(raw) as List;
    return decoded
        .map((e) => (e as Map).map((k, v) => MapEntry(k.toString(), v)))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FluentzColors.lightYellow,
      appBar: AppBar(
        backgroundColor: FluentzColors.lightYellow,
        elevation: 0,
        foregroundColor: FluentzColors.navy,
                title: Row(
          children: [
            Image.asset(
              "assets/images/fluentz_logo.png",
              width: 26,
              height: 26,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 8),
            const Text("Scenarios", style: TextStyle(fontWeight: FontWeight.w900)),
          ],
        ),
      ),
      body: Stack(
        children: [
          const BackgroundBlobs(),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _future,
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final scenarios = snap.data!;
              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: scenarios.length,
                separatorBuilder: (_, __) => const SizedBox(height: 18),
                itemBuilder: (_, i) => _ScenarioCard(
                  s: scenarios[i],
                  onTap: () => _pickRole(context, scenarios[i]),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _pickRole(BuildContext context, Map<String, dynamic> s) async {
    final roles =
        (s["roles"] as List?)?.map((e) => e.toString()).toList() ?? <String>[];

    final role = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) {
        return Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: roles
                .map(
                  (r) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context, r),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: FluentzColors.navy,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: Text(
                          r,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        );
      },
    );

    if (role == null) return;

    // Determine opposite role for AI
    final aiRole = roles.firstWhere((r) => r != role, orElse: () => "AI");

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ScenarioDetailsScreen(
          scenario: s,
          userRole: role,
          aiRole: aiRole,
        ),
      ),
    );
  }
}

class _ScenarioCard extends StatelessWidget {
  const _ScenarioCard({required this.s, required this.onTap});
  final Map<String, dynamic> s;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final title = (s["title"] ?? "").toString();
    final image = (s["image"] ?? "").toString();

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(28),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: FluentzColors.navy.withOpacity(0.05),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
              child: AspectRatio(
                aspectRatio: 16 / 10,
                child: Image.asset(
                  image,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                title,
                style: const TextStyle(
                  color: FluentzColors.navy,
                  fontWeight: FontWeight.w900,
                  fontSize: 20,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
