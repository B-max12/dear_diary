import 'dart:async';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// A zen-focused 5-minute timed freewriting sprint modal.
class FreewriteTimerDialog extends StatefulWidget {
  const FreewriteTimerDialog({
    super.key,
    required this.onFinished,
  });

  final ValueChanged<String> onFinished;

  @override
  State<FreewriteTimerDialog> createState() => _FreewriteTimerDialogState();
}

class _FreewriteTimerDialogState extends State<FreewriteTimerDialog> {
  final _controller = TextEditingController();
  int _secondsRemaining = 300; // 5 minutes
  Timer? _timer;
  bool _isRunning = true;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsRemaining > 0) {
        setState(() => _secondsRemaining--);
      } else {
        _timer?.cancel();
        _finishSprint();
      }
    });
  }

  void _togglePause() {
    if (_isRunning) {
      _timer?.cancel();
      setState(() => _isRunning = false);
    } else {
      _startTimer();
      setState(() => _isRunning = true);
    }
  }

  void _finishSprint() {
    _timer?.cancel();
    final text = _controller.text.trim();
    Navigator.pop(context);
    widget.onFinished(text);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  int get _wordCount {
    final t = _controller.text.trim();
    if (t.isEmpty) return 0;
    return t.split(RegExp(r'\s+')).length;
  }

  String get _timeFormatted {
    final m = (_secondsRemaining ~/ 60).toString().padLeft(2, '0');
    final s = (_secondsRemaining % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () {
              _timer?.cancel();
              Navigator.pop(context);
            },
          ),
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFE5A93C).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '⏱️ $_timeFormatted',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFD97706),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '$_wordCount words',
                style: const TextStyle(fontSize: 13, color: Colors.grey),
              ),
            ],
          ),
          actions: [
            IconButton(
              icon: Icon(_isRunning ? Icons.pause : Icons.play_arrow),
              tooltip: _isRunning ? 'Pause' : 'Resume',
              onPressed: _togglePause,
            ),
            TextButton(
              onPressed: _finishSprint,
              child: const Text('Transfer to Diary'),
            ),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Text(
                  'Flow freely without editing or stopping. Let thoughts pour out.',
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 14,
                    fontStyle: FontStyle.italic,
                    color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: TextField(
                    controller: _controller,
                    autofocus: true,
                    maxLines: null,
                    expands: true,
                    style: const TextStyle(
                      fontFamily: 'serif',
                      fontSize: 16.5,
                      height: 1.6,
                    ),
                    decoration: const InputDecoration(
                      hintText: 'Start writing continuously...',
                      border: InputBorder.none,
                    ),
                    onChanged: (_) => setState(() {}),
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
