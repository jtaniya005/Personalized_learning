import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';

/// Unified rich text + LaTeX math renderer for Flashcards, Cheat Sheets,
/// AI Quizzes, and AI Chat.
///
/// Supports:
/// - Block LaTeX: `$$...$$` and `\[...\]`
/// - Inline LaTeX: `$...$` and `\(...\)`
/// - Multi-formula lines separated by `|` (when [formulaMode] is true)
/// - Raw plain-text math notation (`sin^2θ`, `10^-12`, `√(b^2 - 4ac)`, `a_n`)
///   auto-promoted to crisp TeX or clean Unicode superscripts/subscripts.
class MathText extends StatelessWidget {
  final String text;
  final TextStyle style;
  final TextAlign textAlign;
  final bool formulaMode;
  final double? mathFontSize;

  const MathText(
    this.text, {
    super.key,
    required this.style,
    this.textAlign = TextAlign.start,
    this.formulaMode = false,
    this.mathFontSize,
  });

  static final RegExp _explicitMathRegex = RegExp(
    r'\$\$([\s\S]+?)\$\$|\\\[([\s\S]+?)\\\]|\$([^\n$]+?)\$|\\\((.+?)\\\)',
  );

  static bool _looksLikeStandaloneFormula(String line) {
    final t = line.trim();
    if (t.isEmpty) return false;
    // Already contains explicit LaTeX commands or math carets/subscripts with '='
    final hasLatexCmd = RegExp(r'\\(frac|sqrt|sin|cos|tan|cot|sec|csc|theta|pi|pm|times|cdot|vec|oint|int|sum|Delta|alpha|beta|gamma|lambda|mu|omega|varepsilon|Phi)').hasMatch(t);
    if (hasLatexCmd) return true;
    final hasMathOps = t.contains('=') || t.contains('→') || t.contains('±') || t.contains('√');
    final hasCaretOrSub = RegExp(r'(\^[\-\w\{]|_[\w\{])').hasMatch(t);
    // Avoid treating long English prose sentences as raw TeX
    final wordCount = RegExp(r'[A-Za-z]{4,}').allMatches(t).length;
    return (hasMathOps && hasCaretOrSub && wordCount <= 5) ||
        (hasMathOps && wordCount <= 2 && t.length <= 65);
  }

  /// Normalizes common plain-text math expressions into valid KaTeX/LaTeX.
  static String toTex(String raw) {
    var s = raw.trim();
    // Unicode symbols -> LaTeX commands
    s = s
        .replaceAll('θ', r'\theta ')
        .replaceAll('π', r'\pi ')
        .replaceAll('±', r'\pm ')
        .replaceAll('×', r'\times ')
        .replaceAll('·', r'\cdot ')
        .replaceAll('→', r'\rightarrow ')
        .replaceAll('≤', r'\le ')
        .replaceAll('≥', r'\ge ')
        .replaceAll('≠', r'\ne ')
        .replaceAll('∞', r'\infty ')
        .replaceAll('Φ', r'\Phi ')
        .replaceAll('∮', r'\oint ')
        .replaceAll('ε₀', r'\varepsilon_0 ')
        .replaceAll('ε0', r'\varepsilon_0 ')
        .replaceAll('−', '-')
        .replaceAll('½', r'\frac{1}{2}')
        .replaceAll('²', '^{2}')
        .replaceAll('³', '^{3}')
        .replaceAll('⁶', '^{6}')
        .replaceAll('⁸', '^{8}')
        .replaceAll('ₙ', '_{n}')
        .replaceAll('₁', '_{1}')
        .replaceAll('₂', '_{2}');

    // Standard trig functions
    s = s
        .replaceAllMapped(RegExp(r'\bcosec\b'), (_) => r'\csc')
        .replaceAllMapped(RegExp(r'(?<!\\)\b(sin|cos|tan|cot|sec|csc|log|ln)\b'), (m) => '\\${m.group(1)}');

    // √(expr) -> \sqrt{expr}
    s = s.replaceAllMapped(RegExp(r'√\(([^)]+)\)'), (m) => '\\sqrt{${m.group(1)}}');
    s = s.replaceAllMapped(RegExp(r'√([A-Za-z0-9]+)'), (m) => '\\sqrt{${m.group(1)}}');

    // Multi-char exponents like ^-12, ^2n+2, ^2 -> ^{-12}, ^{2}
    s = s.replaceAllMapped(RegExp(r'\^(-?\d+)'), (m) => '^{${m.group(1)}}');
    // Multi-char subscripts like _eq, _enclosed, _n -> _{\text{eq}}, _{n}
    s = s.replaceAllMapped(RegExp(r'_([A-Za-z]{2,})'), (m) => '_{\\text{${m.group(1)}}}');
    s = s.replaceAllMapped(RegExp(r'_(\d+)'), (m) => '_{${m.group(1)}}');

    return s.trim();
  }

