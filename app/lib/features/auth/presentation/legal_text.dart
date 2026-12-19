import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../core/config/links.dart';
import '../../../core/utils/open_link.dart';

/// "[before] Terms and Privacy Policy[after]", with both names as links.
class LegalText extends StatefulWidget {
  const LegalText({
    super.key,
    required this.before,
    this.after = '.',
    this.align = TextAlign.start,
  });
  final String before;
  final String after;
  final TextAlign align;

  @override
  State<LegalText> createState() => _LegalTextState();
}

class _LegalTextState extends State<LegalText> {
  late final _terms = TapGestureRecognizer()
    ..onTap = () => openLink(context, Links.terms);
  late final _privacy = TapGestureRecognizer()
    ..onTap = () => openLink(context, Links.privacy);

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const link = TextStyle(decoration: TextDecoration.underline);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: '${widget.before} '),
          TextSpan(text: 'Terms', style: link, recognizer: _terms),
          const TextSpan(text: ' and '),
          TextSpan(text: 'Privacy Policy', style: link, recognizer: _privacy),
          TextSpan(text: widget.after),
        ],
      ),
      textAlign: widget.align,
      style: Theme.of(context).textTheme.bodySmall,
    );
  }
}
