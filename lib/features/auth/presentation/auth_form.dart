import 'package:flutter/material.dart';

import '../../../ui/widgets.dart';

/// Login and registration: the game's title banner over a framed board.
class AuthFrame extends StatelessWidget {
  const AuthFrame({super.key, required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    // Phones in landscape are short: keep the whole form on screen.
    final compact = MediaQuery.sizeOf(context).height < 430;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          const Positioned.fill(child: ApeironBackdrop()),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TitleBanner(
                      title: 'Dungeons of Apeiron',
                      subtitle: title,
                      height: compact ? 66 : 82,
                      width: compact ? 420 : 470,
                    ),
                    SizedBox(height: compact ? 2 : 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Board(
                        crest: !compact,
                        padding: compact
                            ? const EdgeInsets.fromLTRB(24, 18, 24, 8)
                            : const EdgeInsets.fromLTRB(26, 26, 26, 12),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: children,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class DevModeNotice extends StatelessWidget {
  const DevModeNotice({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        'Local development mode: accounts are stored in memory only.',
        textAlign: TextAlign.center,
        style: UiText.dim(context.skin, size: 10),
      ),
    );
  }
}

/// Error line under a form.
class FormError extends StatelessWidget {
  const FormError(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Text(
      message,
      textAlign: TextAlign.center,
      style: UiText.body(
        context.skin,
        size: 13,
      ).copyWith(color: const Color(0xFFFF8A70)),
    ),
  );
}

/// "No account? Register" with the action underlined.
class AuthSwitch extends StatelessWidget {
  const AuthSwitch({
    super.key,
    required this.question,
    required this.action,
    required this.onTap,
  });
  final String question;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    return Center(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text.rich(
            TextSpan(
              text: '$question ',
              style: UiText.body(s, size: 14),
              children: [
                TextSpan(
                  text: action,
                  style: UiText.gold(s, size: 14).copyWith(
                    decoration: TextDecoration.underline,
                    decorationColor: s.trim,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
