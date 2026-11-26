// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $NovelsTable extends Novels with TableInfo<$NovelsTable, NovelEntity> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NovelsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _urlMeta = const VerificationMeta('url');
  @override
  late final GeneratedColumn<String> url = GeneratedColumn<String>(
    'url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _authorMeta = const VerificationMeta('author');
  @override
  late final GeneratedColumn<String> author = GeneratedColumn<String>(
    'author',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _artistMeta = const VerificationMeta('artist');
  @override
  late final GeneratedColumn<String> artist = GeneratedColumn<String>(
    'artist',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _coverUrlMeta = const VerificationMeta(
    'coverUrl',
  );
  @override
  late final GeneratedColumn<String> coverUrl = GeneratedColumn<String>(
    'cover_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _languageMeta = const VerificationMeta(
    'language',
  );
  @override
  late final GeneratedColumn<String> language = GeneratedColumn<String>(
    'language',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _genresMeta = const VerificationMeta('genres');
  @override
  late final GeneratedColumn<String> genres = GeneratedColumn<String>(
    'genres',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _inLibraryMeta = const VerificationMeta(
    'inLibrary',
  );
  @override
  late final GeneratedColumn<bool> inLibrary = GeneratedColumn<bool>(
    'in_library',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("in_library" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _dateAddedMeta = const VerificationMeta(
    'dateAdded',
  );
  @override
  late final GeneratedColumn<DateTime> dateAdded = GeneratedColumn<DateTime>(
    'date_added',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastUpdateCheckMeta = const VerificationMeta(
    'lastUpdateCheck',
  );
  @override
  late final GeneratedColumn<DateTime> lastUpdateCheck =
      GeneratedColumn<DateTime>(
        'last_update_check',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _dateAddedToLibraryMeta =
      const VerificationMeta('dateAddedToLibrary');
  @override
  late final GeneratedColumn<DateTime> dateAddedToLibrary =
      GeneratedColumn<DateTime>(
        'date_added_to_library',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _unreadCountMeta = const VerificationMeta(
    'unreadCount',
  );
  @override
  late final GeneratedColumn<int> unreadCount = GeneratedColumn<int>(
    'unread_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastReadChapterIdMeta = const VerificationMeta(
    'lastReadChapterId',
  );
  @override
  late final GeneratedColumn<int> lastReadChapterId = GeneratedColumn<int>(
    'last_read_chapter_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isMangaMeta = const VerificationMeta(
    'isManga',
  );
  @override
  late final GeneratedColumn<bool> isManga = GeneratedColumn<bool>(
    'is_manga',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_manga" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _chapterPrefsMeta = const VerificationMeta(
    'chapterPrefs',
  );
  @override
  late final GeneratedColumn<String> chapterPrefs = GeneratedColumn<String>(
    'chapter_prefs',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fetchIntervalMeta = const VerificationMeta(
    'fetchInterval',
  );
  @override
  late final GeneratedColumn<int> fetchInterval = GeneratedColumn<int>(
    'fetch_interval',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _nextUpdateMeta = const VerificationMeta(
    'nextUpdate',
  );
  @override
  late final GeneratedColumn<DateTime> nextUpdate = GeneratedColumn<DateTime>(
    'next_update',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sourceId,
    url,
    title,
    author,
    artist,
    coverUrl,
    description,
    language,
    status,
    genres,
    inLibrary,
    dateAdded,
    lastUpdateCheck,
    dateAddedToLibrary,
    unreadCount,
    lastReadChapterId,
    isManga,
    chapterPrefs,
    fetchInterval,
    nextUpdate,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'novels';
  @override
  VerificationContext validateIntegrity(
    Insertable<NovelEntity> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('url')) {
      context.handle(
        _urlMeta,
        url.isAcceptableOrUnknown(data['url']!, _urlMeta),
      );
    } else if (isInserting) {
      context.missing(_urlMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('author')) {
      context.handle(
        _authorMeta,
        author.isAcceptableOrUnknown(data['author']!, _authorMeta),
      );
    }
    if (data.containsKey('artist')) {
      context.handle(
        _artistMeta,
        artist.isAcceptableOrUnknown(data['artist']!, _artistMeta),
      );
    }
    if (data.containsKey('cover_url')) {
      context.handle(
        _coverUrlMeta,
        coverUrl.isAcceptableOrUnknown(data['cover_url']!, _coverUrlMeta),
      );
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('language')) {
      context.handle(
        _languageMeta,
        language.isAcceptableOrUnknown(data['language']!, _languageMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('genres')) {
      context.handle(
        _genresMeta,
        genres.isAcceptableOrUnknown(data['genres']!, _genresMeta),
      );
    }
    if (data.containsKey('in_library')) {
      context.handle(
        _inLibraryMeta,
        inLibrary.isAcceptableOrUnknown(data['in_library']!, _inLibraryMeta),
      );
    }
    if (data.containsKey('date_added')) {
      context.handle(
        _dateAddedMeta,
        dateAdded.isAcceptableOrUnknown(data['date_added']!, _dateAddedMeta),
      );
    }
    if (data.containsKey('last_update_check')) {
      context.handle(
        _lastUpdateCheckMeta,
        lastUpdateCheck.isAcceptableOrUnknown(
          data['last_update_check']!,
          _lastUpdateCheckMeta,
        ),
      );
    }
    if (data.containsKey('date_added_to_library')) {
      context.handle(
        _dateAddedToLibraryMeta,
        dateAddedToLibrary.isAcceptableOrUnknown(
          data['date_added_to_library']!,
          _dateAddedToLibraryMeta,
        ),
      );
    }
    if (data.containsKey('unread_count')) {
      context.handle(
        _unreadCountMeta,
        unreadCount.isAcceptableOrUnknown(
          data['unread_count']!,
          _unreadCountMeta,
        ),
      );
    }
    if (data.containsKey('last_read_chapter_id')) {
      context.handle(
        _lastReadChapterIdMeta,
        lastReadChapterId.isAcceptableOrUnknown(
          data['last_read_chapter_id']!,
          _lastReadChapterIdMeta,
        ),
      );
    }
    if (data.containsKey('is_manga')) {
      context.handle(
        _isMangaMeta,
        isManga.isAcceptableOrUnknown(data['is_manga']!, _isMangaMeta),
      );
    }
    if (data.containsKey('chapter_prefs')) {
      context.handle(
        _chapterPrefsMeta,
        chapterPrefs.isAcceptableOrUnknown(
          data['chapter_prefs']!,
          _chapterPrefsMeta,
        ),
      );
    }
    if (data.containsKey('fetch_interval')) {
      context.handle(
        _fetchIntervalMeta,
        fetchInterval.isAcceptableOrUnknown(
          data['fetch_interval']!,
          _fetchIntervalMeta,
        ),
      );
    }
    if (data.containsKey('next_update')) {
      context.handle(
        _nextUpdateMeta,
        nextUpdate.isAcceptableOrUnknown(data['next_update']!, _nextUpdateMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {sourceId, url},
  ];
  @override
  NovelEntity map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NovelEntity(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      url: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}url'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      author: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}author'],
      ),
      artist: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist'],
      ),
      coverUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_url'],
      ),
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      language: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}language'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      ),
      genres: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}genres'],
      ),
      inLibrary: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}in_library'],
      )!,
      dateAdded: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}date_added'],
      ),
      lastUpdateCheck: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_update_check'],
      ),
      dateAddedToLibrary: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}date_added_to_library'],
      ),
      unreadCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}unread_count'],
      )!,
      lastReadChapterId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_read_chapter_id'],
      ),
      isManga: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_manga'],
      )!,
      chapterPrefs: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}chapter_prefs'],
      ),
      fetchInterval: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}fetch_interval'],
      ),
      nextUpdate: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}next_update'],
      ),
    );
  }

  @override
  $NovelsTable createAlias(String alias) {
    return $NovelsTable(attachedDatabase, alias);
  }
}

class NovelEntity extends DataClass implements Insertable<NovelEntity> {
  final int id;
  final String sourceId;
  final String url;
  final String title;
  final String? author;
  final String? artist;
  final String? coverUrl;
  final String? description;

  /// BCP-47 language tag inherited from the source plugin (`ar`, `en`, …).
  final String? language;

  /// `ongoing` / `completed` / `hiatus` / `cancelled` / `licensed` /
  /// `publishing finished` / `unknown` (free-text; the badge renders the
  /// known ones and falls back to "Unknown").
  final String? status;

  /// JSON-serialised `List<String>` of genre tags.
  final String? genres;
  final bool inLibrary;
  final DateTime? dateAdded;
  final DateTime? lastUpdateCheck;

  /// When the novel was added to the library (`inLibrary` → true). Drives
  /// the Updates feed: only chapters first seen (`chapters.dateFetch`)
  /// AFTER this timestamp count as updates — everything present at add
  /// time is "backlog", not an update.
  final DateTime? dateAddedToLibrary;

  /// NOT currently maintained — the Library computes unread counts live
  /// via `libraryUnreadCountsProvider` (a grouped query, now indexed).
  /// These columns are kept for a future denormalisation pass; don't
  /// read them as a source of truth until something writes them.
  final int unreadCount;
  final int? lastReadChapterId;

  /// Future-proofing for image-based content; v1 reader stays text-only.
  final bool isManga;

  /// Per-novel chapter-list preferences (filter / sort / display) as a
  /// compact JSON blob, so reopening a novel restores the user's chosen
  /// chapter view. Null → defaults. Encoded/decoded by `ChapterPrefs`.
  final String? chapterPrefs;

  /// Estimated days between releases, derived from the novel's own
  /// chapter dates by `estimateFetchInterval`. Null until the first
  /// refresh computes it.
  final int? fetchInterval;

  /// When the next chapter is expected, from [fetchInterval] and the
  /// last release. Drives the Upcoming screen and lets a scheduled
  /// refresh skip novels that cannot have anything new. Null → treat as
  /// always due, so a novel added before this existed is never stuck.
  final DateTime? nextUpdate;
  const NovelEntity({
    required this.id,
    required this.sourceId,
    required this.url,
    required this.title,
    this.author,
    this.artist,
    this.coverUrl,
    this.description,
    this.language,
    this.status,
    this.genres,
    required this.inLibrary,
    this.dateAdded,
    this.lastUpdateCheck,
    this.dateAddedToLibrary,
    required this.unreadCount,
    this.lastReadChapterId,
    required this.isManga,
    this.chapterPrefs,
    this.fetchInterval,
    this.nextUpdate,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['source_id'] = Variable<String>(sourceId);
    map['url'] = Variable<String>(url);
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || author != null) {
      map['author'] = Variable<String>(author);
    }
    if (!nullToAbsent || artist != null) {
      map['artist'] = Variable<String>(artist);
    }
    if (!nullToAbsent || coverUrl != null) {
      map['cover_url'] = Variable<String>(coverUrl);
    }
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    if (!nullToAbsent || language != null) {
      map['language'] = Variable<String>(language);
    }
    if (!nullToAbsent || status != null) {
      map['status'] = Variable<String>(status);
    }
    if (!nullToAbsent || genres != null) {
      map['genres'] = Variable<String>(genres);
    }
    map['in_library'] = Variable<bool>(inLibrary);
    if (!nullToAbsent || dateAdded != null) {
      map['date_added'] = Variable<DateTime>(dateAdded);
    }
    if (!nullToAbsent || lastUpdateCheck != null) {
      map['last_update_check'] = Variable<DateTime>(lastUpdateCheck);
    }
    if (!nullToAbsent || dateAddedToLibrary != null) {
      map['date_added_to_library'] = Variable<DateTime>(dateAddedToLibrary);
    }
    map['unread_count'] = Variable<int>(unreadCount);
    if (!nullToAbsent || lastReadChapterId != null) {
      map['last_read_chapter_id'] = Variable<int>(lastReadChapterId);
    }
    map['is_manga'] = Variable<bool>(isManga);
    if (!nullToAbsent || chapterPrefs != null) {
      map['chapter_prefs'] = Variable<String>(chapterPrefs);
    }
    if (!nullToAbsent || fetchInterval != null) {
      map['fetch_interval'] = Variable<int>(fetchInterval);
    }
    if (!nullToAbsent || nextUpdate != null) {
      map['next_update'] = Variable<DateTime>(nextUpdate);
    }
    return map;
  }

  NovelsCompanion toCompanion(bool nullToAbsent) {
    return NovelsCompanion(
      id: Value(id),
      sourceId: Value(sourceId),
      url: Value(url),
      title: Value(title),
      author: author == null && nullToAbsent
          ? const Value.absent()
          : Value(author),
      artist: artist == null && nullToAbsent
          ? const Value.absent()
          : Value(artist),
      coverUrl: coverUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(coverUrl),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      language: language == null && nullToAbsent
          ? const Value.absent()
          : Value(language),
      status: status == null && nullToAbsent
          ? const Value.absent()
          : Value(status),
      genres: genres == null && nullToAbsent
          ? const Value.absent()
          : Value(genres),
      inLibrary: Value(inLibrary),
      dateAdded: dateAdded == null && nullToAbsent
          ? const Value.absent()
          : Value(dateAdded),
      lastUpdateCheck: lastUpdateCheck == null && nullToAbsent
          ? const Value.absent()
          : Value(lastUpdateCheck),
      dateAddedToLibrary: dateAddedToLibrary == null && nullToAbsent
          ? const Value.absent()
          : Value(dateAddedToLibrary),
      unreadCount: Value(unreadCount),
      lastReadChapterId: lastReadChapterId == null && nullToAbsent
          ? const Value.absent()
          : Value(lastReadChapterId),
      isManga: Value(isManga),
      chapterPrefs: chapterPrefs == null && nullToAbsent
          ? const Value.absent()
          : Value(chapterPrefs),
      fetchInterval: fetchInterval == null && nullToAbsent
          ? const Value.absent()
          : Value(fetchInterval),
      nextUpdate: nextUpdate == null && nullToAbsent
          ? const Value.absent()
          : Value(nextUpdate),
    );
  }

  factory NovelEntity.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NovelEntity(
      id: serializer.fromJson<int>(json['id']),
      sourceId: serializer.fromJson<String>(json['sourceId']),
      url: serializer.fromJson<String>(json['url']),
      title: serializer.fromJson<String>(json['title']),
      author: serializer.fromJson<String?>(json['author']),
      artist: serializer.fromJson<String?>(json['artist']),
      coverUrl: serializer.fromJson<String?>(json['coverUrl']),
      description: serializer.fromJson<String?>(json['description']),
      language: serializer.fromJson<String?>(json['language']),
      status: serializer.fromJson<String?>(json['status']),
      genres: serializer.fromJson<String?>(json['genres']),
      inLibrary: serializer.fromJson<bool>(json['inLibrary']),
      dateAdded: serializer.fromJson<DateTime?>(json['dateAdded']),
      lastUpdateCheck: serializer.fromJson<DateTime?>(json['lastUpdateCheck']),
      dateAddedToLibrary: serializer.fromJson<DateTime?>(
        json['dateAddedToLibrary'],
      ),
      unreadCount: serializer.fromJson<int>(json['unreadCount']),
      lastReadChapterId: serializer.fromJson<int?>(json['lastReadChapterId']),
      isManga: serializer.fromJson<bool>(json['isManga']),
      chapterPrefs: serializer.fromJson<String?>(json['chapterPrefs']),
      fetchInterval: serializer.fromJson<int?>(json['fetchInterval']),
      nextUpdate: serializer.fromJson<DateTime?>(json['nextUpdate']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'sourceId': serializer.toJson<String>(sourceId),
      'url': serializer.toJson<String>(url),
      'title': serializer.toJson<String>(title),
      'author': serializer.toJson<String?>(author),
      'artist': serializer.toJson<String?>(artist),
      'coverUrl': serializer.toJson<String?>(coverUrl),
      'description': serializer.toJson<String?>(description),
      'language': serializer.toJson<String?>(language),
      'status': serializer.toJson<String?>(status),
      'genres': serializer.toJson<String?>(genres),
      'inLibrary': serializer.toJson<bool>(inLibrary),
      'dateAdded': serializer.toJson<DateTime?>(dateAdded),
      'lastUpdateCheck': serializer.toJson<DateTime?>(lastUpdateCheck),
      'dateAddedToLibrary': serializer.toJson<DateTime?>(dateAddedToLibrary),
      'unreadCount': serializer.toJson<int>(unreadCount),
      'lastReadChapterId': serializer.toJson<int?>(lastReadChapterId),
      'isManga': serializer.toJson<bool>(isManga),
      'chapterPrefs': serializer.toJson<String?>(chapterPrefs),
      'fetchInterval': serializer.toJson<int?>(fetchInterval),
      'nextUpdate': serializer.toJson<DateTime?>(nextUpdate),
    };
  }

