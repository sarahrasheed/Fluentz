import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';

import '../theme/fluentz_colors.dart';
import '../widgets/auth_shell.dart';
import '../widgets/auth_feedback.dart';
import 'assessment_welcome_screen.dart';
import 'register_screen.dart';

class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({
    super.key,
    required this.userId,
    required this.email,
  });

  final int userId;
  final String email;

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  static const int _backendPort = 8000;

  // Form fields
  DateTime? _dob;
  String? _gender;
  final _bioCtrl = TextEditingController();

  int? _nativeLanguageId;
  int? _targetLanguageId;
  final Set<int> _fluentLanguageIds = {};
  final Set<int> _interestIds = {};

  // Photo upload state
  final _picker = ImagePicker();
  Uint8List? _photoBytes; // for preview (web + mobile)
  String? _uploadedPhotoUrl; // what we send to backend
  bool _uploadingPhoto = false;

  // Meta data
  bool _loadingMeta = true;
  bool _submitting = false;

  List<_Lang> _languages = [];
  List<_Interest> _interests = [];

  @override
  void initState() {
    super.initState();
    _loadMeta();
  }

  @override
  void dispose() {
    _bioCtrl.dispose();
    super.dispose();
  }

  String _baseUrl() {
    if (kIsWeb) return "http://127.0.0.1:$_backendPort";
    return "http://10.0.2.2:$_backendPort";
  }

  String _extractFastApiDetail(String body,
      {String fallback = "Something went wrong."}) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded["detail"] != null) {
        final detail = decoded["detail"];
        if (detail is List && detail.isNotEmpty) {
          final first = detail.first;
          if (first is Map && first["msg"] != null) {
            return first["msg"].toString();
          }
          return detail.toString();
        }
        return detail.toString();
      }
      if (decoded is Map && decoded["message"] != null) {
        return decoded["message"].toString();
      }
    } catch (_) {}
    return fallback;
  }

  Future<void> _loadMeta() async {
    setState(() => _loadingMeta = true);

    try {
      final langsUrl = Uri.parse("${_baseUrl()}/meta/languages");
      final interestsUrl = Uri.parse("${_baseUrl()}/meta/interests");

      final langsRes = await http.get(langsUrl);
      final intsRes = await http.get(interestsUrl);

      if (!mounted) return;

      if (langsRes.statusCode != 200) {
        showAuthError(
          context,
          _extractFastApiDetail(langsRes.body,
              fallback: "Failed to load languages."),
        );
        setState(() => _loadingMeta = false);
        return;
      }

      if (intsRes.statusCode != 200) {
        showAuthError(
          context,
          _extractFastApiDetail(intsRes.body,
              fallback: "Failed to load interests."),
        );
        setState(() => _loadingMeta = false);
        return;
      }

      final langsJson = jsonDecode(langsRes.body);
      final intsJson = jsonDecode(intsRes.body);

      final langs = <_Lang>[];
      if (langsJson is List) {
        for (final item in langsJson) {
          if (item is Map) {
            langs.add(_Lang(
              id: (item["id"] as num).toInt(),
              code: (item["code"] ?? "").toString(),
              name: (item["name"] ?? "").toString(),
            ));
          }
        }
      }

      final ints = <_Interest>[];
      if (intsJson is List) {
        for (final item in intsJson) {
          if (item is Map) {
            ints.add(_Interest(
              id: (item["id"] as num).toInt(),
              name: (item["name"] ?? "").toString(),
            ));
          }
        }
      }

      langs.sort((a, b) => a.name.compareTo(b.name));
      ints.sort((a, b) => a.name.compareTo(b.name));

      setState(() {
        _languages = langs;
        _interests = ints;
        _loadingMeta = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingMeta = false);
      showAuthError(context, "Cannot reach server. Make sure backend is running.");
    }
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final initial = _dob ?? DateTime(now.year - 18, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1900),
      lastDate: now,
      helpText: "Select your date of birth",
    );
    if (picked != null) setState(() => _dob = picked);
  }

  String _fmtDob(DateTime? d) {
    if (d == null) return "Select date";
    final y = d.year.toString().padLeft(4, "0");
    final m = d.month.toString().padLeft(2, "0");
    final day = d.day.toString().padLeft(2, "0");
    return "$y-$m-$day";
  }

  InputDecoration _dec(String label, IconData icon, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, color: FluentzColors.navy.withOpacity(0.75)),
      filled: true,
      fillColor: const Color(0xFFFBFBFC),
      labelStyle: TextStyle(color: FluentzColors.navy.withOpacity(0.7)),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: FluentzColors.navy.withOpacity(0.08)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: FluentzColors.navy.withOpacity(0.10)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: FluentzColors.lightBlue, width: 1.6),
      ),
    );
  }

  void _toggleFluent(int id) {
    setState(() {
      if (_fluentLanguageIds.contains(id)) {
        _fluentLanguageIds.remove(id);
      } else {
        _fluentLanguageIds.add(id);
      }
    });
  }

  void _toggleInterest(int id) {
    setState(() {
      if (_interestIds.contains(id)) {
        _interestIds.remove(id);
      } else {
        _interestIds.add(id);
      }
    });
  }

  void _goBackToRegister() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const RegisterScreen()),
          (route) => false,
    );
  }

  // ----------------------------
  // PHOTO PICK + UPLOAD
  // ----------------------------
  Future<void> _pickAndUploadPhoto() async {
    if (_uploadingPhoto || _submitting) return;

    try {
      final XFile? picked = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80, // compress
      );

      if (picked == null) return;

      // Preview bytes (works on web and mobile)
      final bytes = await picked.readAsBytes();
      setState(() {
        _photoBytes = bytes;
        _uploadingPhoto = true;
      });

      final uri = Uri.parse("${_baseUrl()}/profile/upload-photo");
      final req = http.MultipartRequest("POST", uri);

      // Field name "file" (match backend)
      req.files.add(
        http.MultipartFile.fromBytes(
          "file",
          bytes,
          filename: picked.name,
          contentType: MediaType("image", _inferImageSubtype(picked.name)),
        ),
      );

      final streamed = await req.send();
      final resp = await http.Response.fromStream(streamed);

      if (!mounted) return;

      if (resp.statusCode == 200 || resp.statusCode == 201) {
        final data = jsonDecode(resp.body);
        final url = (data is Map ? (data["photo_url"] ?? data["url"]) : null)
            ?.toString();

        if (url == null || url.trim().isEmpty) {
          showAuthError(context, "Upload succeeded but server didn't return photo_url.");
          setState(() => _uploadingPhoto = false);
          return;
        }

        // If server returns relative like "/uploads/x.jpg", make it absolute for display
        final finalUrl = url.startsWith("http") ? url : "${_baseUrl()}$url";

        setState(() {
          _uploadedPhotoUrl = finalUrl;
          _uploadingPhoto = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Photo uploaded")),
        );
        return;
      }

      showAuthError(context,
          _extractFastApiDetail(resp.body, fallback: "Failed to upload photo."));
    } catch (_) {
      if (!mounted) return;
      showAuthError(context, "Failed to pick/upload photo.");
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  String _inferImageSubtype(String filename) {
    final lower = filename.toLowerCase();
    if (lower.endsWith(".png")) return "png";
    if (lower.endsWith(".webp")) return "webp";
    if (lower.endsWith(".gif")) return "gif";
    return "jpeg";
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();

    if (_nativeLanguageId == null) {
      showAuthError(context, "Please select your native language.");
      return;
    }
    if (_targetLanguageId == null) {
      showAuthError(context, "Please select your target language.");
      return;
    }
    if (_nativeLanguageId == _targetLanguageId) {
      showAuthError(context, "Target language must be different from your native language.");
      return;
    }
    if (_dob == null) {
      showAuthError(context, "Please select your date of birth.");
      return;
    }
    if (_gender == null) {
      showAuthError(context, "Please select your gender.");
      return;
    }
    if (_uploadingPhoto) {
      showAuthError(context, "Please wait, your photo is still uploading.");
      return;
    }

    final bio = _bioCtrl.text.trim();
    if (bio.isNotEmpty && bio.length < 10) {
      showAuthError(context, "Your bio is too short. Write a bit more (10+ characters).");
      return;
    }

    _fluentLanguageIds.remove(_nativeLanguageId);
    _fluentLanguageIds.remove(_targetLanguageId);

    setState(() => _submitting = true);

    try {
      final url = Uri.parse("${_baseUrl()}/profile/complete");
      final payload = {
        "user_id": widget.userId,
        "date_of_birth": _fmtDob(_dob),
        "gender": _gender,
        "short_description": bio,
        "profile_photo_url": _uploadedPhotoUrl,
        "native_language_id": _nativeLanguageId,
        "fluent_language_ids": _fluentLanguageIds.toList(),
        "target_language_ids": [_targetLanguageId],
        "interest_ids": _interestIds.toList(),
      };

      final res = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(payload),
      );

      if (!mounted) return;

      if (res.statusCode == 200) {
        final targetId = _targetLanguageId!;
        final targetName = _languages.firstWhere((l) => l.id == targetId).name;

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => AssessmentWelcomeScreen(
              userId: widget.userId,
              languageId: targetId,
              languageName: targetName,
            ),
          ),
        );
        return;
      }

      showAuthError(context,
          _extractFastApiDetail(res.body, fallback: "Profile setup failed."));
    } catch (_) {
      if (!mounted) return;
      showAuthError(context, "Cannot reach server. Make sure backend is running.");
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FluentzColors.lightYellow,
      appBar: AppBar(
        backgroundColor: FluentzColors.lightYellow,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: FluentzColors.navy),
          onPressed: _submitting ? null : _goBackToRegister,
        ),
        title: const Text(
          "Profile setup",
          style: TextStyle(color: FluentzColors.navy, fontWeight: FontWeight.w900),
        ),
      ),
      body: SafeArea(
        child: AuthShell(
          title: "Complete your profile",
          subtitle: "Tell us a bit about you so we can personalize your learning.",
          child: _loadingMeta
              ? const Center(
            child: Padding(
              padding: EdgeInsets.only(top: 18),
              child: CircularProgressIndicator(),
            ),
          )
              : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Photo picker
              Center(
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 42,
                      backgroundColor: Colors.white,
                      backgroundImage: _photoBytes != null
                          ? MemoryImage(_photoBytes!)
                          : (_uploadedPhotoUrl != null
                          ? NetworkImage(_uploadedPhotoUrl!) as ImageProvider
                          : null),
                      child: (_photoBytes == null && _uploadedPhotoUrl == null)
                          ? Icon(Icons.person, size: 44, color: FluentzColors.navy.withOpacity(0.6))
                          : null,
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: (_submitting || _uploadingPhoto) ? null : _pickAndUploadPhoto,
                      child: _uploadingPhoto
                          ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                          : const Text(
                        "Upload profile photo",
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                    if (_uploadedPhotoUrl != null)
                      Text(
                        "Uploaded",
                        style: TextStyle(
                          color: FluentzColors.navy.withOpacity(0.65),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // DOB + Gender
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: _pickDob,
                      borderRadius: BorderRadius.circular(14),
                      child: InputDecorator(
                        decoration: _dec("Date of birth", Icons.cake_outlined),
                        child: Text(
                          _fmtDob(_dob),
                          style: TextStyle(
                            color: _dob == null
                                ? FluentzColors.navy.withOpacity(0.55)
                                : FluentzColors.navy,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _gender, // ✅ FIXED (was initialValue)
                      decoration: _dec("Gender", Icons.person_outline),
                      items: const [
                        DropdownMenuItem(value: "male", child: Text("Male")),
                        DropdownMenuItem(value: "female", child: Text("Female")),
                        DropdownMenuItem(value: "other", child: Text("Other")),
                      ],
                      onChanged: (v) => setState(() => _gender = v),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              TextField(
                controller: _bioCtrl,
                minLines: 3,
                maxLines: 5,
                decoration: _dec(
                  "Bio (optional)",
                  Icons.edit_outlined,
                  hint: "A short description about you...",
                ),
              ),

              const SizedBox(height: 18),

              const Text(
                "Languages",
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: FluentzColors.navy,
                ),
              ),
              const SizedBox(height: 10),

              DropdownButtonFormField<int>(
                initialValue: _nativeLanguageId, // ✅ FIXED (was initialValue)
                decoration: _dec("Native language (required)", Icons.language_outlined),
                items: _languages
                    .map((l) => DropdownMenuItem<int>(value: l.id, child: Text(l.name)))
                    .toList(),
                onChanged: (v) => setState(() => _nativeLanguageId = v),
              ),

              const SizedBox(height: 12),

              DropdownButtonFormField<int>(
                initialValue: _targetLanguageId, // ✅ FIXED (was initialValue)
                decoration: _dec("Target language (required)", Icons.flag_outlined),
                items: _languages
                    .map((l) => DropdownMenuItem<int>(value: l.id, child: Text(l.name)))
                    .toList(),
                onChanged: (v) => setState(() => _targetLanguageId = v),
              ),

              const SizedBox(height: 14),

              Text(
                "Fluent languages (optional)",
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: FluentzColors.navy.withOpacity(0.85),
                ),
              ),
              const SizedBox(height: 10),

              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: _languages
                    .where((l) => l.id != _nativeLanguageId && l.id != _targetLanguageId)
                    .map((l) {
                  final selected = _fluentLanguageIds.contains(l.id);
                  return FilterChip(
                    label: Text(l.name),
                    selected: selected,
                    onSelected: (_) => _toggleFluent(l.id),
                    selectedColor: FluentzColors.lightBlue.withOpacity(0.25),
                    checkmarkColor: FluentzColors.navy,
                    labelStyle: const TextStyle(
                      color: FluentzColors.navy,
                      fontWeight: FontWeight.w800,
                    ),
                    side: BorderSide(color: FluentzColors.navy.withOpacity(0.12)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                    backgroundColor: Colors.white,
                  );
                }).toList(),
              ),

              const SizedBox(height: 18),

              const Text(
                "Interests",
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: FluentzColors.navy,
                ),
              ),
              const SizedBox(height: 10),

              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: _interests.map((it) {
                  final selected = _interestIds.contains(it.id);
                  return FilterChip(
                    label: Text(it.name),
                    selected: selected,
                    onSelected: (_) => _toggleInterest(it.id),
                    selectedColor: FluentzColors.hotYellow.withOpacity(0.28),
                    checkmarkColor: FluentzColors.navy,
                    labelStyle: const TextStyle(
                      color: FluentzColors.navy,
                      fontWeight: FontWeight.w900,
                    ),
                    side: BorderSide(color: FluentzColors.navy.withOpacity(0.12)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                    backgroundColor: Colors.white,
                  );
                }).toList(),
              ),

              const SizedBox(height: 22),

              ElevatedButton(
                onPressed: (_submitting || _uploadingPhoto) ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: FluentzColors.navy,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 0,
                ),
                child: _submitting
                    ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
                    : const Text(
                  "Save & continue",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Lang {
  final int id;
  final String code;
  final String name;
  _Lang({required this.id, required this.code, required this.name});
}

class _Interest {
  final int id;
  final String name;
  _Interest({required this.id, required this.name});
}