  /// Clean Unicode fallback if TeX parsing fails on mixed prose+symbols.
  static String toPrettyUnicode(String raw) {
    const sup = {
      '0': '⁰', '1': '¹', '2': '²', '3': '³', '4': '⁴',
      '5': '⁵', '6': '⁶', '7': '⁷', '8': '⁸', '9': '⁹',
      '+': '⁺', '-': '⁻', 'n': 'ⁿ', 'i': 'ⁱ',
    };
    const sub = {
      '0': '₀', '1': '₁', '2': '₂', '3': '₃', '4': '₄',
      '5': '₅', '6': '₆', '7': '₇', '8': '₈', '9': '₉',
      '+': '₊', '-': '₋', 'n': 'ₙ', 'a': 'ₐ', 'e': 'ₑ',
    };
    var s = raw
        .replaceAll(r'\theta', 'θ')
        .replaceAll(r'\pi', 'π')
        .replaceAll(r'\pm', '±')
        .replaceAll(r'\times', '×')
        .replaceAll(r'\cdot', '·')
        .replaceAll(r'\rightarrow', '→')
        .replaceAll(r'\varepsilon_0', 'ε₀')
        .replaceAll(r'\Phi', 'Φ')
        .replaceAll(r'\oint', '∮')
        .replaceAll(r'\sin', 'sin')
        .replaceAll(r'\cos', 'cos')
        .replaceAll(r'\tan', 'tan')
        .replaceAll(r'\cot', 'cot')
        .replaceAll(r'\sec', 'sec')
        .replaceAll(r'\csc', 'cosec');

    s = s.replaceAllMapped(RegExp(r'\^\{([^}]+)\}|\^(-?[0-9ni]+)'), (m) {
      final token = m.group(1) ?? m.group(2) ?? '';
      return token.split('').map((c) => sup[c] ?? c).join();
    });
    s = s.replaceAllMapped(RegExp(r'_\{([^}]+)\}|_([0-9n])'), (m) {
      final token = m.group(1) ?? m.group(2) ?? '';
      return token.split('').map((c) => sub[c] ?? c).join();
    });
    return s;
  }

