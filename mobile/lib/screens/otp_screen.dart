import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../theme/fluentz_colors.dart';
import 'profile_setup_screen.dart';
import '../widgets/auth_shell.dart';
import '../widgets/auth_feedback.dart';
import 'register_screen.dart';

class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key, required this.email});
  final String email;

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  bool _loading = false;
  static const int _backendPort = 8000;

  // ✅ OTP boxes
  static const int _otpLen = 6;
  late final List<TextEditingController> _otpCtrls;
  late final List<FocusNode> _otpFocus;
  bool _autoSubmitted = false;

  // ✅ Countdown for resend
  static const int _resendCooldownSeconds = 60;
  int _secondsLeft = _resendCooldownSeconds;
  Timer? _timer;
  bool _resending = false;

  // ✅ Success overlay animation
  bool _showSuccess = false;

  @override
  void initState() {
    super.initState();
    _otpCtrls = List.generate(_otpLen, (_) => TextEditingController());
    _otpFocus = List.generate(_otpLen, (_) => FocusNode());
    _startCountdown();

    // focus first box after build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _otpFocus[0].requestFocus();
    });
  }

  @override
  void dispose() {
    for (final c in _otpCtrls) {
      c.dispose();
    }
    for (final f in _otpFocus) {
      f.dispose();
    }
    _timer?.cancel();
    super.dispose();
  }

  void _startCountdown() {
    _timer?.cancel();
    setState(() => _secondsLeft = _resendCooldownSeconds);

    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_secondsLeft <= 1) {
        t.cancel();
        setState(() => _secondsLeft = 0);
      } else {
        setState(() => _secondsLeft -= 1);
      }
    });
  }

  bool get _canResend => _secondsLeft == 0 && !_resending && !_loading;

  String _baseUrl() {
    if (kIsWeb) return "http://127.0.0.1:$_backendPort";
    return "http://10.0.2.2:$_backendPort";
  }

  String _extractFastApiDetail(String body,
      {String fallback = "Something went wrong"}) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded["detail"] != null) {
        final detail = decoded["detail"];
        if (detail is List && detail.isNotEmpty) {
          final first = detail.first;
          if (first is Map && first["msg"] != null) {
            return first["msg"].toString();
          }
        }
        return detail.toString();
      }
      if (decoded is Map && decoded["message"] != null) {
        return decoded["message"].toString();
      }
    } catch (_) {}
    return fallback;
  }

  String _otpValue() => _otpCtrls.map((c) => c.text.trim()).join();

  void _clearOtp() {
    for (final c in _otpCtrls) {
      c.clear();
    }
    _autoSubmitted = false;
    _showSuccess = false;
    if (mounted) _otpFocus[0].requestFocus();
    setState(() {});
  }

  void _maybeAutoSubmit() {
    final otp = _otpValue();
    if (otp.length == _otpLen &&
        RegExp(r'^\d+$').hasMatch(otp) &&
        !_loading &&
        !_resending &&
        !_autoSubmitted) {
      _autoSubmitted = true; // prevent double-submit
      _verifyOtp();
    }
  }

  Future<void> _playSuccessAndNavigate(int userId, String email) async {
    if (!mounted) return;

    setState(() => _showSuccess = true);

    // short, clean delay to show success
    await Future.delayed(const Duration(milliseconds: 950));

    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ProfileSetupScreen(userId: userId, email: email),
      ),
    );
  }

  Future<void> _verifyOtp() async {
    FocusScope.of(context).unfocus();

    final email = widget.email.trim();
    final otp = _otpValue();

    if (email.isEmpty) {
      showAuthError(context, "Missing email. Please register again.");
      _autoSubmitted = false;
      return;
    }

    if (otp.length != _otpLen) {
      showAuthError(context, "Please enter the full $_otpLen-digit code.");
      _autoSubmitted = false;
      return;
    }

    if (!RegExp(r'^\d+$').hasMatch(otp)) {
      showAuthError(context, "OTP must be numbers only.");
      _autoSubmitted = false;
      return;
    }

    setState(() => _loading = true);

    try {
      final url = Uri.parse("${_baseUrl()}/auth/verify-otp");
      final res = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"email": email, "otp": otp}),
      );

      if (!mounted) return;

      if (res.statusCode == 200) {
        int? userId;
        try {
          final body = jsonDecode(res.body);
          if (body is Map && body["user_id"] != null) {
            userId = (body["user_id"] as num).toInt();
          }
        } catch (_) {}

        if (userId == null) {
          showAuthError(
              context, "Verified, but missing user_id from server response.");
          _autoSubmitted = false;
          return;
        }

        await _playSuccessAndNavigate(userId, email);
        return;
      }

      // ❌ Wrong OTP or error
      showAuthError(
        context,
        _extractFastApiDetail(res.body,
            fallback: "Invalid OTP. Please try again."),
      );
      _clearOtp();
    } catch (_) {
      if (!mounted) return;
      showAuthError(
          context, "Cannot reach server. Make sure backend is running.");
      _autoSubmitted = false;
      _showSuccess = false;
    } finally {
      if (mounted) setState(() => _loading = false);
      _autoSubmitted = false;
    }
  }

  Future<void> _resendOtp() async {
    final email = widget.email.trim();
    if (email.isEmpty) {
      showAuthError(context, "Missing email. Please register again.");
      return;
    }
    if (!_canResend) return;

    setState(() => _resending = true);

    try {
      final url = Uri.parse("${_baseUrl()}/auth/resend-otp");
      final res = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"email": email}),
      );

      if (!mounted) return;

      if (res.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("OTP resent ✅ Check your email.")),
        );
        _clearOtp();
        _startCountdown();
        return;
      }

      showAuthError(context,
          _extractFastApiDetail(res.body, fallback: "Failed to resend OTP"));
    } catch (_) {
      if (!mounted) return;
      showAuthError(
          context, "Cannot reach server. Make sure backend is running.");
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  Widget _otpBox(int i) {
    return SizedBox(
      width: 46,
      height: 54,
      child: TextField(
        controller: _otpCtrls[i],
        focusNode: _otpFocus[i],
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        maxLength: 1,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
        decoration: InputDecoration(
          counterText: "",
          filled: true,
          fillColor: const Color(0xFFFBFBFC),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: FluentzColors.navy.withOpacity(0.10)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: FluentzColors.navy.withOpacity(0.10)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide:
            const BorderSide(color: FluentzColors.lightBlue, width: 1.6),
          ),
        ),
        onChanged: (v) {
          // only keep last digit
          final digit = v.replaceAll(RegExp(r'[^0-9]'), '');
          if (digit != v) {
            _otpCtrls[i].text = digit;
            _otpCtrls[i].selection = TextSelection.fromPosition(
              TextPosition(offset: _otpCtrls[i].text.length),
            );
          }

          if (digit.isNotEmpty) {
            // move forward
            if (i < _otpLen - 1) {
              _otpFocus[i + 1].requestFocus();
            }
          } else {
            // moved back by deletion
            if (i > 0) _otpFocus[i - 1].requestFocus();
          }

          setState(() {});
          _maybeAutoSubmit();
        },
        onTap: () {
          // if user taps later box while previous is empty, bring them to first empty
          final firstEmpty = _otpCtrls.indexWhere((c) => c.text.trim().isEmpty);
          if (firstEmpty != -1 && firstEmpty < i) {
            _otpFocus[firstEmpty].requestFocus();
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final otpFilled = _otpValue().length == _otpLen;

    return Stack(
      children: [
        AuthShell(
          title: "Verify your email",
          subtitle: "We sent a code to ${widget.email}. Enter it below.",
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _loading || _resending
                      ? null
                      : () {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const RegisterScreen()),
                    );
                  },
                  icon: const Icon(Icons.arrow_back),
                  label: const Text("Back"),
                  style: TextButton.styleFrom(
                    foregroundColor: FluentzColors.navy,
                    textStyle: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // ✅ OTP boxes row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(_otpLen, (i) => _otpBox(i)),
              ),

              const SizedBox(height: 12),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _secondsLeft > 0
                        ? "Resend available in $_secondsLeft s"
                        : "Didn’t get the code?",
                    style: TextStyle(
                      color: FluentzColors.navy.withOpacity(0.7),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  TextButton(
                    onPressed: _canResend ? _resendOtp : null,
                    child: _resending
                        ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                        : const Text("Resend OTP"),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              ElevatedButton(
                onPressed:
                (_loading || _resending || !otpFilled) ? null : _verifyOtp,
                style: ElevatedButton.styleFrom(
                  backgroundColor: FluentzColors.navy,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
                child: _loading
                    ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
                    : const Text(
                  "Verify",
                  style: TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
        if (_showSuccess)
          const Positioned.fill(
            child: _SimpleSuccessOverlay(),
          ),
      ],
    );
  }
}

class _SimpleSuccessOverlay extends StatefulWidget {
  const _SimpleSuccessOverlay();

  @override
  State<_SimpleSuccessOverlay> createState() => _SimpleSuccessOverlayState();
}

class _SimpleSuccessOverlayState extends State<_SimpleSuccessOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _fade;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    )..forward();

    _fade = CurvedAnimation(parent: _c, curve: Curves.easeOut);
    _scale = Tween<double>(begin: 0.96, end: 1.0).animate(
      CurvedAnimation(parent: _c, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: Container(
        color: FluentzColors.navy.withOpacity(0.55),
        alignment: Alignment.center,
        child: ScaleTransition(
          scale: _scale,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: FluentzColors.navy.withOpacity(0.10)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.12),
                  blurRadius: 18,
                  offset: const Offset(0, 10),
                )
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: FluentzColors.lightBlue.withOpacity(0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    color: FluentzColors.navy,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Verified",
                      style: TextStyle(
                        color: FluentzColors.navy,
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      "Taking you to profile setup…",
                      style: TextStyle(
                        color: FluentzColors.navy.withOpacity(0.65),
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}