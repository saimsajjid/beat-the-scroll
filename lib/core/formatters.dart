import 'package:intl/intl.dart';

extension StringX on String? {
  bool get isUsable {
    return this != null && this!.trim().isNotEmpty && this!.trim() != 'null';
  }

  String orPlaceholder([String placeholder = '-']) {
    if (!isUsable) return placeholder;
    return this!.trim();
  }
}

extension DateTimeX on DateTime? {
  String formattedDateTime([String? languageCode]) {
    if (this == null) return '-';
    return DateFormat('d MMMM yyyy, HH:mm', languageCode).format(this!);
  }

  String formattedDate([String? languageCode]) {
    if (this == null) return '-';
    return DateFormat('d MMM yyyy', languageCode).format(this!);
  }

  String get formattedTime {
    if (this == null) return '-';
    return DateFormat('HH:mm').format(this!);
  }

  String formattedDayOrDate([String? languageCode]) {
    if (this == null) return '-';
    if (isToday) return 'Today';
    if (isYesterday) return 'Yesterday';
    return formattedDate(languageCode);
  }

  String get formattedForBackend {
    if (this == null) return '';
    return DateFormat('yyyy-MM-dd').format(this!);
  }

  bool get isToday {
    if (this == null) return false;
    final now = DateTime.now();
    return this!.year == now.year &&
        this!.month == now.month &&
        this!.day == now.day;
  }

  bool get isYesterday {
    if (this == null) return false;
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    return this!.year == yesterday.year &&
        this!.month == yesterday.month &&
        this!.day == yesterday.day;
  }
}

extension NumX on num {
  String humanizedCount({int? decimalDigits}) {
    return NumberFormat.decimalPatternDigits(
      decimalDigits: decimalDigits,
    ).format(this);
  }
}

String formatClockSeconds(int totalSeconds) {
  final safeSeconds = totalSeconds < 0 ? 0 : totalSeconds;
  final totalMinutes = safeSeconds ~/ 60;
  final seconds = safeSeconds % 60;
  if (totalMinutes > 60) {
    final hours = totalMinutes ~/ 60;
    final remMinutes = totalMinutes % 60;
    return '$hours:${remMinutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
  final m = totalMinutes.toString().padLeft(2, '0');
  final s = seconds.toString().padLeft(2, '0');
  return '$m:$s';
}
