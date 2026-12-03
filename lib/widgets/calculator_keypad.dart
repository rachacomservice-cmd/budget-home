import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class CalculatorKeypad extends StatefulWidget {
  final double initialAmount;
  final ValueChanged<double> onChanged;

  const CalculatorKeypad({
    super.key,
    this.initialAmount = 0,
    required this.onChanged,
  });

  @override
  State<CalculatorKeypad> createState() => _CalculatorKeypadState();
}

class _CalculatorKeypadState extends State<CalculatorKeypad> {
  String _expression = '0';

  @override
  void initState() {
    super.initState();
    if (widget.initialAmount > 0) {
      _expression = widget.initialAmount == widget.initialAmount.roundToDouble()
          ? widget.initialAmount.toInt().toString()
          : widget.initialAmount.toStringAsFixed(2);
    }
  }

  @override
  void didUpdateWidget(covariant CalculatorKeypad oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialAmount != widget.initialAmount &&
        widget.initialAmount > 0) {
      _expression = widget.initialAmount == widget.initialAmount.roundToDouble()
          ? widget.initialAmount.toInt().toString()
          : widget.initialAmount.toStringAsFixed(2);
    }
  }

  void _onKey(String key) {
    setState(() {
      if (key == 'C') {
        _expression = '0';
      } else if (key == '⌫') {
        if (_expression.length <= 1) {
          _expression = '0';
        } else {
          _expression = _expression.substring(0, _expression.length - 1);
        }
      } else if (key == '=') {
        final result = _evaluate(_expression);
        if (result != null && result >= 0) {
          _expression = result == result.roundToDouble()
              ? result.toInt().toString()
              : result.toStringAsFixed(2);
        }
      } else if (_isOperator(key)) {
        if (_expression.isNotEmpty &&
            _isOperator(_expression[_expression.length - 1])) {
          _expression =
              _expression.substring(0, _expression.length - 1) + key;
        } else {
          _expression += key;
        }
      } else if (key == '.') {
        final lastToken = _expression.split(RegExp(r'[+\-×÷]')).last;
        if (!lastToken.contains('.')) {
          _expression += '.';
        }
      } else {
        if (_expression == '0') {
          _expression = key;
        } else {
          _expression += key;
        }
      }
    });

    final evaluated = _evaluate(_expression);
    if (evaluated != null && evaluated >= 0) {
      widget.onChanged(evaluated);
    }
  }

  bool _isOperator(String ch) =>
      ch == '+' || ch == '-' || ch == '×' || ch == '÷';

  double? _evaluate(String expr) {
    final cleaned = expr.replaceAll('×', '*').replaceAll('÷', '/');
    final tokens = <String>[];
    final buffer = StringBuffer();

    for (int i = 0; i < cleaned.length; i++) {
      final ch = cleaned[i];
      if ('+-*/'.contains(ch) && buffer.isNotEmpty) {
        tokens.add(buffer.toString());
        tokens.add(ch);
        buffer.clear();
      } else {
        buffer.write(ch);
      }
    }
    if (buffer.isNotEmpty) {
      tokens.add(buffer.toString());
    }
    if (tokens.isEmpty) return 0;

    // If trailing operator, evaluate up to previous number
    if (tokens.length >= 2 && '+-*/'.contains(tokens.last)) {
      tokens.removeLast();
    }

    // First pass: * and /
    final pass1 = <String>[];
    int idx = 0;
    while (idx < tokens.length) {
      final tok = tokens[idx];
      if ((tok == '*' || tok == '/') &&
          pass1.isNotEmpty &&
          idx + 1 < tokens.length) {
        final left = double.tryParse(pass1.removeLast()) ?? 0;
        final right = double.tryParse(tokens[idx + 1]) ?? 0;
        final res = tok == '*' ? left * right : (right == 0 ? 0.0 : left / right);
        pass1.add(res.toString());
        idx += 2;
      } else {
        pass1.add(tok);
        idx++;
      }
    }

    // Second pass: + and -
    double total = double.tryParse(pass1.first) ?? 0;
    for (int i = 1; i < pass1.length - 1; i += 2) {
      final op = pass1[i];
      final val = double.tryParse(pass1[i + 1]) ?? 0;
      if (op == '+') total += val;
      if (op == '-') total -= val;
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    final keys = [
      ['7', '8', '9', '÷'],
      ['4', '5', '6', '×'],
      ['1', '2', '3', '-'],
      ['.', '0', '⌫', '+'],
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.border),
          ),
          child: Row(
            children: [
              const Text(
                '฿',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _expression,
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () => _onKey('C'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(36, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: const Text('ล้าง'),
              ),
              FilledButton.tonal(
                onPressed: () => _onKey('='),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(42, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: const Text('=', style: TextStyle(fontSize: 18)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        ...keys.map(
          (row) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: row.map((k) {
                final isOp = _isOperator(k) || k == '⌫';
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: SizedBox(
                      height: 48,
                      child: Material(
                        color: isOp ? const Color(0xFFE2E8F0) : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => _onKey(k),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppTheme.border),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              k,
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                                color: isOp
                                    ? AppTheme.primary
                                    : AppTheme.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }
}
