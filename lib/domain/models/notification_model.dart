import '../text/text_folding.dart';

class NotificationModel {
  final int id;
  final String packageName;
  final String? title;
  final String? content;
  final String? subText;
  final int timestamp;
  final String? category;
  final String? groupKey;
  final bool isGroupSummary;
  final String? messagingUser;
  final bool isRead;
  final bool isStarred;
  final String? tags; // comma-separated tags (Feature 3: Unique - Tagging)

  // --- Merged from base.apk (com.example.fluter) ---
  final bool isOtp;
  final String? extractedCode;
  final bool isPriorityFlagged;
  final String? imagePath; // New feature: path to a saved attached image, if any

  /// New feature A (Recall Radar): epoch millis of the moment the source app
  /// withdrew this notification right after posting it — the fingerprint of a
  /// message the sender deleted. Null means it was never withdrawn.
  final int? recalledAt;

  /// New feature B (Code Shredder): true once the verification code in this row
  /// has been destroyed because it outlived the user's shred window.
  final bool codeShredded;

  /// The phone's owner wrote this one, answering from the notification.
  final bool isOwn;

  /// Every text the message had before its sender edited it, the first one
  /// first, as the listener keeps them (EditHistory.kt); see [earlierTexts].
  final String? earlierText;

  /// The app's own copy of a video, a voice message or a document that came with
  /// it, and its type. [attachmentName] is what the chat app calls the file.
  final String? attachmentPath;
  final String? attachmentType;
  final String? attachmentName;

  /// When the owner wants to be reminded of it, in epoch millis.
  final int? remindAt;

  /// When the digest it was held back for was given; 0 while it still waits.
  final int? digestAt;

  /// What the owner calls the paired phone it arrived on; null for this phone's own.
  final String? sourceDevice;

  NotificationModel({
    required this.id,
    required this.packageName,
    this.title,
    this.content,
    this.subText,
    required this.timestamp,
    this.category,
    this.groupKey,
    required this.isGroupSummary,
    this.messagingUser,
    this.isRead = false,
    this.isStarred = false,
    this.tags,
    this.isOtp = false,
    this.extractedCode,
    this.isPriorityFlagged = false,
    this.imagePath,
    this.recalledAt,
    this.codeShredded = false,
    this.isOwn = false,
    this.earlierText,
    this.attachmentPath,
    this.attachmentType,
    this.attachmentName,
    this.remindAt,
    this.digestAt,
    this.sourceDevice,
  });

  /// New feature A: whether this notification was withdrawn by the app that
  /// posted it — i.e. the sender most likely deleted the message.
  bool get isRecalled => recalledAt != null;

  /// The code in it that is worth copying: not one that was shredded, or that
  /// the owner sent to somebody.
  String? get codeToCopy => isOtp && !codeShredded && !isOwn ? extractedCode : null;

  /// What the message said before its sender edited it, the original first.
  late final List<String> earlierTexts = earlierText?.split('\u001E') ?? const [];

  bool get isEdited => earlierTexts.isNotEmpty;

  /// The latest of [earlierTexts] with [query] (see [foldText]) in it, when what
  /// the message says now does not have it.
  String? earlierTextSaying(String query) {
    if (query.isEmpty || !isEdited || foldText(content ?? '').contains(query)) return null;
    return earlierTexts.reversed.where((t) => foldText(t).contains(query)).firstOrNull;
  }

  /// An address with "http", "www" or a path, or one that ends the way most do.
  /// What stands after an @ is a mail address.
  static final RegExp _link = RegExp(
    r'(?:https?://|www\.)\S'
    r'|(?<![@\w.-])(?:[a-z0-9-]+\.)+(?:[a-z]{2,}/\S|(?:com|org|gov|edu|io|app)(?:\.[a-z]{2})?(?![\w@]))',
    caseSensitive: false,
  );

  /// Whether there is a link in what it says.
  bool get hasLink => _link.hasMatch(content ?? '');

  /// Photo vault: whether a picture from this notification was kept.
  bool get hasImage => imagePath != null && imagePath!.isNotEmpty;

  /// Whether the kept picture is see-through, which stickers are. The listener
  /// says so in the file's name (NotificationImageStore.SEE_THROUGH); before
  /// 2.0.6 it kept some photos as PNG as well.
  bool get hasSeeThroughImage => hasImage && imagePath!.contains('-cutout.');

  /// Whether a video, a voice message or a document was kept with it.
  bool get hasFile => attachmentPath != null;

  bool get isVideo => hasFile && (attachmentType?.startsWith('video/') ?? false);

  bool get isSound => hasFile && (attachmentType?.startsWith('audio/') ?? false);

  /// The file to share or save: of a video that itself, not the picture of it.
  String? get keptPath => attachmentPath ?? imagePath;

