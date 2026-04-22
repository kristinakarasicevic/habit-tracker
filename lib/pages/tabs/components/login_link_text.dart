import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

class LoginLinkText extends StatelessWidget {
  final String prefix;
  final String suffix;
  final VoidCallback onTap;
  final TextAlign textAlign;

  const LoginLinkText({
    super.key,
    required this.prefix,
    required this.suffix,
    required this.onTap,
    this.textAlign = TextAlign.center,
  });

  @override
  Widget build(BuildContext context) {
    final linkColor = Theme.of(context).colorScheme.primary;

    return Text.rich(
      TextSpan(
        children: [
          if (prefix.isNotEmpty) TextSpan(text: prefix),
          TextSpan(
            text: 'Log in',
            style: TextStyle(
              color: linkColor,
              decoration: TextDecoration.underline,
              fontWeight: FontWeight.w600,
            ),
            recognizer: TapGestureRecognizer()..onTap = onTap,
          ),
          if (suffix.isNotEmpty) TextSpan(text: suffix),
        ],
      ),
      textAlign: textAlign,
    );
  }
}
