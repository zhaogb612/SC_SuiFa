/// 备忘录领域模型。
library;

/// 一条备忘录。
///
/// 不可变对象 + [copyWith]，与 [Person]、[DiaryEntry] 风格一致。
class Memo {
  /// 创建备忘录。
  const Memo({
    required this.id,
    required this.content,
    required this.createdAt,
    required this.updatedAt,
    this.title,
    this.isDone = false,
    this.isPinned = false,
    this.remindAt,
  });

  /// 主键。
  final int id;

  /// 标题（可空）。
  final String? title;

  /// 正文。
  final String content;

  /// 是否已完成。
  final bool isDone;

  /// 是否置顶。
  final bool isPinned;

  /// 提醒时间。为 null 表示不提醒。
  final DateTime? remindAt;

  /// 创建时间。
  final DateTime createdAt;

  /// 最后修改时间。
  final DateTime updatedAt;

  /// 是否有标题。
  bool get hasTitle => title != null && title!.trim().isNotEmpty;

  /// 列表显示的标题。
  ///
  /// 无标题时取正文首行，都为空则显示「无标题」。
  String get displayTitle {
    if (hasTitle) return title!.trim();

    final firstLine = content.trim().split('\n').first.trim();
    if (firstLine.isNotEmpty) {
      return firstLine.length > 30
          ? '${firstLine.substring(0, 30)}…'
          : firstLine;
    }
    return '无标题';
  }

  /// 列表显示的摘要。
  ///
  /// 有标题时显示正文，无标题时显示正文除首行外的内容。
  String get preview {
    final body = content.trim();
    if (body.isEmpty) return '';

    if (!hasTitle) {
      final lines = body.split('\n');
      if (lines.length <= 1) return '';
      return lines.skip(1).join('\n').trim();
    }

    return body;
  }

  /// 是否已过期（提醒时间已过且未完成）。
  bool get isOverdue {
    if (isDone) return false;
    final at = remindAt;
    if (at == null) return false;
    return at.isBefore(DateTime.now());
  }

  /// 是否有提醒。
  bool get hasReminder => remindAt != null;

  /// 复制并修改。
  Memo copyWith({
    int? id,
    String? title,
    String? content,
    bool? isDone,
    bool? isPinned,
    DateTime? remindAt,
    bool clearRemindAt = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Memo(
      id: id ?? this.id,
      title: title ?? this.title,
      content: content ?? this.content,
      isDone: isDone ?? this.isDone,
      isPinned: isPinned ?? this.isPinned,
      remindAt: clearRemindAt ? null : (remindAt ?? this.remindAt),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