  String get keptType =>
      attachmentType ??
      switch (imagePath?.split('.').last) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        'gif' => 'image/gif',
        _ => 'image/jpeg',
      };

  /// A photo is kept in a type of its own, so its old name may not fit it.
  String? get keptName => hasFile ? attachmentName : null;

  /// Title and text as search compares them (see [foldText]), worked out once:
  /// a search looks at every row of the archive on every letter typed.
  late final String foldedText = '${foldText(title ?? '')}\n$foldedContent';

  /// The text alone, and what it was before it was edited: a search in a chat
  /// goes by that, where every message has the same title.
  late final String foldedContent = foldText([content ?? '', ...earlierTexts].join('\n'));

  /// Get tags as a list
  List<String> get tagList {
    if (tags == null || tags!.isEmpty) return [];
    return tags!.split(',').map((t) => t.trim()).where((t) => t.isNotEmpty).toList();
  }

  factory NotificationModel.fromMap(Map<Object?, Object?> map) {
    return NotificationModel(
      id: map['id'] as int,
      packageName: map['packageName'] as String,
      title: map['title'] as String?,
      content: map['content'] as String?,
      subText: map['subText'] as String?,
      timestamp: map['timestamp'] as int,
      category: map['category'] as String?,
      groupKey: map['groupKey'] as String?,
      isGroupSummary: map['isGroupSummary'] == 1 || map['isGroupSummary'] == true,
      messagingUser: map['messagingUser'] as String?,
      isRead: map['isRead'] == 1 || map['isRead'] == true,
      isStarred: map['isStarred'] == 1 || map['isStarred'] == true,
      tags: map['tags'] as String?,
      isOtp: map['isOtp'] == 1 || map['isOtp'] == true,
      extractedCode: map['extractedCode'] as String?,
      isPriorityFlagged: map['isPriorityFlagged'] == 1 || map['isPriorityFlagged'] == true,
      imagePath: map['imagePath'] as String?,
      recalledAt: (map['recalledAt'] as num?)?.toInt(),
      codeShredded: map['codeShredded'] == 1 || map['codeShredded'] == true,
      isOwn: map['isOwn'] == true,
      earlierText: map['earlierText'] as String?,
      attachmentPath: map['attachmentPath'] as String?,
      attachmentType: map['attachmentType'] as String?,
      attachmentName: map['attachmentName'] as String?,
      remindAt: (map['remindAt'] as num?)?.toInt(),
      digestAt: (map['digestAt'] as num?)?.toInt(),
      sourceDevice: map['sourceDevice'] as String?,
    );
  }

  NotificationModel copyWith({
    int? id,
    String? packageName,
    String? title,
    String? content,
    String? subText,
    int? timestamp,
    String? category,
    String? groupKey,
    bool? isGroupSummary,
    String? messagingUser,
    bool? isRead,
    bool? isStarred,
    String? tags,
    bool? isOtp,
    String? extractedCode,
    bool? isPriorityFlagged,
    String? imagePath,
    int? recalledAt,
    bool? codeShredded,
    bool? isOwn,
    String? earlierText,
    String? attachmentPath,
    String? attachmentType,
    String? attachmentName,
    int? Function()? remindAt,
    int? digestAt,
    String? sourceDevice,
  }) {
    return NotificationModel(
      id: id ?? this.id,
      packageName: packageName ?? this.packageName,
      title: title ?? this.title,
      content: content ?? this.content,
      subText: subText ?? this.subText,
      timestamp: timestamp ?? this.timestamp,
      category: category ?? this.category,
      groupKey: groupKey ?? this.groupKey,
      isGroupSummary: isGroupSummary ?? this.isGroupSummary,
      messagingUser: messagingUser ?? this.messagingUser,
      isRead: isRead ?? this.isRead,
      isStarred: isStarred ?? this.isStarred,
      tags: tags ?? this.tags,
      isOtp: isOtp ?? this.isOtp,
      extractedCode: extractedCode ?? this.extractedCode,
      isPriorityFlagged: isPriorityFlagged ?? this.isPriorityFlagged,
      imagePath: imagePath ?? this.imagePath,
      recalledAt: recalledAt ?? this.recalledAt,
      codeShredded: codeShredded ?? this.codeShredded,
      isOwn: isOwn ?? this.isOwn,
      earlierText: earlierText ?? this.earlierText,
      attachmentPath: attachmentPath ?? this.attachmentPath,
      attachmentType: attachmentType ?? this.attachmentType,
      attachmentName: attachmentName ?? this.attachmentName,
      remindAt: remindAt == null ? this.remindAt : remindAt(),
      digestAt: digestAt ?? this.digestAt,
      sourceDevice: sourceDevice ?? this.sourceDevice,
    );
  }
}