  NovelEntity copyWith({
    int? id,
    String? sourceId,
    String? url,
    String? title,
    Value<String?> author = const Value.absent(),
    Value<String?> artist = const Value.absent(),
    Value<String?> coverUrl = const Value.absent(),
    Value<String?> description = const Value.absent(),
    Value<String?> language = const Value.absent(),
    Value<String?> status = const Value.absent(),
    Value<String?> genres = const Value.absent(),
    bool? inLibrary,
    Value<DateTime?> dateAdded = const Value.absent(),
    Value<DateTime?> lastUpdateCheck = const Value.absent(),
    Value<DateTime?> dateAddedToLibrary = const Value.absent(),
    int? unreadCount,
    Value<int?> lastReadChapterId = const Value.absent(),
    bool? isManga,
    Value<String?> chapterPrefs = const Value.absent(),
    Value<int?> fetchInterval = const Value.absent(),
    Value<DateTime?> nextUpdate = const Value.absent(),
  }) => NovelEntity(
    id: id ?? this.id,
    sourceId: sourceId ?? this.sourceId,
    url: url ?? this.url,
    title: title ?? this.title,
    author: author.present ? author.value : this.author,
    artist: artist.present ? artist.value : this.artist,
    coverUrl: coverUrl.present ? coverUrl.value : this.coverUrl,
    description: description.present ? description.value : this.description,
    language: language.present ? language.value : this.language,
    status: status.present ? status.value : this.status,
    genres: genres.present ? genres.value : this.genres,
    inLibrary: inLibrary ?? this.inLibrary,
    dateAdded: dateAdded.present ? dateAdded.value : this.dateAdded,
    lastUpdateCheck: lastUpdateCheck.present
        ? lastUpdateCheck.value
        : this.lastUpdateCheck,
    dateAddedToLibrary: dateAddedToLibrary.present
        ? dateAddedToLibrary.value
        : this.dateAddedToLibrary,
    unreadCount: unreadCount ?? this.unreadCount,
    lastReadChapterId: lastReadChapterId.present
        ? lastReadChapterId.value
        : this.lastReadChapterId,
    isManga: isManga ?? this.isManga,
    chapterPrefs: chapterPrefs.present ? chapterPrefs.value : this.chapterPrefs,
    fetchInterval: fetchInterval.present
        ? fetchInterval.value
        : this.fetchInterval,
    nextUpdate: nextUpdate.present ? nextUpdate.value : this.nextUpdate,
  );
  NovelEntity copyWithCompanion(NovelsCompanion data) {
    return NovelEntity(
      id: data.id.present ? data.id.value : this.id,
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      url: data.url.present ? data.url.value : this.url,
      title: data.title.present ? data.title.value : this.title,
      author: data.author.present ? data.author.value : this.author,
      artist: data.artist.present ? data.artist.value : this.artist,
      coverUrl: data.coverUrl.present ? data.coverUrl.value : this.coverUrl,
      description: data.description.present
          ? data.description.value
          : this.description,
      language: data.language.present ? data.language.value : this.language,
      status: data.status.present ? data.status.value : this.status,
      genres: data.genres.present ? data.genres.value : this.genres,
      inLibrary: data.inLibrary.present ? data.inLibrary.value : this.inLibrary,
      dateAdded: data.dateAdded.present ? data.dateAdded.value : this.dateAdded,
      lastUpdateCheck: data.lastUpdateCheck.present
          ? data.lastUpdateCheck.value
          : this.lastUpdateCheck,
      dateAddedToLibrary: data.dateAddedToLibrary.present
          ? data.dateAddedToLibrary.value
          : this.dateAddedToLibrary,
      unreadCount: data.unreadCount.present
          ? data.unreadCount.value
          : this.unreadCount,
      lastReadChapterId: data.lastReadChapterId.present
          ? data.lastReadChapterId.value
          : this.lastReadChapterId,
      isManga: data.isManga.present ? data.isManga.value : this.isManga,
      chapterPrefs: data.chapterPrefs.present
          ? data.chapterPrefs.value
          : this.chapterPrefs,
      fetchInterval: data.fetchInterval.present
          ? data.fetchInterval.value
          : this.fetchInterval,
      nextUpdate: data.nextUpdate.present
          ? data.nextUpdate.value
          : this.nextUpdate,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NovelEntity(')
          ..write('id: $id, ')
          ..write('sourceId: $sourceId, ')
          ..write('url: $url, ')
          ..write('title: $title, ')
          ..write('author: $author, ')
          ..write('artist: $artist, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('description: $description, ')
          ..write('language: $language, ')
          ..write('status: $status, ')
          ..write('genres: $genres, ')
          ..write('inLibrary: $inLibrary, ')
          ..write('dateAdded: $dateAdded, ')
          ..write('lastUpdateCheck: $lastUpdateCheck, ')
          ..write('dateAddedToLibrary: $dateAddedToLibrary, ')
          ..write('unreadCount: $unreadCount, ')
          ..write('lastReadChapterId: $lastReadChapterId, ')
          ..write('isManga: $isManga, ')
          ..write('chapterPrefs: $chapterPrefs, ')
          ..write('fetchInterval: $fetchInterval, ')
          ..write('nextUpdate: $nextUpdate')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    sourceId,
    url,
    title,
    author,
    artist,
    coverUrl,
    description,
    language,
    status,
    genres,
    inLibrary,
    dateAdded,
    lastUpdateCheck,
    dateAddedToLibrary,
    unreadCount,
    lastReadChapterId,
    isManga,
    chapterPrefs,
    fetchInterval,
    nextUpdate,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NovelEntity &&
          other.id == this.id &&
          other.sourceId == this.sourceId &&
          other.url == this.url &&
          other.title == this.title &&
          other.author == this.author &&
          other.artist == this.artist &&
          other.coverUrl == this.coverUrl &&
          other.description == this.description &&
          other.language == this.language &&
          other.status == this.status &&
          other.genres == this.genres &&
          other.inLibrary == this.inLibrary &&
          other.dateAdded == this.dateAdded &&
          other.lastUpdateCheck == this.lastUpdateCheck &&
          other.dateAddedToLibrary == this.dateAddedToLibrary &&
          other.unreadCount == this.unreadCount &&
          other.lastReadChapterId == this.lastReadChapterId &&
          other.isManga == this.isManga &&
          other.chapterPrefs == this.chapterPrefs &&
          other.fetchInterval == this.fetchInterval &&
          other.nextUpdate == this.nextUpdate);
}

class NovelsCompanion extends UpdateCompanion<NovelEntity> {
  final Value<int> id;
  final Value<String> sourceId;
  final Value<String> url;
  final Value<String> title;
  final Value<String?> author;
  final Value<String?> artist;
  final Value<String?> coverUrl;
  final Value<String?> description;
  final Value<String?> language;
  final Value<String?> status;
  final Value<String?> genres;
  final Value<bool> inLibrary;
  final Value<DateTime?> dateAdded;
  final Value<DateTime?> lastUpdateCheck;
  final Value<DateTime?> dateAddedToLibrary;
  final Value<int> unreadCount;
  final Value<int?> lastReadChapterId;
  final Value<bool> isManga;
  final Value<String?> chapterPrefs;
  final Value<int?> fetchInterval;
  final Value<DateTime?> nextUpdate;
  const NovelsCompanion({
    this.id = const Value.absent(),
    this.sourceId = const Value.absent(),
    this.url = const Value.absent(),
    this.title = const Value.absent(),
    this.author = const Value.absent(),
    this.artist = const Value.absent(),
    this.coverUrl = const Value.absent(),
    this.description = const Value.absent(),
    this.language = const Value.absent(),
    this.status = const Value.absent(),
    this.genres = const Value.absent(),
    this.inLibrary = const Value.absent(),
    this.dateAdded = const Value.absent(),
    this.lastUpdateCheck = const Value.absent(),
    this.dateAddedToLibrary = const Value.absent(),
    this.unreadCount = const Value.absent(),
    this.lastReadChapterId = const Value.absent(),
    this.isManga = const Value.absent(),
    this.chapterPrefs = const Value.absent(),
    this.fetchInterval = const Value.absent(),
    this.nextUpdate = const Value.absent(),
  });
  NovelsCompanion.insert({
    this.id = const Value.absent(),
    required String sourceId,
    required String url,
    required String title,
    this.author = const Value.absent(),
    this.artist = const Value.absent(),
    this.coverUrl = const Value.absent(),
    this.description = const Value.absent(),
    this.language = const Value.absent(),
    this.status = const Value.absent(),
    this.genres = const Value.absent(),
    this.inLibrary = const Value.absent(),
    this.dateAdded = const Value.absent(),
    this.lastUpdateCheck = const Value.absent(),
    this.dateAddedToLibrary = const Value.absent(),
    this.unreadCount = const Value.absent(),
    this.lastReadChapterId = const Value.absent(),
    this.isManga = const Value.absent(),
    this.chapterPrefs = const Value.absent(),
    this.fetchInterval = const Value.absent(),
    this.nextUpdate = const Value.absent(),
  }) : sourceId = Value(sourceId),
       url = Value(url),
       title = Value(title);
  static Insertable<NovelEntity> custom({
    Expression<int>? id,
    Expression<String>? sourceId,
    Expression<String>? url,
    Expression<String>? title,
    Expression<String>? author,
    Expression<String>? artist,
    Expression<String>? coverUrl,
    Expression<String>? description,
    Expression<String>? language,
    Expression<String>? status,
    Expression<String>? genres,
    Expression<bool>? inLibrary,
    Expression<DateTime>? dateAdded,
    Expression<DateTime>? lastUpdateCheck,
    Expression<DateTime>? dateAddedToLibrary,
    Expression<int>? unreadCount,
    Expression<int>? lastReadChapterId,
    Expression<bool>? isManga,
    Expression<String>? chapterPrefs,
    Expression<int>? fetchInterval,
    Expression<DateTime>? nextUpdate,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sourceId != null) 'source_id': sourceId,
      if (url != null) 'url': url,
      if (title != null) 'title': title,
      if (author != null) 'author': author,
      if (artist != null) 'artist': artist,
      if (coverUrl != null) 'cover_url': coverUrl,
      if (description != null) 'description': description,
      if (language != null) 'language': language,
      if (status != null) 'status': status,
      if (genres != null) 'genres': genres,
      if (inLibrary != null) 'in_library': inLibrary,
      if (dateAdded != null) 'date_added': dateAdded,
      if (lastUpdateCheck != null) 'last_update_check': lastUpdateCheck,
      if (dateAddedToLibrary != null)
        'date_added_to_library': dateAddedToLibrary,
      if (unreadCount != null) 'unread_count': unreadCount,
      if (lastReadChapterId != null) 'last_read_chapter_id': lastReadChapterId,
      if (isManga != null) 'is_manga': isManga,
      if (chapterPrefs != null) 'chapter_prefs': chapterPrefs,
      if (fetchInterval != null) 'fetch_interval': fetchInterval,
      if (nextUpdate != null) 'next_update': nextUpdate,
    });
  }

  NovelsCompanion copyWith({
    Value<int>? id,
    Value<String>? sourceId,
    Value<String>? url,
    Value<String>? title,
    Value<String?>? author,
    Value<String?>? artist,
    Value<String?>? coverUrl,
    Value<String?>? description,
    Value<String?>? language,
    Value<String?>? status,
    Value<String?>? genres,
    Value<bool>? inLibrary,
    Value<DateTime?>? dateAdded,
    Value<DateTime?>? lastUpdateCheck,
    Value<DateTime?>? dateAddedToLibrary,
    Value<int>? unreadCount,
    Value<int?>? lastReadChapterId,
    Value<bool>? isManga,
    Value<String?>? chapterPrefs,
    Value<int?>? fetchInterval,
    Value<DateTime?>? nextUpdate,
  }) {
    return NovelsCompanion(
      id: id ?? this.id,
      sourceId: sourceId ?? this.sourceId,
      url: url ?? this.url,
      title: title ?? this.title,
      author: author ?? this.author,
      artist: artist ?? this.artist,
      coverUrl: coverUrl ?? this.coverUrl,
      description: description ?? this.description,
      language: language ?? this.language,
      status: status ?? this.status,
      genres: genres ?? this.genres,
      inLibrary: inLibrary ?? this.inLibrary,
      dateAdded: dateAdded ?? this.dateAdded,
      lastUpdateCheck: lastUpdateCheck ?? this.lastUpdateCheck,
      dateAddedToLibrary: dateAddedToLibrary ?? this.dateAddedToLibrary,
      unreadCount: unreadCount ?? this.unreadCount,
      lastReadChapterId: lastReadChapterId ?? this.lastReadChapterId,
      isManga: isManga ?? this.isManga,
      chapterPrefs: chapterPrefs ?? this.chapterPrefs,
      fetchInterval: fetchInterval ?? this.fetchInterval,
      nextUpdate: nextUpdate ?? this.nextUpdate,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (url.present) {
      map['url'] = Variable<String>(url.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (author.present) {
      map['author'] = Variable<String>(author.value);
    }
    if (artist.present) {
      map['artist'] = Variable<String>(artist.value);
    }
    if (coverUrl.present) {
      map['cover_url'] = Variable<String>(coverUrl.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (language.present) {
      map['language'] = Variable<String>(language.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (genres.present) {
      map['genres'] = Variable<String>(genres.value);
    }
    if (inLibrary.present) {
      map['in_library'] = Variable<bool>(inLibrary.value);
    }
    if (dateAdded.present) {
      map['date_added'] = Variable<DateTime>(dateAdded.value);
    }
    if (lastUpdateCheck.present) {
      map['last_update_check'] = Variable<DateTime>(lastUpdateCheck.value);
    }
    if (dateAddedToLibrary.present) {
      map['date_added_to_library'] = Variable<DateTime>(
        dateAddedToLibrary.value,
      );
    }
    if (unreadCount.present) {
      map['unread_count'] = Variable<int>(unreadCount.value);
    }
    if (lastReadChapterId.present) {
      map['last_read_chapter_id'] = Variable<int>(lastReadChapterId.value);
    }
    if (isManga.present) {
      map['is_manga'] = Variable<bool>(isManga.value);
    }
    if (chapterPrefs.present) {
      map['chapter_prefs'] = Variable<String>(chapterPrefs.value);
    }
    if (fetchInterval.present) {
      map['fetch_interval'] = Variable<int>(fetchInterval.value);
    }
    if (nextUpdate.present) {
      map['next_update'] = Variable<DateTime>(nextUpdate.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NovelsCompanion(')
          ..write('id: $id, ')
          ..write('sourceId: $sourceId, ')
          ..write('url: $url, ')
          ..write('title: $title, ')
          ..write('author: $author, ')
          ..write('artist: $artist, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('description: $description, ')
          ..write('language: $language, ')
          ..write('status: $status, ')
          ..write('genres: $genres, ')
          ..write('inLibrary: $inLibrary, ')
          ..write('dateAdded: $dateAdded, ')
          ..write('lastUpdateCheck: $lastUpdateCheck, ')
          ..write('dateAddedToLibrary: $dateAddedToLibrary, ')
          ..write('unreadCount: $unreadCount, ')
          ..write('lastReadChapterId: $lastReadChapterId, ')
          ..write('isManga: $isManga, ')
          ..write('chapterPrefs: $chapterPrefs, ')
          ..write('fetchInterval: $fetchInterval, ')
          ..write('nextUpdate: $nextUpdate')
          ..write(')'))
        .toString();
  }
}

class $ChaptersTable extends Chapters
    with TableInfo<$ChaptersTable, ChapterEntity> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ChaptersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _novelIdMeta = const VerificationMeta(
    'novelId',
  );
  @override
  late final GeneratedColumn<int> novelId = GeneratedColumn<int>(
    'novel_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES novels (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _urlMeta = const VerificationMeta('url');
  @override
  late final GeneratedColumn<String> url = GeneratedColumn<String>(
    'url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _chapterNumberMeta = const VerificationMeta(
    'chapterNumber',
  );
  @override
  late final GeneratedColumn<double> chapterNumber = GeneratedColumn<double>(
    'chapter_number',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dateUploadMeta = const VerificationMeta(
    'dateUpload',
  );
  @override
  late final GeneratedColumn<DateTime> dateUpload = GeneratedColumn<DateTime>(
    'date_upload',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isReadMeta = const VerificationMeta('isRead');
  @override
  late final GeneratedColumn<bool> isRead = GeneratedColumn<bool>(
    'is_read',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_read" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isBookmarkedMeta = const VerificationMeta(
    'isBookmarked',
  );
  @override
  late final GeneratedColumn<bool> isBookmarked = GeneratedColumn<bool>(
    'is_bookmarked',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_bookmarked" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _scrollPositionMeta = const VerificationMeta(
    'scrollPosition',
  );
  @override
  late final GeneratedColumn<double> scrollPosition = GeneratedColumn<double>(
    'scroll_position',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.0),
  );
  static const VerificationMeta _lastReadAtMeta = const VerificationMeta(
    'lastReadAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastReadAt = GeneratedColumn<DateTime>(
    'last_read_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceOrderMeta = const VerificationMeta(
    'sourceOrder',
  );
  @override
  late final GeneratedColumn<int> sourceOrder = GeneratedColumn<int>(
    'source_order',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dateFetchMeta = const VerificationMeta(
    'dateFetch',
  );
  @override
  late final GeneratedColumn<DateTime> dateFetch = GeneratedColumn<DateTime>(
    'date_fetch',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    novelId,
    url,
    name,
    chapterNumber,
    dateUpload,
    isRead,
    isBookmarked,
    scrollPosition,
    lastReadAt,
    sourceOrder,
    dateFetch,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'chapters';
  @override
  VerificationContext validateIntegrity(
    Insertable<ChapterEntity> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('novel_id')) {
      context.handle(
        _novelIdMeta,
        novelId.isAcceptableOrUnknown(data['novel_id']!, _novelIdMeta),
      );
    } else if (isInserting) {
      context.missing(_novelIdMeta);
    }
    if (data.containsKey('url')) {
      context.handle(
        _urlMeta,
        url.isAcceptableOrUnknown(data['url']!, _urlMeta),
      );
    } else if (isInserting) {
      context.missing(_urlMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('chapter_number')) {
      context.handle(
        _chapterNumberMeta,
        chapterNumber.isAcceptableOrUnknown(
          data['chapter_number']!,
          _chapterNumberMeta,
        ),
      );
    }
    if (data.containsKey('date_upload')) {
      context.handle(
        _dateUploadMeta,
        dateUpload.isAcceptableOrUnknown(data['date_upload']!, _dateUploadMeta),
      );
    }
    if (data.containsKey('is_read')) {
      context.handle(
        _isReadMeta,
        isRead.isAcceptableOrUnknown(data['is_read']!, _isReadMeta),
      );
    }
    if (data.containsKey('is_bookmarked')) {
      context.handle(
        _isBookmarkedMeta,
        isBookmarked.isAcceptableOrUnknown(
          data['is_bookmarked']!,
          _isBookmarkedMeta,
        ),
      );
    }
    if (data.containsKey('scroll_position')) {
      context.handle(
        _scrollPositionMeta,
        scrollPosition.isAcceptableOrUnknown(
          data['scroll_position']!,
          _scrollPositionMeta,
        ),
      );
    }
    if (data.containsKey('last_read_at')) {
      context.handle(
        _lastReadAtMeta,
        lastReadAt.isAcceptableOrUnknown(
          data['last_read_at']!,
          _lastReadAtMeta,
        ),
      );
    }
    if (data.containsKey('source_order')) {
      context.handle(
        _sourceOrderMeta,
        sourceOrder.isAcceptableOrUnknown(
          data['source_order']!,
          _sourceOrderMeta,
        ),
      );
    }
    if (data.containsKey('date_fetch')) {
      context.handle(
        _dateFetchMeta,
        dateFetch.isAcceptableOrUnknown(data['date_fetch']!, _dateFetchMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {novelId, url},
  ];
  @override
  ChapterEntity map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ChapterEntity(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      novelId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}novel_id'],
      )!,
      url: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}url'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      chapterNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}chapter_number'],
      ),
      dateUpload: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}date_upload'],
      ),
      isRead: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_read'],
      )!,
      isBookmarked: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_bookmarked'],
      )!,
      scrollPosition: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}scroll_position'],
      )!,
      lastReadAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_read_at'],
      ),
      sourceOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}source_order'],
      ),
      dateFetch: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}date_fetch'],
      ),
    );
  }

  @override
  $ChaptersTable createAlias(String alias) {
    return $ChaptersTable(attachedDatabase, alias);
  }
}

class ChapterEntity extends DataClass implements Insertable<ChapterEntity> {
  final int id;
  final int novelId;
  final String url;
  final String name;
  final double? chapterNumber;
  final DateTime? dateUpload;
  final bool isRead;
  final bool isBookmarked;

  /// Paragraph index + intra-paragraph fraction encoded as a single
  /// double — see ARCHITECTURE.md §19.2. Stored as 0.0 until first read.
  final double scrollPosition;
  final DateTime? lastReadAt;

  /// Order returned by the source — preserve so chapter list doesn't
  /// re-sort after a refresh fetches more.
  final int? sourceOrder;

  /// When this chapter row was FIRST inserted (set on insert, preserved
  /// across re-fetch upserts). The Updates feed uses this — not the
  /// source-provided `dateUpload`, which is frequently null for sources
  /// that publish relative dates (e.g. Arabic "منذ يومين") — to tell a
  /// freshly-appeared chapter from the backlog.
  final DateTime? dateFetch;
  const ChapterEntity({
    required this.id,
    required this.novelId,
    required this.url,
    required this.name,
    this.chapterNumber,
    this.dateUpload,
    required this.isRead,
    required this.isBookmarked,
    required this.scrollPosition,
    this.lastReadAt,
    this.sourceOrder,
    this.dateFetch,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['novel_id'] = Variable<int>(novelId);
    map['url'] = Variable<String>(url);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || chapterNumber != null) {
      map['chapter_number'] = Variable<double>(chapterNumber);
    }
    if (!nullToAbsent || dateUpload != null) {
      map['date_upload'] = Variable<DateTime>(dateUpload);
    }
    map['is_read'] = Variable<bool>(isRead);
    map['is_bookmarked'] = Variable<bool>(isBookmarked);
    map['scroll_position'] = Variable<double>(scrollPosition);
    if (!nullToAbsent || lastReadAt != null) {
      map['last_read_at'] = Variable<DateTime>(lastReadAt);
    }
    if (!nullToAbsent || sourceOrder != null) {
      map['source_order'] = Variable<int>(sourceOrder);
    }
    if (!nullToAbsent || dateFetch != null) {
      map['date_fetch'] = Variable<DateTime>(dateFetch);
    }
    return map;
  }

