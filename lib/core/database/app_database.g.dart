// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $ShowsTable extends Shows with TableInfo<$ShowsTable, Show> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ShowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _localIdMeta = const VerificationMeta(
    'localId',
  );
  @override
  late final GeneratedColumn<int> localId = GeneratedColumn<int>(
    'local_id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<MediaSource, String> source =
      GeneratedColumn<String>(
        'source',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<MediaSource>($ShowsTable.$convertersource);
  static const VerificationMeta _externalIdMeta = const VerificationMeta(
    'externalId',
  );
  @override
  late final GeneratedColumn<String> externalId = GeneratedColumn<String>(
    'external_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<MediaType, String> mediaType =
      GeneratedColumn<String>(
        'media_type',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('tv'),
      ).withConverter<MediaType>($ShowsTable.$convertermediaType);
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _overviewMeta = const VerificationMeta(
    'overview',
  );
  @override
  late final GeneratedColumn<String> overview = GeneratedColumn<String>(
    'overview',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _posterPathMeta = const VerificationMeta(
    'posterPath',
  );
  @override
  late final GeneratedColumn<String> posterPath = GeneratedColumn<String>(
    'poster_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<ShowStatus, String> status =
      GeneratedColumn<String>(
        'status',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('watching'),
      ).withConverter<ShowStatus>($ShowsTable.$converterstatus);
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
  @override
  List<GeneratedColumn> get $columns => [
    localId,
    source,
    externalId,
    mediaType,
    title,
    overview,
    posterPath,
    status,
    lastSyncedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'shows';
  @override
  VerificationContext validateIntegrity(
    Insertable<Show> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('local_id')) {
      context.handle(
        _localIdMeta,
        localId.isAcceptableOrUnknown(data['local_id']!, _localIdMeta),
      );
    }
    if (data.containsKey('external_id')) {
      context.handle(
        _externalIdMeta,
        externalId.isAcceptableOrUnknown(data['external_id']!, _externalIdMeta),
      );
    } else if (isInserting) {
      context.missing(_externalIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('overview')) {
      context.handle(
        _overviewMeta,
        overview.isAcceptableOrUnknown(data['overview']!, _overviewMeta),
      );
    }
    if (data.containsKey('poster_path')) {
      context.handle(
        _posterPathMeta,
        posterPath.isAcceptableOrUnknown(data['poster_path']!, _posterPathMeta),
      );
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
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {localId};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {source, externalId},
  ];
  @override
  Show map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Show(
      localId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}local_id'],
      )!,
      source: $ShowsTable.$convertersource.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}source'],
        )!,
      ),
      externalId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}external_id'],
      )!,
      mediaType: $ShowsTable.$convertermediaType.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}media_type'],
        )!,
      ),
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      overview: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}overview'],
      )!,
      posterPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}poster_path'],
      ),
      status: $ShowsTable.$converterstatus.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}status'],
        )!,
      ),
      lastSyncedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_synced_at'],
      ),
    );
  }

  @override
  $ShowsTable createAlias(String alias) {
    return $ShowsTable(attachedDatabase, alias);
  }

  static TypeConverter<MediaSource, String> $convertersource =
      const MediaSourceConverter();
  static TypeConverter<MediaType, String> $convertermediaType =
      const MediaTypeConverter();
  static TypeConverter<ShowStatus, String> $converterstatus =
      const ShowStatusConverter();
}

class Show extends DataClass implements Insertable<Show> {
  final int localId;
  final MediaSource source;
  final String externalId;
  final MediaType mediaType;
  final String title;
  final String overview;
  final String? posterPath;
  final ShowStatus status;
  final DateTime? lastSyncedAt;
  const Show({
    required this.localId,
    required this.source,
    required this.externalId,
    required this.mediaType,
    required this.title,
    required this.overview,
    this.posterPath,
    required this.status,
    this.lastSyncedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['local_id'] = Variable<int>(localId);
    {
      map['source'] = Variable<String>(
        $ShowsTable.$convertersource.toSql(source),
      );
    }
    map['external_id'] = Variable<String>(externalId);
    {
      map['media_type'] = Variable<String>(
        $ShowsTable.$convertermediaType.toSql(mediaType),
      );
    }
    map['title'] = Variable<String>(title);
    map['overview'] = Variable<String>(overview);
    if (!nullToAbsent || posterPath != null) {
      map['poster_path'] = Variable<String>(posterPath);
    }
    {
      map['status'] = Variable<String>(
        $ShowsTable.$converterstatus.toSql(status),
      );
    }
    if (!nullToAbsent || lastSyncedAt != null) {
      map['last_synced_at'] = Variable<DateTime>(lastSyncedAt);
    }
    return map;
  }

  ShowsCompanion toCompanion(bool nullToAbsent) {
    return ShowsCompanion(
      localId: Value(localId),
      source: Value(source),
      externalId: Value(externalId),
      mediaType: Value(mediaType),
      title: Value(title),
      overview: Value(overview),
      posterPath: posterPath == null && nullToAbsent
          ? const Value.absent()
          : Value(posterPath),
      status: Value(status),
      lastSyncedAt: lastSyncedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastSyncedAt),
    );
  }

