import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/date_format.dart';
import '../../../core/utils/time_of_day_format.dart';
import '../../../domain/entities/routine_task.dart';
import '../providers/routine_providers.dart';

/// Modal bottom sheet for creating or editing a [RoutineTask].
class RoutineTaskSheet extends ConsumerStatefulWidget {
  const RoutineTaskSheet({super.key, this.existing});

  final RoutineTask? existing;

  @override
  ConsumerState<RoutineTaskSheet> createState() => _RoutineTaskSheetState();
}

class _RoutineTaskSheetState extends ConsumerState<RoutineTaskSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;

  String? _timeOfDay;
  late String _repeatRule;
  late DateTime _startDate;
  DateTime? _endDate;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _descriptionController =
        TextEditingController(text: existing?.description ?? '');
    _timeOfDay = existing?.timeOfDay;
    _repeatRule = existing?.repeatRule ?? 'daily';
    _startDate = existing?.startDate ?? DateTime.now();
    _endDate = existing?.endDate;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final current = DiaryTimeFormat.parse(_timeOfDay) ?? TimeOfDay.now();
    final picked = await showTimePicker(
      context: context,
      initialTime: current,
    );
    if (picked == null) return;
    setState(() {
      _timeOfDay = DiaryTimeFormat.format(picked);
    });
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _startDate = DateTime(picked.year, picked.month, picked.day);
      if (_endDate != null && _endDate!.isBefore(_startDate)) {
        _endDate = null;
      }
    });
  }

  Future<void> _pickEndDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate ?? _startDate,
      firstDate: _startDate,
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _endDate = DateTime(picked.year, picked.month, picked.day);
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    final repo = ref.read(routineRepositoryProvider);
    try {
      if (widget.existing != null) {
        await repo.updateTask(widget.existing!.copyWith(
          title: _titleController.text.trim(),
          description: _descriptionController.text.trim(),
          timeOfDay: _timeOfDay,
          repeatRule: _repeatRule,
          startDate: _startDate,
          endDate: _endDate,
          updatedAt: DateTime.now(),
        ));
      } else {
        await repo.createTask(
          title: _titleController.text.trim(),
          description: _descriptionController.text.trim(),
          timeOfDay: _timeOfDay,
          repeatRule: _repeatRule,
          startDate: _startDate,
          endDate: _endDate,
        );
      }
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = e.toString().replaceAll('Failure: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEditing = widget.existing != null;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          child: Form(
            key: _formKey,
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        isEditing ? 'Edit Task' : 'New Task',
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (_error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.error.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _error!,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                TextFormField(
                  controller: _titleController,
                  autofocus: !isEditing,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Task Title',
                    hintText: 'e.g. Read Quran, Morning run, Meditate',
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter a task title.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _descriptionController,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Description (optional)',
                    hintText: 'Any extra details or target',
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 16),
                Text('Schedule & Time', style: theme.textTheme.labelLarge),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickTime,
                        icon: const Icon(Icons.access_time, size: 18),
                        label: Text(
                          _timeOfDay != null
                              ? (DiaryTimeFormat.display(_timeOfDay) ?? 'Time')
                              : 'Set Time',
                        ),
                      ),
                    ),
                    if (_timeOfDay != null) ...[
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        tooltip: 'Clear time',
                        onPressed: () => setState(() => _timeOfDay = null),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 16),
                Text('Repeat', style: theme.textTheme.labelLarge),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'daily',
                      label: Text('Every Day'),
                      icon: Icon(Icons.repeat, size: 16),
                    ),
                    ButtonSegment(
                      value: 'weekdays',
                      label: Text('Weekdays'),
                      icon: Icon(Icons.work_outline, size: 16),
                    ),
                  ],
                  selected: {_repeatRule},
                  onSelectionChanged: (selection) =>
                      setState(() => _repeatRule = selection.first),
                ),
                const SizedBox(height: 16),
                Text('Active Dates', style: theme.textTheme.labelLarge),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickStartDate,
                        icon: const Icon(Icons.calendar_today_outlined, size: 16),
                        label: Text(
                            'Starts ${DiaryDateFormat.shortDate(_startDate)}'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickEndDate,
                        icon: const Icon(Icons.event_available, size: 16),
                        label: Text(
                          _endDate != null
                              ? 'Ends ${DiaryDateFormat.shortDate(_endDate!)}'
                              : 'No End Date',
                        ),
                      ),
                    ),
                    if (_endDate != null) ...[
                      const SizedBox(width: 4),
                      IconButton(
                        icon: const Icon(Icons.clear, size: 16),
                        tooltip: 'Clear end date',
                        onPressed: () => setState(() => _endDate = null),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _submitting ? null : _save,
                  child: _submitting
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(isEditing ? 'Save Changes' : 'Create Task'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