  ChaptersCompanion toCompanion(bool nullToAbsent) {
    return ChaptersCompanion(
      id: Value(id),
      novelId: Value(novelId),
      url: Value(url),
      name: Value(name),
      chapterNumber: chapterNumber == null && nullToAbsent
          ? const Value.absent()
          : Value(chapterNumber),
      dateUpload: dateUpload == null && nullToAbsent
          ? const Value.absent()
          : Value(dateUpload),
      isRead: Value(isRead),
      isBookmarked: Value(isBookmarked),
      scrollPosition: Value(scrollPosition),
      lastReadAt: lastReadAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastReadAt),
      sourceOrder: sourceOrder == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceOrder),
      dateFetch: dateFetch == null && nullToAbsent
          ? const Value.absent()
          : Value(dateFetch),
    );
  }

  factory ChapterEntity.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ChapterEntity(
      id: serializer.fromJson<int>(json['id']),
      novelId: serializer.fromJson<int>(json['novelId']),
      url: serializer.fromJson<String>(json['url']),
      name: serializer.fromJson<String>(json['name']),
      chapterNumber: serializer.fromJson<double?>(json['chapterNumber']),
      dateUpload: serializer.fromJson<DateTime?>(json['dateUpload']),
      isRead: serializer.fromJson<bool>(json['isRead']),
      isBookmarked: serializer.fromJson<bool>(json['isBookmarked']),
      scrollPosition: serializer.fromJson<double>(json['scrollPosition']),
      lastReadAt: serializer.fromJson<DateTime?>(json['lastReadAt']),
      sourceOrder: serializer.fromJson<int?>(json['sourceOrder']),
      dateFetch: serializer.fromJson<DateTime?>(json['dateFetch']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'novelId': serializer.toJson<int>(novelId),
      'url': serializer.toJson<String>(url),
      'name': serializer.toJson<String>(name),
      'chapterNumber': serializer.toJson<double?>(chapterNumber),
      'dateUpload': serializer.toJson<DateTime?>(dateUpload),
      'isRead': serializer.toJson<bool>(isRead),
      'isBookmarked': serializer.toJson<bool>(isBookmarked),
      'scrollPosition': serializer.toJson<double>(scrollPosition),
      'lastReadAt': serializer.toJson<DateTime?>(lastReadAt),
      'sourceOrder': serializer.toJson<int?>(sourceOrder),
      'dateFetch': serializer.toJson<DateTime?>(dateFetch),
    };
  }

  ChapterEntity copyWith({
    int? id,
    int? novelId,
    String? url,
    String? name,
    Value<double?> chapterNumber = const Value.absent(),
    Value<DateTime?> dateUpload = const Value.absent(),
    bool? isRead,
    bool? isBookmarked,
    double? scrollPosition,
    Value<DateTime?> lastReadAt = const Value.absent(),
    Value<int?> sourceOrder = const Value.absent(),
    Value<DateTime?> dateFetch = const Value.absent(),
  }) => ChapterEntity(
    id: id ?? this.id,
    novelId: novelId ?? this.novelId,
    url: url ?? this.url,
    name: name ?? this.name,
    chapterNumber: chapterNumber.present
        ? chapterNumber.value
        : this.chapterNumber,
    dateUpload: dateUpload.present ? dateUpload.value : this.dateUpload,
    isRead: isRead ?? this.isRead,
    isBookmarked: isBookmarked ?? this.isBookmarked,
    scrollPosition: scrollPosition ?? this.scrollPosition,
    lastReadAt: lastReadAt.present ? lastReadAt.value : this.lastReadAt,
    sourceOrder: sourceOrder.present ? sourceOrder.value : this.sourceOrder,
    dateFetch: dateFetch.present ? dateFetch.value : this.dateFetch,
  );
  ChapterEntity copyWithCompanion(ChaptersCompanion data) {
    return ChapterEntity(
      id: data.id.present ? data.id.value : this.id,
      novelId: data.novelId.present ? data.novelId.value : this.novelId,
      url: data.url.present ? data.url.value : this.url,
      name: data.name.present ? data.name.value : this.name,
      chapterNumber: data.chapterNumber.present
          ? data.chapterNumber.value
          : this.chapterNumber,
      dateUpload: data.dateUpload.present
          ? data.dateUpload.value
          : this.dateUpload,
      isRead: data.isRead.present ? data.isRead.value : this.isRead,
      isBookmarked: data.isBookmarked.present
          ? data.isBookmarked.value
          : this.isBookmarked,
      scrollPosition: data.scrollPosition.present
          ? data.scrollPosition.value
          : this.scrollPosition,
      lastReadAt: data.lastReadAt.present
          ? data.lastReadAt.value
          : this.lastReadAt,
      sourceOrder: data.sourceOrder.present
          ? data.sourceOrder.value
          : this.sourceOrder,
      dateFetch: data.dateFetch.present ? data.dateFetch.value : this.dateFetch,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ChapterEntity(')
          ..write('id: $id, ')
          ..write('novelId: $novelId, ')
          ..write('url: $url, ')
          ..write('name: $name, ')
          ..write('chapterNumber: $chapterNumber, ')
          ..write('dateUpload: $dateUpload, ')
          ..write('isRead: $isRead, ')
          ..write('isBookmarked: $isBookmarked, ')
          ..write('scrollPosition: $scrollPosition, ')
          ..write('lastReadAt: $lastReadAt, ')
          ..write('sourceOrder: $sourceOrder, ')
          ..write('dateFetch: $dateFetch')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    novelId,
    url,
    name,
    chapterNumber,
    dateUpload,
    isRead,
    isBookmarked,
    scrollPosition,
    lastReadAt,
    sourceOrder,
    dateFetch,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ChapterEntity &&
          other.id == this.id &&
          other.novelId == this.novelId &&
          other.url == this.url &&
          other.name == this.name &&
          other.chapterNumber == this.chapterNumber &&
          other.dateUpload == this.dateUpload &&
          other.isRead == this.isRead &&
          other.isBookmarked == this.isBookmarked &&
          other.scrollPosition == this.scrollPosition &&
          other.lastReadAt == this.lastReadAt &&
          other.sourceOrder == this.sourceOrder &&
          other.dateFetch == this.dateFetch);
}

class ChaptersCompanion extends UpdateCompanion<ChapterEntity> {
  final Value<int> id;
  final Value<int> novelId;
  final Value<String> url;
  final Value<String> name;
  final Value<double?> chapterNumber;
  final Value<DateTime?> dateUpload;
  final Value<bool> isRead;
  final Value<bool> isBookmarked;
  final Value<double> scrollPosition;
  final Value<DateTime?> lastReadAt;
  final Value<int?> sourceOrder;
  final Value<DateTime?> dateFetch;
  const ChaptersCompanion({
    this.id = const Value.absent(),
    this.novelId = const Value.absent(),
    this.url = const Value.absent(),
    this.name = const Value.absent(),
    this.chapterNumber = const Value.absent(),
    this.dateUpload = const Value.absent(),
    this.isRead = const Value.absent(),
    this.isBookmarked = const Value.absent(),
    this.scrollPosition = const Value.absent(),
    this.lastReadAt = const Value.absent(),
    this.sourceOrder = const Value.absent(),
    this.dateFetch = const Value.absent(),
  });
  ChaptersCompanion.insert({
    this.id = const Value.absent(),
    required int novelId,
    required String url,
    required String name,
    this.chapterNumber = const Value.absent(),
    this.dateUpload = const Value.absent(),
    this.isRead = const Value.absent(),
    this.isBookmarked = const Value.absent(),
    this.scrollPosition = const Value.absent(),
    this.lastReadAt = const Value.absent(),
    this.sourceOrder = const Value.absent(),
    this.dateFetch = const Value.absent(),
  }) : novelId = Value(novelId),
       url = Value(url),
       name = Value(name);
  static Insertable<ChapterEntity> custom({
    Expression<int>? id,
    Expression<int>? novelId,
    Expression<String>? url,
    Expression<String>? name,
    Expression<double>? chapterNumber,
    Expression<DateTime>? dateUpload,
    Expression<bool>? isRead,
    Expression<bool>? isBookmarked,
    Expression<double>? scrollPosition,
    Expression<DateTime>? lastReadAt,
    Expression<int>? sourceOrder,
    Expression<DateTime>? dateFetch,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (novelId != null) 'novel_id': novelId,
      if (url != null) 'url': url,
      if (name != null) 'name': name,
      if (chapterNumber != null) 'chapter_number': chapterNumber,
      if (dateUpload != null) 'date_upload': dateUpload,
      if (isRead != null) 'is_read': isRead,
      if (isBookmarked != null) 'is_bookmarked': isBookmarked,
      if (scrollPosition != null) 'scroll_position': scrollPosition,
      if (lastReadAt != null) 'last_read_at': lastReadAt,
      if (sourceOrder != null) 'source_order': sourceOrder,
      if (dateFetch != null) 'date_fetch': dateFetch,
    });
  }

  ChaptersCompanion copyWith({
    Value<int>? id,
    Value<int>? novelId,
    Value<String>? url,
    Value<String>? name,
    Value<double?>? chapterNumber,
    Value<DateTime?>? dateUpload,
    Value<bool>? isRead,
    Value<bool>? isBookmarked,
    Value<double>? scrollPosition,
    Value<DateTime?>? lastReadAt,
    Value<int?>? sourceOrder,
    Value<DateTime?>? dateFetch,
  }) {
    return ChaptersCompanion(
      id: id ?? this.id,
      novelId: novelId ?? this.novelId,
      url: url ?? this.url,
      name: name ?? this.name,
      chapterNumber: chapterNumber ?? this.chapterNumber,
      dateUpload: dateUpload ?? this.dateUpload,
      isRead: isRead ?? this.isRead,
      isBookmarked: isBookmarked ?? this.isBookmarked,
      scrollPosition: scrollPosition ?? this.scrollPosition,
      lastReadAt: lastReadAt ?? this.lastReadAt,
      sourceOrder: sourceOrder ?? this.sourceOrder,
      dateFetch: dateFetch ?? this.dateFetch,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (novelId.present) {
      map['novel_id'] = Variable<int>(novelId.value);
    }
    if (url.present) {
      map['url'] = Variable<String>(url.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (chapterNumber.present) {
      map['chapter_number'] = Variable<double>(chapterNumber.value);
    }
    if (dateUpload.present) {
      map['date_upload'] = Variable<DateTime>(dateUpload.value);
    }
    if (isRead.present) {
      map['is_read'] = Variable<bool>(isRead.value);
    }
    if (isBookmarked.present) {
      map['is_bookmarked'] = Variable<bool>(isBookmarked.value);
    }
    if (scrollPosition.present) {
      map['scroll_position'] = Variable<double>(scrollPosition.value);
    }
    if (lastReadAt.present) {
      map['last_read_at'] = Variable<DateTime>(lastReadAt.value);
    }
    if (sourceOrder.present) {
      map['source_order'] = Variable<int>(sourceOrder.value);
    }
    if (dateFetch.present) {
      map['date_fetch'] = Variable<DateTime>(dateFetch.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChaptersCompanion(')
          ..write('id: $id, ')
          ..write('novelId: $novelId, ')
          ..write('url: $url, ')
          ..write('name: $name, ')
          ..write('chapterNumber: $chapterNumber, ')
          ..write('dateUpload: $dateUpload, ')
          ..write('isRead: $isRead, ')
          ..write('isBookmarked: $isBookmarked, ')
          ..write('scrollPosition: $scrollPosition, ')
          ..write('lastReadAt: $lastReadAt, ')
          ..write('sourceOrder: $sourceOrder, ')
          ..write('dateFetch: $dateFetch')
          ..write(')'))
        .toString();
  }
}

class $PluginsTable extends Plugins
    with TableInfo<$PluginsTable, PluginEntity> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PluginsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _languageMeta = const VerificationMeta(
    'language',
  );
  @override
  late final GeneratedColumn<String> language = GeneratedColumn<String>(
    'language',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<String> version = GeneratedColumn<String>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _repoUrlMeta = const VerificationMeta(
    'repoUrl',
  );
  @override
  late final GeneratedColumn<String> repoUrl = GeneratedColumn<String>(
    'repo_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _jsCodeMeta = const VerificationMeta('jsCode');
  @override
  late final GeneratedColumn<String> jsCode = GeneratedColumn<String>(
    'js_code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _iconPathMeta = const VerificationMeta(
    'iconPath',
  );
  @override
  late final GeneratedColumn<String> iconPath = GeneratedColumn<String>(
    'icon_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isNsfwMeta = const VerificationMeta('isNsfw');
  @override
  late final GeneratedColumn<bool> isNsfw = GeneratedColumn<bool>(
    'is_nsfw',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_nsfw" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _installedAtMeta = const VerificationMeta(
    'installedAt',
  );
  @override
  late final GeneratedColumn<DateTime> installedAt = GeneratedColumn<DateTime>(
    'installed_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    language,
    version,
    repoUrl,
    jsCode,
    iconPath,
    isNsfw,
    installedAt,
    enabled,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'plugins';
  @override
  VerificationContext validateIntegrity(
    Insertable<PluginEntity> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('language')) {
      context.handle(
        _languageMeta,
        language.isAcceptableOrUnknown(data['language']!, _languageMeta),
      );
    } else if (isInserting) {
      context.missing(_languageMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    } else if (isInserting) {
      context.missing(_versionMeta);
    }
    if (data.containsKey('repo_url')) {
      context.handle(
        _repoUrlMeta,
        repoUrl.isAcceptableOrUnknown(data['repo_url']!, _repoUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_repoUrlMeta);
    }
    if (data.containsKey('js_code')) {
      context.handle(
        _jsCodeMeta,
        jsCode.isAcceptableOrUnknown(data['js_code']!, _jsCodeMeta),
      );
    } else if (isInserting) {
      context.missing(_jsCodeMeta);
    }
    if (data.containsKey('icon_path')) {
      context.handle(
        _iconPathMeta,
        iconPath.isAcceptableOrUnknown(data['icon_path']!, _iconPathMeta),
      );
    }
    if (data.containsKey('is_nsfw')) {
      context.handle(
        _isNsfwMeta,
        isNsfw.isAcceptableOrUnknown(data['is_nsfw']!, _isNsfwMeta),
      );
    }
    if (data.containsKey('installed_at')) {
      context.handle(
        _installedAtMeta,
        installedAt.isAcceptableOrUnknown(
          data['installed_at']!,
          _installedAtMeta,
        ),
      );
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PluginEntity map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PluginEntity(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      language: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}language'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}version'],
      )!,
      repoUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}repo_url'],
      )!,
      jsCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}js_code'],
      )!,
      iconPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon_path'],
      ),
      isNsfw: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_nsfw'],
      )!,
      installedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}installed_at'],
      ),
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
    );
  }

  @override
  $PluginsTable createAlias(String alias) {
    return $PluginsTable(attachedDatabase, alias);
  }
}

class PluginEntity extends DataClass implements Insertable<PluginEntity> {
  final String id;
  final String name;
  final String language;
  final String version;

  /// Where the plugin came from — used for updates and re-install on restore.
  final String repoUrl;

  /// Source code itself. Re-fetchable from `repoUrl` so backups can omit it.
  final String jsCode;
  final String? iconPath;
  final bool isNsfw;
  final DateTime? installedAt;

