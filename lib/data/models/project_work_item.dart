import 'package:intl/intl.dart';

class ProjectWorkItem {
  const ProjectWorkItem({required this.name, this.deadline, this.completed = false});

  final String name;
  final DateTime? deadline;
  final bool completed;

  String get deadlineLabel => deadline == null ? 'No date' : DateFormat('d MMM yyyy').format(deadline!);

  String get shortDeadlineLabel => deadline == null ? 'No date' : DateFormat('d MMM').format(deadline!);

  String get line {
    if (completed) return '$name · Completed';
    if (deadline == null) return name;
    return '$name · $deadlineLabel';
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'completed': completed,
      if (deadline != null) 'deadline': formatIsoDate(deadline!),
    };
  }

  static List<ProjectWorkItem> listFrom(dynamic value) {
    if (value is! List) return const [];
    final items = <ProjectWorkItem>[];
    for (final item in value) {
      if (item is String) {
        final name = item.trim();
        if (name.isNotEmpty) items.add(ProjectWorkItem(name: name));
        continue;
      }
      if (item is! Map) continue;
      final data = Map<String, dynamic>.from(item);
      final name = (data['name'] as String? ?? '').trim();
      if (name.isEmpty) continue;
      items.add(ProjectWorkItem(name: name, deadline: readIsoDate(data['deadline']), completed: data['completed'] == true));
    }
    return items;
  }
}

enum WorkItemTiming { overdue, dueToday, dueSoon, onTrack, missing }

WorkItemTiming workItemTiming(DateTime? deadline, DateTime today) {
  if (deadline == null) return WorkItemTiming.missing;
  final due = DateTime(deadline.year, deadline.month, deadline.day);
  final day = DateTime(today.year, today.month, today.day);
  final days = due.difference(day).inDays;
  if (days < 0) return WorkItemTiming.overdue;
  if (days == 0) return WorkItemTiming.dueToday;
  if (days <= 7) return WorkItemTiming.dueSoon;
  return WorkItemTiming.onTrack;
}

String workItemTimingLabel(WorkItemTiming timing) {
  switch (timing) {
    case WorkItemTiming.overdue:
      return 'Overdue';
    case WorkItemTiming.dueToday:
      return 'Due today';
    case WorkItemTiming.dueSoon:
      return 'Due soon';
    case WorkItemTiming.onTrack:
      return 'On track';
    case WorkItemTiming.missing:
      return 'No date';
  }
}

int workItemUrgency(DateTime? deadline, DateTime today) {
  switch (workItemTiming(deadline, today)) {
    case WorkItemTiming.overdue:
      return 0;
    case WorkItemTiming.dueToday:
      return 1;
    case WorkItemTiming.dueSoon:
      return 2;
    case WorkItemTiming.missing:
      return 3;
    case WorkItemTiming.onTrack:
      return 4;
  }
}

List<ProjectWorkItem> sortedByDeadline(List<ProjectWorkItem> items, DateTime today) {
  final copy = [...items];
  copy.sort((a, b) {
    final byStatus = _workRank(a, today).compareTo(_workRank(b, today));
    if (byStatus != 0) return byStatus;
    final ad = a.deadline;
    final bd = b.deadline;
    if (ad == null && bd == null) return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    if (ad == null) return 1;
    if (bd == null) return -1;
    final byDate = ad.compareTo(bd);
    if (byDate != 0) return byDate;
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });
  return copy;
}

int _workRank(ProjectWorkItem item, DateTime today) {
  if (item.completed) return 5;
  return workItemUrgency(item.deadline, today);
}

/// Not started, in progress, or completed, based on which work items are finished.
String constructionStatus(List<ProjectWorkItem> items) {
  if (items.isEmpty) return 'Not started';
  final done = items.where((item) => item.completed).length;
  if (done == 0) return 'Not started';
  if (done == items.length) return 'Completed';
  return 'In progress';
}