  factory Show.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Show(
      localId: serializer.fromJson<int>(json['localId']),
      source: serializer.fromJson<MediaSource>(json['source']),
      externalId: serializer.fromJson<String>(json['externalId']),
      mediaType: serializer.fromJson<MediaType>(json['mediaType']),
      title: serializer.fromJson<String>(json['title']),
      overview: serializer.fromJson<String>(json['overview']),
      posterPath: serializer.fromJson<String?>(json['posterPath']),
      status: serializer.fromJson<ShowStatus>(json['status']),
      lastSyncedAt: serializer.fromJson<DateTime?>(json['lastSyncedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'localId': serializer.toJson<int>(localId),
      'source': serializer.toJson<MediaSource>(source),
      'externalId': serializer.toJson<String>(externalId),
      'mediaType': serializer.toJson<MediaType>(mediaType),
      'title': serializer.toJson<String>(title),
      'overview': serializer.toJson<String>(overview),
      'posterPath': serializer.toJson<String?>(posterPath),
      'status': serializer.toJson<ShowStatus>(status),
      'lastSyncedAt': serializer.toJson<DateTime?>(lastSyncedAt),
    };
  }

  Show copyWith({
    int? localId,
    MediaSource? source,
    String? externalId,
    MediaType? mediaType,
    String? title,
    String? overview,
    Value<String?> posterPath = const Value.absent(),
    ShowStatus? status,
    Value<DateTime?> lastSyncedAt = const Value.absent(),
  }) => Show(
    localId: localId ?? this.localId,
    source: source ?? this.source,
    externalId: externalId ?? this.externalId,
    mediaType: mediaType ?? this.mediaType,
    title: title ?? this.title,
    overview: overview ?? this.overview,
    posterPath: posterPath.present ? posterPath.value : this.posterPath,
    status: status ?? this.status,
    lastSyncedAt: lastSyncedAt.present ? lastSyncedAt.value : this.lastSyncedAt,
  );
  Show copyWithCompanion(ShowsCompanion data) {
    return Show(
      localId: data.localId.present ? data.localId.value : this.localId,
      source: data.source.present ? data.source.value : this.source,
      externalId: data.externalId.present
          ? data.externalId.value
          : this.externalId,
      mediaType: data.mediaType.present ? data.mediaType.value : this.mediaType,
      title: data.title.present ? data.title.value : this.title,
      overview: data.overview.present ? data.overview.value : this.overview,
      posterPath: data.posterPath.present
          ? data.posterPath.value
          : this.posterPath,
      status: data.status.present ? data.status.value : this.status,
      lastSyncedAt: data.lastSyncedAt.present
          ? data.lastSyncedAt.value
          : this.lastSyncedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Show(')
          ..write('localId: $localId, ')
          ..write('source: $source, ')
          ..write('externalId: $externalId, ')
          ..write('mediaType: $mediaType, ')
          ..write('title: $title, ')
          ..write('overview: $overview, ')
          ..write('posterPath: $posterPath, ')
          ..write('status: $status, ')
          ..write('lastSyncedAt: $lastSyncedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    localId,
    source,
    externalId,
    mediaType,
    title,
    overview,
    posterPath,
    status,
    lastSyncedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Show &&
          other.localId == this.localId &&
          other.source == this.source &&
          other.externalId == this.externalId &&
          other.mediaType == this.mediaType &&
          other.title == this.title &&
          other.overview == this.overview &&
          other.posterPath == this.posterPath &&
          other.status == this.status &&
          other.lastSyncedAt == this.lastSyncedAt);
}

class ShowsCompanion extends UpdateCompanion<Show> {
  final Value<int> localId;
  final Value<MediaSource> source;
  final Value<String> externalId;
  final Value<MediaType> mediaType;
  final Value<String> title;
  final Value<String> overview;
  final Value<String?> posterPath;
  final Value<ShowStatus> status;
  final Value<DateTime?> lastSyncedAt;
  const ShowsCompanion({
    this.localId = const Value.absent(),
    this.source = const Value.absent(),
    this.externalId = const Value.absent(),
    this.mediaType = const Value.absent(),
    this.title = const Value.absent(),
    this.overview = const Value.absent(),
    this.posterPath = const Value.absent(),
    this.status = const Value.absent(),
    this.lastSyncedAt = const Value.absent(),
  });
  ShowsCompanion.insert({
    this.localId = const Value.absent(),
    required MediaSource source,
    required String externalId,
    this.mediaType = const Value.absent(),
    required String title,
    this.overview = const Value.absent(),
    this.posterPath = const Value.absent(),
    this.status = const Value.absent(),
    this.lastSyncedAt = const Value.absent(),
  }) : source = Value(source),
       externalId = Value(externalId),
       title = Value(title);
  static Insertable<Show> custom({
    Expression<int>? localId,
    Expression<String>? source,
    Expression<String>? externalId,
    Expression<String>? mediaType,
    Expression<String>? title,
    Expression<String>? overview,
    Expression<String>? posterPath,
    Expression<String>? status,
    Expression<DateTime>? lastSyncedAt,
  }) {
    return RawValuesInsertable({
      if (localId != null) 'local_id': localId,
      if (source != null) 'source': source,
      if (externalId != null) 'external_id': externalId,
      if (mediaType != null) 'media_type': mediaType,
      if (title != null) 'title': title,
      if (overview != null) 'overview': overview,
      if (posterPath != null) 'poster_path': posterPath,
      if (status != null) 'status': status,
      if (lastSyncedAt != null) 'last_synced_at': lastSyncedAt,
    });
  }

  ShowsCompanion copyWith({
    Value<int>? localId,
    Value<MediaSource>? source,
    Value<String>? externalId,
    Value<MediaType>? mediaType,
    Value<String>? title,
    Value<String>? overview,
    Value<String?>? posterPath,
    Value<ShowStatus>? status,
    Value<DateTime?>? lastSyncedAt,
  }) {
    return ShowsCompanion(
      localId: localId ?? this.localId,
      source: source ?? this.source,
      externalId: externalId ?? this.externalId,
      mediaType: mediaType ?? this.mediaType,
      title: title ?? this.title,
      overview: overview ?? this.overview,
      posterPath: posterPath ?? this.posterPath,
      status: status ?? this.status,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (localId.present) {
      map['local_id'] = Variable<int>(localId.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(
        $ShowsTable.$convertersource.toSql(source.value),
      );
    }
    if (externalId.present) {
      map['external_id'] = Variable<String>(externalId.value);
    }
    if (mediaType.present) {
      map['media_type'] = Variable<String>(
        $ShowsTable.$convertermediaType.toSql(mediaType.value),
      );
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (overview.present) {
      map['overview'] = Variable<String>(overview.value);
    }
    if (posterPath.present) {
      map['poster_path'] = Variable<String>(posterPath.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(
        $ShowsTable.$converterstatus.toSql(status.value),
      );
    }
    if (lastSyncedAt.present) {
      map['last_synced_at'] = Variable<DateTime>(lastSyncedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ShowsCompanion(')
          ..write('localId: $localId, ')
          ..write('source: $source, ')
          ..write('externalId: $externalId, ')
          ..write('mediaType: $mediaType, ')
          ..write('title: $title, ')
          ..write('overview: $overview, ')
          ..write('posterPath: $posterPath, ')
          ..write('status: $status, ')
          ..write('lastSyncedAt: $lastSyncedAt')
          ..write(')'))
        .toString();
  }
}

class $EpisodesTable extends Episodes with TableInfo<$EpisodesTable, Episode> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EpisodesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _localIdMeta = const VerificationMeta(
    'localId',
  );
  @override
  late final GeneratedColumn<int> localId = GeneratedColumn<int>(
    'local_id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _showLocalIdMeta = const VerificationMeta(
    'showLocalId',
  );
  @override
  late final GeneratedColumn<int> showLocalId = GeneratedColumn<int>(
    'show_local_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES shows (local_id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _seasonNumberMeta = const VerificationMeta(
    'seasonNumber',
  );
  @override
  late final GeneratedColumn<int> seasonNumber = GeneratedColumn<int>(
    'season_number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _episodeNumberMeta = const VerificationMeta(
    'episodeNumber',
  );
  @override
  late final GeneratedColumn<int> episodeNumber = GeneratedColumn<int>(
    'episode_number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _airDateMeta = const VerificationMeta(
    'airDate',
  );
  @override
  late final GeneratedColumn<DateTime> airDate = GeneratedColumn<DateTime>(
    'air_date',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _watchedMeta = const VerificationMeta(
    'watched',
  );
  @override
  late final GeneratedColumn<bool> watched = GeneratedColumn<bool>(
    'watched',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("watched" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _watchedAtMeta = const VerificationMeta(
    'watchedAt',
  );
  @override
  late final GeneratedColumn<DateTime> watchedAt = GeneratedColumn<DateTime>(
    'watched_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    localId,
    showLocalId,
    seasonNumber,
    episodeNumber,
    title,
    airDate,
    watched,
    watchedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'episodes';
  @override
  VerificationContext validateIntegrity(
    Insertable<Episode> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('local_id')) {
      context.handle(
        _localIdMeta,
        localId.isAcceptableOrUnknown(data['local_id']!, _localIdMeta),
      );
    }
    if (data.containsKey('show_local_id')) {
      context.handle(
        _showLocalIdMeta,
        showLocalId.isAcceptableOrUnknown(
          data['show_local_id']!,
          _showLocalIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_showLocalIdMeta);
    }
    if (data.containsKey('season_number')) {
      context.handle(
        _seasonNumberMeta,
        seasonNumber.isAcceptableOrUnknown(
          data['season_number']!,
          _seasonNumberMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_seasonNumberMeta);
    }
    if (data.containsKey('episode_number')) {
      context.handle(
        _episodeNumberMeta,
        episodeNumber.isAcceptableOrUnknown(
          data['episode_number']!,
          _episodeNumberMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_episodeNumberMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    if (data.containsKey('air_date')) {
      context.handle(
        _airDateMeta,
        airDate.isAcceptableOrUnknown(data['air_date']!, _airDateMeta),
      );
    }
    if (data.containsKey('watched')) {
      context.handle(
        _watchedMeta,
        watched.isAcceptableOrUnknown(data['watched']!, _watchedMeta),
      );
    }
    if (data.containsKey('watched_at')) {
      context.handle(
        _watchedAtMeta,
        watchedAt.isAcceptableOrUnknown(data['watched_at']!, _watchedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {localId};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {showLocalId, seasonNumber, episodeNumber},
  ];
  @override
  Episode map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Episode(
      localId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}local_id'],
      )!,
      showLocalId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}show_local_id'],
      )!,
      seasonNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}season_number'],
      )!,
      episodeNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}episode_number'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      airDate: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}air_date'],
      ),
      watched: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}watched'],
      )!,
      watchedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}watched_at'],
      ),
    );
  }

  @override
  $EpisodesTable createAlias(String alias) {
    return $EpisodesTable(attachedDatabase, alias);
  }
}

class Episode extends DataClass implements Insertable<Episode> {
  final int localId;
  final int showLocalId;
  final int seasonNumber;
  final int episodeNumber;
  final String title;
  final DateTime? airDate;
  final bool watched;
  final DateTime? watchedAt;
  const Episode({
    required this.localId,
    required this.showLocalId,
    required this.seasonNumber,
    required this.episodeNumber,
    required this.title,
    this.airDate,
    required this.watched,
    this.watchedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['local_id'] = Variable<int>(localId);
    map['show_local_id'] = Variable<int>(showLocalId);
    map['season_number'] = Variable<int>(seasonNumber);
    map['episode_number'] = Variable<int>(episodeNumber);
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || airDate != null) {
      map['air_date'] = Variable<DateTime>(airDate);
    }
    map['watched'] = Variable<bool>(watched);
    if (!nullToAbsent || watchedAt != null) {
      map['watched_at'] = Variable<DateTime>(watchedAt);
    }
    return map;
  }

  EpisodesCompanion toCompanion(bool nullToAbsent) {
    return EpisodesCompanion(
      localId: Value(localId),
      showLocalId: Value(showLocalId),
      seasonNumber: Value(seasonNumber),
      episodeNumber: Value(episodeNumber),
      title: Value(title),
      airDate: airDate == null && nullToAbsent
          ? const Value.absent()
          : Value(airDate),
      watched: Value(watched),
      watchedAt: watchedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(watchedAt),
    );
  }

  factory Episode.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Episode(
      localId: serializer.fromJson<int>(json['localId']),
      showLocalId: serializer.fromJson<int>(json['showLocalId']),
      seasonNumber: serializer.fromJson<int>(json['seasonNumber']),
      episodeNumber: serializer.fromJson<int>(json['episodeNumber']),
      title: serializer.fromJson<String>(json['title']),
      airDate: serializer.fromJson<DateTime?>(json['airDate']),
      watched: serializer.fromJson<bool>(json['watched']),
      watchedAt: serializer.fromJson<DateTime?>(json['watchedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'localId': serializer.toJson<int>(localId),
      'showLocalId': serializer.toJson<int>(showLocalId),
      'seasonNumber': serializer.toJson<int>(seasonNumber),
      'episodeNumber': serializer.toJson<int>(episodeNumber),
      'title': serializer.toJson<String>(title),
      'airDate': serializer.toJson<DateTime?>(airDate),
      'watched': serializer.toJson<bool>(watched),
      'watchedAt': serializer.toJson<DateTime?>(watchedAt),
    };
  }

  Episode copyWith({
    int? localId,
    int? showLocalId,
    int? seasonNumber,
    int? episodeNumber,
    String? title,
    Value<DateTime?> airDate = const Value.absent(),
    bool? watched,
    Value<DateTime?> watchedAt = const Value.absent(),
  }) => Episode(
    localId: localId ?? this.localId,
    showLocalId: showLocalId ?? this.showLocalId,
    seasonNumber: seasonNumber ?? this.seasonNumber,
    episodeNumber: episodeNumber ?? this.episodeNumber,
    title: title ?? this.title,
    airDate: airDate.present ? airDate.value : this.airDate,
    watched: watched ?? this.watched,
    watchedAt: watchedAt.present ? watchedAt.value : this.watchedAt,
  );
  Episode copyWithCompanion(EpisodesCompanion data) {
    return Episode(
      localId: data.localId.present ? data.localId.value : this.localId,
      showLocalId: data.showLocalId.present
          ? data.showLocalId.value
          : this.showLocalId,
      seasonNumber: data.seasonNumber.present
          ? data.seasonNumber.value
          : this.seasonNumber,
      episodeNumber: data.episodeNumber.present
          ? data.episodeNumber.value
          : this.episodeNumber,
      title: data.title.present ? data.title.value : this.title,
      airDate: data.airDate.present ? data.airDate.value : this.airDate,
      watched: data.watched.present ? data.watched.value : this.watched,
      watchedAt: data.watchedAt.present ? data.watchedAt.value : this.watchedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Episode(')
          ..write('localId: $localId, ')
          ..write('showLocalId: $showLocalId, ')
          ..write('seasonNumber: $seasonNumber, ')
          ..write('episodeNumber: $episodeNumber, ')
          ..write('title: $title, ')
          ..write('airDate: $airDate, ')
          ..write('watched: $watched, ')
          ..write('watchedAt: $watchedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    localId,
    showLocalId,
    seasonNumber,
    episodeNumber,
    title,
    airDate,
    watched,
    watchedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Episode &&
          other.localId == this.localId &&
          other.showLocalId == this.showLocalId &&
          other.seasonNumber == this.seasonNumber &&
          other.episodeNumber == this.episodeNumber &&
          other.title == this.title &&
          other.airDate == this.airDate &&
          other.watched == this.watched &&
          other.watchedAt == this.watchedAt);
}

class EpisodesCompanion extends UpdateCompanion<Episode> {
  final Value<int> localId;
  final Value<int> showLocalId;
  final Value<int> seasonNumber;
  final Value<int> episodeNumber;
  final Value<String> title;
  final Value<DateTime?> airDate;
  final Value<bool> watched;
  final Value<DateTime?> watchedAt;
  const EpisodesCompanion({
    this.localId = const Value.absent(),
    this.showLocalId = const Value.absent(),
    this.seasonNumber = const Value.absent(),
    this.episodeNumber = const Value.absent(),
    this.title = const Value.absent(),
    this.airDate = const Value.absent(),
    this.watched = const Value.absent(),
    this.watchedAt = const Value.absent(),
  });
  EpisodesCompanion.insert({
    this.localId = const Value.absent(),
    required int showLocalId,
    required int seasonNumber,
    required int episodeNumber,
    this.title = const Value.absent(),
    this.airDate = const Value.absent(),
    this.watched = const Value.absent(),
    this.watchedAt = const Value.absent(),
  }) : showLocalId = Value(showLocalId),
       seasonNumber = Value(seasonNumber),
       episodeNumber = Value(episodeNumber);
  static Insertable<Episode> custom({
    Expression<int>? localId,
    Expression<int>? showLocalId,
    Expression<int>? seasonNumber,
    Expression<int>? episodeNumber,
    Expression<String>? title,
    Expression<DateTime>? airDate,
    Expression<bool>? watched,
    Expression<DateTime>? watchedAt,
  }) {
    return RawValuesInsertable({
      if (localId != null) 'local_id': localId,
      if (showLocalId != null) 'show_local_id': showLocalId,
      if (seasonNumber != null) 'season_number': seasonNumber,
      if (episodeNumber != null) 'episode_number': episodeNumber,
      if (title != null) 'title': title,
      if (airDate != null) 'air_date': airDate,
      if (watched != null) 'watched': watched,
      if (watchedAt != null) 'watched_at': watchedAt,
    });
  }

  EpisodesCompanion copyWith({
    Value<int>? localId,
    Value<int>? showLocalId,
    Value<int>? seasonNumber,
    Value<int>? episodeNumber,
    Value<String>? title,
    Value<DateTime?>? airDate,
    Value<bool>? watched,
    Value<DateTime?>? watchedAt,
  }) {
    return EpisodesCompanion(
      localId: localId ?? this.localId,
      showLocalId: showLocalId ?? this.showLocalId,
      seasonNumber: seasonNumber ?? this.seasonNumber,
      episodeNumber: episodeNumber ?? this.episodeNumber,
      title: title ?? this.title,
      airDate: airDate ?? this.airDate,
      watched: watched ?? this.watched,
      watchedAt: watchedAt ?? this.watchedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (localId.present) {
      map['local_id'] = Variable<int>(localId.value);
    }
    if (showLocalId.present) {
      map['show_local_id'] = Variable<int>(showLocalId.value);
    }
    if (seasonNumber.present) {
      map['season_number'] = Variable<int>(seasonNumber.value);
    }
    if (episodeNumber.present) {
      map['episode_number'] = Variable<int>(episodeNumber.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (airDate.present) {
      map['air_date'] = Variable<DateTime>(airDate.value);
    }
    if (watched.present) {
      map['watched'] = Variable<bool>(watched.value);
    }
    if (watchedAt.present) {
      map['watched_at'] = Variable<DateTime>(watchedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EpisodesCompanion(')
          ..write('localId: $localId, ')
          ..write('showLocalId: $showLocalId, ')
          ..write('seasonNumber: $seasonNumber, ')
          ..write('episodeNumber: $episodeNumber, ')
          ..write('title: $title, ')
          ..write('airDate: $airDate, ')
          ..write('watched: $watched, ')
          ..write('watchedAt: $watchedAt')
          ..write(')'))
        .toString();
  }
}

class $BackupStatesTable extends BackupStates
    with TableInfo<$BackupStatesTable, BackupStateEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BackupStatesTable(this.attachedDatabase, [this._alias]);
  @override
  late final GeneratedColumnWithTypeConverter<BackupProviderType, String>
  provider = GeneratedColumn<String>(
    'provider',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  ).withConverter<BackupProviderType>($BackupStatesTable.$converterprovider);
  static const VerificationMeta _lastBackupAtMeta = const VerificationMeta(
    'lastBackupAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastBackupAt = GeneratedColumn<DateTime>(
    'last_backup_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastRestoreAtMeta = const VerificationMeta(
    'lastRestoreAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastRestoreAt =
      GeneratedColumn<DateTime>(
        'last_restore_at',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _remoteFileIdMeta = const VerificationMeta(
    'remoteFileId',
  );
  @override
  late final GeneratedColumn<String> remoteFileId = GeneratedColumn<String>(
    'remote_file_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    provider,
    lastBackupAt,
    lastRestoreAt,
    remoteFileId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'backup_state';
  @override
  VerificationContext validateIntegrity(
    Insertable<BackupStateEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('last_backup_at')) {
      context.handle(
        _lastBackupAtMeta,
        lastBackupAt.isAcceptableOrUnknown(
          data['last_backup_at']!,
          _lastBackupAtMeta,
        ),
      );
    }
    if (data.containsKey('last_restore_at')) {
      context.handle(
        _lastRestoreAtMeta,
        lastRestoreAt.isAcceptableOrUnknown(
          data['last_restore_at']!,
          _lastRestoreAtMeta,
        ),
      );
    }
    if (data.containsKey('remote_file_id')) {
      context.handle(
        _remoteFileIdMeta,
        remoteFileId.isAcceptableOrUnknown(
          data['remote_file_id']!,
          _remoteFileIdMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {provider};
  @override
  BackupStateEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BackupStateEntry(
      provider: $BackupStatesTable.$converterprovider.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}provider'],
        )!,
      ),
      lastBackupAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_backup_at'],
      ),
      lastRestoreAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_restore_at'],
      ),
      remoteFileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}remote_file_id'],
      ),
    );
  }

  @override
  $BackupStatesTable createAlias(String alias) {
    return $BackupStatesTable(attachedDatabase, alias);
  }

  static TypeConverter<BackupProviderType, String> $converterprovider =
      const BackupProviderTypeConverter();
}

class BackupStateEntry extends DataClass
    implements Insertable<BackupStateEntry> {
  final BackupProviderType provider;
  final DateTime? lastBackupAt;
  final DateTime? lastRestoreAt;
  final String? remoteFileId;
  const BackupStateEntry({
    required this.provider,
    this.lastBackupAt,
    this.lastRestoreAt,
    this.remoteFileId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    {
      map['provider'] = Variable<String>(
        $BackupStatesTable.$converterprovider.toSql(provider),
      );
    }
    if (!nullToAbsent || lastBackupAt != null) {
      map['last_backup_at'] = Variable<DateTime>(lastBackupAt);
    }
    if (!nullToAbsent || lastRestoreAt != null) {
      map['last_restore_at'] = Variable<DateTime>(lastRestoreAt);
    }
    if (!nullToAbsent || remoteFileId != null) {
      map['remote_file_id'] = Variable<String>(remoteFileId);
    }
    return map;
  }

  BackupStatesCompanion toCompanion(bool nullToAbsent) {
    return BackupStatesCompanion(
      provider: Value(provider),
      lastBackupAt: lastBackupAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastBackupAt),
      lastRestoreAt: lastRestoreAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastRestoreAt),
      remoteFileId: remoteFileId == null && nullToAbsent
          ? const Value.absent()
          : Value(remoteFileId),
    );
  }

  factory BackupStateEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BackupStateEntry(
      provider: serializer.fromJson<BackupProviderType>(json['provider']),
      lastBackupAt: serializer.fromJson<DateTime?>(json['lastBackupAt']),
      lastRestoreAt: serializer.fromJson<DateTime?>(json['lastRestoreAt']),
      remoteFileId: serializer.fromJson<String?>(json['remoteFileId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'provider': serializer.toJson<BackupProviderType>(provider),
      'lastBackupAt': serializer.toJson<DateTime?>(lastBackupAt),
      'lastRestoreAt': serializer.toJson<DateTime?>(lastRestoreAt),
      'remoteFileId': serializer.toJson<String?>(remoteFileId),
    };
  }

  BackupStateEntry copyWith({
    BackupProviderType? provider,
    Value<DateTime?> lastBackupAt = const Value.absent(),
    Value<DateTime?> lastRestoreAt = const Value.absent(),
    Value<String?> remoteFileId = const Value.absent(),
  }) => BackupStateEntry(
    provider: provider ?? this.provider,
    lastBackupAt: lastBackupAt.present ? lastBackupAt.value : this.lastBackupAt,
    lastRestoreAt: lastRestoreAt.present
        ? lastRestoreAt.value
        : this.lastRestoreAt,
    remoteFileId: remoteFileId.present ? remoteFileId.value : this.remoteFileId,
  );
  BackupStateEntry copyWithCompanion(BackupStatesCompanion data) {
    return BackupStateEntry(
      provider: data.provider.present ? data.provider.value : this.provider,
      lastBackupAt: data.lastBackupAt.present
          ? data.lastBackupAt.value
          : this.lastBackupAt,
      lastRestoreAt: data.lastRestoreAt.present
          ? data.lastRestoreAt.value
          : this.lastRestoreAt,
      remoteFileId: data.remoteFileId.present
          ? data.remoteFileId.value
          : this.remoteFileId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BackupStateEntry(')
          ..write('provider: $provider, ')
          ..write('lastBackupAt: $lastBackupAt, ')
          ..write('lastRestoreAt: $lastRestoreAt, ')
          ..write('remoteFileId: $remoteFileId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(provider, lastBackupAt, lastRestoreAt, remoteFileId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BackupStateEntry &&
          other.provider == this.provider &&
          other.lastBackupAt == this.lastBackupAt &&
          other.lastRestoreAt == this.lastRestoreAt &&
          other.remoteFileId == this.remoteFileId);
}

class BackupStatesCompanion extends UpdateCompanion<BackupStateEntry> {
  final Value<BackupProviderType> provider;
  final Value<DateTime?> lastBackupAt;
  final Value<DateTime?> lastRestoreAt;
  final Value<String?> remoteFileId;
  final Value<int> rowid;
  const BackupStatesCompanion({
    this.provider = const Value.absent(),
    this.lastBackupAt = const Value.absent(),
    this.lastRestoreAt = const Value.absent(),
    this.remoteFileId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BackupStatesCompanion.insert({
    required BackupProviderType provider,
    this.lastBackupAt = const Value.absent(),
    this.lastRestoreAt = const Value.absent(),
    this.remoteFileId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : provider = Value(provider);
  static Insertable<BackupStateEntry> custom({
    Expression<String>? provider,
    Expression<DateTime>? lastBackupAt,
    Expression<DateTime>? lastRestoreAt,
    Expression<String>? remoteFileId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (provider != null) 'provider': provider,
      if (lastBackupAt != null) 'last_backup_at': lastBackupAt,
      if (lastRestoreAt != null) 'last_restore_at': lastRestoreAt,
      if (remoteFileId != null) 'remote_file_id': remoteFileId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BackupStatesCompanion copyWith({
    Value<BackupProviderType>? provider,
    Value<DateTime?>? lastBackupAt,
    Value<DateTime?>? lastRestoreAt,
    Value<String?>? remoteFileId,
    Value<int>? rowid,
  }) {
    return BackupStatesCompanion(
      provider: provider ?? this.provider,
      lastBackupAt: lastBackupAt ?? this.lastBackupAt,
      lastRestoreAt: lastRestoreAt ?? this.lastRestoreAt,
      remoteFileId: remoteFileId ?? this.remoteFileId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (provider.present) {
      map['provider'] = Variable<String>(
        $BackupStatesTable.$converterprovider.toSql(provider.value),
      );
    }
    if (lastBackupAt.present) {
      map['last_backup_at'] = Variable<DateTime>(lastBackupAt.value);
    }
    if (lastRestoreAt.present) {
      map['last_restore_at'] = Variable<DateTime>(lastRestoreAt.value);
    }
    if (remoteFileId.present) {
      map['remote_file_id'] = Variable<String>(remoteFileId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BackupStatesCompanion(')
          ..write('provider: $provider, ')
          ..write('lastBackupAt: $lastBackupAt, ')
          ..write('lastRestoreAt: $lastRestoreAt, ')
          ..write('remoteFileId: $remoteFileId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $ShowsTable shows = $ShowsTable(this);
  late final $EpisodesTable episodes = $EpisodesTable(this);
  late final $BackupStatesTable backupStates = $BackupStatesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    shows,
    episodes,
    backupStates,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'shows',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('episodes', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$ShowsTableCreateCompanionBuilder =
    ShowsCompanion Function({
      Value<int> localId,
      required MediaSource source,
      required String externalId,
      Value<MediaType> mediaType,
      required String title,
      Value<String> overview,
      Value<String?> posterPath,
      Value<ShowStatus> status,
      Value<DateTime?> lastSyncedAt,
    });
typedef $$ShowsTableUpdateCompanionBuilder =
    ShowsCompanion Function({
      Value<int> localId,
      Value<MediaSource> source,
      Value<String> externalId,
      Value<MediaType> mediaType,
      Value<String> title,
      Value<String> overview,
      Value<String?> posterPath,
      Value<ShowStatus> status,
      Value<DateTime?> lastSyncedAt,
    });

final class $$ShowsTableReferences
    extends BaseReferences<_$AppDatabase, $ShowsTable, Show> {
  $$ShowsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$EpisodesTable, List<Episode>> _episodesRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.episodes,
    aliasName: 'shows__local_id__episodes__show_local_id',
  );

  $$EpisodesTableProcessedTableManager get episodesRefs {
    final manager = $$EpisodesTableTableManager($_db, $_db.episodes).filter(
      (f) => f.showLocalId.localId.sqlEquals($_itemColumn<int>('local_id')!),
    );

    final cache = $_typedResult.readTableOrNull(_episodesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ShowsTableFilterComposer extends Composer<_$AppDatabase, $ShowsTable> {
  $$ShowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get localId => $composableBuilder(
    column: $table.localId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<MediaSource, MediaSource, String> get source =>
      $composableBuilder(
        column: $table.source,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<String> get externalId => $composableBuilder(
    column: $table.externalId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<MediaType, MediaType, String> get mediaType =>
      $composableBuilder(
        column: $table.mediaType,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get overview => $composableBuilder(
    column: $table.overview,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get posterPath => $composableBuilder(
    column: $table.posterPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<ShowStatus, ShowStatus, String> get status =>
      $composableBuilder(
        column: $table.status,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<DateTime> get lastSyncedAt => $composableBuilder(
    column: $table.lastSyncedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> episodesRefs(
    Expression<bool> Function($$EpisodesTableFilterComposer f) f,
  ) {
    final $$EpisodesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.localId,
      referencedTable: $db.episodes,
      getReferencedColumn: (t) => t.showLocalId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$EpisodesTableFilterComposer(
            $db: $db,
            $table: $db.episodes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ShowsTableOrderingComposer
    extends Composer<_$AppDatabase, $ShowsTable> {
  $$ShowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get localId => $composableBuilder(
    column: $table.localId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get externalId => $composableBuilder(
    column: $table.externalId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mediaType => $composableBuilder(
    column: $table.mediaType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get overview => $composableBuilder(
    column: $table.overview,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get posterPath => $composableBuilder(
    column: $table.posterPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastSyncedAt => $composableBuilder(
    column: $table.lastSyncedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ShowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ShowsTable> {
  $$ShowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get localId =>
      $composableBuilder(column: $table.localId, builder: (column) => column);

  GeneratedColumnWithTypeConverter<MediaSource, String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get externalId => $composableBuilder(
    column: $table.externalId,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<MediaType, String> get mediaType =>
      $composableBuilder(column: $table.mediaType, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get overview =>
      $composableBuilder(column: $table.overview, builder: (column) => column);

  GeneratedColumn<String> get posterPath => $composableBuilder(
    column: $table.posterPath,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<ShowStatus, String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<DateTime> get lastSyncedAt => $composableBuilder(
    column: $table.lastSyncedAt,
    builder: (column) => column,
  );

  Expression<T> episodesRefs<T extends Object>(
    Expression<T> Function($$EpisodesTableAnnotationComposer a) f,
  ) {
    final $$EpisodesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.localId,
      referencedTable: $db.episodes,
      getReferencedColumn: (t) => t.showLocalId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$EpisodesTableAnnotationComposer(
            $db: $db,
            $table: $db.episodes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ShowsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ShowsTable,
          Show,
          $$ShowsTableFilterComposer,
          $$ShowsTableOrderingComposer,
          $$ShowsTableAnnotationComposer,
          $$ShowsTableCreateCompanionBuilder,
          $$ShowsTableUpdateCompanionBuilder,
          (Show, $$ShowsTableReferences),
          Show,
          PrefetchHooks Function({bool episodesRefs})
        > {
  $$ShowsTableTableManager(_$AppDatabase db, $ShowsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ShowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ShowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ShowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> localId = const Value.absent(),
                Value<MediaSource> source = const Value.absent(),
                Value<String> externalId = const Value.absent(),
                Value<MediaType> mediaType = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> overview = const Value.absent(),
                Value<String?> posterPath = const Value.absent(),
                Value<ShowStatus> status = const Value.absent(),
                Value<DateTime?> lastSyncedAt = const Value.absent(),
              }) => ShowsCompanion(
                localId: localId,
                source: source,
                externalId: externalId,
                mediaType: mediaType,
                title: title,
                overview: overview,
                posterPath: posterPath,
                status: status,
                lastSyncedAt: lastSyncedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> localId = const Value.absent(),
                required MediaSource source,
                required String externalId,
                Value<MediaType> mediaType = const Value.absent(),
                required String title,
                Value<String> overview = const Value.absent(),
                Value<String?> posterPath = const Value.absent(),
                Value<ShowStatus> status = const Value.absent(),
                Value<DateTime?> lastSyncedAt = const Value.absent(),
              }) => ShowsCompanion.insert(
                localId: localId,
                source: source,
                externalId: externalId,
                mediaType: mediaType,
                title: title,
                overview: overview,
                posterPath: posterPath,
                status: status,
                lastSyncedAt: lastSyncedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ShowsTable, Show>(table),
                  $$ShowsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({episodesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (episodesRefs) db.episodes],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (episodesRefs)
                    await $_getPrefetchedDataByColumns<
                      Show,
                      $ShowsTable,
                      Episode,
                      $EpisodesTable
                    >(
                      currentTable: table,
                      referencedTable: $$ShowsTableReferences
                          ._episodesRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$ShowsTableReferences(db, table, p0).episodesRefs,
                      currentColumn: 'local_id',
                      referencedColumn: 'show_local_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$ShowsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ShowsTable,
      Show,
      $$ShowsTableFilterComposer,
      $$ShowsTableOrderingComposer,
      $$ShowsTableAnnotationComposer,
      $$ShowsTableCreateCompanionBuilder,
      $$ShowsTableUpdateCompanionBuilder,
      (Show, $$ShowsTableReferences),
      Show,
      PrefetchHooks Function({bool episodesRefs})
    >;
typedef $$EpisodesTableCreateCompanionBuilder =
    EpisodesCompanion Function({
      Value<int> localId,
      required int showLocalId,
      required int seasonNumber,
      required int episodeNumber,
      Value<String> title,
      Value<DateTime?> airDate,
      Value<bool> watched,
      Value<DateTime?> watchedAt,
    });
typedef $$EpisodesTableUpdateCompanionBuilder =
    EpisodesCompanion Function({
      Value<int> localId,
      Value<int> showLocalId,
      Value<int> seasonNumber,
      Value<int> episodeNumber,
      Value<String> title,
      Value<DateTime?> airDate,
      Value<bool> watched,
      Value<DateTime?> watchedAt,
    });

final class $$EpisodesTableReferences
    extends BaseReferences<_$AppDatabase, $EpisodesTable, Episode> {
  $$EpisodesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ShowsTable _showLocalIdTable(_$AppDatabase db) =>
      db.shows.createAlias('episodes__show_local_id__shows__local_id');

  $$ShowsTableProcessedTableManager get showLocalId {
    final $_column = $_itemColumn<int>('show_local_id')!;

    final manager = $$ShowsTableTableManager(
      $_db,
      $_db.shows,
    ).filter((f) => f.localId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_showLocalIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$EpisodesTableFilterComposer
    extends Composer<_$AppDatabase, $EpisodesTable> {
  $$EpisodesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get localId => $composableBuilder(
    column: $table.localId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get seasonNumber => $composableBuilder(
    column: $table.seasonNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get episodeNumber => $composableBuilder(
    column: $table.episodeNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get airDate => $composableBuilder(
    column: $table.airDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get watched => $composableBuilder(
    column: $table.watched,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get watchedAt => $composableBuilder(
    column: $table.watchedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$ShowsTableFilterComposer get showLocalId {
    final $$ShowsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.showLocalId,
      referencedTable: $db.shows,
      getReferencedColumn: (t) => t.localId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ShowsTableFilterComposer(
            $db: $db,
            $table: $db.shows,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$EpisodesTableOrderingComposer
    extends Composer<_$AppDatabase, $EpisodesTable> {
  $$EpisodesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get localId => $composableBuilder(
    column: $table.localId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get seasonNumber => $composableBuilder(
    column: $table.seasonNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get episodeNumber => $composableBuilder(
    column: $table.episodeNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get airDate => $composableBuilder(
    column: $table.airDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get watched => $composableBuilder(
    column: $table.watched,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get watchedAt => $composableBuilder(
    column: $table.watchedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$ShowsTableOrderingComposer get showLocalId {
    final $$ShowsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.showLocalId,
      referencedTable: $db.shows,
      getReferencedColumn: (t) => t.localId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ShowsTableOrderingComposer(
            $db: $db,
            $table: $db.shows,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$EpisodesTableAnnotationComposer
    extends Composer<_$AppDatabase, $EpisodesTable> {
  $$EpisodesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get localId =>
      $composableBuilder(column: $table.localId, builder: (column) => column);

  GeneratedColumn<int> get seasonNumber => $composableBuilder(
    column: $table.seasonNumber,
    builder: (column) => column,
  );

  GeneratedColumn<int> get episodeNumber => $composableBuilder(
    column: $table.episodeNumber,
    builder: (column) => column,
  );

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<DateTime> get airDate =>
      $composableBuilder(column: $table.airDate, builder: (column) => column);

  GeneratedColumn<bool> get watched =>
      $composableBuilder(column: $table.watched, builder: (column) => column);

  GeneratedColumn<DateTime> get watchedAt =>
      $composableBuilder(column: $table.watchedAt, builder: (column) => column);

  $$ShowsTableAnnotationComposer get showLocalId {
    final $$ShowsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.showLocalId,
      referencedTable: $db.shows,
      getReferencedColumn: (t) => t.localId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ShowsTableAnnotationComposer(
            $db: $db,
            $table: $db.shows,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$EpisodesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $EpisodesTable,
          Episode,
          $$EpisodesTableFilterComposer,
          $$EpisodesTableOrderingComposer,
          $$EpisodesTableAnnotationComposer,
          $$EpisodesTableCreateCompanionBuilder,
          $$EpisodesTableUpdateCompanionBuilder,
          (Episode, $$EpisodesTableReferences),
          Episode,
          PrefetchHooks Function({bool showLocalId})
        > {
  $$EpisodesTableTableManager(_$AppDatabase db, $EpisodesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EpisodesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EpisodesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EpisodesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> localId = const Value.absent(),
                Value<int> showLocalId = const Value.absent(),
                Value<int> seasonNumber = const Value.absent(),
                Value<int> episodeNumber = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<DateTime?> airDate = const Value.absent(),
                Value<bool> watched = const Value.absent(),
                Value<DateTime?> watchedAt = const Value.absent(),
              }) => EpisodesCompanion(
                localId: localId,
                showLocalId: showLocalId,
                seasonNumber: seasonNumber,
                episodeNumber: episodeNumber,
                title: title,
                airDate: airDate,
                watched: watched,
                watchedAt: watchedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> localId = const Value.absent(),
                required int showLocalId,
                required int seasonNumber,
                required int episodeNumber,
                Value<String> title = const Value.absent(),
                Value<DateTime?> airDate = const Value.absent(),
                Value<bool> watched = const Value.absent(),
                Value<DateTime?> watchedAt = const Value.absent(),
              }) => EpisodesCompanion.insert(
                localId: localId,
                showLocalId: showLocalId,
                seasonNumber: seasonNumber,
                episodeNumber: episodeNumber,
                title: title,
                airDate: airDate,
                watched: watched,
                watchedAt: watchedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$EpisodesTable, Episode>(table),
                  $$EpisodesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({showLocalId = false}) {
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
                    if (showLocalId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.showLocalId,
                                referencedTable: $$EpisodesTableReferences
                                    ._showLocalIdTable(db),
                                referencedColumn: $$EpisodesTableReferences
                                    ._showLocalIdTable(db)
                                    .localId,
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

typedef $$EpisodesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $EpisodesTable,
      Episode,
      $$EpisodesTableFilterComposer,
      $$EpisodesTableOrderingComposer,
      $$EpisodesTableAnnotationComposer,
      $$EpisodesTableCreateCompanionBuilder,
      $$EpisodesTableUpdateCompanionBuilder,
      (Episode, $$EpisodesTableReferences),
      Episode,
      PrefetchHooks Function({bool showLocalId})
    >;
typedef $$BackupStatesTableCreateCompanionBuilder =
    BackupStatesCompanion Function({
      required BackupProviderType provider,
      Value<DateTime?> lastBackupAt,
      Value<DateTime?> lastRestoreAt,
      Value<String?> remoteFileId,
      Value<int> rowid,
    });
typedef $$BackupStatesTableUpdateCompanionBuilder =
    BackupStatesCompanion Function({
      Value<BackupProviderType> provider,
      Value<DateTime?> lastBackupAt,
      Value<DateTime?> lastRestoreAt,
      Value<String?> remoteFileId,
      Value<int> rowid,
    });

class $$BackupStatesTableFilterComposer
    extends Composer<_$AppDatabase, $BackupStatesTable> {
  $$BackupStatesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnWithTypeConverterFilters<BackupProviderType, BackupProviderType, String>
  get provider => $composableBuilder(
    column: $table.provider,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<DateTime> get lastBackupAt => $composableBuilder(
    column: $table.lastBackupAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastRestoreAt => $composableBuilder(
    column: $table.lastRestoreAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get remoteFileId => $composableBuilder(
    column: $table.remoteFileId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BackupStatesTableOrderingComposer
    extends Composer<_$AppDatabase, $BackupStatesTable> {
  $$BackupStatesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get provider => $composableBuilder(
    column: $table.provider,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastBackupAt => $composableBuilder(
    column: $table.lastBackupAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastRestoreAt => $composableBuilder(
    column: $table.lastRestoreAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get remoteFileId => $composableBuilder(
    column: $table.remoteFileId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BackupStatesTableAnnotationComposer
    extends Composer<_$AppDatabase, $BackupStatesTable> {
  $$BackupStatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumnWithTypeConverter<BackupProviderType, String> get provider =>
      $composableBuilder(column: $table.provider, builder: (column) => column);

  GeneratedColumn<DateTime> get lastBackupAt => $composableBuilder(
    column: $table.lastBackupAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get lastRestoreAt => $composableBuilder(
    column: $table.lastRestoreAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get remoteFileId => $composableBuilder(
    column: $table.remoteFileId,
    builder: (column) => column,
  );
}

class $$BackupStatesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BackupStatesTable,
          BackupStateEntry,
          $$BackupStatesTableFilterComposer,
          $$BackupStatesTableOrderingComposer,
          $$BackupStatesTableAnnotationComposer,
          $$BackupStatesTableCreateCompanionBuilder,
          $$BackupStatesTableUpdateCompanionBuilder,
          (
            BackupStateEntry,
            BaseReferences<_$AppDatabase, $BackupStatesTable, BackupStateEntry>,
          ),
          BackupStateEntry,
          PrefetchHooks Function()
        > {
  $$BackupStatesTableTableManager(_$AppDatabase db, $BackupStatesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BackupStatesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BackupStatesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BackupStatesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<BackupProviderType> provider = const Value.absent(),
                Value<DateTime?> lastBackupAt = const Value.absent(),
                Value<DateTime?> lastRestoreAt = const Value.absent(),
                Value<String?> remoteFileId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BackupStatesCompanion(
                provider: provider,
                lastBackupAt: lastBackupAt,
                lastRestoreAt: lastRestoreAt,
                remoteFileId: remoteFileId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required BackupProviderType provider,
                Value<DateTime?> lastBackupAt = const Value.absent(),
                Value<DateTime?> lastRestoreAt = const Value.absent(),
                Value<String?> remoteFileId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BackupStatesCompanion.insert(
                provider: provider,
                lastBackupAt: lastBackupAt,
                lastRestoreAt: lastRestoreAt,
                remoteFileId: remoteFileId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BackupStatesTable, BackupStateEntry>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $BackupStatesTable,
                    BackupStateEntry
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BackupStatesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BackupStatesTable,
      BackupStateEntry,
      $$BackupStatesTableFilterComposer,
      $$BackupStatesTableOrderingComposer,
      $$BackupStatesTableAnnotationComposer,
      $$BackupStatesTableCreateCompanionBuilder,
      $$BackupStatesTableUpdateCompanionBuilder,
      (
        BackupStateEntry,
        BaseReferences<_$AppDatabase, $BackupStatesTable, BackupStateEntry>,
      ),
      BackupStateEntry,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$ShowsTableTableManager get shows =>
      $$ShowsTableTableManager(_db, _db.shows);
  $$EpisodesTableTableManager get episodes =>
      $$EpisodesTableTableManager(_db, _db.episodes);
  $$BackupStatesTableTableManager get backupStates =>
      $$BackupStatesTableTableManager(_db, _db.backupStates);
}