  /// User can disable without uninstalling — keeps library novels usable
  /// while pausing the source.
  final bool enabled;
  const PluginEntity({
    required this.id,
    required this.name,
    required this.language,
    required this.version,
    required this.repoUrl,
    required this.jsCode,
    this.iconPath,
    required this.isNsfw,
    this.installedAt,
    required this.enabled,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['language'] = Variable<String>(language);
    map['version'] = Variable<String>(version);
    map['repo_url'] = Variable<String>(repoUrl);
    map['js_code'] = Variable<String>(jsCode);
    if (!nullToAbsent || iconPath != null) {
      map['icon_path'] = Variable<String>(iconPath);
    }
    map['is_nsfw'] = Variable<bool>(isNsfw);
    if (!nullToAbsent || installedAt != null) {
      map['installed_at'] = Variable<DateTime>(installedAt);
    }
    map['enabled'] = Variable<bool>(enabled);
    return map;
  }

  PluginsCompanion toCompanion(bool nullToAbsent) {
    return PluginsCompanion(
      id: Value(id),
      name: Value(name),
      language: Value(language),
      version: Value(version),
      repoUrl: Value(repoUrl),
      jsCode: Value(jsCode),
      iconPath: iconPath == null && nullToAbsent
          ? const Value.absent()
          : Value(iconPath),
      isNsfw: Value(isNsfw),
      installedAt: installedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(installedAt),
      enabled: Value(enabled),
    );
  }

  factory PluginEntity.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PluginEntity(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      language: serializer.fromJson<String>(json['language']),
      version: serializer.fromJson<String>(json['version']),
      repoUrl: serializer.fromJson<String>(json['repoUrl']),
      jsCode: serializer.fromJson<String>(json['jsCode']),
      iconPath: serializer.fromJson<String?>(json['iconPath']),
      isNsfw: serializer.fromJson<bool>(json['isNsfw']),
      installedAt: serializer.fromJson<DateTime?>(json['installedAt']),
      enabled: serializer.fromJson<bool>(json['enabled']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'language': serializer.toJson<String>(language),
      'version': serializer.toJson<String>(version),
      'repoUrl': serializer.toJson<String>(repoUrl),
      'jsCode': serializer.toJson<String>(jsCode),
      'iconPath': serializer.toJson<String?>(iconPath),
      'isNsfw': serializer.toJson<bool>(isNsfw),
      'installedAt': serializer.toJson<DateTime?>(installedAt),
      'enabled': serializer.toJson<bool>(enabled),
    };
  }

  PluginEntity copyWith({
    String? id,
    String? name,
    String? language,
    String? version,
    String? repoUrl,
    String? jsCode,
    Value<String?> iconPath = const Value.absent(),
    bool? isNsfw,
    Value<DateTime?> installedAt = const Value.absent(),
    bool? enabled,
  }) => PluginEntity(
    id: id ?? this.id,
    name: name ?? this.name,
    language: language ?? this.language,
    version: version ?? this.version,
    repoUrl: repoUrl ?? this.repoUrl,
    jsCode: jsCode ?? this.jsCode,
    iconPath: iconPath.present ? iconPath.value : this.iconPath,
    isNsfw: isNsfw ?? this.isNsfw,
    installedAt: installedAt.present ? installedAt.value : this.installedAt,
    enabled: enabled ?? this.enabled,
  );
  PluginEntity copyWithCompanion(PluginsCompanion data) {
    return PluginEntity(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      language: data.language.present ? data.language.value : this.language,
      version: data.version.present ? data.version.value : this.version,
      repoUrl: data.repoUrl.present ? data.repoUrl.value : this.repoUrl,
      jsCode: data.jsCode.present ? data.jsCode.value : this.jsCode,
      iconPath: data.iconPath.present ? data.iconPath.value : this.iconPath,
      isNsfw: data.isNsfw.present ? data.isNsfw.value : this.isNsfw,
      installedAt: data.installedAt.present
          ? data.installedAt.value
          : this.installedAt,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PluginEntity(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('language: $language, ')
          ..write('version: $version, ')
          ..write('repoUrl: $repoUrl, ')
          ..write('jsCode: $jsCode, ')
          ..write('iconPath: $iconPath, ')
          ..write('isNsfw: $isNsfw, ')
          ..write('installedAt: $installedAt, ')
          ..write('enabled: $enabled')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    language,
    version,
    repoUrl,
    jsCode,
    iconPath,
    isNsfw,
    installedAt,
    enabled,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PluginEntity &&
          other.id == this.id &&
          other.name == this.name &&
          other.language == this.language &&
          other.version == this.version &&
          other.repoUrl == this.repoUrl &&
          other.jsCode == this.jsCode &&
          other.iconPath == this.iconPath &&
          other.isNsfw == this.isNsfw &&
          other.installedAt == this.installedAt &&
          other.enabled == this.enabled);
}

class PluginsCompanion extends UpdateCompanion<PluginEntity> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> language;
  final Value<String> version;
  final Value<String> repoUrl;
  final Value<String> jsCode;
  final Value<String?> iconPath;
  final Value<bool> isNsfw;
  final Value<DateTime?> installedAt;
  final Value<bool> enabled;
  final Value<int> rowid;
  const PluginsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.language = const Value.absent(),
    this.version = const Value.absent(),
    this.repoUrl = const Value.absent(),
    this.jsCode = const Value.absent(),
    this.iconPath = const Value.absent(),
    this.isNsfw = const Value.absent(),
    this.installedAt = const Value.absent(),
    this.enabled = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PluginsCompanion.insert({
    required String id,
    required String name,
    required String language,
    required String version,
    required String repoUrl,
    required String jsCode,
    this.iconPath = const Value.absent(),
    this.isNsfw = const Value.absent(),
    this.installedAt = const Value.absent(),
    this.enabled = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       language = Value(language),
       version = Value(version),
       repoUrl = Value(repoUrl),
       jsCode = Value(jsCode);
  static Insertable<PluginEntity> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? language,
    Expression<String>? version,
    Expression<String>? repoUrl,
    Expression<String>? jsCode,
    Expression<String>? iconPath,
    Expression<bool>? isNsfw,
    Expression<DateTime>? installedAt,
    Expression<bool>? enabled,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (language != null) 'language': language,
      if (version != null) 'version': version,
      if (repoUrl != null) 'repo_url': repoUrl,
      if (jsCode != null) 'js_code': jsCode,
      if (iconPath != null) 'icon_path': iconPath,
      if (isNsfw != null) 'is_nsfw': isNsfw,
      if (installedAt != null) 'installed_at': installedAt,
      if (enabled != null) 'enabled': enabled,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PluginsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? language,
    Value<String>? version,
    Value<String>? repoUrl,
    Value<String>? jsCode,
    Value<String?>? iconPath,
    Value<bool>? isNsfw,
    Value<DateTime?>? installedAt,
    Value<bool>? enabled,
    Value<int>? rowid,
  }) {
    return PluginsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      language: language ?? this.language,
      version: version ?? this.version,
      repoUrl: repoUrl ?? this.repoUrl,
      jsCode: jsCode ?? this.jsCode,
      iconPath: iconPath ?? this.iconPath,
      isNsfw: isNsfw ?? this.isNsfw,
      installedAt: installedAt ?? this.installedAt,
      enabled: enabled ?? this.enabled,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (language.present) {
      map['language'] = Variable<String>(language.value);
    }
    if (version.present) {
      map['version'] = Variable<String>(version.value);
    }
    if (repoUrl.present) {
      map['repo_url'] = Variable<String>(repoUrl.value);
    }
    if (jsCode.present) {
      map['js_code'] = Variable<String>(jsCode.value);
    }
    if (iconPath.present) {
      map['icon_path'] = Variable<String>(iconPath.value);
    }
    if (isNsfw.present) {
      map['is_nsfw'] = Variable<bool>(isNsfw.value);
    }
    if (installedAt.present) {
      map['installed_at'] = Variable<DateTime>(installedAt.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PluginsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('language: $language, ')
          ..write('version: $version, ')
          ..write('repoUrl: $repoUrl, ')
          ..write('jsCode: $jsCode, ')
          ..write('iconPath: $iconPath, ')
          ..write('isNsfw: $isNsfw, ')
          ..write('installedAt: $installedAt, ')
          ..write('enabled: $enabled, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PluginReposTable extends PluginRepos
    with TableInfo<$PluginReposTable, PluginRepoEntity> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PluginReposTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _urlMeta = const VerificationMeta('url');
  @override
  late final GeneratedColumn<String> url = GeneratedColumn<String>(
    'url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _lastSyncedAtMeta = const VerificationMeta(
    'lastSyncedAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastSyncedAt = GeneratedColumn<DateTime>(
    'last_synced_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _localizedNamesMeta = const VerificationMeta(
    'localizedNames',
  );
  @override
  late final GeneratedColumn<String> localizedNames = GeneratedColumn<String>(
    'localized_names',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    url,
    lastSyncedAt,
    enabled,
    localizedNames,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'plugin_repos';
  @override
  VerificationContext validateIntegrity(
    Insertable<PluginRepoEntity> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    }
    if (data.containsKey('url')) {
      context.handle(
        _urlMeta,
        url.isAcceptableOrUnknown(data['url']!, _urlMeta),
      );
    } else if (isInserting) {
      context.missing(_urlMeta);
    }
    if (data.containsKey('last_synced_at')) {
      context.handle(
        _lastSyncedAtMeta,
        lastSyncedAt.isAcceptableOrUnknown(
          data['last_synced_at']!,
          _lastSyncedAtMeta,
        ),
      );
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    if (data.containsKey('localized_names')) {
      context.handle(
        _localizedNamesMeta,
        localizedNames.isAcceptableOrUnknown(
          data['localized_names']!,
          _localizedNamesMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PluginRepoEntity map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PluginRepoEntity(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      ),
      url: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}url'],
      )!,
      lastSyncedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_synced_at'],
      ),
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
      localizedNames: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}localized_names'],
      ),
    );
  }

  @override
  $PluginReposTable createAlias(String alias) {
    return $PluginReposTable(attachedDatabase, alias);
  }
}

class PluginRepoEntity extends DataClass
    implements Insertable<PluginRepoEntity> {
  final int id;
  final String? name;
  final String url;
  final DateTime? lastSyncedAt;
  final bool enabled;

  /// The repository's per-language names, from the manifest's optional
  /// `repo.names`, as a JSON object (language code → name); null when it
  /// gave none. See `plugin_repos/data/repo_names.dart`.
  final String? localizedNames;
  const PluginRepoEntity({
    required this.id,
    this.name,
    required this.url,
    this.lastSyncedAt,
    required this.enabled,
    this.localizedNames,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    if (!nullToAbsent || name != null) {
      map['name'] = Variable<String>(name);
    }
    map['url'] = Variable<String>(url);
    if (!nullToAbsent || lastSyncedAt != null) {
      map['last_synced_at'] = Variable<DateTime>(lastSyncedAt);
    }
    map['enabled'] = Variable<bool>(enabled);
    if (!nullToAbsent || localizedNames != null) {
      map['localized_names'] = Variable<String>(localizedNames);
    }
    return map;
  }

  PluginReposCompanion toCompanion(bool nullToAbsent) {
    return PluginReposCompanion(
      id: Value(id),
      name: name == null && nullToAbsent ? const Value.absent() : Value(name),
      url: Value(url),
      lastSyncedAt: lastSyncedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastSyncedAt),
      enabled: Value(enabled),
      localizedNames: localizedNames == null && nullToAbsent
          ? const Value.absent()
          : Value(localizedNames),
    );
  }

  factory PluginRepoEntity.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PluginRepoEntity(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String?>(json['name']),
      url: serializer.fromJson<String>(json['url']),
      lastSyncedAt: serializer.fromJson<DateTime?>(json['lastSyncedAt']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      localizedNames: serializer.fromJson<String?>(json['localizedNames']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String?>(name),
      'url': serializer.toJson<String>(url),
      'lastSyncedAt': serializer.toJson<DateTime?>(lastSyncedAt),
      'enabled': serializer.toJson<bool>(enabled),
      'localizedNames': serializer.toJson<String?>(localizedNames),
    };
  }

  PluginRepoEntity copyWith({
    int? id,
    Value<String?> name = const Value.absent(),
    String? url,
    Value<DateTime?> lastSyncedAt = const Value.absent(),
    bool? enabled,
    Value<String?> localizedNames = const Value.absent(),
  }) => PluginRepoEntity(
    id: id ?? this.id,
    name: name.present ? name.value : this.name,
    url: url ?? this.url,
    lastSyncedAt: lastSyncedAt.present ? lastSyncedAt.value : this.lastSyncedAt,
    enabled: enabled ?? this.enabled,
    localizedNames: localizedNames.present
        ? localizedNames.value
        : this.localizedNames,
  );
  PluginRepoEntity copyWithCompanion(PluginReposCompanion data) {
    return PluginRepoEntity(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      url: data.url.present ? data.url.value : this.url,
      lastSyncedAt: data.lastSyncedAt.present
          ? data.lastSyncedAt.value
          : this.lastSyncedAt,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      localizedNames: data.localizedNames.present
          ? data.localizedNames.value
          : this.localizedNames,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PluginRepoEntity(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('url: $url, ')
          ..write('lastSyncedAt: $lastSyncedAt, ')
          ..write('enabled: $enabled, ')
          ..write('localizedNames: $localizedNames')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, name, url, lastSyncedAt, enabled, localizedNames);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PluginRepoEntity &&
          other.id == this.id &&
          other.name == this.name &&
          other.url == this.url &&
          other.lastSyncedAt == this.lastSyncedAt &&
          other.enabled == this.enabled &&
          other.localizedNames == this.localizedNames);
}

class PluginReposCompanion extends UpdateCompanion<PluginRepoEntity> {
  final Value<int> id;
  final Value<String?> name;
  final Value<String> url;
  final Value<DateTime?> lastSyncedAt;
  final Value<bool> enabled;
  final Value<String?> localizedNames;
  const PluginReposCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.url = const Value.absent(),
    this.lastSyncedAt = const Value.absent(),
    this.enabled = const Value.absent(),
    this.localizedNames = const Value.absent(),
  });
  PluginReposCompanion.insert({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    required String url,
    this.lastSyncedAt = const Value.absent(),
    this.enabled = const Value.absent(),
    this.localizedNames = const Value.absent(),
  }) : url = Value(url);
  static Insertable<PluginRepoEntity> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? url,
    Expression<DateTime>? lastSyncedAt,
    Expression<bool>? enabled,
    Expression<String>? localizedNames,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (url != null) 'url': url,
      if (lastSyncedAt != null) 'last_synced_at': lastSyncedAt,
      if (enabled != null) 'enabled': enabled,
      if (localizedNames != null) 'localized_names': localizedNames,
    });
  }

  PluginReposCompanion copyWith({
    Value<int>? id,
    Value<String?>? name,
    Value<String>? url,
    Value<DateTime?>? lastSyncedAt,
    Value<bool>? enabled,
    Value<String?>? localizedNames,
  }) {
    return PluginReposCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      url: url ?? this.url,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      enabled: enabled ?? this.enabled,
      localizedNames: localizedNames ?? this.localizedNames,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (url.present) {
      map['url'] = Variable<String>(url.value);
    }
    if (lastSyncedAt.present) {
      map['last_synced_at'] = Variable<DateTime>(lastSyncedAt.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (localizedNames.present) {
      map['localized_names'] = Variable<String>(localizedNames.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PluginReposCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('url: $url, ')
          ..write('lastSyncedAt: $lastSyncedAt, ')
          ..write('enabled: $enabled, ')
          ..write('localizedNames: $localizedNames')
          ..write(')'))
        .toString();
  }
}

class $CategoriesTable extends Categories
    with TableInfo<$CategoriesTable, CategoryEntity> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CategoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, sortOrder];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'categories';
  @override
  VerificationContext validateIntegrity(
    Insertable<CategoryEntity> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CategoryEntity map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CategoryEntity(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $CategoriesTable createAlias(String alias) {
    return $CategoriesTable(attachedDatabase, alias);
  }
}

class CategoryEntity extends DataClass implements Insertable<CategoryEntity> {
  final int id;
  final String name;
  final int sortOrder;
  const CategoryEntity({
    required this.id,
    required this.name,
    required this.sortOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['sort_order'] = Variable<int>(sortOrder);
    return map;
  }

  CategoriesCompanion toCompanion(bool nullToAbsent) {
    return CategoriesCompanion(
      id: Value(id),
      name: Value(name),
      sortOrder: Value(sortOrder),
    );
  }

  factory CategoryEntity.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CategoryEntity(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'sortOrder': serializer.toJson<int>(sortOrder),
    };
  }

  CategoryEntity copyWith({int? id, String? name, int? sortOrder}) =>
      CategoryEntity(
        id: id ?? this.id,
        name: name ?? this.name,
        sortOrder: sortOrder ?? this.sortOrder,
      );
  CategoryEntity copyWithCompanion(CategoriesCompanion data) {
    return CategoryEntity(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CategoryEntity(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, sortOrder);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CategoryEntity &&
          other.id == this.id &&
          other.name == this.name &&
          other.sortOrder == this.sortOrder);
}

class CategoriesCompanion extends UpdateCompanion<CategoryEntity> {
  final Value<int> id;
  final Value<String> name;
  final Value<int> sortOrder;
  const CategoriesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.sortOrder = const Value.absent(),
  });
  CategoriesCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    this.sortOrder = const Value.absent(),
  }) : name = Value(name);
  static Insertable<CategoryEntity> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<int>? sortOrder,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (sortOrder != null) 'sort_order': sortOrder,
    });
  }

  CategoriesCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<int>? sortOrder,
  }) {
    return CategoriesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CategoriesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }
}

class $NovelCategoriesTable extends NovelCategories
    with TableInfo<$NovelCategoriesTable, NovelCategoryEntity> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NovelCategoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _novelIdMeta = const VerificationMeta(
    'novelId',
  );
  @override
  late final GeneratedColumn<int> novelId = GeneratedColumn<int>(
    'novel_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES novels (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _categoryIdMeta = const VerificationMeta(
    'categoryId',
  );
  @override
  late final GeneratedColumn<int> categoryId = GeneratedColumn<int>(
    'category_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES categories (id) ON DELETE CASCADE',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [novelId, categoryId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'novel_categories';
  @override
  VerificationContext validateIntegrity(
    Insertable<NovelCategoryEntity> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('novel_id')) {
      context.handle(
        _novelIdMeta,
        novelId.isAcceptableOrUnknown(data['novel_id']!, _novelIdMeta),
      );
    } else if (isInserting) {
      context.missing(_novelIdMeta);
    }
    if (data.containsKey('category_id')) {
      context.handle(
        _categoryIdMeta,
        categoryId.isAcceptableOrUnknown(data['category_id']!, _categoryIdMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {novelId, categoryId};
  @override
  NovelCategoryEntity map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NovelCategoryEntity(
      novelId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}novel_id'],
      )!,
      categoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}category_id'],
      )!,
    );
  }

  @override
  $NovelCategoriesTable createAlias(String alias) {
    return $NovelCategoriesTable(attachedDatabase, alias);
  }
}