/// Saved project status. Work items decide the construction state. An empty list keeps the chosen status.
String statusForCompletedWork(String currentStatus, List<ProjectWorkItem> items) {
  if (items.isEmpty) return currentStatus;
  return constructionStatus(items);
}

String displayedConstructionStatus(String storedStatus, List<ProjectWorkItem> items) {
  if (items.isNotEmpty) return constructionStatus(items);
  if (storedStatus == 'Completed' || storedStatus == 'In progress' || storedStatus == 'On hold' || storedStatus == 'Not started') {
    return storedStatus;
  }
  return 'Not started';
}

enum WorkCircle { completed, inProgress, notCompleted }

/// One circle for each work item. Finished work is green, the current step is orange, and the rest are grey.
List<WorkCircle> constructionCircles(List<ProjectWorkItem> items) {
  if (items.isEmpty) return const [];
  final anyDone = items.any((item) => item.completed);
  final allDone = items.every((item) => item.completed);
  final circles = <WorkCircle>[];
  var markedCurrent = false;
  for (final item in items) {
    if (item.completed) {
      circles.add(WorkCircle.completed);
    } else if (anyDone && !allDone && !markedCurrent) {
      circles.add(WorkCircle.inProgress);
      markedCurrent = true;
    } else {
      circles.add(WorkCircle.notCompleted);
    }
  }
  return circles;
}

String shortWorkItemName(String name) {
  const known = {
    'column footing': 'Footing',
    'pillar works': 'Pillar',
    'basement': 'Base',
    'structure': 'Struct',
    'foundation': 'Found',
    'plinth': 'Plinth',
    'slab': 'Slab',
    'brick work': 'Brick',
    'plastering': 'Plaster',
    'flooring': 'Floor',
    'roofing': 'Roof',
    'finishing': 'Finish',
    'interior works': 'Interior',
    'plumbing works': 'Plumb',
    'wiring works': 'Wiring',
  };
  final match = known[name.trim().toLowerCase()];
  if (match != null) return match;
  final first = name.trim().split(RegExp(r'\s+')).first;
  if (first.isEmpty) return name.trim();
  return first.length <= 8 ? first : first.substring(0, 8);
}

const suggestedWorkItems = [
  'Column footing',
  'Pillar works',
  'Basement',
  'Structure',
  'Foundation',
  'Plinth',
  'Slab',
  'Brick work',
  'Plastering',
  'Flooring',
  'Roofing',
  'Finishing',
  'Interior works',
  'Plumbing works',
  'Wiring works',
];

DateTime? readIsoDate(dynamic value) {
  if (value is! String) return null;
  final parts = value.split('-');
  if (parts.length != 3) return null;
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  final day = int.tryParse(parts[2]);
  if (year == null || month == null || day == null) return null;
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  final date = DateTime(year, month, day);
  if (date.year != year || date.month != month || date.day != day) return null;
  return date;
}

String formatIsoDate(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

bool visitNeedsAlert(DateTime? nextVisit, DateTime today) {
  switch (workItemTiming(nextVisit, today)) {
    case WorkItemTiming.overdue:
    case WorkItemTiming.dueToday:
    case WorkItemTiming.dueSoon:
      return true;
    case WorkItemTiming.onTrack:
    case WorkItemTiming.missing:
      return false;
  }
}

String visitAlertLabel(DateTime nextVisit, DateTime today) {
  final timing = workItemTiming(nextVisit, today);
  final date = DateFormat('d MMM yyyy').format(nextVisit);
  switch (timing) {
    case WorkItemTiming.overdue:
      return 'Visit overdue · $date';
    case WorkItemTiming.dueToday:
      return 'Visit today · $date';
    case WorkItemTiming.dueSoon:
      return 'Visit soon · $date';
    case WorkItemTiming.onTrack:
      return 'Next visit · $date';
    case WorkItemTiming.missing:
      return 'No visit date';
  }
}
