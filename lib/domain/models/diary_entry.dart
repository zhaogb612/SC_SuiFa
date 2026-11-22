/// 日记条目的领域模型。
///
/// **纯 Dart**，不依赖 Flutter。
///
/// 普通日记与加密日记共用此模型，区别仅在于存储位置：
/// 普通日记存于 `app_data.db`，加密日记存于 `encrypted_diary.db`。
///
/// 见 `docs/09-数据模型.md`。
library;

/// 日记的心情标签。
enum DiaryMood {
  /// 开心。
  happy('开心'),

  /// 平静。
  calm('平静'),

  /// 难过。
  sad('难过'),

  /// 疲惫。
  tired('疲惫'),

  /// 兴奋。
  excited('兴奋');

  const DiaryMood(this.label);

  /// 中文显示名。
  final String label;

  /// 从存储值解析，未知值返回 `null`。
  static DiaryMood? fromName(String? name) {
    if (name == null) return null;
    for (final mood in DiaryMood.values) {
      if (mood.name == name) return mood;
    }
    return null;
  }
}

/// 一篇日记。
class DiaryEntry {
  /// 创建一篇日记。
  const DiaryEntry({
    required this.id,
    required this.entryDate,
    required this.content,
    required this.createdAt,
    required this.updatedAt,
    this.title,
    this.mood,
    this.contentDelta,
    this.encrypted = false,
  });

  /// 主键。
  final int id;

  /// 日记所属日期（零点）。
  final DateTime entryDate;

  /// 正文内容。
  final String content;

  /// 创建时间。
  final DateTime createdAt;

  /// 最后修改时间。
  final DateTime updatedAt;

  /// 标题，可为空。
  final String? title;

  /// 心情标签。
  final DiaryMood? mood;

  /// 是否属于加密日记。
  final bool encrypted;

  /// 富文本内容（Quill Delta 的 JSON 字符串）。
  ///
  /// 与 [content]（纯文本）并存：
  /// · content 用于列表摘要与搜索
  /// · contentDelta 用于还原加粗、颜色等样式
  ///
  /// 为 null 表示早期版本的纯文本日记。
  final String? contentDelta;

  /// 用于展示的标题：有标题则用标题，否则用正文首行截断。
  String get displayTitle {
    final t = title?.trim();
    if (t != null && t.isNotEmpty) return t;

    final firstLine = content.trim().split('\n').first.trim();
    if (firstLine.isEmpty) return '（无标题）';
    return firstLine.length > 20 ? '${firstLine.substring(0, 20)}…' : firstLine;
  }

  /// 正文摘要。
  String get preview {
    final body = content.trim();
    if (body.isEmpty) return '';
    return body.length > 60 ? '${body.substring(0, 60)}…' : body;
  }

  /// 复制并修改部分字段。
  DiaryEntry copyWith({
    int? id,
    DateTime? entryDate,
    String? content,
    String? contentDelta,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? title,
    DiaryMood? mood,
    bool? encrypted,
  }) {
    return DiaryEntry(
      id: id ?? this.id,
      entryDate: entryDate ?? this.entryDate,
      content: content ?? this.content,
      contentDelta: contentDelta ?? this.contentDelta,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      title: title ?? this.title,
      mood: mood ?? this.mood,
      encrypted: encrypted ?? this.encrypted,
    );
  }

  @override
  String toString() => 'DiaryEntry(id: $id, date: $entryDate, "$displayTitle")';

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is DiaryEntry && other.id == id);

  @override
  int get hashCode => id.hashCode;
}