class NovelCategoryEntity extends DataClass
    implements Insertable<NovelCategoryEntity> {
  final int novelId;
  final int categoryId;
  const NovelCategoryEntity({required this.novelId, required this.categoryId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['novel_id'] = Variable<int>(novelId);
    map['category_id'] = Variable<int>(categoryId);
    return map;
  }

  NovelCategoriesCompanion toCompanion(bool nullToAbsent) {
    return NovelCategoriesCompanion(
      novelId: Value(novelId),
      categoryId: Value(categoryId),
    );
  }

  factory NovelCategoryEntity.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NovelCategoryEntity(
      novelId: serializer.fromJson<int>(json['novelId']),
      categoryId: serializer.fromJson<int>(json['categoryId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'novelId': serializer.toJson<int>(novelId),
      'categoryId': serializer.toJson<int>(categoryId),
    };
  }

  NovelCategoryEntity copyWith({int? novelId, int? categoryId}) =>
      NovelCategoryEntity(
        novelId: novelId ?? this.novelId,
        categoryId: categoryId ?? this.categoryId,
      );
  NovelCategoryEntity copyWithCompanion(NovelCategoriesCompanion data) {
    return NovelCategoryEntity(
      novelId: data.novelId.present ? data.novelId.value : this.novelId,
      categoryId: data.categoryId.present
          ? data.categoryId.value
          : this.categoryId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NovelCategoryEntity(')
          ..write('novelId: $novelId, ')
          ..write('categoryId: $categoryId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(novelId, categoryId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NovelCategoryEntity &&
          other.novelId == this.novelId &&
          other.categoryId == this.categoryId);
}

class NovelCategoriesCompanion extends UpdateCompanion<NovelCategoryEntity> {
  final Value<int> novelId;
  final Value<int> categoryId;
  final Value<int> rowid;
  const NovelCategoriesCompanion({
    this.novelId = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  NovelCategoriesCompanion.insert({
    required int novelId,
    required int categoryId,
    this.rowid = const Value.absent(),
  }) : novelId = Value(novelId),
       categoryId = Value(categoryId);
  static Insertable<NovelCategoryEntity> custom({
    Expression<int>? novelId,
    Expression<int>? categoryId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (novelId != null) 'novel_id': novelId,
      if (categoryId != null) 'category_id': categoryId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  NovelCategoriesCompanion copyWith({
    Value<int>? novelId,
    Value<int>? categoryId,
    Value<int>? rowid,
  }) {
    return NovelCategoriesCompanion(
      novelId: novelId ?? this.novelId,
      categoryId: categoryId ?? this.categoryId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (novelId.present) {
      map['novel_id'] = Variable<int>(novelId.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<int>(categoryId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NovelCategoriesCompanion(')
          ..write('novelId: $novelId, ')
          ..write('categoryId: $categoryId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $HistoryEntriesTable extends HistoryEntries
    with TableInfo<$HistoryEntriesTable, HistoryEntity> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HistoryEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _chapterIdMeta = const VerificationMeta(
    'chapterId',
  );
  @override
  late final GeneratedColumn<int> chapterId = GeneratedColumn<int>(
    'chapter_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES chapters (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _readAtMeta = const VerificationMeta('readAt');
  @override
  late final GeneratedColumn<DateTime> readAt = GeneratedColumn<DateTime>(
    'read_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _readingDurationMsMeta = const VerificationMeta(
    'readingDurationMs',
  );
  @override
  late final GeneratedColumn<int> readingDurationMs = GeneratedColumn<int>(
    'reading_duration_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    chapterId,
    readAt,
    readingDurationMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'history_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<HistoryEntity> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('chapter_id')) {
      context.handle(
        _chapterIdMeta,
        chapterId.isAcceptableOrUnknown(data['chapter_id']!, _chapterIdMeta),
      );
    } else if (isInserting) {
      context.missing(_chapterIdMeta);
    }
    if (data.containsKey('read_at')) {
      context.handle(
        _readAtMeta,
        readAt.isAcceptableOrUnknown(data['read_at']!, _readAtMeta),
      );
    } else if (isInserting) {
      context.missing(_readAtMeta);
    }
    if (data.containsKey('reading_duration_ms')) {
      context.handle(
        _readingDurationMsMeta,
        readingDurationMs.isAcceptableOrUnknown(
          data['reading_duration_ms']!,
          _readingDurationMsMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  HistoryEntity map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return HistoryEntity(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      chapterId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}chapter_id'],
      )!,
      readAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}read_at'],
      )!,
      readingDurationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reading_duration_ms'],
      ),
    );
  }

  @override
  $HistoryEntriesTable createAlias(String alias) {
    return $HistoryEntriesTable(attachedDatabase, alias);
  }
}

class HistoryEntity extends DataClass implements Insertable<HistoryEntity> {
  final int id;
  final int chapterId;
  final DateTime readAt;

  /// Optional analytics value — how long the chapter held focus. Nullable
  /// because some entries (resume mid-chapter) may not have a duration.
  final int? readingDurationMs;
  const HistoryEntity({
    required this.id,
    required this.chapterId,
    required this.readAt,
    this.readingDurationMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['chapter_id'] = Variable<int>(chapterId);
    map['read_at'] = Variable<DateTime>(readAt);
    if (!nullToAbsent || readingDurationMs != null) {
      map['reading_duration_ms'] = Variable<int>(readingDurationMs);
    }
    return map;
  }

  HistoryEntriesCompanion toCompanion(bool nullToAbsent) {
    return HistoryEntriesCompanion(
      id: Value(id),
      chapterId: Value(chapterId),
      readAt: Value(readAt),
      readingDurationMs: readingDurationMs == null && nullToAbsent
          ? const Value.absent()
          : Value(readingDurationMs),
    );
  }

  factory HistoryEntity.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return HistoryEntity(
      id: serializer.fromJson<int>(json['id']),
      chapterId: serializer.fromJson<int>(json['chapterId']),
      readAt: serializer.fromJson<DateTime>(json['readAt']),
      readingDurationMs: serializer.fromJson<int?>(json['readingDurationMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'chapterId': serializer.toJson<int>(chapterId),
      'readAt': serializer.toJson<DateTime>(readAt),
      'readingDurationMs': serializer.toJson<int?>(readingDurationMs),
    };
  }

  HistoryEntity copyWith({
    int? id,
    int? chapterId,
    DateTime? readAt,
    Value<int?> readingDurationMs = const Value.absent(),
  }) => HistoryEntity(
    id: id ?? this.id,
    chapterId: chapterId ?? this.chapterId,
    readAt: readAt ?? this.readAt,
    readingDurationMs: readingDurationMs.present
        ? readingDurationMs.value
        : this.readingDurationMs,
  );
  HistoryEntity copyWithCompanion(HistoryEntriesCompanion data) {
    return HistoryEntity(
      id: data.id.present ? data.id.value : this.id,
      chapterId: data.chapterId.present ? data.chapterId.value : this.chapterId,
      readAt: data.readAt.present ? data.readAt.value : this.readAt,
      readingDurationMs: data.readingDurationMs.present
          ? data.readingDurationMs.value
          : this.readingDurationMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('HistoryEntity(')
          ..write('id: $id, ')
          ..write('chapterId: $chapterId, ')
          ..write('readAt: $readAt, ')
          ..write('readingDurationMs: $readingDurationMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, chapterId, readAt, readingDurationMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is HistoryEntity &&
          other.id == this.id &&
          other.chapterId == this.chapterId &&
          other.readAt == this.readAt &&
          other.readingDurationMs == this.readingDurationMs);
}

class HistoryEntriesCompanion extends UpdateCompanion<HistoryEntity> {
  final Value<int> id;
  final Value<int> chapterId;
  final Value<DateTime> readAt;
  final Value<int?> readingDurationMs;
  const HistoryEntriesCompanion({
    this.id = const Value.absent(),
    this.chapterId = const Value.absent(),
    this.readAt = const Value.absent(),
    this.readingDurationMs = const Value.absent(),
  });
  HistoryEntriesCompanion.insert({
    this.id = const Value.absent(),
    required int chapterId,
    required DateTime readAt,
    this.readingDurationMs = const Value.absent(),
  }) : chapterId = Value(chapterId),
       readAt = Value(readAt);
  static Insertable<HistoryEntity> custom({
    Expression<int>? id,
    Expression<int>? chapterId,
    Expression<DateTime>? readAt,
    Expression<int>? readingDurationMs,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (chapterId != null) 'chapter_id': chapterId,
      if (readAt != null) 'read_at': readAt,
      if (readingDurationMs != null) 'reading_duration_ms': readingDurationMs,
    });
  }

  HistoryEntriesCompanion copyWith({
    Value<int>? id,
    Value<int>? chapterId,
    Value<DateTime>? readAt,
    Value<int?>? readingDurationMs,
  }) {
    return HistoryEntriesCompanion(
      id: id ?? this.id,
      chapterId: chapterId ?? this.chapterId,
      readAt: readAt ?? this.readAt,
      readingDurationMs: readingDurationMs ?? this.readingDurationMs,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (chapterId.present) {
      map['chapter_id'] = Variable<int>(chapterId.value);
    }
    if (readAt.present) {
      map['read_at'] = Variable<DateTime>(readAt.value);
    }
    if (readingDurationMs.present) {
      map['reading_duration_ms'] = Variable<int>(readingDurationMs.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HistoryEntriesCompanion(')
          ..write('id: $id, ')
          ..write('chapterId: $chapterId, ')
          ..write('readAt: $readAt, ')
          ..write('readingDurationMs: $readingDurationMs')
          ..write(')'))
        .toString();
  }
}

class $DownloadsTable extends Downloads
    with TableInfo<$DownloadsTable, DownloadEntity> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DownloadsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _chapterIdMeta = const VerificationMeta(
    'chapterId',
  );
  @override
  late final GeneratedColumn<int> chapterId = GeneratedColumn<int>(
    'chapter_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'UNIQUE REFERENCES chapters (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _localPathMeta = const VerificationMeta(
    'localPath',
  );
  @override
  late final GeneratedColumn<String> localPath = GeneratedColumn<String>(
    'local_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _errorMeta = const VerificationMeta('error');
  @override
  late final GeneratedColumn<String> error = GeneratedColumn<String>(
    'error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _attemptsMeta = const VerificationMeta(
    'attempts',
  );
  @override
  late final GeneratedColumn<int> attempts = GeneratedColumn<int>(
    'attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _queuedAtMeta = const VerificationMeta(
    'queuedAt',
  );
  @override
  late final GeneratedColumn<DateTime> queuedAt = GeneratedColumn<DateTime>(
    'queued_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _completedAtMeta = const VerificationMeta(
    'completedAt',
  );
  @override
  late final GeneratedColumn<DateTime> completedAt = GeneratedColumn<DateTime>(
    'completed_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    chapterId,
    status,
    localPath,
    error,
    attempts,
    queuedAt,
    completedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'downloads';
  @override
  VerificationContext validateIntegrity(
    Insertable<DownloadEntity> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('chapter_id')) {
      context.handle(
        _chapterIdMeta,
        chapterId.isAcceptableOrUnknown(data['chapter_id']!, _chapterIdMeta),
      );
    } else if (isInserting) {
      context.missing(_chapterIdMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('local_path')) {
      context.handle(
        _localPathMeta,
        localPath.isAcceptableOrUnknown(data['local_path']!, _localPathMeta),
      );
    }
    if (data.containsKey('error')) {
      context.handle(
        _errorMeta,
        error.isAcceptableOrUnknown(data['error']!, _errorMeta),
      );
    }
    if (data.containsKey('attempts')) {
      context.handle(
        _attemptsMeta,
        attempts.isAcceptableOrUnknown(data['attempts']!, _attemptsMeta),
      );
    }
    if (data.containsKey('queued_at')) {
      context.handle(
        _queuedAtMeta,
        queuedAt.isAcceptableOrUnknown(data['queued_at']!, _queuedAtMeta),
      );
    }
    if (data.containsKey('completed_at')) {
      context.handle(
        _completedAtMeta,
        completedAt.isAcceptableOrUnknown(
          data['completed_at']!,
          _completedAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DownloadEntity map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DownloadEntity(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      chapterId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}chapter_id'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      localPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_path'],
      ),
      error: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error'],
      ),
      attempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempts'],
      )!,
      queuedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}queued_at'],
      ),
      completedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}completed_at'],
      ),
    );
  }

  @override
  $DownloadsTable createAlias(String alias) {
    return $DownloadsTable(attachedDatabase, alias);
  }
}

class DownloadEntity extends DataClass implements Insertable<DownloadEntity> {
  final int id;
  final int chapterId;

  /// `queued` / `downloading` / `done` / `failed` / `cancelled`.
  final String status;
  final String? localPath;
  final String? error;
  final int attempts;
  final DateTime? queuedAt;
  final DateTime? completedAt;
  const DownloadEntity({
    required this.id,
    required this.chapterId,
    required this.status,
    this.localPath,
    this.error,
    required this.attempts,
    this.queuedAt,
    this.completedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['chapter_id'] = Variable<int>(chapterId);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || localPath != null) {
      map['local_path'] = Variable<String>(localPath);
    }
    if (!nullToAbsent || error != null) {
      map['error'] = Variable<String>(error);
    }
    map['attempts'] = Variable<int>(attempts);
    if (!nullToAbsent || queuedAt != null) {
      map['queued_at'] = Variable<DateTime>(queuedAt);
    }
    if (!nullToAbsent || completedAt != null) {
      map['completed_at'] = Variable<DateTime>(completedAt);
    }
    return map;
  }

  DownloadsCompanion toCompanion(bool nullToAbsent) {
    return DownloadsCompanion(
      id: Value(id),
      chapterId: Value(chapterId),
      status: Value(status),
      localPath: localPath == null && nullToAbsent
          ? const Value.absent()
          : Value(localPath),
      error: error == null && nullToAbsent
          ? const Value.absent()
          : Value(error),
      attempts: Value(attempts),
      queuedAt: queuedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(queuedAt),
      completedAt: completedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(completedAt),
    );
  }

  factory DownloadEntity.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DownloadEntity(
      id: serializer.fromJson<int>(json['id']),
      chapterId: serializer.fromJson<int>(json['chapterId']),
      status: serializer.fromJson<String>(json['status']),
      localPath: serializer.fromJson<String?>(json['localPath']),
      error: serializer.fromJson<String?>(json['error']),
      attempts: serializer.fromJson<int>(json['attempts']),
      queuedAt: serializer.fromJson<DateTime?>(json['queuedAt']),
      completedAt: serializer.fromJson<DateTime?>(json['completedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'chapterId': serializer.toJson<int>(chapterId),
      'status': serializer.toJson<String>(status),
      'localPath': serializer.toJson<String?>(localPath),
      'error': serializer.toJson<String?>(error),
      'attempts': serializer.toJson<int>(attempts),
      'queuedAt': serializer.toJson<DateTime?>(queuedAt),
      'completedAt': serializer.toJson<DateTime?>(completedAt),
    };
  }

  DownloadEntity copyWith({
    int? id,
    int? chapterId,
    String? status,
    Value<String?> localPath = const Value.absent(),
    Value<String?> error = const Value.absent(),
    int? attempts,
    Value<DateTime?> queuedAt = const Value.absent(),
    Value<DateTime?> completedAt = const Value.absent(),
  }) => DownloadEntity(
    id: id ?? this.id,
    chapterId: chapterId ?? this.chapterId,
    status: status ?? this.status,
    localPath: localPath.present ? localPath.value : this.localPath,
    error: error.present ? error.value : this.error,
    attempts: attempts ?? this.attempts,
    queuedAt: queuedAt.present ? queuedAt.value : this.queuedAt,
    completedAt: completedAt.present ? completedAt.value : this.completedAt,
  );
  DownloadEntity copyWithCompanion(DownloadsCompanion data) {
    return DownloadEntity(
      id: data.id.present ? data.id.value : this.id,
      chapterId: data.chapterId.present ? data.chapterId.value : this.chapterId,
      status: data.status.present ? data.status.value : this.status,
      localPath: data.localPath.present ? data.localPath.value : this.localPath,
      error: data.error.present ? data.error.value : this.error,
      attempts: data.attempts.present ? data.attempts.value : this.attempts,
      queuedAt: data.queuedAt.present ? data.queuedAt.value : this.queuedAt,
      completedAt: data.completedAt.present
          ? data.completedAt.value
          : this.completedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DownloadEntity(')
          ..write('id: $id, ')
          ..write('chapterId: $chapterId, ')
          ..write('status: $status, ')
          ..write('localPath: $localPath, ')
          ..write('error: $error, ')
          ..write('attempts: $attempts, ')
          ..write('queuedAt: $queuedAt, ')
          ..write('completedAt: $completedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    chapterId,
    status,
    localPath,
    error,
    attempts,
    queuedAt,
    completedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DownloadEntity &&
          other.id == this.id &&
          other.chapterId == this.chapterId &&
          other.status == this.status &&
          other.localPath == this.localPath &&
          other.error == this.error &&
          other.attempts == this.attempts &&
          other.queuedAt == this.queuedAt &&
          other.completedAt == this.completedAt);
}

class DownloadsCompanion extends UpdateCompanion<DownloadEntity> {
  final Value<int> id;
  final Value<int> chapterId;
  final Value<String> status;
  final Value<String?> localPath;
  final Value<String?> error;
  final Value<int> attempts;
  final Value<DateTime?> queuedAt;
  final Value<DateTime?> completedAt;
  const DownloadsCompanion({
    this.id = const Value.absent(),
    this.chapterId = const Value.absent(),
    this.status = const Value.absent(),
    this.localPath = const Value.absent(),
    this.error = const Value.absent(),
    this.attempts = const Value.absent(),
    this.queuedAt = const Value.absent(),
    this.completedAt = const Value.absent(),
  });
  DownloadsCompanion.insert({
    this.id = const Value.absent(),
    required int chapterId,
    required String status,
    this.localPath = const Value.absent(),
    this.error = const Value.absent(),
    this.attempts = const Value.absent(),
    this.queuedAt = const Value.absent(),
    this.completedAt = const Value.absent(),
  }) : chapterId = Value(chapterId),
       status = Value(status);
  static Insertable<DownloadEntity> custom({
    Expression<int>? id,
    Expression<int>? chapterId,
    Expression<String>? status,
    Expression<String>? localPath,
    Expression<String>? error,
    Expression<int>? attempts,
    Expression<DateTime>? queuedAt,
    Expression<DateTime>? completedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (chapterId != null) 'chapter_id': chapterId,
      if (status != null) 'status': status,
      if (localPath != null) 'local_path': localPath,
      if (error != null) 'error': error,
      if (attempts != null) 'attempts': attempts,
      if (queuedAt != null) 'queued_at': queuedAt,
      if (completedAt != null) 'completed_at': completedAt,
    });
  }

  DownloadsCompanion copyWith({
    Value<int>? id,
    Value<int>? chapterId,
    Value<String>? status,
    Value<String?>? localPath,
    Value<String?>? error,
    Value<int>? attempts,
    Value<DateTime?>? queuedAt,
    Value<DateTime?>? completedAt,
  }) {
    return DownloadsCompanion(
      id: id ?? this.id,
      chapterId: chapterId ?? this.chapterId,
      status: status ?? this.status,
      localPath: localPath ?? this.localPath,
      error: error ?? this.error,
      attempts: attempts ?? this.attempts,
      queuedAt: queuedAt ?? this.queuedAt,
      completedAt: completedAt ?? this.completedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (chapterId.present) {
      map['chapter_id'] = Variable<int>(chapterId.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (localPath.present) {
      map['local_path'] = Variable<String>(localPath.value);
    }
    if (error.present) {
      map['error'] = Variable<String>(error.value);
    }
    if (attempts.present) {
      map['attempts'] = Variable<int>(attempts.value);
    }
    if (queuedAt.present) {
      map['queued_at'] = Variable<DateTime>(queuedAt.value);
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<DateTime>(completedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DownloadsCompanion(')
          ..write('id: $id, ')
          ..write('chapterId: $chapterId, ')
          ..write('status: $status, ')
          ..write('localPath: $localPath, ')
          ..write('error: $error, ')
          ..write('attempts: $attempts, ')
          ..write('queuedAt: $queuedAt, ')
          ..write('completedAt: $completedAt')
          ..write(')'))
        .toString();
  }
}

class $AppSettingsTable extends AppSettings
    with TableInfo<$AppSettingsTable, AppSettingEntity> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'app_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<AppSettingEntity> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  AppSettingEntity map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppSettingEntity(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $AppSettingsTable createAlias(String alias) {
    return $AppSettingsTable(attachedDatabase, alias);
  }
}

class AppSettingEntity extends DataClass
    implements Insertable<AppSettingEntity> {
  final String key;
  final String value;
  const AppSettingEntity({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  AppSettingsCompanion toCompanion(bool nullToAbsent) {
    return AppSettingsCompanion(key: Value(key), value: Value(value));
  }

  factory AppSettingEntity.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppSettingEntity(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  AppSettingEntity copyWith({String? key, String? value}) =>
      AppSettingEntity(key: key ?? this.key, value: value ?? this.value);
  AppSettingEntity copyWithCompanion(AppSettingsCompanion data) {
    return AppSettingEntity(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingEntity(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppSettingEntity &&
          other.key == this.key &&
          other.value == this.value);
}

class AppSettingsCompanion extends UpdateCompanion<AppSettingEntity> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const AppSettingsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AppSettingsCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<AppSettingEntity> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AppSettingsCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return AppSettingsCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PluginSettingsTable extends PluginSettings
    with TableInfo<$PluginSettingsTable, PluginSettingEntity> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PluginSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _pluginIdMeta = const VerificationMeta(
    'pluginId',
  );
  @override
  late final GeneratedColumn<String> pluginId = GeneratedColumn<String>(
    'plugin_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES plugins (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [pluginId, key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'plugin_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<PluginSettingEntity> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('plugin_id')) {
      context.handle(
        _pluginIdMeta,
        pluginId.isAcceptableOrUnknown(data['plugin_id']!, _pluginIdMeta),
      );
    } else if (isInserting) {
      context.missing(_pluginIdMeta);
    }
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {pluginId, key};
  @override
  PluginSettingEntity map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PluginSettingEntity(
      pluginId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}plugin_id'],
      )!,
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $PluginSettingsTable createAlias(String alias) {
    return $PluginSettingsTable(attachedDatabase, alias);
  }
}

class PluginSettingEntity extends DataClass
    implements Insertable<PluginSettingEntity> {
  final String pluginId;
  final String key;
  final String value;
  const PluginSettingEntity({
    required this.pluginId,
    required this.key,
    required this.value,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['plugin_id'] = Variable<String>(pluginId);
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  PluginSettingsCompanion toCompanion(bool nullToAbsent) {
    return PluginSettingsCompanion(
      pluginId: Value(pluginId),
      key: Value(key),
      value: Value(value),
    );
  }

  factory PluginSettingEntity.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PluginSettingEntity(
      pluginId: serializer.fromJson<String>(json['pluginId']),
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'pluginId': serializer.toJson<String>(pluginId),
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  PluginSettingEntity copyWith({
    String? pluginId,
    String? key,
    String? value,
  }) => PluginSettingEntity(
    pluginId: pluginId ?? this.pluginId,
    key: key ?? this.key,
    value: value ?? this.value,
  );
  PluginSettingEntity copyWithCompanion(PluginSettingsCompanion data) {
    return PluginSettingEntity(
      pluginId: data.pluginId.present ? data.pluginId.value : this.pluginId,
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PluginSettingEntity(')
          ..write('pluginId: $pluginId, ')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(pluginId, key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PluginSettingEntity &&
          other.pluginId == this.pluginId &&
          other.key == this.key &&
          other.value == this.value);
}

class PluginSettingsCompanion extends UpdateCompanion<PluginSettingEntity> {
  final Value<String> pluginId;
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const PluginSettingsCompanion({
    this.pluginId = const Value.absent(),
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PluginSettingsCompanion.insert({
    required String pluginId,
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : pluginId = Value(pluginId),
       key = Value(key),
       value = Value(value);
  static Insertable<PluginSettingEntity> custom({
    Expression<String>? pluginId,
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (pluginId != null) 'plugin_id': pluginId,
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PluginSettingsCompanion copyWith({
    Value<String>? pluginId,
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return PluginSettingsCompanion(
      pluginId: pluginId ?? this.pluginId,
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (pluginId.present) {
      map['plugin_id'] = Variable<String>(pluginId.value);
    }
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PluginSettingsCompanion(')
          ..write('pluginId: $pluginId, ')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ReadingPositionsTable extends ReadingPositions
    with TableInfo<$ReadingPositionsTable, ReadingPositionEntity> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReadingPositionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _chapterIdMeta = const VerificationMeta(
    'chapterId',
  );
  @override
  late final GeneratedColumn<int> chapterId = GeneratedColumn<int>(
    'chapter_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES chapters (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _itemMeta = const VerificationMeta('item');
  @override
  late final GeneratedColumn<int> item = GeneratedColumn<int>(
    'item',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _itemOffsetMeta = const VerificationMeta(
    'itemOffset',
  );
  @override
  late final GeneratedColumn<double> itemOffset = GeneratedColumn<double>(
    'item_offset',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [chapterId, item, itemOffset];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reading_positions';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReadingPositionEntity> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('chapter_id')) {
      context.handle(
        _chapterIdMeta,
        chapterId.isAcceptableOrUnknown(data['chapter_id']!, _chapterIdMeta),
      );
    }
    if (data.containsKey('item')) {
      context.handle(
        _itemMeta,
        item.isAcceptableOrUnknown(data['item']!, _itemMeta),
      );
    } else if (isInserting) {
      context.missing(_itemMeta);
    }
    if (data.containsKey('item_offset')) {
      context.handle(
        _itemOffsetMeta,
        itemOffset.isAcceptableOrUnknown(data['item_offset']!, _itemOffsetMeta),
      );
    } else if (isInserting) {
      context.missing(_itemOffsetMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {chapterId};
  @override
  ReadingPositionEntity map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReadingPositionEntity(
      chapterId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}chapter_id'],
      )!,
      item: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}item'],
      )!,
      itemOffset: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}item_offset'],
      )!,
    );
  }

  @override
  $ReadingPositionsTable createAlias(String alias) {
    return $ReadingPositionsTable(attachedDatabase, alias);
  }
}

class ReadingPositionEntity extends DataClass
    implements Insertable<ReadingPositionEntity> {
  final int chapterId;
  final int item;
  final double itemOffset;
  const ReadingPositionEntity({
    required this.chapterId,
    required this.item,
    required this.itemOffset,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['chapter_id'] = Variable<int>(chapterId);
    map['item'] = Variable<int>(item);
    map['item_offset'] = Variable<double>(itemOffset);
    return map;
  }

  ReadingPositionsCompanion toCompanion(bool nullToAbsent) {
    return ReadingPositionsCompanion(
      chapterId: Value(chapterId),
      item: Value(item),
      itemOffset: Value(itemOffset),
    );
  }

  factory ReadingPositionEntity.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReadingPositionEntity(
      chapterId: serializer.fromJson<int>(json['chapterId']),
      item: serializer.fromJson<int>(json['item']),
      itemOffset: serializer.fromJson<double>(json['itemOffset']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'chapterId': serializer.toJson<int>(chapterId),
      'item': serializer.toJson<int>(item),
      'itemOffset': serializer.toJson<double>(itemOffset),
    };
  }

  ReadingPositionEntity copyWith({
    int? chapterId,
    int? item,
    double? itemOffset,
  }) => ReadingPositionEntity(
    chapterId: chapterId ?? this.chapterId,
    item: item ?? this.item,
    itemOffset: itemOffset ?? this.itemOffset,
  );
  ReadingPositionEntity copyWithCompanion(ReadingPositionsCompanion data) {
    return ReadingPositionEntity(
      chapterId: data.chapterId.present ? data.chapterId.value : this.chapterId,
      item: data.item.present ? data.item.value : this.item,
      itemOffset: data.itemOffset.present
          ? data.itemOffset.value
          : this.itemOffset,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReadingPositionEntity(')
          ..write('chapterId: $chapterId, ')
          ..write('item: $item, ')
          ..write('itemOffset: $itemOffset')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(chapterId, item, itemOffset);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReadingPositionEntity &&
          other.chapterId == this.chapterId &&
          other.item == this.item &&
          other.itemOffset == this.itemOffset);
}

class ReadingPositionsCompanion extends UpdateCompanion<ReadingPositionEntity> {
  final Value<int> chapterId;
  final Value<int> item;
  final Value<double> itemOffset;
  const ReadingPositionsCompanion({
    this.chapterId = const Value.absent(),
    this.item = const Value.absent(),
    this.itemOffset = const Value.absent(),
  });
  ReadingPositionsCompanion.insert({
    this.chapterId = const Value.absent(),
    required int item,
    required double itemOffset,
  }) : item = Value(item),
       itemOffset = Value(itemOffset);
  static Insertable<ReadingPositionEntity> custom({
    Expression<int>? chapterId,
    Expression<int>? item,
    Expression<double>? itemOffset,
  }) {
    return RawValuesInsertable({
      if (chapterId != null) 'chapter_id': chapterId,
      if (item != null) 'item': item,
      if (itemOffset != null) 'item_offset': itemOffset,
    });
  }

  ReadingPositionsCompanion copyWith({
    Value<int>? chapterId,
    Value<int>? item,
    Value<double>? itemOffset,
  }) {
    return ReadingPositionsCompanion(
      chapterId: chapterId ?? this.chapterId,
      item: item ?? this.item,
      itemOffset: itemOffset ?? this.itemOffset,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (chapterId.present) {
      map['chapter_id'] = Variable<int>(chapterId.value);
    }
    if (item.present) {
      map['item'] = Variable<int>(item.value);
    }
    if (itemOffset.present) {
      map['item_offset'] = Variable<double>(itemOffset.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReadingPositionsCompanion(')
          ..write('chapterId: $chapterId, ')
          ..write('item: $item, ')
          ..write('itemOffset: $itemOffset')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $NovelsTable novels = $NovelsTable(this);
  late final $ChaptersTable chapters = $ChaptersTable(this);
  late final $PluginsTable plugins = $PluginsTable(this);
  late final $PluginReposTable pluginRepos = $PluginReposTable(this);
  late final $CategoriesTable categories = $CategoriesTable(this);
  late final $NovelCategoriesTable novelCategories = $NovelCategoriesTable(
    this,
  );
  late final $HistoryEntriesTable historyEntries = $HistoryEntriesTable(this);
  late final $DownloadsTable downloads = $DownloadsTable(this);
  late final $AppSettingsTable appSettings = $AppSettingsTable(this);
  late final $PluginSettingsTable pluginSettings = $PluginSettingsTable(this);
  late final $ReadingPositionsTable readingPositions = $ReadingPositionsTable(
    this,
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    novels,
    chapters,
    plugins,
    pluginRepos,
    categories,
    novelCategories,
    historyEntries,
    downloads,
    appSettings,
    pluginSettings,
    readingPositions,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'novels',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('chapters', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'novels',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('novel_categories', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'categories',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('novel_categories', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'chapters',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('history_entries', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'chapters',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('downloads', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'plugins',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('plugin_settings', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'chapters',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('reading_positions', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$NovelsTableCreateCompanionBuilder =
    NovelsCompanion Function({
      Value<int> id,
      required String sourceId,
      required String url,
      required String title,
      Value<String?> author,
      Value<String?> artist,
      Value<String?> coverUrl,
      Value<String?> description,
      Value<String?> language,
      Value<String?> status,
      Value<String?> genres,
      Value<bool> inLibrary,
      Value<DateTime?> dateAdded,
      Value<DateTime?> lastUpdateCheck,
      Value<DateTime?> dateAddedToLibrary,
      Value<int> unreadCount,
      Value<int?> lastReadChapterId,
      Value<bool> isManga,
      Value<String?> chapterPrefs,
      Value<int?> fetchInterval,
      Value<DateTime?> nextUpdate,
    });
typedef $$NovelsTableUpdateCompanionBuilder =
    NovelsCompanion Function({
      Value<int> id,
      Value<String> sourceId,
      Value<String> url,
      Value<String> title,
      Value<String?> author,
      Value<String?> artist,
      Value<String?> coverUrl,
      Value<String?> description,
      Value<String?> language,
      Value<String?> status,
      Value<String?> genres,
      Value<bool> inLibrary,
      Value<DateTime?> dateAdded,
      Value<DateTime?> lastUpdateCheck,
      Value<DateTime?> dateAddedToLibrary,
      Value<int> unreadCount,
      Value<int?> lastReadChapterId,
      Value<bool> isManga,
      Value<String?> chapterPrefs,
      Value<int?> fetchInterval,
      Value<DateTime?> nextUpdate,
    });

final class $$NovelsTableReferences
    extends BaseReferences<_$AppDatabase, $NovelsTable, NovelEntity> {
  $$NovelsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$ChaptersTable, List<ChapterEntity>>
  _chaptersRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.chapters,
    aliasName: $_aliasNameGenerator(db.novels.id, db.chapters.novelId),
  );

  $$ChaptersTableProcessedTableManager get chaptersRefs {
    final manager = $$ChaptersTableTableManager(
      $_db,
      $_db.chapters,
    ).filter((f) => f.novelId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_chaptersRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$NovelCategoriesTable, List<NovelCategoryEntity>>
  _novelCategoriesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.novelCategories,
    aliasName: $_aliasNameGenerator(db.novels.id, db.novelCategories.novelId),
  );

  $$NovelCategoriesTableProcessedTableManager get novelCategoriesRefs {
    final manager = $$NovelCategoriesTableTableManager(
      $_db,
      $_db.novelCategories,
    ).filter((f) => f.novelId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _novelCategoriesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$NovelsTableFilterComposer
    extends Composer<_$AppDatabase, $NovelsTable> {
  $$NovelsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get author => $composableBuilder(
    column: $table.author,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artist => $composableBuilder(
    column: $table.artist,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverUrl => $composableBuilder(
    column: $table.coverUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get language => $composableBuilder(
    column: $table.language,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get genres => $composableBuilder(
    column: $table.genres,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get inLibrary => $composableBuilder(
    column: $table.inLibrary,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get dateAdded => $composableBuilder(
    column: $table.dateAdded,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastUpdateCheck => $composableBuilder(
    column: $table.lastUpdateCheck,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get dateAddedToLibrary => $composableBuilder(
    column: $table.dateAddedToLibrary,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get unreadCount => $composableBuilder(
    column: $table.unreadCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastReadChapterId => $composableBuilder(
    column: $table.lastReadChapterId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isManga => $composableBuilder(
    column: $table.isManga,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get chapterPrefs => $composableBuilder(
    column: $table.chapterPrefs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fetchInterval => $composableBuilder(
    column: $table.fetchInterval,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get nextUpdate => $composableBuilder(
    column: $table.nextUpdate,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> chaptersRefs(
    Expression<bool> Function($$ChaptersTableFilterComposer f) f,
  ) {
    final $$ChaptersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.chapters,
      getReferencedColumn: (t) => t.novelId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChaptersTableFilterComposer(
            $db: $db,
            $table: $db.chapters,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> novelCategoriesRefs(
    Expression<bool> Function($$NovelCategoriesTableFilterComposer f) f,
  ) {
    final $$NovelCategoriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.novelCategories,
      getReferencedColumn: (t) => t.novelId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelCategoriesTableFilterComposer(
            $db: $db,
            $table: $db.novelCategories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$NovelsTableOrderingComposer
    extends Composer<_$AppDatabase, $NovelsTable> {
  $$NovelsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get author => $composableBuilder(
    column: $table.author,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artist => $composableBuilder(
    column: $table.artist,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverUrl => $composableBuilder(
    column: $table.coverUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get language => $composableBuilder(
    column: $table.language,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get genres => $composableBuilder(
    column: $table.genres,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get inLibrary => $composableBuilder(
    column: $table.inLibrary,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get dateAdded => $composableBuilder(
    column: $table.dateAdded,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastUpdateCheck => $composableBuilder(
    column: $table.lastUpdateCheck,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get dateAddedToLibrary => $composableBuilder(
    column: $table.dateAddedToLibrary,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get unreadCount => $composableBuilder(
    column: $table.unreadCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastReadChapterId => $composableBuilder(
    column: $table.lastReadChapterId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isManga => $composableBuilder(
    column: $table.isManga,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get chapterPrefs => $composableBuilder(
    column: $table.chapterPrefs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fetchInterval => $composableBuilder(
    column: $table.fetchInterval,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get nextUpdate => $composableBuilder(
    column: $table.nextUpdate,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$NovelsTableAnnotationComposer
    extends Composer<_$AppDatabase, $NovelsTable> {
  $$NovelsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get url =>
      $composableBuilder(column: $table.url, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get author =>
      $composableBuilder(column: $table.author, builder: (column) => column);

  GeneratedColumn<String> get artist =>
      $composableBuilder(column: $table.artist, builder: (column) => column);

  GeneratedColumn<String> get coverUrl =>
      $composableBuilder(column: $table.coverUrl, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<String> get language =>
      $composableBuilder(column: $table.language, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get genres =>
      $composableBuilder(column: $table.genres, builder: (column) => column);

  GeneratedColumn<bool> get inLibrary =>
      $composableBuilder(column: $table.inLibrary, builder: (column) => column);

  GeneratedColumn<DateTime> get dateAdded =>
      $composableBuilder(column: $table.dateAdded, builder: (column) => column);

  GeneratedColumn<DateTime> get lastUpdateCheck => $composableBuilder(
    column: $table.lastUpdateCheck,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get dateAddedToLibrary => $composableBuilder(
    column: $table.dateAddedToLibrary,
    builder: (column) => column,
  );

  GeneratedColumn<int> get unreadCount => $composableBuilder(
    column: $table.unreadCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastReadChapterId => $composableBuilder(
    column: $table.lastReadChapterId,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isManga =>
      $composableBuilder(column: $table.isManga, builder: (column) => column);

  GeneratedColumn<String> get chapterPrefs => $composableBuilder(
    column: $table.chapterPrefs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get fetchInterval => $composableBuilder(
    column: $table.fetchInterval,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get nextUpdate => $composableBuilder(
    column: $table.nextUpdate,
    builder: (column) => column,
  );

  Expression<T> chaptersRefs<T extends Object>(
    Expression<T> Function($$ChaptersTableAnnotationComposer a) f,
  ) {
    final $$ChaptersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.chapters,
      getReferencedColumn: (t) => t.novelId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChaptersTableAnnotationComposer(
            $db: $db,
            $table: $db.chapters,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> novelCategoriesRefs<T extends Object>(
    Expression<T> Function($$NovelCategoriesTableAnnotationComposer a) f,
  ) {
    final $$NovelCategoriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.novelCategories,
      getReferencedColumn: (t) => t.novelId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelCategoriesTableAnnotationComposer(
            $db: $db,
            $table: $db.novelCategories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$NovelsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $NovelsTable,
          NovelEntity,
          $$NovelsTableFilterComposer,
          $$NovelsTableOrderingComposer,
          $$NovelsTableAnnotationComposer,
          $$NovelsTableCreateCompanionBuilder,
          $$NovelsTableUpdateCompanionBuilder,
          (NovelEntity, $$NovelsTableReferences),
          NovelEntity,
          PrefetchHooks Function({bool chaptersRefs, bool novelCategoriesRefs})
        > {
  $$NovelsTableTableManager(_$AppDatabase db, $NovelsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NovelsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NovelsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NovelsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> sourceId = const Value.absent(),
                Value<String> url = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String?> author = const Value.absent(),
                Value<String?> artist = const Value.absent(),
                Value<String?> coverUrl = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String?> language = const Value.absent(),
                Value<String?> status = const Value.absent(),
                Value<String?> genres = const Value.absent(),
                Value<bool> inLibrary = const Value.absent(),
                Value<DateTime?> dateAdded = const Value.absent(),
                Value<DateTime?> lastUpdateCheck = const Value.absent(),
                Value<DateTime?> dateAddedToLibrary = const Value.absent(),
                Value<int> unreadCount = const Value.absent(),
                Value<int?> lastReadChapterId = const Value.absent(),
                Value<bool> isManga = const Value.absent(),
                Value<String?> chapterPrefs = const Value.absent(),
                Value<int?> fetchInterval = const Value.absent(),
                Value<DateTime?> nextUpdate = const Value.absent(),
              }) => NovelsCompanion(
                id: id,
                sourceId: sourceId,
                url: url,
                title: title,
                author: author,
                artist: artist,
                coverUrl: coverUrl,
                description: description,
                language: language,
                status: status,
                genres: genres,
                inLibrary: inLibrary,
                dateAdded: dateAdded,
                lastUpdateCheck: lastUpdateCheck,
                dateAddedToLibrary: dateAddedToLibrary,
                unreadCount: unreadCount,
                lastReadChapterId: lastReadChapterId,
                isManga: isManga,
                chapterPrefs: chapterPrefs,
                fetchInterval: fetchInterval,
                nextUpdate: nextUpdate,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String sourceId,
                required String url,
                required String title,
                Value<String?> author = const Value.absent(),
                Value<String?> artist = const Value.absent(),
                Value<String?> coverUrl = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String?> language = const Value.absent(),
                Value<String?> status = const Value.absent(),
                Value<String?> genres = const Value.absent(),
                Value<bool> inLibrary = const Value.absent(),
                Value<DateTime?> dateAdded = const Value.absent(),
                Value<DateTime?> lastUpdateCheck = const Value.absent(),
                Value<DateTime?> dateAddedToLibrary = const Value.absent(),
                Value<int> unreadCount = const Value.absent(),
                Value<int?> lastReadChapterId = const Value.absent(),
                Value<bool> isManga = const Value.absent(),
                Value<String?> chapterPrefs = const Value.absent(),
                Value<int?> fetchInterval = const Value.absent(),
                Value<DateTime?> nextUpdate = const Value.absent(),
              }) => NovelsCompanion.insert(
                id: id,
                sourceId: sourceId,
                url: url,
                title: title,
                author: author,
                artist: artist,
                coverUrl: coverUrl,
                description: description,
                language: language,
                status: status,
                genres: genres,
                inLibrary: inLibrary,
                dateAdded: dateAdded,
                lastUpdateCheck: lastUpdateCheck,
                dateAddedToLibrary: dateAddedToLibrary,
                unreadCount: unreadCount,
                lastReadChapterId: lastReadChapterId,
                isManga: isManga,
                chapterPrefs: chapterPrefs,
                fetchInterval: fetchInterval,
                nextUpdate: nextUpdate,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) =>
                    (e.readTable(table), $$NovelsTableReferences(db, table, e)),
              )
              .toList(),
          prefetchHooksCallback:
              ({chaptersRefs = false, novelCategoriesRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (chaptersRefs) db.chapters,
                    if (novelCategoriesRefs) db.novelCategories,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (chaptersRefs)
                        await $_getPrefetchedData<
                          NovelEntity,
                          $NovelsTable,
                          ChapterEntity
                        >(
                          currentTable: table,
                          referencedTable: $$NovelsTableReferences
                              ._chaptersRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$NovelsTableReferences(
                                db,
                                table,
                                p0,
                              ).chaptersRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.novelId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (novelCategoriesRefs)
                        await $_getPrefetchedData<
                          NovelEntity,
                          $NovelsTable,
                          NovelCategoryEntity
                        >(
                          currentTable: table,
                          referencedTable: $$NovelsTableReferences
                              ._novelCategoriesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$NovelsTableReferences(
                                db,
                                table,
                                p0,
                              ).novelCategoriesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.novelId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$NovelsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $NovelsTable,
      NovelEntity,
      $$NovelsTableFilterComposer,
      $$NovelsTableOrderingComposer,
      $$NovelsTableAnnotationComposer,
      $$NovelsTableCreateCompanionBuilder,
      $$NovelsTableUpdateCompanionBuilder,
      (NovelEntity, $$NovelsTableReferences),
      NovelEntity,
      PrefetchHooks Function({bool chaptersRefs, bool novelCategoriesRefs})
    >;
typedef $$ChaptersTableCreateCompanionBuilder =
    ChaptersCompanion Function({
      Value<int> id,
      required int novelId,
      required String url,
      required String name,
      Value<double?> chapterNumber,
      Value<DateTime?> dateUpload,
      Value<bool> isRead,
      Value<bool> isBookmarked,
      Value<double> scrollPosition,
      Value<DateTime?> lastReadAt,
      Value<int?> sourceOrder,
      Value<DateTime?> dateFetch,
    });
typedef $$ChaptersTableUpdateCompanionBuilder =
    ChaptersCompanion Function({
      Value<int> id,
      Value<int> novelId,
      Value<String> url,
      Value<String> name,
      Value<double?> chapterNumber,
      Value<DateTime?> dateUpload,
      Value<bool> isRead,
      Value<bool> isBookmarked,
      Value<double> scrollPosition,
      Value<DateTime?> lastReadAt,
      Value<int?> sourceOrder,
      Value<DateTime?> dateFetch,
    });

final class $$ChaptersTableReferences
    extends BaseReferences<_$AppDatabase, $ChaptersTable, ChapterEntity> {
  $$ChaptersTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $NovelsTable _novelIdTable(_$AppDatabase db) => db.novels.createAlias(
    $_aliasNameGenerator(db.chapters.novelId, db.novels.id),
  );

  $$NovelsTableProcessedTableManager get novelId {
    final $_column = $_itemColumn<int>('novel_id')!;

    final manager = $$NovelsTableTableManager(
      $_db,
      $_db.novels,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_novelIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$HistoryEntriesTable, List<HistoryEntity>>
  _historyEntriesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.historyEntries,
    aliasName: $_aliasNameGenerator(
      db.chapters.id,
      db.historyEntries.chapterId,
    ),
  );

  $$HistoryEntriesTableProcessedTableManager get historyEntriesRefs {
    final manager = $$HistoryEntriesTableTableManager(
      $_db,
      $_db.historyEntries,
    ).filter((f) => f.chapterId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_historyEntriesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$DownloadsTable, List<DownloadEntity>>
  _downloadsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.downloads,
    aliasName: $_aliasNameGenerator(db.chapters.id, db.downloads.chapterId),
  );

  $$DownloadsTableProcessedTableManager get downloadsRefs {
    final manager = $$DownloadsTableTableManager(
      $_db,
      $_db.downloads,
    ).filter((f) => f.chapterId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_downloadsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $ReadingPositionsTable,
    List<ReadingPositionEntity>
  >
  _readingPositionsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.readingPositions,
    aliasName: $_aliasNameGenerator(
      db.chapters.id,
      db.readingPositions.chapterId,
    ),
  );

  $$ReadingPositionsTableProcessedTableManager get readingPositionsRefs {
    final manager = $$ReadingPositionsTableTableManager(
      $_db,
      $_db.readingPositions,
    ).filter((f) => f.chapterId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _readingPositionsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ChaptersTableFilterComposer
    extends Composer<_$AppDatabase, $ChaptersTable> {
  $$ChaptersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get chapterNumber => $composableBuilder(
    column: $table.chapterNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get dateUpload => $composableBuilder(
    column: $table.dateUpload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isRead => $composableBuilder(
    column: $table.isRead,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isBookmarked => $composableBuilder(
    column: $table.isBookmarked,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get scrollPosition => $composableBuilder(
    column: $table.scrollPosition,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastReadAt => $composableBuilder(
    column: $table.lastReadAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sourceOrder => $composableBuilder(
    column: $table.sourceOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get dateFetch => $composableBuilder(
    column: $table.dateFetch,
    builder: (column) => ColumnFilters(column),
  );

  $$NovelsTableFilterComposer get novelId {
    final $$NovelsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novels,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelsTableFilterComposer(
            $db: $db,
            $table: $db.novels,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> historyEntriesRefs(
    Expression<bool> Function($$HistoryEntriesTableFilterComposer f) f,
  ) {
    final $$HistoryEntriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.historyEntries,
      getReferencedColumn: (t) => t.chapterId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HistoryEntriesTableFilterComposer(
            $db: $db,
            $table: $db.historyEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> downloadsRefs(
    Expression<bool> Function($$DownloadsTableFilterComposer f) f,
  ) {
    final $$DownloadsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.downloads,
      getReferencedColumn: (t) => t.chapterId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DownloadsTableFilterComposer(
            $db: $db,
            $table: $db.downloads,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> readingPositionsRefs(
    Expression<bool> Function($$ReadingPositionsTableFilterComposer f) f,
  ) {
    final $$ReadingPositionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.readingPositions,
      getReferencedColumn: (t) => t.chapterId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReadingPositionsTableFilterComposer(
            $db: $db,
            $table: $db.readingPositions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ChaptersTableOrderingComposer
    extends Composer<_$AppDatabase, $ChaptersTable> {
  $$ChaptersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get chapterNumber => $composableBuilder(
    column: $table.chapterNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get dateUpload => $composableBuilder(
    column: $table.dateUpload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isRead => $composableBuilder(
    column: $table.isRead,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isBookmarked => $composableBuilder(
    column: $table.isBookmarked,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get scrollPosition => $composableBuilder(
    column: $table.scrollPosition,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastReadAt => $composableBuilder(
    column: $table.lastReadAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sourceOrder => $composableBuilder(
    column: $table.sourceOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get dateFetch => $composableBuilder(
    column: $table.dateFetch,
    builder: (column) => ColumnOrderings(column),
  );

  $$NovelsTableOrderingComposer get novelId {
    final $$NovelsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novels,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelsTableOrderingComposer(
            $db: $db,
            $table: $db.novels,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ChaptersTableAnnotationComposer
    extends Composer<_$AppDatabase, $ChaptersTable> {
  $$ChaptersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get url =>
      $composableBuilder(column: $table.url, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<double> get chapterNumber => $composableBuilder(
    column: $table.chapterNumber,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get dateUpload => $composableBuilder(
    column: $table.dateUpload,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isRead =>
      $composableBuilder(column: $table.isRead, builder: (column) => column);

  GeneratedColumn<bool> get isBookmarked => $composableBuilder(
    column: $table.isBookmarked,
    builder: (column) => column,
  );

  GeneratedColumn<double> get scrollPosition => $composableBuilder(
    column: $table.scrollPosition,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get lastReadAt => $composableBuilder(
    column: $table.lastReadAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sourceOrder => $composableBuilder(
    column: $table.sourceOrder,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get dateFetch =>
      $composableBuilder(column: $table.dateFetch, builder: (column) => column);

  $$NovelsTableAnnotationComposer get novelId {
    final $$NovelsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novels,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelsTableAnnotationComposer(
            $db: $db,
            $table: $db.novels,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> historyEntriesRefs<T extends Object>(
    Expression<T> Function($$HistoryEntriesTableAnnotationComposer a) f,
  ) {
    final $$HistoryEntriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.historyEntries,
      getReferencedColumn: (t) => t.chapterId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HistoryEntriesTableAnnotationComposer(
            $db: $db,
            $table: $db.historyEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> downloadsRefs<T extends Object>(
    Expression<T> Function($$DownloadsTableAnnotationComposer a) f,
  ) {
    final $$DownloadsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.downloads,
      getReferencedColumn: (t) => t.chapterId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DownloadsTableAnnotationComposer(
            $db: $db,
            $table: $db.downloads,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> readingPositionsRefs<T extends Object>(
    Expression<T> Function($$ReadingPositionsTableAnnotationComposer a) f,
  ) {
    final $$ReadingPositionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.readingPositions,
      getReferencedColumn: (t) => t.chapterId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReadingPositionsTableAnnotationComposer(
            $db: $db,
            $table: $db.readingPositions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ChaptersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ChaptersTable,
          ChapterEntity,
          $$ChaptersTableFilterComposer,
          $$ChaptersTableOrderingComposer,
          $$ChaptersTableAnnotationComposer,
          $$ChaptersTableCreateCompanionBuilder,
          $$ChaptersTableUpdateCompanionBuilder,
          (ChapterEntity, $$ChaptersTableReferences),
          ChapterEntity,
          PrefetchHooks Function({
            bool novelId,
            bool historyEntriesRefs,
            bool downloadsRefs,
            bool readingPositionsRefs,
          })
        > {
  $$ChaptersTableTableManager(_$AppDatabase db, $ChaptersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ChaptersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ChaptersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ChaptersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> novelId = const Value.absent(),
                Value<String> url = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<double?> chapterNumber = const Value.absent(),
                Value<DateTime?> dateUpload = const Value.absent(),
                Value<bool> isRead = const Value.absent(),
                Value<bool> isBookmarked = const Value.absent(),
                Value<double> scrollPosition = const Value.absent(),
                Value<DateTime?> lastReadAt = const Value.absent(),
                Value<int?> sourceOrder = const Value.absent(),
                Value<DateTime?> dateFetch = const Value.absent(),
              }) => ChaptersCompanion(
                id: id,
                novelId: novelId,
                url: url,
                name: name,
                chapterNumber: chapterNumber,
                dateUpload: dateUpload,
                isRead: isRead,
                isBookmarked: isBookmarked,
                scrollPosition: scrollPosition,
                lastReadAt: lastReadAt,
                sourceOrder: sourceOrder,
                dateFetch: dateFetch,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int novelId,
                required String url,
                required String name,
                Value<double?> chapterNumber = const Value.absent(),
                Value<DateTime?> dateUpload = const Value.absent(),
                Value<bool> isRead = const Value.absent(),
                Value<bool> isBookmarked = const Value.absent(),
                Value<double> scrollPosition = const Value.absent(),
                Value<DateTime?> lastReadAt = const Value.absent(),
                Value<int?> sourceOrder = const Value.absent(),
                Value<DateTime?> dateFetch = const Value.absent(),
              }) => ChaptersCompanion.insert(
                id: id,
                novelId: novelId,
                url: url,
                name: name,
                chapterNumber: chapterNumber,
                dateUpload: dateUpload,
                isRead: isRead,
                isBookmarked: isBookmarked,
                scrollPosition: scrollPosition,
                lastReadAt: lastReadAt,
                sourceOrder: sourceOrder,
                dateFetch: dateFetch,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$ChaptersTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                novelId = false,
                historyEntriesRefs = false,
                downloadsRefs = false,
                readingPositionsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (historyEntriesRefs) db.historyEntries,
                    if (downloadsRefs) db.downloads,
                    if (readingPositionsRefs) db.readingPositions,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (novelId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.novelId,
                                    referencedTable: $$ChaptersTableReferences
                                        ._novelIdTable(db),
                                    referencedColumn: $$ChaptersTableReferences
                                        ._novelIdTable(db)
                                        .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (historyEntriesRefs)
                        await $_getPrefetchedData<
                          ChapterEntity,
                          $ChaptersTable,
                          HistoryEntity
                        >(
                          currentTable: table,
                          referencedTable: $$ChaptersTableReferences
                              ._historyEntriesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ChaptersTableReferences(
                                db,
                                table,
                                p0,
                              ).historyEntriesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.chapterId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (downloadsRefs)
                        await $_getPrefetchedData<
                          ChapterEntity,
                          $ChaptersTable,
                          DownloadEntity
                        >(
                          currentTable: table,
                          referencedTable: $$ChaptersTableReferences
                              ._downloadsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ChaptersTableReferences(
                                db,
                                table,
                                p0,
                              ).downloadsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.chapterId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (readingPositionsRefs)
                        await $_getPrefetchedData<
                          ChapterEntity,
                          $ChaptersTable,
                          ReadingPositionEntity
                        >(
                          currentTable: table,
                          referencedTable: $$ChaptersTableReferences
                              ._readingPositionsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ChaptersTableReferences(
                                db,
                                table,
                                p0,
                              ).readingPositionsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.chapterId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$ChaptersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ChaptersTable,
      ChapterEntity,
      $$ChaptersTableFilterComposer,
      $$ChaptersTableOrderingComposer,
      $$ChaptersTableAnnotationComposer,
      $$ChaptersTableCreateCompanionBuilder,
      $$ChaptersTableUpdateCompanionBuilder,
      (ChapterEntity, $$ChaptersTableReferences),
      ChapterEntity,
      PrefetchHooks Function({
        bool novelId,
        bool historyEntriesRefs,
        bool downloadsRefs,
        bool readingPositionsRefs,
      })
    >;
typedef $$PluginsTableCreateCompanionBuilder =
    PluginsCompanion Function({
      required String id,
      required String name,
      required String language,
      required String version,
      required String repoUrl,
      required String jsCode,
      Value<String?> iconPath,
      Value<bool> isNsfw,
      Value<DateTime?> installedAt,
      Value<bool> enabled,
      Value<int> rowid,
    });
typedef $$PluginsTableUpdateCompanionBuilder =
    PluginsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> language,
      Value<String> version,
      Value<String> repoUrl,
      Value<String> jsCode,
      Value<String?> iconPath,
      Value<bool> isNsfw,
      Value<DateTime?> installedAt,
      Value<bool> enabled,
      Value<int> rowid,
    });

final class $$PluginsTableReferences
    extends BaseReferences<_$AppDatabase, $PluginsTable, PluginEntity> {
  $$PluginsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$PluginSettingsTable, List<PluginSettingEntity>>
  _pluginSettingsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.pluginSettings,
    aliasName: $_aliasNameGenerator(db.plugins.id, db.pluginSettings.pluginId),
  );

  $$PluginSettingsTableProcessedTableManager get pluginSettingsRefs {
    final manager = $$PluginSettingsTableTableManager(
      $_db,
      $_db.pluginSettings,
    ).filter((f) => f.pluginId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_pluginSettingsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$PluginsTableFilterComposer
    extends Composer<_$AppDatabase, $PluginsTable> {
  $$PluginsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get language => $composableBuilder(
    column: $table.language,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get repoUrl => $composableBuilder(
    column: $table.repoUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get jsCode => $composableBuilder(
    column: $table.jsCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get iconPath => $composableBuilder(
    column: $table.iconPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isNsfw => $composableBuilder(
    column: $table.isNsfw,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get installedAt => $composableBuilder(
    column: $table.installedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> pluginSettingsRefs(
    Expression<bool> Function($$PluginSettingsTableFilterComposer f) f,
  ) {
    final $$PluginSettingsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.pluginSettings,
      getReferencedColumn: (t) => t.pluginId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PluginSettingsTableFilterComposer(
            $db: $db,
            $table: $db.pluginSettings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$PluginsTableOrderingComposer
    extends Composer<_$AppDatabase, $PluginsTable> {
  $$PluginsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get language => $composableBuilder(
    column: $table.language,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get repoUrl => $composableBuilder(
    column: $table.repoUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get jsCode => $composableBuilder(
    column: $table.jsCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get iconPath => $composableBuilder(
    column: $table.iconPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isNsfw => $composableBuilder(
    column: $table.isNsfw,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get installedAt => $composableBuilder(
    column: $table.installedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PluginsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PluginsTable> {
  $$PluginsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get language =>
      $composableBuilder(column: $table.language, builder: (column) => column);

  GeneratedColumn<String> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<String> get repoUrl =>
      $composableBuilder(column: $table.repoUrl, builder: (column) => column);

  GeneratedColumn<String> get jsCode =>
      $composableBuilder(column: $table.jsCode, builder: (column) => column);

  GeneratedColumn<String> get iconPath =>
      $composableBuilder(column: $table.iconPath, builder: (column) => column);

  GeneratedColumn<bool> get isNsfw =>
      $composableBuilder(column: $table.isNsfw, builder: (column) => column);

  GeneratedColumn<DateTime> get installedAt => $composableBuilder(
    column: $table.installedAt,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  Expression<T> pluginSettingsRefs<T extends Object>(
    Expression<T> Function($$PluginSettingsTableAnnotationComposer a) f,
  ) {
    final $$PluginSettingsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.pluginSettings,
      getReferencedColumn: (t) => t.pluginId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PluginSettingsTableAnnotationComposer(
            $db: $db,
            $table: $db.pluginSettings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$PluginsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PluginsTable,
          PluginEntity,
          $$PluginsTableFilterComposer,
          $$PluginsTableOrderingComposer,
          $$PluginsTableAnnotationComposer,
          $$PluginsTableCreateCompanionBuilder,
          $$PluginsTableUpdateCompanionBuilder,
          (PluginEntity, $$PluginsTableReferences),
          PluginEntity,
          PrefetchHooks Function({bool pluginSettingsRefs})
        > {
  $$PluginsTableTableManager(_$AppDatabase db, $PluginsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PluginsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PluginsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PluginsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> language = const Value.absent(),
                Value<String> version = const Value.absent(),
                Value<String> repoUrl = const Value.absent(),
                Value<String> jsCode = const Value.absent(),
                Value<String?> iconPath = const Value.absent(),
                Value<bool> isNsfw = const Value.absent(),
                Value<DateTime?> installedAt = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PluginsCompanion(
                id: id,
                name: name,
                language: language,
                version: version,
                repoUrl: repoUrl,
                jsCode: jsCode,
                iconPath: iconPath,
                isNsfw: isNsfw,
                installedAt: installedAt,
                enabled: enabled,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String language,
                required String version,
                required String repoUrl,
                required String jsCode,
                Value<String?> iconPath = const Value.absent(),
                Value<bool> isNsfw = const Value.absent(),
                Value<DateTime?> installedAt = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PluginsCompanion.insert(
                id: id,
                name: name,
                language: language,
                version: version,
                repoUrl: repoUrl,
                jsCode: jsCode,
                iconPath: iconPath,
                isNsfw: isNsfw,
                installedAt: installedAt,
                enabled: enabled,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$PluginsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({pluginSettingsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (pluginSettingsRefs) db.pluginSettings,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (pluginSettingsRefs)
                    await $_getPrefetchedData<
                      PluginEntity,
                      $PluginsTable,
                      PluginSettingEntity
                    >(
                      currentTable: table,
                      referencedTable: $$PluginsTableReferences
                          ._pluginSettingsRefsTable(db),
                      managerFromTypedResult: (p0) => $$PluginsTableReferences(
                        db,
                        table,
                        p0,
                      ).pluginSettingsRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where((e) => e.pluginId == item.id),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$PluginsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PluginsTable,
      PluginEntity,
      $$PluginsTableFilterComposer,
      $$PluginsTableOrderingComposer,
      $$PluginsTableAnnotationComposer,
      $$PluginsTableCreateCompanionBuilder,
      $$PluginsTableUpdateCompanionBuilder,
      (PluginEntity, $$PluginsTableReferences),
      PluginEntity,
      PrefetchHooks Function({bool pluginSettingsRefs})
    >;
typedef $$PluginReposTableCreateCompanionBuilder =
    PluginReposCompanion Function({
      Value<int> id,
      Value<String?> name,
      required String url,
      Value<DateTime?> lastSyncedAt,
      Value<bool> enabled,
      Value<String?> localizedNames,
    });
typedef $$PluginReposTableUpdateCompanionBuilder =
    PluginReposCompanion Function({
      Value<int> id,
      Value<String?> name,
      Value<String> url,
      Value<DateTime?> lastSyncedAt,
      Value<bool> enabled,
      Value<String?> localizedNames,
    });

class $$PluginReposTableFilterComposer
    extends Composer<_$AppDatabase, $PluginReposTable> {
  $$PluginReposTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastSyncedAt => $composableBuilder(
    column: $table.lastSyncedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get localizedNames => $composableBuilder(
    column: $table.localizedNames,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PluginReposTableOrderingComposer
    extends Composer<_$AppDatabase, $PluginReposTable> {
  $$PluginReposTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastSyncedAt => $composableBuilder(
    column: $table.lastSyncedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get localizedNames => $composableBuilder(
    column: $table.localizedNames,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PluginReposTableAnnotationComposer
    extends Composer<_$AppDatabase, $PluginReposTable> {
  $$PluginReposTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get url =>
      $composableBuilder(column: $table.url, builder: (column) => column);

  GeneratedColumn<DateTime> get lastSyncedAt => $composableBuilder(
    column: $table.lastSyncedAt,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<String> get localizedNames => $composableBuilder(
    column: $table.localizedNames,
    builder: (column) => column,
  );
}

class $$PluginReposTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PluginReposTable,
          PluginRepoEntity,
          $$PluginReposTableFilterComposer,
          $$PluginReposTableOrderingComposer,
          $$PluginReposTableAnnotationComposer,
          $$PluginReposTableCreateCompanionBuilder,
          $$PluginReposTableUpdateCompanionBuilder,
          (
            PluginRepoEntity,
            BaseReferences<_$AppDatabase, $PluginReposTable, PluginRepoEntity>,
          ),
          PluginRepoEntity,
          PrefetchHooks Function()
        > {
  $$PluginReposTableTableManager(_$AppDatabase db, $PluginReposTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PluginReposTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PluginReposTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PluginReposTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String?> name = const Value.absent(),
                Value<String> url = const Value.absent(),
                Value<DateTime?> lastSyncedAt = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<String?> localizedNames = const Value.absent(),
              }) => PluginReposCompanion(
                id: id,
                name: name,
                url: url,
                lastSyncedAt: lastSyncedAt,
                enabled: enabled,
                localizedNames: localizedNames,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String?> name = const Value.absent(),
                required String url,
                Value<DateTime?> lastSyncedAt = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<String?> localizedNames = const Value.absent(),
              }) => PluginReposCompanion.insert(
                id: id,
                name: name,
                url: url,
                lastSyncedAt: lastSyncedAt,
                enabled: enabled,
                localizedNames: localizedNames,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PluginReposTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PluginReposTable,
      PluginRepoEntity,
      $$PluginReposTableFilterComposer,
      $$PluginReposTableOrderingComposer,
      $$PluginReposTableAnnotationComposer,
      $$PluginReposTableCreateCompanionBuilder,
      $$PluginReposTableUpdateCompanionBuilder,
      (
        PluginRepoEntity,
        BaseReferences<_$AppDatabase, $PluginReposTable, PluginRepoEntity>,
      ),
      PluginRepoEntity,
      PrefetchHooks Function()
    >;
typedef $$CategoriesTableCreateCompanionBuilder =
    CategoriesCompanion Function({
      Value<int> id,
      required String name,
      Value<int> sortOrder,
    });
typedef $$CategoriesTableUpdateCompanionBuilder =
    CategoriesCompanion Function({
      Value<int> id,
      Value<String> name,
      Value<int> sortOrder,
    });

final class $$CategoriesTableReferences
    extends BaseReferences<_$AppDatabase, $CategoriesTable, CategoryEntity> {
  $$CategoriesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$NovelCategoriesTable, List<NovelCategoryEntity>>
  _novelCategoriesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.novelCategories,
    aliasName: $_aliasNameGenerator(
      db.categories.id,
      db.novelCategories.categoryId,
    ),
  );

  $$NovelCategoriesTableProcessedTableManager get novelCategoriesRefs {
    final manager = $$NovelCategoriesTableTableManager(
      $_db,
      $_db.novelCategories,
    ).filter((f) => f.categoryId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _novelCategoriesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$CategoriesTableFilterComposer
    extends Composer<_$AppDatabase, $CategoriesTable> {
  $$CategoriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> novelCategoriesRefs(
    Expression<bool> Function($$NovelCategoriesTableFilterComposer f) f,
  ) {
    final $$NovelCategoriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.novelCategories,
      getReferencedColumn: (t) => t.categoryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelCategoriesTableFilterComposer(
            $db: $db,
            $table: $db.novelCategories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CategoriesTableOrderingComposer
    extends Composer<_$AppDatabase, $CategoriesTable> {
  $$CategoriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CategoriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CategoriesTable> {
  $$CategoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  Expression<T> novelCategoriesRefs<T extends Object>(
    Expression<T> Function($$NovelCategoriesTableAnnotationComposer a) f,
  ) {
    final $$NovelCategoriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.novelCategories,
      getReferencedColumn: (t) => t.categoryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelCategoriesTableAnnotationComposer(
            $db: $db,
            $table: $db.novelCategories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CategoriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CategoriesTable,
          CategoryEntity,
          $$CategoriesTableFilterComposer,
          $$CategoriesTableOrderingComposer,
          $$CategoriesTableAnnotationComposer,
          $$CategoriesTableCreateCompanionBuilder,
          $$CategoriesTableUpdateCompanionBuilder,
          (CategoryEntity, $$CategoriesTableReferences),
          CategoryEntity,
          PrefetchHooks Function({bool novelCategoriesRefs})
        > {
  $$CategoriesTableTableManager(_$AppDatabase db, $CategoriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CategoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CategoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CategoriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
              }) =>
                  CategoriesCompanion(id: id, name: name, sortOrder: sortOrder),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                Value<int> sortOrder = const Value.absent(),
              }) => CategoriesCompanion.insert(
                id: id,
                name: name,
                sortOrder: sortOrder,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$CategoriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({novelCategoriesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (novelCategoriesRefs) db.novelCategories,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (novelCategoriesRefs)
                    await $_getPrefetchedData<
                      CategoryEntity,
                      $CategoriesTable,
                      NovelCategoryEntity
                    >(
                      currentTable: table,
                      referencedTable: $$CategoriesTableReferences
                          ._novelCategoriesRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$CategoriesTableReferences(
                            db,
                            table,
                            p0,
                          ).novelCategoriesRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where((e) => e.categoryId == item.id),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$CategoriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CategoriesTable,
      CategoryEntity,
      $$CategoriesTableFilterComposer,
      $$CategoriesTableOrderingComposer,
      $$CategoriesTableAnnotationComposer,
      $$CategoriesTableCreateCompanionBuilder,
      $$CategoriesTableUpdateCompanionBuilder,
      (CategoryEntity, $$CategoriesTableReferences),
      CategoryEntity,
      PrefetchHooks Function({bool novelCategoriesRefs})
    >;
typedef $$NovelCategoriesTableCreateCompanionBuilder =
    NovelCategoriesCompanion Function({
      required int novelId,
      required int categoryId,
      Value<int> rowid,
    });
typedef $$NovelCategoriesTableUpdateCompanionBuilder =
    NovelCategoriesCompanion Function({
      Value<int> novelId,
      Value<int> categoryId,
      Value<int> rowid,
    });

final class $$NovelCategoriesTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $NovelCategoriesTable,
          NovelCategoryEntity
        > {
  $$NovelCategoriesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $NovelsTable _novelIdTable(_$AppDatabase db) => db.novels.createAlias(
    $_aliasNameGenerator(db.novelCategories.novelId, db.novels.id),
  );

  $$NovelsTableProcessedTableManager get novelId {
    final $_column = $_itemColumn<int>('novel_id')!;

    final manager = $$NovelsTableTableManager(
      $_db,
      $_db.novels,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_novelIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CategoriesTable _categoryIdTable(_$AppDatabase db) =>
      db.categories.createAlias(
        $_aliasNameGenerator(db.novelCategories.categoryId, db.categories.id),
      );

  $$CategoriesTableProcessedTableManager get categoryId {
    final $_column = $_itemColumn<int>('category_id')!;

    final manager = $$CategoriesTableTableManager(
      $_db,
      $_db.categories,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_categoryIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$NovelCategoriesTableFilterComposer
    extends Composer<_$AppDatabase, $NovelCategoriesTable> {
  $$NovelCategoriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$NovelsTableFilterComposer get novelId {
    final $$NovelsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novels,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelsTableFilterComposer(
            $db: $db,
            $table: $db.novels,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoriesTableFilterComposer get categoryId {
    final $$CategoriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.categories,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoriesTableFilterComposer(
            $db: $db,
            $table: $db.categories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$NovelCategoriesTableOrderingComposer
    extends Composer<_$AppDatabase, $NovelCategoriesTable> {
  $$NovelCategoriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$NovelsTableOrderingComposer get novelId {
    final $$NovelsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novels,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelsTableOrderingComposer(
            $db: $db,
            $table: $db.novels,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoriesTableOrderingComposer get categoryId {
    final $$CategoriesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.categories,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoriesTableOrderingComposer(
            $db: $db,
            $table: $db.categories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$NovelCategoriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $NovelCategoriesTable> {
  $$NovelCategoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$NovelsTableAnnotationComposer get novelId {
    final $$NovelsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.novelId,
      referencedTable: $db.novels,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NovelsTableAnnotationComposer(
            $db: $db,
            $table: $db.novels,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoriesTableAnnotationComposer get categoryId {
    final $$CategoriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.categories,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoriesTableAnnotationComposer(
            $db: $db,
            $table: $db.categories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$NovelCategoriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $NovelCategoriesTable,
          NovelCategoryEntity,
          $$NovelCategoriesTableFilterComposer,
          $$NovelCategoriesTableOrderingComposer,
          $$NovelCategoriesTableAnnotationComposer,
          $$NovelCategoriesTableCreateCompanionBuilder,
          $$NovelCategoriesTableUpdateCompanionBuilder,
          (NovelCategoryEntity, $$NovelCategoriesTableReferences),
          NovelCategoryEntity,
          PrefetchHooks Function({bool novelId, bool categoryId})
        > {
  $$NovelCategoriesTableTableManager(
    _$AppDatabase db,
    $NovelCategoriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NovelCategoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NovelCategoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NovelCategoriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> novelId = const Value.absent(),
                Value<int> categoryId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => NovelCategoriesCompanion(
                novelId: novelId,
                categoryId: categoryId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int novelId,
                required int categoryId,
                Value<int> rowid = const Value.absent(),
              }) => NovelCategoriesCompanion.insert(
                novelId: novelId,
                categoryId: categoryId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$NovelCategoriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({novelId = false, categoryId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (novelId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.novelId,
                                referencedTable:
                                    $$NovelCategoriesTableReferences
                                        ._novelIdTable(db),
                                referencedColumn:
                                    $$NovelCategoriesTableReferences
                                        ._novelIdTable(db)
                                        .id,
                              )
                              as T;
                    }
                    if (categoryId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.categoryId,
                                referencedTable:
                                    $$NovelCategoriesTableReferences
                                        ._categoryIdTable(db),
                                referencedColumn:
                                    $$NovelCategoriesTableReferences
                                        ._categoryIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$NovelCategoriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $NovelCategoriesTable,
      NovelCategoryEntity,
      $$NovelCategoriesTableFilterComposer,
      $$NovelCategoriesTableOrderingComposer,
      $$NovelCategoriesTableAnnotationComposer,
      $$NovelCategoriesTableCreateCompanionBuilder,
      $$NovelCategoriesTableUpdateCompanionBuilder,
      (NovelCategoryEntity, $$NovelCategoriesTableReferences),
      NovelCategoryEntity,
      PrefetchHooks Function({bool novelId, bool categoryId})
    >;
typedef $$HistoryEntriesTableCreateCompanionBuilder =
    HistoryEntriesCompanion Function({
      Value<int> id,
      required int chapterId,
      required DateTime readAt,
      Value<int?> readingDurationMs,
    });
typedef $$HistoryEntriesTableUpdateCompanionBuilder =
    HistoryEntriesCompanion Function({
      Value<int> id,
      Value<int> chapterId,
      Value<DateTime> readAt,
      Value<int?> readingDurationMs,
    });

final class $$HistoryEntriesTableReferences
    extends BaseReferences<_$AppDatabase, $HistoryEntriesTable, HistoryEntity> {
  $$HistoryEntriesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ChaptersTable _chapterIdTable(_$AppDatabase db) =>
      db.chapters.createAlias(
        $_aliasNameGenerator(db.historyEntries.chapterId, db.chapters.id),
      );

  $$ChaptersTableProcessedTableManager get chapterId {
    final $_column = $_itemColumn<int>('chapter_id')!;

    final manager = $$ChaptersTableTableManager(
      $_db,
      $_db.chapters,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_chapterIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$HistoryEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $HistoryEntriesTable> {
  $$HistoryEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get readAt => $composableBuilder(
    column: $table.readAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get readingDurationMs => $composableBuilder(
    column: $table.readingDurationMs,
    builder: (column) => ColumnFilters(column),
  );

  $$ChaptersTableFilterComposer get chapterId {
    final $$ChaptersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.chapterId,
      referencedTable: $db.chapters,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChaptersTableFilterComposer(
            $db: $db,
            $table: $db.chapters,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$HistoryEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $HistoryEntriesTable> {
  $$HistoryEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get readAt => $composableBuilder(
    column: $table.readAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get readingDurationMs => $composableBuilder(
    column: $table.readingDurationMs,
    builder: (column) => ColumnOrderings(column),
  );

  $$ChaptersTableOrderingComposer get chapterId {
    final $$ChaptersTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.chapterId,
      referencedTable: $db.chapters,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChaptersTableOrderingComposer(
            $db: $db,
            $table: $db.chapters,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$HistoryEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $HistoryEntriesTable> {
  $$HistoryEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get readAt =>
      $composableBuilder(column: $table.readAt, builder: (column) => column);

  GeneratedColumn<int> get readingDurationMs => $composableBuilder(
    column: $table.readingDurationMs,
    builder: (column) => column,
  );

  $$ChaptersTableAnnotationComposer get chapterId {
    final $$ChaptersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.chapterId,
      referencedTable: $db.chapters,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChaptersTableAnnotationComposer(
            $db: $db,
            $table: $db.chapters,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$HistoryEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $HistoryEntriesTable,
          HistoryEntity,
          $$HistoryEntriesTableFilterComposer,
          $$HistoryEntriesTableOrderingComposer,
          $$HistoryEntriesTableAnnotationComposer,
          $$HistoryEntriesTableCreateCompanionBuilder,
          $$HistoryEntriesTableUpdateCompanionBuilder,
          (HistoryEntity, $$HistoryEntriesTableReferences),
          HistoryEntity,
          PrefetchHooks Function({bool chapterId})
        > {
  $$HistoryEntriesTableTableManager(
    _$AppDatabase db,
    $HistoryEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HistoryEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HistoryEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$HistoryEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> chapterId = const Value.absent(),
                Value<DateTime> readAt = const Value.absent(),
                Value<int?> readingDurationMs = const Value.absent(),
              }) => HistoryEntriesCompanion(
                id: id,
                chapterId: chapterId,
                readAt: readAt,
                readingDurationMs: readingDurationMs,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int chapterId,
                required DateTime readAt,
                Value<int?> readingDurationMs = const Value.absent(),
              }) => HistoryEntriesCompanion.insert(
                id: id,
                chapterId: chapterId,
                readAt: readAt,
                readingDurationMs: readingDurationMs,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$HistoryEntriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({chapterId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (chapterId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.chapterId,
                                referencedTable: $$HistoryEntriesTableReferences
                                    ._chapterIdTable(db),
                                referencedColumn:
                                    $$HistoryEntriesTableReferences
                                        ._chapterIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$HistoryEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $HistoryEntriesTable,
      HistoryEntity,
      $$HistoryEntriesTableFilterComposer,
      $$HistoryEntriesTableOrderingComposer,
      $$HistoryEntriesTableAnnotationComposer,
      $$HistoryEntriesTableCreateCompanionBuilder,
      $$HistoryEntriesTableUpdateCompanionBuilder,
      (HistoryEntity, $$HistoryEntriesTableReferences),
      HistoryEntity,
      PrefetchHooks Function({bool chapterId})
    >;
typedef $$DownloadsTableCreateCompanionBuilder =
    DownloadsCompanion Function({
      Value<int> id,
      required int chapterId,
      required String status,
      Value<String?> localPath,
      Value<String?> error,
      Value<int> attempts,
      Value<DateTime?> queuedAt,
      Value<DateTime?> completedAt,
    });
typedef $$DownloadsTableUpdateCompanionBuilder =
    DownloadsCompanion Function({
      Value<int> id,
      Value<int> chapterId,
      Value<String> status,
      Value<String?> localPath,
      Value<String?> error,
      Value<int> attempts,
      Value<DateTime?> queuedAt,
      Value<DateTime?> completedAt,
    });

final class $$DownloadsTableReferences
    extends BaseReferences<_$AppDatabase, $DownloadsTable, DownloadEntity> {
  $$DownloadsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ChaptersTable _chapterIdTable(_$AppDatabase db) =>
      db.chapters.createAlias(
        $_aliasNameGenerator(db.downloads.chapterId, db.chapters.id),
      );

  $$ChaptersTableProcessedTableManager get chapterId {
    final $_column = $_itemColumn<int>('chapter_id')!;

    final manager = $$ChaptersTableTableManager(
      $_db,
      $_db.chapters,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_chapterIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$DownloadsTableFilterComposer
    extends Composer<_$AppDatabase, $DownloadsTable> {
  $$DownloadsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get localPath => $composableBuilder(
    column: $table.localPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get error => $composableBuilder(
    column: $table.error,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get queuedAt => $composableBuilder(
    column: $table.queuedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$ChaptersTableFilterComposer get chapterId {
    final $$ChaptersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.chapterId,
      referencedTable: $db.chapters,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChaptersTableFilterComposer(
            $db: $db,
            $table: $db.chapters,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DownloadsTableOrderingComposer
    extends Composer<_$AppDatabase, $DownloadsTable> {
  $$DownloadsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get localPath => $composableBuilder(
    column: $table.localPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get error => $composableBuilder(
    column: $table.error,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get queuedAt => $composableBuilder(
    column: $table.queuedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$ChaptersTableOrderingComposer get chapterId {
    final $$ChaptersTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.chapterId,
      referencedTable: $db.chapters,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChaptersTableOrderingComposer(
            $db: $db,
            $table: $db.chapters,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DownloadsTableAnnotationComposer
    extends Composer<_$AppDatabase, $DownloadsTable> {
  $$DownloadsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get localPath =>
      $composableBuilder(column: $table.localPath, builder: (column) => column);

  GeneratedColumn<String> get error =>
      $composableBuilder(column: $table.error, builder: (column) => column);

  GeneratedColumn<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => column);

  GeneratedColumn<DateTime> get queuedAt =>
      $composableBuilder(column: $table.queuedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => column,
  );

  $$ChaptersTableAnnotationComposer get chapterId {
    final $$ChaptersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.chapterId,
      referencedTable: $db.chapters,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChaptersTableAnnotationComposer(
            $db: $db,
            $table: $db.chapters,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DownloadsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DownloadsTable,
          DownloadEntity,
          $$DownloadsTableFilterComposer,
          $$DownloadsTableOrderingComposer,
          $$DownloadsTableAnnotationComposer,
          $$DownloadsTableCreateCompanionBuilder,
          $$DownloadsTableUpdateCompanionBuilder,
          (DownloadEntity, $$DownloadsTableReferences),
          DownloadEntity,
          PrefetchHooks Function({bool chapterId})
        > {
  $$DownloadsTableTableManager(_$AppDatabase db, $DownloadsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DownloadsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DownloadsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DownloadsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> chapterId = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> localPath = const Value.absent(),
                Value<String?> error = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<DateTime?> queuedAt = const Value.absent(),
                Value<DateTime?> completedAt = const Value.absent(),
              }) => DownloadsCompanion(
                id: id,
                chapterId: chapterId,
                status: status,
                localPath: localPath,
                error: error,
                attempts: attempts,
                queuedAt: queuedAt,
                completedAt: completedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int chapterId,
                required String status,
                Value<String?> localPath = const Value.absent(),
                Value<String?> error = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<DateTime?> queuedAt = const Value.absent(),
                Value<DateTime?> completedAt = const Value.absent(),
              }) => DownloadsCompanion.insert(
                id: id,
                chapterId: chapterId,
                status: status,
                localPath: localPath,
                error: error,
                attempts: attempts,
                queuedAt: queuedAt,
                completedAt: completedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$DownloadsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({chapterId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (chapterId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.chapterId,
                                referencedTable: $$DownloadsTableReferences
                                    ._chapterIdTable(db),
                                referencedColumn: $$DownloadsTableReferences
                                    ._chapterIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$DownloadsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DownloadsTable,
      DownloadEntity,
      $$DownloadsTableFilterComposer,
      $$DownloadsTableOrderingComposer,
      $$DownloadsTableAnnotationComposer,
      $$DownloadsTableCreateCompanionBuilder,
      $$DownloadsTableUpdateCompanionBuilder,
      (DownloadEntity, $$DownloadsTableReferences),
      DownloadEntity,
      PrefetchHooks Function({bool chapterId})
    >;
typedef $$AppSettingsTableCreateCompanionBuilder =
    AppSettingsCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$AppSettingsTableUpdateCompanionBuilder =
    AppSettingsCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$AppSettingsTableFilterComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AppSettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AppSettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$AppSettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AppSettingsTable,
          AppSettingEntity,
          $$AppSettingsTableFilterComposer,
          $$AppSettingsTableOrderingComposer,
          $$AppSettingsTableAnnotationComposer,
          $$AppSettingsTableCreateCompanionBuilder,
          $$AppSettingsTableUpdateCompanionBuilder,
          (
            AppSettingEntity,
            BaseReferences<_$AppDatabase, $AppSettingsTable, AppSettingEntity>,
          ),
          AppSettingEntity,
          PrefetchHooks Function()
        > {
  $$AppSettingsTableTableManager(_$AppDatabase db, $AppSettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AppSettingsCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => AppSettingsCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AppSettingsTable,
      AppSettingEntity,
      $$AppSettingsTableFilterComposer,
      $$AppSettingsTableOrderingComposer,
      $$AppSettingsTableAnnotationComposer,
      $$AppSettingsTableCreateCompanionBuilder,
      $$AppSettingsTableUpdateCompanionBuilder,
      (
        AppSettingEntity,
        BaseReferences<_$AppDatabase, $AppSettingsTable, AppSettingEntity>,
      ),
      AppSettingEntity,
      PrefetchHooks Function()
    >;
typedef $$PluginSettingsTableCreateCompanionBuilder =
    PluginSettingsCompanion Function({
      required String pluginId,
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$PluginSettingsTableUpdateCompanionBuilder =
    PluginSettingsCompanion Function({
      Value<String> pluginId,
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

final class $$PluginSettingsTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $PluginSettingsTable,
          PluginSettingEntity
        > {
  $$PluginSettingsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $PluginsTable _pluginIdTable(_$AppDatabase db) =>
      db.plugins.createAlias(
        $_aliasNameGenerator(db.pluginSettings.pluginId, db.plugins.id),
      );

  $$PluginsTableProcessedTableManager get pluginId {
    final $_column = $_itemColumn<String>('plugin_id')!;

    final manager = $$PluginsTableTableManager(
      $_db,
      $_db.plugins,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_pluginIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$PluginSettingsTableFilterComposer
    extends Composer<_$AppDatabase, $PluginSettingsTable> {
  $$PluginSettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );

  $$PluginsTableFilterComposer get pluginId {
    final $$PluginsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pluginId,
      referencedTable: $db.plugins,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PluginsTableFilterComposer(
            $db: $db,
            $table: $db.plugins,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PluginSettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $PluginSettingsTable> {
  $$PluginSettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );

  $$PluginsTableOrderingComposer get pluginId {
    final $$PluginsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pluginId,
      referencedTable: $db.plugins,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PluginsTableOrderingComposer(
            $db: $db,
            $table: $db.plugins,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PluginSettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PluginSettingsTable> {
  $$PluginSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  $$PluginsTableAnnotationComposer get pluginId {
    final $$PluginsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.pluginId,
      referencedTable: $db.plugins,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PluginsTableAnnotationComposer(
            $db: $db,
            $table: $db.plugins,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PluginSettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PluginSettingsTable,
          PluginSettingEntity,
          $$PluginSettingsTableFilterComposer,
          $$PluginSettingsTableOrderingComposer,
          $$PluginSettingsTableAnnotationComposer,
          $$PluginSettingsTableCreateCompanionBuilder,
          $$PluginSettingsTableUpdateCompanionBuilder,
          (PluginSettingEntity, $$PluginSettingsTableReferences),
          PluginSettingEntity,
          PrefetchHooks Function({bool pluginId})
        > {
  $$PluginSettingsTableTableManager(
    _$AppDatabase db,
    $PluginSettingsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PluginSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PluginSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PluginSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> pluginId = const Value.absent(),
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PluginSettingsCompanion(
                pluginId: pluginId,
                key: key,
                value: value,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String pluginId,
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => PluginSettingsCompanion.insert(
                pluginId: pluginId,
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$PluginSettingsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({pluginId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (pluginId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.pluginId,
                                referencedTable: $$PluginSettingsTableReferences
                                    ._pluginIdTable(db),
                                referencedColumn:
                                    $$PluginSettingsTableReferences
                                        ._pluginIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$PluginSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PluginSettingsTable,
      PluginSettingEntity,
      $$PluginSettingsTableFilterComposer,
      $$PluginSettingsTableOrderingComposer,
      $$PluginSettingsTableAnnotationComposer,
      $$PluginSettingsTableCreateCompanionBuilder,
      $$PluginSettingsTableUpdateCompanionBuilder,
      (PluginSettingEntity, $$PluginSettingsTableReferences),
      PluginSettingEntity,
      PrefetchHooks Function({bool pluginId})
    >;
typedef $$ReadingPositionsTableCreateCompanionBuilder =
    ReadingPositionsCompanion Function({
      Value<int> chapterId,
      required int item,
      required double itemOffset,
    });
typedef $$ReadingPositionsTableUpdateCompanionBuilder =
    ReadingPositionsCompanion Function({
      Value<int> chapterId,
      Value<int> item,
      Value<double> itemOffset,
    });

final class $$ReadingPositionsTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $ReadingPositionsTable,
          ReadingPositionEntity
        > {
  $$ReadingPositionsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ChaptersTable _chapterIdTable(_$AppDatabase db) =>
      db.chapters.createAlias(
        $_aliasNameGenerator(db.readingPositions.chapterId, db.chapters.id),
      );

  $$ChaptersTableProcessedTableManager get chapterId {
    final $_column = $_itemColumn<int>('chapter_id')!;

    final manager = $$ChaptersTableTableManager(
      $_db,
      $_db.chapters,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_chapterIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ReadingPositionsTableFilterComposer
    extends Composer<_$AppDatabase, $ReadingPositionsTable> {
  $$ReadingPositionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get item => $composableBuilder(
    column: $table.item,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get itemOffset => $composableBuilder(
    column: $table.itemOffset,
    builder: (column) => ColumnFilters(column),
  );

  $$ChaptersTableFilterComposer get chapterId {
    final $$ChaptersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.chapterId,
      referencedTable: $db.chapters,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChaptersTableFilterComposer(
            $db: $db,
            $table: $db.chapters,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ReadingPositionsTableOrderingComposer
    extends Composer<_$AppDatabase, $ReadingPositionsTable> {
  $$ReadingPositionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get item => $composableBuilder(
    column: $table.item,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get itemOffset => $composableBuilder(
    column: $table.itemOffset,
    builder: (column) => ColumnOrderings(column),
  );

  $$ChaptersTableOrderingComposer get chapterId {
    final $$ChaptersTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.chapterId,
      referencedTable: $db.chapters,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChaptersTableOrderingComposer(
            $db: $db,
            $table: $db.chapters,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ReadingPositionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReadingPositionsTable> {
  $$ReadingPositionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get item =>
      $composableBuilder(column: $table.item, builder: (column) => column);

  GeneratedColumn<double> get itemOffset => $composableBuilder(
    column: $table.itemOffset,
    builder: (column) => column,
  );

  $$ChaptersTableAnnotationComposer get chapterId {
    final $$ChaptersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.chapterId,
      referencedTable: $db.chapters,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChaptersTableAnnotationComposer(
            $db: $db,
            $table: $db.chapters,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ReadingPositionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ReadingPositionsTable,
          ReadingPositionEntity,
          $$ReadingPositionsTableFilterComposer,
          $$ReadingPositionsTableOrderingComposer,
          $$ReadingPositionsTableAnnotationComposer,
          $$ReadingPositionsTableCreateCompanionBuilder,
          $$ReadingPositionsTableUpdateCompanionBuilder,
          (ReadingPositionEntity, $$ReadingPositionsTableReferences),
          ReadingPositionEntity,
          PrefetchHooks Function({bool chapterId})
        > {
  $$ReadingPositionsTableTableManager(
    _$AppDatabase db,
    $ReadingPositionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReadingPositionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReadingPositionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReadingPositionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> chapterId = const Value.absent(),
                Value<int> item = const Value.absent(),
                Value<double> itemOffset = const Value.absent(),
              }) => ReadingPositionsCompanion(
                chapterId: chapterId,
                item: item,
                itemOffset: itemOffset,
              ),
          createCompanionCallback:
              ({
                Value<int> chapterId = const Value.absent(),
                required int item,
                required double itemOffset,
              }) => ReadingPositionsCompanion.insert(
                chapterId: chapterId,
                item: item,
                itemOffset: itemOffset,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$ReadingPositionsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({chapterId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (chapterId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.chapterId,
                                referencedTable:
                                    $$ReadingPositionsTableReferences
                                        ._chapterIdTable(db),
                                referencedColumn:
                                    $$ReadingPositionsTableReferences
                                        ._chapterIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ReadingPositionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ReadingPositionsTable,
      ReadingPositionEntity,
      $$ReadingPositionsTableFilterComposer,
      $$ReadingPositionsTableOrderingComposer,
      $$ReadingPositionsTableAnnotationComposer,
      $$ReadingPositionsTableCreateCompanionBuilder,
      $$ReadingPositionsTableUpdateCompanionBuilder,
      (ReadingPositionEntity, $$ReadingPositionsTableReferences),
      ReadingPositionEntity,
      PrefetchHooks Function({bool chapterId})
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$NovelsTableTableManager get novels =>
      $$NovelsTableTableManager(_db, _db.novels);
  $$ChaptersTableTableManager get chapters =>
      $$ChaptersTableTableManager(_db, _db.chapters);
  $$PluginsTableTableManager get plugins =>
      $$PluginsTableTableManager(_db, _db.plugins);
  $$PluginReposTableTableManager get pluginRepos =>
      $$PluginReposTableTableManager(_db, _db.pluginRepos);
  $$CategoriesTableTableManager get categories =>
      $$CategoriesTableTableManager(_db, _db.categories);
  $$NovelCategoriesTableTableManager get novelCategories =>
      $$NovelCategoriesTableTableManager(_db, _db.novelCategories);
  $$HistoryEntriesTableTableManager get historyEntries =>
      $$HistoryEntriesTableTableManager(_db, _db.historyEntries);
  $$DownloadsTableTableManager get downloads =>
      $$DownloadsTableTableManager(_db, _db.downloads);
  $$AppSettingsTableTableManager get appSettings =>
      $$AppSettingsTableTableManager(_db, _db.appSettings);
  $$PluginSettingsTableTableManager get pluginSettings =>
      $$PluginSettingsTableTableManager(_db, _db.pluginSettings);
  $$ReadingPositionsTableTableManager get readingPositions =>
      $$ReadingPositionsTableTableManager(_db, _db.readingPositions);
}