  Widget _buildTexWidget(String tex, {required bool isDisplay}) {
    final fSize = mathFontSize ??
        (style.fontSize != null
            ? (isDisplay ? style.fontSize! * 1.08 : style.fontSize! * 1.02)
            : (isDisplay ? 18.0 : 15.0));

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Math.tex(
        toTex(tex),
        mathStyle: isDisplay ? MathStyle.display : MathStyle.text,
        textStyle: TextStyle(
          fontSize: fSize,
          fontWeight: style.fontWeight ?? FontWeight.w600,
          color: style.color,
        ),
        onErrorFallback: (_) => Text(
          toPrettyUnicode(tex),
          textAlign: textAlign,
          style: style,
        ),
      ),
    );
  }

  Widget _buildSingleLine(String line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) return const SizedBox.shrink();

    // Case 1: Contains explicit $...$, $$...$$, \(...\), \[...\]
    if (_explicitMathRegex.hasMatch(trimmed)) {
      final matches = _explicitMathRegex.allMatches(trimmed).toList();
      // If the whole line is a single math block, render centered display math
      if (matches.length == 1 &&
          matches.first.start == 0 &&
          matches.first.end == trimmed.length) {
        final m = matches.first;
        final isBlock = m.group(1) != null || m.group(2) != null || formulaMode;
        final tex = (m.group(1) ?? m.group(2) ?? m.group(3) ?? m.group(4) ?? '').trim();
        return Align(
          alignment: textAlign == TextAlign.center ? Alignment.center : Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: _buildTexWidget(tex, isDisplay: isBlock),
          ),
        );
      }

      // Mixed prose + inline LaTeX using WidgetSpan so equations flow inside text
      final spans = <InlineSpan>[];
      int cursor = 0;
      for (final m in matches) {
        if (m.start > cursor) {
          spans.add(TextSpan(text: toPrettyUnicode(trimmed.substring(cursor, m.start))));
        }
        final isBlock = m.group(1) != null || m.group(2) != null;
        final tex = (m.group(1) ?? m.group(2) ?? m.group(3) ?? m.group(4) ?? '').trim();
        final fSize = mathFontSize ?? ((style.fontSize ?? 14.5) * (isBlock ? 1.08 : 1.02));
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
              child: Math.tex(
                toTex(tex),
                mathStyle: isBlock ? MathStyle.display : MathStyle.text,
                textStyle: TextStyle(
                  fontSize: fSize,
                  fontWeight: style.fontWeight ?? FontWeight.w600,
                  color: style.color,
                ),
                onErrorFallback: (_) => Text(toPrettyUnicode(tex), style: style),
              ),
            ),
          ),
        );
        cursor = m.end;
      }
      if (cursor < trimmed.length) {
        spans.add(TextSpan(text: toPrettyUnicode(trimmed.substring(cursor))));
      }
      return Text.rich(
        TextSpan(style: style, children: spans),
        textAlign: textAlign,
      );
    }

    // Case 2: Standalone formula line without explicit $...$ delimiters
    if (formulaMode && _looksLikeStandaloneFormula(trimmed)) {
      // Handle "Label: formula" split (e.g., "Series: R_eq = R1 + R2")
      final colonIdx = trimmed.indexOf(':');
      if (colonIdx > 0 && colonIdx < 24 && !trimmed.substring(0, colonIdx).contains('=')) {
        final label = trimmed.substring(0, colonIdx + 1).trim();
        final expr = trimmed.substring(colonIdx + 1).trim();
        if (_looksLikeStandaloneFormula(expr)) {
          return Wrap(
            alignment: textAlign == TextAlign.center ? WrapAlignment.center : WrapAlignment.start,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 4,
            children: [
              Text(label, style: style.copyWith(fontWeight: FontWeight.w700)),
              _buildTexWidget(expr, isDisplay: false),
            ],
          );
        }
      }
      return Align(
        alignment: textAlign == TextAlign.center ? Alignment.center : Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: _buildTexWidget(trimmed, isDisplay: true),
        ),
      );
    }

    // Case 3: Prose / mixed text — still beautify any stray ^2, _n, etc.
    return Text(
      toPrettyUnicode(trimmed),
      textAlign: textAlign,
      style: style,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cleaned = text.trim();
    if (cleaned.isEmpty) return const SizedBox.shrink();

    // In formulaMode, split multi-formula strings joined by `|` or `\n` into neat stacked lines
    final lines = formulaMode
        ? cleaned
            .split(RegExp(r'\n|\s+\|\s+'))
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList()
        : cleaned.split('\n');

    if (lines.length == 1) {
      return _buildSingleLine(lines.first);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: textAlign == TextAlign.center
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < lines.length; i++) ...[
          if (i > 0) SizedBox(height: formulaMode ? 10 : 4),
          _buildSingleLine(lines[i]),
        ],
      ],
    );
  }
}
