import 'package:flutter/material.dart';
import '../theme/fluentz_colors.dart';
import '../widgets/background_blobs.dart';
import 'scenario_chat_screen.dart';

class ScenarioDetailsScreen extends StatelessWidget {
  const ScenarioDetailsScreen({
    super.key,
    required this.scenario,
    required this.userRole,
    required this.aiRole,
  });

  final Map<String, dynamic> scenario;
  final String userRole;
  final String aiRole;

  @override
  Widget build(BuildContext context) {
    final title = (scenario["title"] ?? "").toString();
    final image = (scenario["image"] ?? "").toString();
    final setting = (scenario["setting"] ?? "").toString();
    final desc = (scenario["description"] ?? "").toString();
    final roleDescriptions = scenario["role_descriptions"] as Map?;
    final yourRoleText = roleDescriptions?[userRole] ?? "";
    
    return Scaffold(
      backgroundColor: FluentzColors.lightYellow,
      appBar: AppBar(
        backgroundColor: FluentzColors.lightYellow,
        elevation: 0,
        foregroundColor: FluentzColors.navy,
        title: const Text("Roleplays",
            style: TextStyle(fontWeight: FontWeight.w900)),
      ),
      body: Stack(
        children: [
          const BackgroundBlobs(),
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Big card like screenshot
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border:
                      Border.all(color: FluentzColors.navy.withOpacity(0.08)),
                  boxShadow: [
                    BoxShadow(
                      color: FluentzColors.navy.withOpacity(0.05),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Image.asset(
                          image,
                          width: 140,
                          height: 200,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(
                                color: FluentzColors.navy,
                                fontWeight: FontWeight.w900,
                                fontSize: 20,
                              ),
                            ),
                            const SizedBox(height: 12),
                            _Line(label: "Setting:", value: setting),
                            const SizedBox(height: 10),
                            _Line(label: "Scenario:", value: desc),
                            const SizedBox(height: 10),
                            _Line(
                              label: "Your role:",
                              value: yourRoleText.isNotEmpty
                                  ? yourRoleText
                                  : "You are the $userRole. The AI will be the $aiRole.",
                            ),
                            const SizedBox(height: 18),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => ScenarioChatScreen(
                                        scenarioId:
                                            (scenario["id"] ?? "").toString(),
                                        scenarioTitle: title,
                                        description: desc,
                                        userRole: userRole,
                                        aiRole: aiRole,
                                        keywords:
                                            (scenario["keywords"] as List?)
                                                    ?.map((e) => e.toString())
                                                    .toList() ??
                                                const [],
                                      ),
                                    ),
                                  );
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF2F3DBF),
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 16),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                ),
                                child: const Text(
                                  "Start",
                                  style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 16),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: TextStyle(
          color: FluentzColors.navy.withOpacity(0.65),
          fontWeight: FontWeight.w700,
          height: 1.35,
          fontSize: 14,
        ),
        children: [
          TextSpan(
            text: "$label ",
            style: const TextStyle(
              color: FluentzColors.navy,
              fontWeight: FontWeight.w900,
            ),
          ),
          TextSpan(text: value),
        ],
      ),
    );
  }
}
