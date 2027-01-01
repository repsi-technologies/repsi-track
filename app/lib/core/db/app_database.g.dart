// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $LocalRidesTable extends LocalRides
    with TableInfo<$LocalRidesTable, LocalRide> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalRidesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<RideStatus, String> status =
      GeneratedColumn<String>(
        'status',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<RideStatus>($LocalRidesTable.$converterstatus);
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endedAtMeta = const VerificationMeta(
    'endedAt',
  );
  @override
  late final GeneratedColumn<DateTime> endedAt = GeneratedColumn<DateTime>(
    'ended_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _summaryJsonMeta = const VerificationMeta(
    'summaryJson',
  );
  @override
  late final GeneratedColumn<String> summaryJson = GeneratedColumn<String>(
    'summary_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pausesJsonMeta = const VerificationMeta(
    'pausesJson',
  );
  @override
  late final GeneratedColumn<String> pausesJson = GeneratedColumn<String>(
    'pauses_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _attemptMeta = const VerificationMeta(
    'attempt',
  );
  @override
  late final GeneratedColumn<String> attempt = GeneratedColumn<String>(
    'attempt',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bikeIdMeta = const VerificationMeta('bikeId');
  @override
  late final GeneratedColumn<String> bikeId = GeneratedColumn<String>(
    'bike_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _reachedSafelyMeta = const VerificationMeta(
    'reachedSafely',
  );
  @override
  late final GeneratedColumn<bool> reachedSafely = GeneratedColumn<bool>(
    'reached_safely',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("reached_safely" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _discoveryEnabledMeta = const VerificationMeta(
    'discoveryEnabled',
  );
  @override
  late final GeneratedColumn<bool> discoveryEnabled = GeneratedColumn<bool>(
    'discovery_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("discovery_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  late final GeneratedColumnWithTypeConverter<SyncState, String> syncState =
      GeneratedColumn<String>(
        'sync_state',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: Constant(SyncState.pending.name),
      ).withConverter<SyncState>($LocalRidesTable.$convertersyncState);
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    userId,
    status,
    startedAt,
    endedAt,
    summaryJson,
    pausesJson,
    attempt,
    title,
    bikeId,
    reachedSafely,
    discoveryEnabled,
    syncState,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_rides';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalRide> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('ended_at')) {
      context.handle(
        _endedAtMeta,
        endedAt.isAcceptableOrUnknown(data['ended_at']!, _endedAtMeta),
      );
    }
    if (data.containsKey('summary_json')) {
      context.handle(
        _summaryJsonMeta,
        summaryJson.isAcceptableOrUnknown(
          data['summary_json']!,
          _summaryJsonMeta,
        ),
      );
    }
    if (data.containsKey('pauses_json')) {
      context.handle(
        _pausesJsonMeta,
        pausesJson.isAcceptableOrUnknown(data['pauses_json']!, _pausesJsonMeta),
      );
    }
    if (data.containsKey('attempt')) {
      context.handle(
        _attemptMeta,
        attempt.isAcceptableOrUnknown(data['attempt']!, _attemptMeta),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    if (data.containsKey('bike_id')) {
      context.handle(
        _bikeIdMeta,
        bikeId.isAcceptableOrUnknown(data['bike_id']!, _bikeIdMeta),
      );
    }
    if (data.containsKey('reached_safely')) {
      context.handle(
        _reachedSafelyMeta,
        reachedSafely.isAcceptableOrUnknown(
          data['reached_safely']!,
          _reachedSafelyMeta,
        ),
      );
    }
    if (data.containsKey('discovery_enabled')) {
      context.handle(
        _discoveryEnabledMeta,
        discoveryEnabled.isAcceptableOrUnknown(
          data['discovery_enabled']!,
          _discoveryEnabledMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalRide map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalRide(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      ),
      status: $LocalRidesTable.$converterstatus.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}status'],
        )!,
      ),
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_at'],
      )!,
      endedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}ended_at'],
      ),
      summaryJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}summary_json'],
      ),
      pausesJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pauses_json'],
      )!,
      attempt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}attempt'],
      ),
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      ),
      bikeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}bike_id'],
      ),
      reachedSafely: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}reached_safely'],
      )!,
      discoveryEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}discovery_enabled'],
      )!,
      syncState: $LocalRidesTable.$convertersyncState.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}sync_state'],
        )!,
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LocalRidesTable createAlias(String alias) {
    return $LocalRidesTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<RideStatus, String, String> $converterstatus =
      const EnumNameConverter<RideStatus>(RideStatus.values);
  static JsonTypeConverter2<SyncState, String, String> $convertersyncState =
      const EnumNameConverter<SyncState>(SyncState.values);
}

class LocalRide extends DataClass implements Insertable<LocalRide> {
  final String id;

  /// Who recorded it. Only that account uploads or sees it, so a shared
  /// phone never mixes riders' data. Null for rides from before sign-in
  /// scoping; the next signed-in user claims those.
  final String? userId;
  final RideStatus status;
  final DateTime startedAt;
  final DateTime? endedAt;
  final String? summaryJson;

  /// Pauses as JSON `[[startMs, endMs|null], …]`; lets a killed app rebuild
  /// elapsed time and skip paused gaps.
  final String pausesJson;

  /// Name of a record attempt ("Kashmir to Kanyakumari"); null for an
  /// ordinary ride. An attempt's clock never stops (ADR-022).
  final String? attempt;

  /// The name the rider gave the ride; null until they name it. The app
  /// never makes one up (no "Morning ride").
  final String? title;

  /// The bike ridden (`local_bikes.id`); null when the rider has no bikes
  /// or didn't pick one.
  final String? bikeId;

  /// The rider said at the finish that they reached safely; people with the
  /// live link are told (ADR-039).
  final bool reachedSafely;
  final bool discoveryEnabled;
  final SyncState syncState;
  final DateTime updatedAt;
  const LocalRide({
    required this.id,
    this.userId,
    required this.status,
    required this.startedAt,
    this.endedAt,
    this.summaryJson,
    required this.pausesJson,
    this.attempt,
    this.title,
    this.bikeId,
    required this.reachedSafely,
    required this.discoveryEnabled,
    required this.syncState,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || userId != null) {
      map['user_id'] = Variable<String>(userId);
    }
    {
      map['status'] = Variable<String>(
        $LocalRidesTable.$converterstatus.toSql(status),
      );
    }
    map['started_at'] = Variable<DateTime>(startedAt);
    if (!nullToAbsent || endedAt != null) {
      map['ended_at'] = Variable<DateTime>(endedAt);
    }
    if (!nullToAbsent || summaryJson != null) {
      map['summary_json'] = Variable<String>(summaryJson);
    }
    map['pauses_json'] = Variable<String>(pausesJson);
    if (!nullToAbsent || attempt != null) {
      map['attempt'] = Variable<String>(attempt);
    }
    if (!nullToAbsent || title != null) {
      map['title'] = Variable<String>(title);
    }
    if (!nullToAbsent || bikeId != null) {
      map['bike_id'] = Variable<String>(bikeId);
    }
    map['reached_safely'] = Variable<bool>(reachedSafely);
    map['discovery_enabled'] = Variable<bool>(discoveryEnabled);
    {
      map['sync_state'] = Variable<String>(
        $LocalRidesTable.$convertersyncState.toSql(syncState),
      );
    }
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  LocalRidesCompanion toCompanion(bool nullToAbsent) {
    return LocalRidesCompanion(
      id: Value(id),
      userId: userId == null && nullToAbsent
          ? const Value.absent()
          : Value(userId),
      status: Value(status),
      startedAt: Value(startedAt),
      endedAt: endedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(endedAt),
      summaryJson: summaryJson == null && nullToAbsent
          ? const Value.absent()
          : Value(summaryJson),
      pausesJson: Value(pausesJson),
      attempt: attempt == null && nullToAbsent
          ? const Value.absent()
          : Value(attempt),
      title: title == null && nullToAbsent
          ? const Value.absent()
          : Value(title),
      bikeId: bikeId == null && nullToAbsent
          ? const Value.absent()
          : Value(bikeId),
      reachedSafely: Value(reachedSafely),
      discoveryEnabled: Value(discoveryEnabled),
      syncState: Value(syncState),
      updatedAt: Value(updatedAt),
    );
  }

  factory LocalRide.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalRide(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String?>(json['userId']),
      status: $LocalRidesTable.$converterstatus.fromJson(
        serializer.fromJson<String>(json['status']),
      ),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      endedAt: serializer.fromJson<DateTime?>(json['endedAt']),
      summaryJson: serializer.fromJson<String?>(json['summaryJson']),
      pausesJson: serializer.fromJson<String>(json['pausesJson']),
      attempt: serializer.fromJson<String?>(json['attempt']),
      title: serializer.fromJson<String?>(json['title']),
      bikeId: serializer.fromJson<String?>(json['bikeId']),
      reachedSafely: serializer.fromJson<bool>(json['reachedSafely']),
      discoveryEnabled: serializer.fromJson<bool>(json['discoveryEnabled']),
      syncState: $LocalRidesTable.$convertersyncState.fromJson(
        serializer.fromJson<String>(json['syncState']),
      ),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'userId': serializer.toJson<String?>(userId),
      'status': serializer.toJson<String>(
        $LocalRidesTable.$converterstatus.toJson(status),
      ),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'endedAt': serializer.toJson<DateTime?>(endedAt),
      'summaryJson': serializer.toJson<String?>(summaryJson),
      'pausesJson': serializer.toJson<String>(pausesJson),
      'attempt': serializer.toJson<String?>(attempt),
      'title': serializer.toJson<String?>(title),
      'bikeId': serializer.toJson<String?>(bikeId),
      'reachedSafely': serializer.toJson<bool>(reachedSafely),
      'discoveryEnabled': serializer.toJson<bool>(discoveryEnabled),
      'syncState': serializer.toJson<String>(
        $LocalRidesTable.$convertersyncState.toJson(syncState),
      ),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  LocalRide copyWith({
    String? id,
    Value<String?> userId = const Value.absent(),
    RideStatus? status,
    DateTime? startedAt,
    Value<DateTime?> endedAt = const Value.absent(),
    Value<String?> summaryJson = const Value.absent(),
    String? pausesJson,
    Value<String?> attempt = const Value.absent(),
    Value<String?> title = const Value.absent(),
    Value<String?> bikeId = const Value.absent(),
    bool? reachedSafely,
    bool? discoveryEnabled,
    SyncState? syncState,
    DateTime? updatedAt,
  }) => LocalRide(
    id: id ?? this.id,
    userId: userId.present ? userId.value : this.userId,
    status: status ?? this.status,
    startedAt: startedAt ?? this.startedAt,
    endedAt: endedAt.present ? endedAt.value : this.endedAt,
    summaryJson: summaryJson.present ? summaryJson.value : this.summaryJson,
    pausesJson: pausesJson ?? this.pausesJson,
    attempt: attempt.present ? attempt.value : this.attempt,
    title: title.present ? title.value : this.title,
    bikeId: bikeId.present ? bikeId.value : this.bikeId,
    reachedSafely: reachedSafely ?? this.reachedSafely,
    discoveryEnabled: discoveryEnabled ?? this.discoveryEnabled,
    syncState: syncState ?? this.syncState,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  LocalRide copyWithCompanion(LocalRidesCompanion data) {
    return LocalRide(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      status: data.status.present ? data.status.value : this.status,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      endedAt: data.endedAt.present ? data.endedAt.value : this.endedAt,
      summaryJson: data.summaryJson.present
          ? data.summaryJson.value
          : this.summaryJson,
      pausesJson: data.pausesJson.present
          ? data.pausesJson.value
          : this.pausesJson,
      attempt: data.attempt.present ? data.attempt.value : this.attempt,
      title: data.title.present ? data.title.value : this.title,
      bikeId: data.bikeId.present ? data.bikeId.value : this.bikeId,
      reachedSafely: data.reachedSafely.present
          ? data.reachedSafely.value
          : this.reachedSafely,
      discoveryEnabled: data.discoveryEnabled.present
          ? data.discoveryEnabled.value
          : this.discoveryEnabled,
      syncState: data.syncState.present ? data.syncState.value : this.syncState,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalRide(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('status: $status, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('summaryJson: $summaryJson, ')
          ..write('pausesJson: $pausesJson, ')
          ..write('attempt: $attempt, ')
          ..write('title: $title, ')
          ..write('bikeId: $bikeId, ')
          ..write('reachedSafely: $reachedSafely, ')
          ..write('discoveryEnabled: $discoveryEnabled, ')
          ..write('syncState: $syncState, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    userId,
    status,
    startedAt,
    endedAt,
    summaryJson,
    pausesJson,
    attempt,
    title,
    bikeId,
    reachedSafely,
    discoveryEnabled,
    syncState,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalRide &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.status == this.status &&
          other.startedAt == this.startedAt &&
          other.endedAt == this.endedAt &&
          other.summaryJson == this.summaryJson &&
          other.pausesJson == this.pausesJson &&
          other.attempt == this.attempt &&
          other.title == this.title &&
          other.bikeId == this.bikeId &&
          other.reachedSafely == this.reachedSafely &&
          other.discoveryEnabled == this.discoveryEnabled &&
          other.syncState == this.syncState &&
          other.updatedAt == this.updatedAt);
}

class LocalRidesCompanion extends UpdateCompanion<LocalRide> {
  final Value<String> id;
  final Value<String?> userId;
  final Value<RideStatus> status;
  final Value<DateTime> startedAt;
  final Value<DateTime?> endedAt;
  final Value<String?> summaryJson;
  final Value<String> pausesJson;
  final Value<String?> attempt;
  final Value<String?> title;
  final Value<String?> bikeId;
  final Value<bool> reachedSafely;
  final Value<bool> discoveryEnabled;
  final Value<SyncState> syncState;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const LocalRidesCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.status = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.endedAt = const Value.absent(),
    this.summaryJson = const Value.absent(),
    this.pausesJson = const Value.absent(),
    this.attempt = const Value.absent(),
    this.title = const Value.absent(),
    this.bikeId = const Value.absent(),
    this.reachedSafely = const Value.absent(),
    this.discoveryEnabled = const Value.absent(),
    this.syncState = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalRidesCompanion.insert({
    required String id,
    this.userId = const Value.absent(),
    required RideStatus status,
    required DateTime startedAt,
    this.endedAt = const Value.absent(),
    this.summaryJson = const Value.absent(),
    this.pausesJson = const Value.absent(),
    this.attempt = const Value.absent(),
    this.title = const Value.absent(),
    this.bikeId = const Value.absent(),
    this.reachedSafely = const Value.absent(),
    this.discoveryEnabled = const Value.absent(),
    this.syncState = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       status = Value(status),
       startedAt = Value(startedAt),
       updatedAt = Value(updatedAt);
  static Insertable<LocalRide> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? status,
    Expression<DateTime>? startedAt,
    Expression<DateTime>? endedAt,
    Expression<String>? summaryJson,
    Expression<String>? pausesJson,
    Expression<String>? attempt,
    Expression<String>? title,
    Expression<String>? bikeId,
    Expression<bool>? reachedSafely,
    Expression<bool>? discoveryEnabled,
    Expression<String>? syncState,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (status != null) 'status': status,
      if (startedAt != null) 'started_at': startedAt,
      if (endedAt != null) 'ended_at': endedAt,
      if (summaryJson != null) 'summary_json': summaryJson,
      if (pausesJson != null) 'pauses_json': pausesJson,
      if (attempt != null) 'attempt': attempt,
      if (title != null) 'title': title,
      if (bikeId != null) 'bike_id': bikeId,
      if (reachedSafely != null) 'reached_safely': reachedSafely,
      if (discoveryEnabled != null) 'discovery_enabled': discoveryEnabled,
      if (syncState != null) 'sync_state': syncState,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalRidesCompanion copyWith({
    Value<String>? id,
    Value<String?>? userId,
    Value<RideStatus>? status,
    Value<DateTime>? startedAt,
    Value<DateTime?>? endedAt,
    Value<String?>? summaryJson,
    Value<String>? pausesJson,
    Value<String?>? attempt,
    Value<String?>? title,
    Value<String?>? bikeId,
    Value<bool>? reachedSafely,
    Value<bool>? discoveryEnabled,
    Value<SyncState>? syncState,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return LocalRidesCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      status: status ?? this.status,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      summaryJson: summaryJson ?? this.summaryJson,
      pausesJson: pausesJson ?? this.pausesJson,
      attempt: attempt ?? this.attempt,
      title: title ?? this.title,
      bikeId: bikeId ?? this.bikeId,
      reachedSafely: reachedSafely ?? this.reachedSafely,
      discoveryEnabled: discoveryEnabled ?? this.discoveryEnabled,
      syncState: syncState ?? this.syncState,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(
        $LocalRidesTable.$converterstatus.toSql(status.value),
      );
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (endedAt.present) {
      map['ended_at'] = Variable<DateTime>(endedAt.value);
    }
    if (summaryJson.present) {
      map['summary_json'] = Variable<String>(summaryJson.value);
    }
    if (pausesJson.present) {
      map['pauses_json'] = Variable<String>(pausesJson.value);
    }
    if (attempt.present) {
      map['attempt'] = Variable<String>(attempt.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (bikeId.present) {
      map['bike_id'] = Variable<String>(bikeId.value);
    }
    if (reachedSafely.present) {
      map['reached_safely'] = Variable<bool>(reachedSafely.value);
    }
    if (discoveryEnabled.present) {
      map['discovery_enabled'] = Variable<bool>(discoveryEnabled.value);
    }
    if (syncState.present) {
      map['sync_state'] = Variable<String>(
        $LocalRidesTable.$convertersyncState.toSql(syncState.value),
      );
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalRidesCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('status: $status, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('summaryJson: $summaryJson, ')
          ..write('pausesJson: $pausesJson, ')
          ..write('attempt: $attempt, ')
          ..write('title: $title, ')
          ..write('bikeId: $bikeId, ')
          ..write('reachedSafely: $reachedSafely, ')
          ..write('discoveryEnabled: $discoveryEnabled, ')
          ..write('syncState: $syncState, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalPointsTable extends LocalPoints
    with TableInfo<$LocalPointsTable, LocalPoint> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalPointsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rideIdMeta = const VerificationMeta('rideId');
  @override
  late final GeneratedColumn<String> rideId = GeneratedColumn<String>(
    'ride_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES local_rides (id)',
    ),
  );
  static const VerificationMeta _recordedAtMeta = const VerificationMeta(
    'recordedAt',
  );
  @override
  late final GeneratedColumn<DateTime> recordedAt = GeneratedColumn<DateTime>(
    'recorded_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _latMeta = const VerificationMeta('lat');
  @override
  late final GeneratedColumn<double> lat = GeneratedColumn<double>(
    'lat',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lngMeta = const VerificationMeta('lng');
  @override
  late final GeneratedColumn<double> lng = GeneratedColumn<double>(
    'lng',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _accuracyMMeta = const VerificationMeta(
    'accuracyM',
  );
  @override
  late final GeneratedColumn<double> accuracyM = GeneratedColumn<double>(
    'accuracy_m',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _altitudeMMeta = const VerificationMeta(
    'altitudeM',
  );
  @override
  late final GeneratedColumn<double> altitudeM = GeneratedColumn<double>(
    'altitude_m',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _speedMpsMeta = const VerificationMeta(
    'speedMps',
  );
  @override
  late final GeneratedColumn<double> speedMps = GeneratedColumn<double>(
    'speed_mps',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _headingDegMeta = const VerificationMeta(
    'headingDeg',
  );
  @override
  late final GeneratedColumn<double> headingDeg = GeneratedColumn<double>(
    'heading_deg',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<UploadState, String> uploadState =
      GeneratedColumn<String>(
        'upload_state',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: Constant(UploadState.pending.name),
      ).withConverter<UploadState>($LocalPointsTable.$converteruploadState);
  static const VerificationMeta _attemptCountMeta = const VerificationMeta(
    'attemptCount',
  );
  @override
  late final GeneratedColumn<int> attemptCount = GeneratedColumn<int>(
    'attempt_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _inflightSinceMeta = const VerificationMeta(
    'inflightSince',
  );
  @override
  late final GeneratedColumn<DateTime> inflightSince =
      GeneratedColumn<DateTime>(
        'inflight_since',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    rideId,
    recordedAt,
    lat,
    lng,
    accuracyM,
    altitudeM,
    speedMps,
    headingDeg,
    source,
    uploadState,
    attemptCount,
    inflightSince,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_points';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalPoint> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('ride_id')) {
      context.handle(
        _rideIdMeta,
        rideId.isAcceptableOrUnknown(data['ride_id']!, _rideIdMeta),
      );
    } else if (isInserting) {
      context.missing(_rideIdMeta);
    }
    if (data.containsKey('recorded_at')) {
      context.handle(
        _recordedAtMeta,
        recordedAt.isAcceptableOrUnknown(data['recorded_at']!, _recordedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_recordedAtMeta);
    }
    if (data.containsKey('lat')) {
      context.handle(
        _latMeta,
        lat.isAcceptableOrUnknown(data['lat']!, _latMeta),
      );
    } else if (isInserting) {
      context.missing(_latMeta);
    }
    if (data.containsKey('lng')) {
      context.handle(
        _lngMeta,
        lng.isAcceptableOrUnknown(data['lng']!, _lngMeta),
      );
    } else if (isInserting) {
      context.missing(_lngMeta);
    }
    if (data.containsKey('accuracy_m')) {
      context.handle(
        _accuracyMMeta,
        accuracyM.isAcceptableOrUnknown(data['accuracy_m']!, _accuracyMMeta),
      );
    } else if (isInserting) {
      context.missing(_accuracyMMeta);
    }
    if (data.containsKey('altitude_m')) {
      context.handle(
        _altitudeMMeta,
        altitudeM.isAcceptableOrUnknown(data['altitude_m']!, _altitudeMMeta),
      );
    }
    if (data.containsKey('speed_mps')) {
      context.handle(
        _speedMpsMeta,
        speedMps.isAcceptableOrUnknown(data['speed_mps']!, _speedMpsMeta),
      );
    }
    if (data.containsKey('heading_deg')) {
      context.handle(
        _headingDegMeta,
        headingDeg.isAcceptableOrUnknown(data['heading_deg']!, _headingDegMeta),
      );
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('attempt_count')) {
      context.handle(
        _attemptCountMeta,
        attemptCount.isAcceptableOrUnknown(
          data['attempt_count']!,
          _attemptCountMeta,
        ),
      );
    }
    if (data.containsKey('inflight_since')) {
      context.handle(
        _inflightSinceMeta,
        inflightSince.isAcceptableOrUnknown(
          data['inflight_since']!,
          _inflightSinceMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalPoint map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalPoint(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      rideId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ride_id'],
      )!,
      recordedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}recorded_at'],
      )!,
      lat: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}lat'],
      )!,
      lng: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}lng'],
      )!,
      accuracyM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}accuracy_m'],
      )!,
      altitudeM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}altitude_m'],
      ),
      speedMps: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}speed_mps'],
      ),
      headingDeg: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}heading_deg'],
      ),
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      uploadState: $LocalPointsTable.$converteruploadState.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}upload_state'],
        )!,
      ),
      attemptCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempt_count'],
      )!,
      inflightSince: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}inflight_since'],
      ),
    );
  }

  @override
  $LocalPointsTable createAlias(String alias) {
    return $LocalPointsTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<UploadState, String, String> $converteruploadState =
      const EnumNameConverter<UploadState>(UploadState.values);
}

class LocalPoint extends DataClass implements Insertable<LocalPoint> {
  final String id;
  final String rideId;
  final DateTime recordedAt;
  final double lat;
  final double lng;
  final double accuracyM;
  final double? altitudeM;
  final double? speedMps;
  final double? headingDeg;
  final String source;
  final UploadState uploadState;
  final int attemptCount;
  final DateTime? inflightSince;
  const LocalPoint({
    required this.id,
    required this.rideId,
    required this.recordedAt,
    required this.lat,
    required this.lng,
    required this.accuracyM,
    this.altitudeM,
    this.speedMps,
    this.headingDeg,
    required this.source,
    required this.uploadState,
    required this.attemptCount,
    this.inflightSince,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['ride_id'] = Variable<String>(rideId);
    map['recorded_at'] = Variable<DateTime>(recordedAt);
    map['lat'] = Variable<double>(lat);
    map['lng'] = Variable<double>(lng);
    map['accuracy_m'] = Variable<double>(accuracyM);
    if (!nullToAbsent || altitudeM != null) {
      map['altitude_m'] = Variable<double>(altitudeM);
    }
    if (!nullToAbsent || speedMps != null) {
      map['speed_mps'] = Variable<double>(speedMps);
    }
    if (!nullToAbsent || headingDeg != null) {
      map['heading_deg'] = Variable<double>(headingDeg);
    }
    map['source'] = Variable<String>(source);
    {
      map['upload_state'] = Variable<String>(
        $LocalPointsTable.$converteruploadState.toSql(uploadState),
      );
    }
    map['attempt_count'] = Variable<int>(attemptCount);
    if (!nullToAbsent || inflightSince != null) {
      map['inflight_since'] = Variable<DateTime>(inflightSince);
    }
    return map;
  }

  LocalPointsCompanion toCompanion(bool nullToAbsent) {
    return LocalPointsCompanion(
      id: Value(id),
      rideId: Value(rideId),
      recordedAt: Value(recordedAt),
      lat: Value(lat),
      lng: Value(lng),
      accuracyM: Value(accuracyM),
      altitudeM: altitudeM == null && nullToAbsent
          ? const Value.absent()
          : Value(altitudeM),
      speedMps: speedMps == null && nullToAbsent
          ? const Value.absent()
          : Value(speedMps),
      headingDeg: headingDeg == null && nullToAbsent
          ? const Value.absent()
          : Value(headingDeg),
      source: Value(source),
      uploadState: Value(uploadState),
      attemptCount: Value(attemptCount),
      inflightSince: inflightSince == null && nullToAbsent
          ? const Value.absent()
          : Value(inflightSince),
    );
  }

  factory LocalPoint.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalPoint(
      id: serializer.fromJson<String>(json['id']),
      rideId: serializer.fromJson<String>(json['rideId']),
      recordedAt: serializer.fromJson<DateTime>(json['recordedAt']),
      lat: serializer.fromJson<double>(json['lat']),
      lng: serializer.fromJson<double>(json['lng']),
      accuracyM: serializer.fromJson<double>(json['accuracyM']),
      altitudeM: serializer.fromJson<double?>(json['altitudeM']),
      speedMps: serializer.fromJson<double?>(json['speedMps']),
      headingDeg: serializer.fromJson<double?>(json['headingDeg']),
      source: serializer.fromJson<String>(json['source']),
      uploadState: $LocalPointsTable.$converteruploadState.fromJson(
        serializer.fromJson<String>(json['uploadState']),
      ),
      attemptCount: serializer.fromJson<int>(json['attemptCount']),
      inflightSince: serializer.fromJson<DateTime?>(json['inflightSince']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'rideId': serializer.toJson<String>(rideId),
      'recordedAt': serializer.toJson<DateTime>(recordedAt),
      'lat': serializer.toJson<double>(lat),
      'lng': serializer.toJson<double>(lng),
      'accuracyM': serializer.toJson<double>(accuracyM),
      'altitudeM': serializer.toJson<double?>(altitudeM),
      'speedMps': serializer.toJson<double?>(speedMps),
      'headingDeg': serializer.toJson<double?>(headingDeg),
      'source': serializer.toJson<String>(source),
      'uploadState': serializer.toJson<String>(
        $LocalPointsTable.$converteruploadState.toJson(uploadState),
      ),
      'attemptCount': serializer.toJson<int>(attemptCount),
      'inflightSince': serializer.toJson<DateTime?>(inflightSince),
    };
  }

  LocalPoint copyWith({
    String? id,
    String? rideId,
    DateTime? recordedAt,
    double? lat,
    double? lng,
    double? accuracyM,
    Value<double?> altitudeM = const Value.absent(),
    Value<double?> speedMps = const Value.absent(),
    Value<double?> headingDeg = const Value.absent(),
    String? source,
    UploadState? uploadState,
    int? attemptCount,
    Value<DateTime?> inflightSince = const Value.absent(),
  }) => LocalPoint(
    id: id ?? this.id,
    rideId: rideId ?? this.rideId,
    recordedAt: recordedAt ?? this.recordedAt,
    lat: lat ?? this.lat,
    lng: lng ?? this.lng,
    accuracyM: accuracyM ?? this.accuracyM,
    altitudeM: altitudeM.present ? altitudeM.value : this.altitudeM,
    speedMps: speedMps.present ? speedMps.value : this.speedMps,
    headingDeg: headingDeg.present ? headingDeg.value : this.headingDeg,
    source: source ?? this.source,
    uploadState: uploadState ?? this.uploadState,
    attemptCount: attemptCount ?? this.attemptCount,
    inflightSince: inflightSince.present
        ? inflightSince.value
        : this.inflightSince,
  );
  LocalPoint copyWithCompanion(LocalPointsCompanion data) {
    return LocalPoint(
      id: data.id.present ? data.id.value : this.id,
      rideId: data.rideId.present ? data.rideId.value : this.rideId,
      recordedAt: data.recordedAt.present
          ? data.recordedAt.value
          : this.recordedAt,
      lat: data.lat.present ? data.lat.value : this.lat,
      lng: data.lng.present ? data.lng.value : this.lng,
      accuracyM: data.accuracyM.present ? data.accuracyM.value : this.accuracyM,
      altitudeM: data.altitudeM.present ? data.altitudeM.value : this.altitudeM,
      speedMps: data.speedMps.present ? data.speedMps.value : this.speedMps,
      headingDeg: data.headingDeg.present
          ? data.headingDeg.value
          : this.headingDeg,
      source: data.source.present ? data.source.value : this.source,
      uploadState: data.uploadState.present
          ? data.uploadState.value
          : this.uploadState,
      attemptCount: data.attemptCount.present
          ? data.attemptCount.value
          : this.attemptCount,
      inflightSince: data.inflightSince.present
          ? data.inflightSince.value
          : this.inflightSince,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalPoint(')
          ..write('id: $id, ')
          ..write('rideId: $rideId, ')
          ..write('recordedAt: $recordedAt, ')
          ..write('lat: $lat, ')
          ..write('lng: $lng, ')
          ..write('accuracyM: $accuracyM, ')
          ..write('altitudeM: $altitudeM, ')
          ..write('speedMps: $speedMps, ')
          ..write('headingDeg: $headingDeg, ')
          ..write('source: $source, ')
          ..write('uploadState: $uploadState, ')
          ..write('attemptCount: $attemptCount, ')
          ..write('inflightSince: $inflightSince')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    rideId,
    recordedAt,
    lat,
    lng,
    accuracyM,
    altitudeM,
    speedMps,
    headingDeg,
    source,
    uploadState,
    attemptCount,
    inflightSince,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalPoint &&
          other.id == this.id &&
          other.rideId == this.rideId &&
          other.recordedAt == this.recordedAt &&
          other.lat == this.lat &&
          other.lng == this.lng &&
          other.accuracyM == this.accuracyM &&
          other.altitudeM == this.altitudeM &&
          other.speedMps == this.speedMps &&
          other.headingDeg == this.headingDeg &&
          other.source == this.source &&
          other.uploadState == this.uploadState &&
          other.attemptCount == this.attemptCount &&
          other.inflightSince == this.inflightSince);
}

class LocalPointsCompanion extends UpdateCompanion<LocalPoint> {
  final Value<String> id;
  final Value<String> rideId;
  final Value<DateTime> recordedAt;
  final Value<double> lat;
  final Value<double> lng;
  final Value<double> accuracyM;
  final Value<double?> altitudeM;
  final Value<double?> speedMps;
  final Value<double?> headingDeg;
  final Value<String> source;
  final Value<UploadState> uploadState;
  final Value<int> attemptCount;
  final Value<DateTime?> inflightSince;
  final Value<int> rowid;
  const LocalPointsCompanion({
    this.id = const Value.absent(),
    this.rideId = const Value.absent(),
    this.recordedAt = const Value.absent(),
    this.lat = const Value.absent(),
    this.lng = const Value.absent(),
    this.accuracyM = const Value.absent(),
    this.altitudeM = const Value.absent(),
    this.speedMps = const Value.absent(),
    this.headingDeg = const Value.absent(),
    this.source = const Value.absent(),
    this.uploadState = const Value.absent(),
    this.attemptCount = const Value.absent(),
    this.inflightSince = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalPointsCompanion.insert({
    required String id,
    required String rideId,
    required DateTime recordedAt,
    required double lat,
    required double lng,
    required double accuracyM,
    this.altitudeM = const Value.absent(),
    this.speedMps = const Value.absent(),
    this.headingDeg = const Value.absent(),
    required String source,
    this.uploadState = const Value.absent(),
    this.attemptCount = const Value.absent(),
    this.inflightSince = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       rideId = Value(rideId),
       recordedAt = Value(recordedAt),
       lat = Value(lat),
       lng = Value(lng),
       accuracyM = Value(accuracyM),
       source = Value(source);
  static Insertable<LocalPoint> custom({
    Expression<String>? id,
    Expression<String>? rideId,
    Expression<DateTime>? recordedAt,
    Expression<double>? lat,
    Expression<double>? lng,
    Expression<double>? accuracyM,
    Expression<double>? altitudeM,
    Expression<double>? speedMps,
    Expression<double>? headingDeg,
    Expression<String>? source,
    Expression<String>? uploadState,
    Expression<int>? attemptCount,
    Expression<DateTime>? inflightSince,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (rideId != null) 'ride_id': rideId,
      if (recordedAt != null) 'recorded_at': recordedAt,
      if (lat != null) 'lat': lat,
      if (lng != null) 'lng': lng,
      if (accuracyM != null) 'accuracy_m': accuracyM,
      if (altitudeM != null) 'altitude_m': altitudeM,
      if (speedMps != null) 'speed_mps': speedMps,
      if (headingDeg != null) 'heading_deg': headingDeg,
      if (source != null) 'source': source,
      if (uploadState != null) 'upload_state': uploadState,
      if (attemptCount != null) 'attempt_count': attemptCount,
      if (inflightSince != null) 'inflight_since': inflightSince,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalPointsCompanion copyWith({
    Value<String>? id,
    Value<String>? rideId,
    Value<DateTime>? recordedAt,
    Value<double>? lat,
    Value<double>? lng,
    Value<double>? accuracyM,
    Value<double?>? altitudeM,
    Value<double?>? speedMps,
    Value<double?>? headingDeg,
    Value<String>? source,
    Value<UploadState>? uploadState,
    Value<int>? attemptCount,
    Value<DateTime?>? inflightSince,
    Value<int>? rowid,
  }) {
    return LocalPointsCompanion(
      id: id ?? this.id,
      rideId: rideId ?? this.rideId,
      recordedAt: recordedAt ?? this.recordedAt,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      accuracyM: accuracyM ?? this.accuracyM,
      altitudeM: altitudeM ?? this.altitudeM,
      speedMps: speedMps ?? this.speedMps,
      headingDeg: headingDeg ?? this.headingDeg,
      source: source ?? this.source,
      uploadState: uploadState ?? this.uploadState,
      attemptCount: attemptCount ?? this.attemptCount,
      inflightSince: inflightSince ?? this.inflightSince,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (rideId.present) {
      map['ride_id'] = Variable<String>(rideId.value);
    }
    if (recordedAt.present) {
      map['recorded_at'] = Variable<DateTime>(recordedAt.value);
    }
    if (lat.present) {
      map['lat'] = Variable<double>(lat.value);
    }
    if (lng.present) {
      map['lng'] = Variable<double>(lng.value);
    }
    if (accuracyM.present) {
      map['accuracy_m'] = Variable<double>(accuracyM.value);
    }
    if (altitudeM.present) {
      map['altitude_m'] = Variable<double>(altitudeM.value);
    }
    if (speedMps.present) {
      map['speed_mps'] = Variable<double>(speedMps.value);
    }
    if (headingDeg.present) {
      map['heading_deg'] = Variable<double>(headingDeg.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (uploadState.present) {
      map['upload_state'] = Variable<String>(
        $LocalPointsTable.$converteruploadState.toSql(uploadState.value),
      );
    }
    if (attemptCount.present) {
      map['attempt_count'] = Variable<int>(attemptCount.value);
    }
    if (inflightSince.present) {
      map['inflight_since'] = Variable<DateTime>(inflightSince.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalPointsCompanion(')
          ..write('id: $id, ')
          ..write('rideId: $rideId, ')
          ..write('recordedAt: $recordedAt, ')
          ..write('lat: $lat, ')
          ..write('lng: $lng, ')
          ..write('accuracyM: $accuracyM, ')
          ..write('altitudeM: $altitudeM, ')
          ..write('speedMps: $speedMps, ')
          ..write('headingDeg: $headingDeg, ')
          ..write('source: $source, ')
          ..write('uploadState: $uploadState, ')
          ..write('attemptCount: $attemptCount, ')
          ..write('inflightSince: $inflightSince, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalSharesTable extends LocalShares
    with TableInfo<$LocalSharesTable, LocalShare> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalSharesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tokenMeta = const VerificationMeta('token');
  @override
  late final GeneratedColumn<String> token = GeneratedColumn<String>(
    'token',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rideIdMeta = const VerificationMeta('rideId');
  @override
  late final GeneratedColumn<String> rideId = GeneratedColumn<String>(
    'ride_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<ShareLength, String> length =
      GeneratedColumn<String>(
        'length',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<ShareLength>($LocalSharesTable.$converterlength);
  static const VerificationMeta _showNameMeta = const VerificationMeta(
    'showName',
  );
  @override
  late final GeneratedColumn<bool> showName = GeneratedColumn<bool>(
    'show_name',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("show_name" IN (0, 1))',
    ),
  );
  static const VerificationMeta _showNumbersMeta = const VerificationMeta(
    'showNumbers',
  );
  @override
  late final GeneratedColumn<bool> showNumbers = GeneratedColumn<bool>(
    'show_numbers',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("show_numbers" IN (0, 1))',
    ),
  );
  static const VerificationMeta _showRouteMeta = const VerificationMeta(
    'showRoute',
  );
  @override
  late final GeneratedColumn<bool> showRoute = GeneratedColumn<bool>(
    'show_route',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("show_route" IN (0, 1))',
    ),
  );
  static const VerificationMeta _showArrivalMeta = const VerificationMeta(
    'showArrival',
  );
  @override
  late final GeneratedColumn<bool> showArrival = GeneratedColumn<bool>(
    'show_arrival',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("show_arrival" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _expiresAtMeta = const VerificationMeta(
    'expiresAt',
  );
  @override
  late final GeneratedColumn<DateTime> expiresAt = GeneratedColumn<DateTime>(
    'expires_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _syncedMeta = const VerificationMeta('synced');
  @override
  late final GeneratedColumn<bool> synced = GeneratedColumn<bool>(
    'synced',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("synced" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _stoppedMeta = const VerificationMeta(
    'stopped',
  );
  @override
  late final GeneratedColumn<bool> stopped = GeneratedColumn<bool>(
    'stopped',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("stopped" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    userId,
    token,
    rideId,
    length,
    showName,
    showNumbers,
    showRoute,
    showArrival,
    createdAt,
    expiresAt,
    synced,
    stopped,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_shares';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalShare> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('token')) {
      context.handle(
        _tokenMeta,
        token.isAcceptableOrUnknown(data['token']!, _tokenMeta),
      );
    } else if (isInserting) {
      context.missing(_tokenMeta);
    }
    if (data.containsKey('ride_id')) {
      context.handle(
        _rideIdMeta,
        rideId.isAcceptableOrUnknown(data['ride_id']!, _rideIdMeta),
      );
    }
    if (data.containsKey('show_name')) {
      context.handle(
        _showNameMeta,
        showName.isAcceptableOrUnknown(data['show_name']!, _showNameMeta),
      );
    } else if (isInserting) {
      context.missing(_showNameMeta);
    }
    if (data.containsKey('show_numbers')) {
      context.handle(
        _showNumbersMeta,
        showNumbers.isAcceptableOrUnknown(
          data['show_numbers']!,
          _showNumbersMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_showNumbersMeta);
    }
    if (data.containsKey('show_route')) {
      context.handle(
        _showRouteMeta,
        showRoute.isAcceptableOrUnknown(data['show_route']!, _showRouteMeta),
      );
    } else if (isInserting) {
      context.missing(_showRouteMeta);
    }
    if (data.containsKey('show_arrival')) {
      context.handle(
        _showArrivalMeta,
        showArrival.isAcceptableOrUnknown(
          data['show_arrival']!,
          _showArrivalMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('expires_at')) {
      context.handle(
        _expiresAtMeta,
        expiresAt.isAcceptableOrUnknown(data['expires_at']!, _expiresAtMeta),
      );
    } else if (isInserting) {
      context.missing(_expiresAtMeta);
    }
    if (data.containsKey('synced')) {
      context.handle(
        _syncedMeta,
        synced.isAcceptableOrUnknown(data['synced']!, _syncedMeta),
      );
    }
    if (data.containsKey('stopped')) {
      context.handle(
        _stoppedMeta,
        stopped.isAcceptableOrUnknown(data['stopped']!, _stoppedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalShare map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalShare(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      token: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}token'],
      )!,
      rideId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ride_id'],
      ),
      length: $LocalSharesTable.$converterlength.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}length'],
        )!,
      ),
      showName: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}show_name'],
      )!,
      showNumbers: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}show_numbers'],
      )!,
      showRoute: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}show_route'],
      )!,
      showArrival: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}show_arrival'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      expiresAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}expires_at'],
      )!,
      synced: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}synced'],
      )!,
      stopped: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}stopped'],
      )!,
    );
  }

  @override
  $LocalSharesTable createAlias(String alias) {
    return $LocalSharesTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<ShareLength, String, String> $converterlength =
      const EnumNameConverter<ShareLength>(ShareLength.values);
}

class LocalShare extends DataClass implements Insertable<LocalShare> {
  final String id;
  final String userId;

  /// The secret part of the link; the server only gets its hash.
  final String token;
  final String? rideId;
  final ShareLength length;
  final bool showName;
  final bool showNumbers;
  final bool showRoute;

  /// Arrival time and phone battery (ADR-039).
  final bool showArrival;
  final DateTime createdAt;
  final DateTime expiresAt;

  /// The server knows the link as it is now.
  final bool synced;

  /// Stopped by the rider; the server may not know yet.
  final bool stopped;
  const LocalShare({
    required this.id,
    required this.userId,
    required this.token,
    this.rideId,
    required this.length,
    required this.showName,
    required this.showNumbers,
    required this.showRoute,
    required this.showArrival,
    required this.createdAt,
    required this.expiresAt,
    required this.synced,
    required this.stopped,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['user_id'] = Variable<String>(userId);
    map['token'] = Variable<String>(token);
    if (!nullToAbsent || rideId != null) {
      map['ride_id'] = Variable<String>(rideId);
    }
    {
      map['length'] = Variable<String>(
        $LocalSharesTable.$converterlength.toSql(length),
      );
    }
    map['show_name'] = Variable<bool>(showName);
    map['show_numbers'] = Variable<bool>(showNumbers);
    map['show_route'] = Variable<bool>(showRoute);
    map['show_arrival'] = Variable<bool>(showArrival);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['expires_at'] = Variable<DateTime>(expiresAt);
    map['synced'] = Variable<bool>(synced);
    map['stopped'] = Variable<bool>(stopped);
    return map;
  }

  LocalSharesCompanion toCompanion(bool nullToAbsent) {
    return LocalSharesCompanion(
      id: Value(id),
      userId: Value(userId),
      token: Value(token),
      rideId: rideId == null && nullToAbsent
          ? const Value.absent()
          : Value(rideId),
      length: Value(length),
      showName: Value(showName),
      showNumbers: Value(showNumbers),
      showRoute: Value(showRoute),
      showArrival: Value(showArrival),
      createdAt: Value(createdAt),
      expiresAt: Value(expiresAt),
      synced: Value(synced),
      stopped: Value(stopped),
    );
  }

  factory LocalShare.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalShare(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['userId']),
      token: serializer.fromJson<String>(json['token']),
      rideId: serializer.fromJson<String?>(json['rideId']),
      length: $LocalSharesTable.$converterlength.fromJson(
        serializer.fromJson<String>(json['length']),
      ),
      showName: serializer.fromJson<bool>(json['showName']),
      showNumbers: serializer.fromJson<bool>(json['showNumbers']),
      showRoute: serializer.fromJson<bool>(json['showRoute']),
      showArrival: serializer.fromJson<bool>(json['showArrival']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      expiresAt: serializer.fromJson<DateTime>(json['expiresAt']),
      synced: serializer.fromJson<bool>(json['synced']),
      stopped: serializer.fromJson<bool>(json['stopped']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'userId': serializer.toJson<String>(userId),
      'token': serializer.toJson<String>(token),
      'rideId': serializer.toJson<String?>(rideId),
      'length': serializer.toJson<String>(
        $LocalSharesTable.$converterlength.toJson(length),
      ),
      'showName': serializer.toJson<bool>(showName),
      'showNumbers': serializer.toJson<bool>(showNumbers),
      'showRoute': serializer.toJson<bool>(showRoute),
      'showArrival': serializer.toJson<bool>(showArrival),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'expiresAt': serializer.toJson<DateTime>(expiresAt),
      'synced': serializer.toJson<bool>(synced),
      'stopped': serializer.toJson<bool>(stopped),
    };
  }

  LocalShare copyWith({
    String? id,
    String? userId,
    String? token,
    Value<String?> rideId = const Value.absent(),
    ShareLength? length,
    bool? showName,
    bool? showNumbers,
    bool? showRoute,
    bool? showArrival,
    DateTime? createdAt,
    DateTime? expiresAt,
    bool? synced,
    bool? stopped,
  }) => LocalShare(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    token: token ?? this.token,
    rideId: rideId.present ? rideId.value : this.rideId,
    length: length ?? this.length,
    showName: showName ?? this.showName,
    showNumbers: showNumbers ?? this.showNumbers,
    showRoute: showRoute ?? this.showRoute,
    showArrival: showArrival ?? this.showArrival,
    createdAt: createdAt ?? this.createdAt,
    expiresAt: expiresAt ?? this.expiresAt,
    synced: synced ?? this.synced,
    stopped: stopped ?? this.stopped,
  );
  LocalShare copyWithCompanion(LocalSharesCompanion data) {
    return LocalShare(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      token: data.token.present ? data.token.value : this.token,
      rideId: data.rideId.present ? data.rideId.value : this.rideId,
      length: data.length.present ? data.length.value : this.length,
      showName: data.showName.present ? data.showName.value : this.showName,
      showNumbers: data.showNumbers.present
          ? data.showNumbers.value
          : this.showNumbers,
      showRoute: data.showRoute.present ? data.showRoute.value : this.showRoute,
      showArrival: data.showArrival.present
          ? data.showArrival.value
          : this.showArrival,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      expiresAt: data.expiresAt.present ? data.expiresAt.value : this.expiresAt,
      synced: data.synced.present ? data.synced.value : this.synced,
      stopped: data.stopped.present ? data.stopped.value : this.stopped,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalShare(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('token: $token, ')
          ..write('rideId: $rideId, ')
          ..write('length: $length, ')
          ..write('showName: $showName, ')
          ..write('showNumbers: $showNumbers, ')
          ..write('showRoute: $showRoute, ')
          ..write('showArrival: $showArrival, ')
          ..write('createdAt: $createdAt, ')
          ..write('expiresAt: $expiresAt, ')
          ..write('synced: $synced, ')
          ..write('stopped: $stopped')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    userId,
    token,
    rideId,
    length,
    showName,
    showNumbers,
    showRoute,
    showArrival,
    createdAt,
    expiresAt,
    synced,
    stopped,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalShare &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.token == this.token &&
          other.rideId == this.rideId &&
          other.length == this.length &&
          other.showName == this.showName &&
          other.showNumbers == this.showNumbers &&
          other.showRoute == this.showRoute &&
          other.showArrival == this.showArrival &&
          other.createdAt == this.createdAt &&
          other.expiresAt == this.expiresAt &&
          other.synced == this.synced &&
          other.stopped == this.stopped);
}

class LocalSharesCompanion extends UpdateCompanion<LocalShare> {
  final Value<String> id;
  final Value<String> userId;
  final Value<String> token;
  final Value<String?> rideId;
  final Value<ShareLength> length;
  final Value<bool> showName;
  final Value<bool> showNumbers;
  final Value<bool> showRoute;
  final Value<bool> showArrival;
  final Value<DateTime> createdAt;
  final Value<DateTime> expiresAt;
  final Value<bool> synced;
  final Value<bool> stopped;
  final Value<int> rowid;
  const LocalSharesCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.token = const Value.absent(),
    this.rideId = const Value.absent(),
    this.length = const Value.absent(),
    this.showName = const Value.absent(),
    this.showNumbers = const Value.absent(),
    this.showRoute = const Value.absent(),
    this.showArrival = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.expiresAt = const Value.absent(),
    this.synced = const Value.absent(),
    this.stopped = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalSharesCompanion.insert({
    required String id,
    required String userId,
    required String token,
    this.rideId = const Value.absent(),
    required ShareLength length,
    required bool showName,
    required bool showNumbers,
    required bool showRoute,
    this.showArrival = const Value.absent(),
    required DateTime createdAt,
    required DateTime expiresAt,
    this.synced = const Value.absent(),
    this.stopped = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       userId = Value(userId),
       token = Value(token),
       length = Value(length),
       showName = Value(showName),
       showNumbers = Value(showNumbers),
       showRoute = Value(showRoute),
       createdAt = Value(createdAt),
       expiresAt = Value(expiresAt);
  static Insertable<LocalShare> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? token,
    Expression<String>? rideId,
    Expression<String>? length,
    Expression<bool>? showName,
    Expression<bool>? showNumbers,
    Expression<bool>? showRoute,
    Expression<bool>? showArrival,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? expiresAt,
    Expression<bool>? synced,
    Expression<bool>? stopped,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (token != null) 'token': token,
      if (rideId != null) 'ride_id': rideId,
      if (length != null) 'length': length,
      if (showName != null) 'show_name': showName,
      if (showNumbers != null) 'show_numbers': showNumbers,
      if (showRoute != null) 'show_route': showRoute,
      if (showArrival != null) 'show_arrival': showArrival,
      if (createdAt != null) 'created_at': createdAt,
      if (expiresAt != null) 'expires_at': expiresAt,
      if (synced != null) 'synced': synced,
      if (stopped != null) 'stopped': stopped,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalSharesCompanion copyWith({
    Value<String>? id,
    Value<String>? userId,
    Value<String>? token,
    Value<String?>? rideId,
    Value<ShareLength>? length,
    Value<bool>? showName,
    Value<bool>? showNumbers,
    Value<bool>? showRoute,
    Value<bool>? showArrival,
    Value<DateTime>? createdAt,
    Value<DateTime>? expiresAt,
    Value<bool>? synced,
    Value<bool>? stopped,
    Value<int>? rowid,
  }) {
    return LocalSharesCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      token: token ?? this.token,
      rideId: rideId ?? this.rideId,
      length: length ?? this.length,
      showName: showName ?? this.showName,
      showNumbers: showNumbers ?? this.showNumbers,
      showRoute: showRoute ?? this.showRoute,
      showArrival: showArrival ?? this.showArrival,
      createdAt: createdAt ?? this.createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      synced: synced ?? this.synced,
      stopped: stopped ?? this.stopped,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (token.present) {
      map['token'] = Variable<String>(token.value);
    }
    if (rideId.present) {
      map['ride_id'] = Variable<String>(rideId.value);
    }
    if (length.present) {
      map['length'] = Variable<String>(
        $LocalSharesTable.$converterlength.toSql(length.value),
      );
    }
    if (showName.present) {
      map['show_name'] = Variable<bool>(showName.value);
    }
    if (showNumbers.present) {
      map['show_numbers'] = Variable<bool>(showNumbers.value);
    }
    if (showRoute.present) {
      map['show_route'] = Variable<bool>(showRoute.value);
    }
    if (showArrival.present) {
      map['show_arrival'] = Variable<bool>(showArrival.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (expiresAt.present) {
      map['expires_at'] = Variable<DateTime>(expiresAt.value);
    }
    if (synced.present) {
      map['synced'] = Variable<bool>(synced.value);
    }
    if (stopped.present) {
      map['stopped'] = Variable<bool>(stopped.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalSharesCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('token: $token, ')
          ..write('rideId: $rideId, ')
          ..write('length: $length, ')
          ..write('showName: $showName, ')
          ..write('showNumbers: $showNumbers, ')
          ..write('showRoute: $showRoute, ')
          ..write('showArrival: $showArrival, ')
          ..write('createdAt: $createdAt, ')
          ..write('expiresAt: $expiresAt, ')
          ..write('synced: $synced, ')
          ..write('stopped: $stopped, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $OutboxTable extends Outbox with TableInfo<$OutboxTable, OutboxItem> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OutboxTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _priorityMeta = const VerificationMeta(
    'priority',
  );
  @override
  late final GeneratedColumn<int> priority = GeneratedColumn<int>(
    'priority',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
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
  static const VerificationMeta _nextAttemptAtMeta = const VerificationMeta(
    'nextAttemptAt',
  );
  @override
  late final GeneratedColumn<DateTime> nextAttemptAt =
      GeneratedColumn<DateTime>(
        'next_attempt_at',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    kind,
    payloadJson,
    priority,
    attempts,
    nextAttemptAt,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'outbox';
  @override
  VerificationContext validateIntegrity(
    Insertable<OutboxItem> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('priority')) {
      context.handle(
        _priorityMeta,
        priority.isAcceptableOrUnknown(data['priority']!, _priorityMeta),
      );
    }
    if (data.containsKey('attempts')) {
      context.handle(
        _attemptsMeta,
        attempts.isAcceptableOrUnknown(data['attempts']!, _attemptsMeta),
      );
    }
    if (data.containsKey('next_attempt_at')) {
      context.handle(
        _nextAttemptAtMeta,
        nextAttemptAt.isAcceptableOrUnknown(
          data['next_attempt_at']!,
          _nextAttemptAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_nextAttemptAtMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OutboxItem map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OutboxItem(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      priority: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}priority'],
      )!,
      attempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempts'],
      )!,
      nextAttemptAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}next_attempt_at'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $OutboxTable createAlias(String alias) {
    return $OutboxTable(attachedDatabase, alias);
  }
}

class OutboxItem extends DataClass implements Insertable<OutboxItem> {
  final int id;
  final String kind;
  final String payloadJson;
  final int priority;
  final int attempts;
  final DateTime nextAttemptAt;
  final DateTime createdAt;
  const OutboxItem({
    required this.id,
    required this.kind,
    required this.payloadJson,
    required this.priority,
    required this.attempts,
    required this.nextAttemptAt,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['kind'] = Variable<String>(kind);
    map['payload_json'] = Variable<String>(payloadJson);
    map['priority'] = Variable<int>(priority);
    map['attempts'] = Variable<int>(attempts);
    map['next_attempt_at'] = Variable<DateTime>(nextAttemptAt);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  OutboxCompanion toCompanion(bool nullToAbsent) {
    return OutboxCompanion(
      id: Value(id),
      kind: Value(kind),
      payloadJson: Value(payloadJson),
      priority: Value(priority),
      attempts: Value(attempts),
      nextAttemptAt: Value(nextAttemptAt),
      createdAt: Value(createdAt),
    );
  }

  factory OutboxItem.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OutboxItem(
      id: serializer.fromJson<int>(json['id']),
      kind: serializer.fromJson<String>(json['kind']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      priority: serializer.fromJson<int>(json['priority']),
      attempts: serializer.fromJson<int>(json['attempts']),
      nextAttemptAt: serializer.fromJson<DateTime>(json['nextAttemptAt']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'kind': serializer.toJson<String>(kind),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'priority': serializer.toJson<int>(priority),
      'attempts': serializer.toJson<int>(attempts),
      'nextAttemptAt': serializer.toJson<DateTime>(nextAttemptAt),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  OutboxItem copyWith({
    int? id,
    String? kind,
    String? payloadJson,
    int? priority,
    int? attempts,
    DateTime? nextAttemptAt,
    DateTime? createdAt,
  }) => OutboxItem(
    id: id ?? this.id,
    kind: kind ?? this.kind,
    payloadJson: payloadJson ?? this.payloadJson,
    priority: priority ?? this.priority,
    attempts: attempts ?? this.attempts,
    nextAttemptAt: nextAttemptAt ?? this.nextAttemptAt,
    createdAt: createdAt ?? this.createdAt,
  );
  OutboxItem copyWithCompanion(OutboxCompanion data) {
    return OutboxItem(
      id: data.id.present ? data.id.value : this.id,
      kind: data.kind.present ? data.kind.value : this.kind,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      priority: data.priority.present ? data.priority.value : this.priority,
      attempts: data.attempts.present ? data.attempts.value : this.attempts,
      nextAttemptAt: data.nextAttemptAt.present
          ? data.nextAttemptAt.value
          : this.nextAttemptAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OutboxItem(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('priority: $priority, ')
          ..write('attempts: $attempts, ')
          ..write('nextAttemptAt: $nextAttemptAt, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    kind,
    payloadJson,
    priority,
    attempts,
    nextAttemptAt,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OutboxItem &&
          other.id == this.id &&
          other.kind == this.kind &&
          other.payloadJson == this.payloadJson &&
          other.priority == this.priority &&
          other.attempts == this.attempts &&
          other.nextAttemptAt == this.nextAttemptAt &&
          other.createdAt == this.createdAt);
}

class OutboxCompanion extends UpdateCompanion<OutboxItem> {
  final Value<int> id;
  final Value<String> kind;
  final Value<String> payloadJson;
  final Value<int> priority;
  final Value<int> attempts;
  final Value<DateTime> nextAttemptAt;
  final Value<DateTime> createdAt;
  const OutboxCompanion({
    this.id = const Value.absent(),
    this.kind = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.priority = const Value.absent(),
    this.attempts = const Value.absent(),
    this.nextAttemptAt = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  OutboxCompanion.insert({
    this.id = const Value.absent(),
    required String kind,
    required String payloadJson,
    this.priority = const Value.absent(),
    this.attempts = const Value.absent(),
    required DateTime nextAttemptAt,
    required DateTime createdAt,
  }) : kind = Value(kind),
       payloadJson = Value(payloadJson),
       nextAttemptAt = Value(nextAttemptAt),
       createdAt = Value(createdAt);
  static Insertable<OutboxItem> custom({
    Expression<int>? id,
    Expression<String>? kind,
    Expression<String>? payloadJson,
    Expression<int>? priority,
    Expression<int>? attempts,
    Expression<DateTime>? nextAttemptAt,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (kind != null) 'kind': kind,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (priority != null) 'priority': priority,
      if (attempts != null) 'attempts': attempts,
      if (nextAttemptAt != null) 'next_attempt_at': nextAttemptAt,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  OutboxCompanion copyWith({
    Value<int>? id,
    Value<String>? kind,
    Value<String>? payloadJson,
    Value<int>? priority,
    Value<int>? attempts,
    Value<DateTime>? nextAttemptAt,
    Value<DateTime>? createdAt,
  }) {
    return OutboxCompanion(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      payloadJson: payloadJson ?? this.payloadJson,
      priority: priority ?? this.priority,
      attempts: attempts ?? this.attempts,
      nextAttemptAt: nextAttemptAt ?? this.nextAttemptAt,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (priority.present) {
      map['priority'] = Variable<int>(priority.value);
    }
    if (attempts.present) {
      map['attempts'] = Variable<int>(attempts.value);
    }
    if (nextAttemptAt.present) {
      map['next_attempt_at'] = Variable<DateTime>(nextAttemptAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OutboxCompanion(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('priority: $priority, ')
          ..write('attempts: $attempts, ')
          ..write('nextAttemptAt: $nextAttemptAt, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $LocalLogEntriesTable extends LocalLogEntries
    with TableInfo<$LocalLogEntriesTable, LocalLogEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalLogEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rideIdMeta = const VerificationMeta('rideId');
  @override
  late final GeneratedColumn<String> rideId = GeneratedColumn<String>(
    'ride_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES local_rides (id)',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<LogKind, String> kind =
      GeneratedColumn<String>(
        'kind',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<LogKind>($LocalLogEntriesTable.$converterkind);
  static const VerificationMeta _atMeta = const VerificationMeta('at');
  @override
  late final GeneratedColumn<DateTime> at = GeneratedColumn<DateTime>(
    'at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _latMeta = const VerificationMeta('lat');
  @override
  late final GeneratedColumn<double> lat = GeneratedColumn<double>(
    'lat',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lngMeta = const VerificationMeta('lng');
  @override
  late final GeneratedColumn<double> lng = GeneratedColumn<double>(
    'lng',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _accuracyMMeta = const VerificationMeta(
    'accuracyM',
  );
  @override
  late final GeneratedColumn<double> accuracyM = GeneratedColumn<double>(
    'accuracy_m',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _distanceMMeta = const VerificationMeta(
    'distanceM',
  );
  @override
  late final GeneratedColumn<double> distanceM = GeneratedColumn<double>(
    'distance_m',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _placeMeta = const VerificationMeta('place');
  @override
  late final GeneratedColumn<String> place = GeneratedColumn<String>(
    'place',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _witnessNameMeta = const VerificationMeta(
    'witnessName',
  );
  @override
  late final GeneratedColumn<String> witnessName = GeneratedColumn<String>(
    'witness_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _witnessContactMeta = const VerificationMeta(
    'witnessContact',
  );
  @override
  late final GeneratedColumn<String> witnessContact = GeneratedColumn<String>(
    'witness_contact',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    rideId,
    kind,
    at,
    lat,
    lng,
    accuracyM,
    distanceM,
    place,
    note,
    witnessName,
    witnessContact,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_log_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalLogEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('ride_id')) {
      context.handle(
        _rideIdMeta,
        rideId.isAcceptableOrUnknown(data['ride_id']!, _rideIdMeta),
      );
    } else if (isInserting) {
      context.missing(_rideIdMeta);
    }
    if (data.containsKey('at')) {
      context.handle(_atMeta, at.isAcceptableOrUnknown(data['at']!, _atMeta));
    } else if (isInserting) {
      context.missing(_atMeta);
    }
    if (data.containsKey('lat')) {
      context.handle(
        _latMeta,
        lat.isAcceptableOrUnknown(data['lat']!, _latMeta),
      );
    }
    if (data.containsKey('lng')) {
      context.handle(
        _lngMeta,
        lng.isAcceptableOrUnknown(data['lng']!, _lngMeta),
      );
    }
    if (data.containsKey('accuracy_m')) {
      context.handle(
        _accuracyMMeta,
        accuracyM.isAcceptableOrUnknown(data['accuracy_m']!, _accuracyMMeta),
      );
    }
    if (data.containsKey('distance_m')) {
      context.handle(
        _distanceMMeta,
        distanceM.isAcceptableOrUnknown(data['distance_m']!, _distanceMMeta),
      );
    } else if (isInserting) {
      context.missing(_distanceMMeta);
    }
    if (data.containsKey('place')) {
      context.handle(
        _placeMeta,
        place.isAcceptableOrUnknown(data['place']!, _placeMeta),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('witness_name')) {
      context.handle(
        _witnessNameMeta,
        witnessName.isAcceptableOrUnknown(
          data['witness_name']!,
          _witnessNameMeta,
        ),
      );
    }
    if (data.containsKey('witness_contact')) {
      context.handle(
        _witnessContactMeta,
        witnessContact.isAcceptableOrUnknown(
          data['witness_contact']!,
          _witnessContactMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalLogEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalLogEntry(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      rideId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ride_id'],
      )!,
      kind: $LocalLogEntriesTable.$converterkind.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}kind'],
        )!,
      ),
      at: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}at'],
      )!,
      lat: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}lat'],
      ),
      lng: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}lng'],
      ),
      accuracyM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}accuracy_m'],
      ),
      distanceM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}distance_m'],
      )!,
      place: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}place'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      )!,
      witnessName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}witness_name'],
      )!,
      witnessContact: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}witness_contact'],
      )!,
    );
  }

  @override
  $LocalLogEntriesTable createAlias(String alias) {
    return $LocalLogEntriesTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<LogKind, String, String> $converterkind =
      const EnumNameConverter<LogKind>(LogKind.values);
}

class LocalLogEntry extends DataClass implements Insertable<LocalLogEntry> {
  final String id;
  final String rideId;
  final LogKind kind;
  final DateTime at;

  /// Null when there was no GPS fix close to [at].
  final double? lat;
  final double? lng;
  final double? accuracyM;
  final double distanceM;
  final String place;
  final String note;
  final String witnessName;
  final String witnessContact;
  const LocalLogEntry({
    required this.id,
    required this.rideId,
    required this.kind,
    required this.at,
    this.lat,
    this.lng,
    this.accuracyM,
    required this.distanceM,
    required this.place,
    required this.note,
    required this.witnessName,
    required this.witnessContact,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['ride_id'] = Variable<String>(rideId);
    {
      map['kind'] = Variable<String>(
        $LocalLogEntriesTable.$converterkind.toSql(kind),
      );
    }
    map['at'] = Variable<DateTime>(at);
    if (!nullToAbsent || lat != null) {
      map['lat'] = Variable<double>(lat);
    }
    if (!nullToAbsent || lng != null) {
      map['lng'] = Variable<double>(lng);
    }
    if (!nullToAbsent || accuracyM != null) {
      map['accuracy_m'] = Variable<double>(accuracyM);
    }
    map['distance_m'] = Variable<double>(distanceM);
    map['place'] = Variable<String>(place);
    map['note'] = Variable<String>(note);
    map['witness_name'] = Variable<String>(witnessName);
    map['witness_contact'] = Variable<String>(witnessContact);
    return map;
  }

  LocalLogEntriesCompanion toCompanion(bool nullToAbsent) {
    return LocalLogEntriesCompanion(
      id: Value(id),
      rideId: Value(rideId),
      kind: Value(kind),
      at: Value(at),
      lat: lat == null && nullToAbsent ? const Value.absent() : Value(lat),
      lng: lng == null && nullToAbsent ? const Value.absent() : Value(lng),
      accuracyM: accuracyM == null && nullToAbsent
          ? const Value.absent()
          : Value(accuracyM),
      distanceM: Value(distanceM),
      place: Value(place),
      note: Value(note),
      witnessName: Value(witnessName),
      witnessContact: Value(witnessContact),
    );
  }

  factory LocalLogEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalLogEntry(
      id: serializer.fromJson<String>(json['id']),
      rideId: serializer.fromJson<String>(json['rideId']),
      kind: $LocalLogEntriesTable.$converterkind.fromJson(
        serializer.fromJson<String>(json['kind']),
      ),
      at: serializer.fromJson<DateTime>(json['at']),
      lat: serializer.fromJson<double?>(json['lat']),
      lng: serializer.fromJson<double?>(json['lng']),
      accuracyM: serializer.fromJson<double?>(json['accuracyM']),
      distanceM: serializer.fromJson<double>(json['distanceM']),
      place: serializer.fromJson<String>(json['place']),
      note: serializer.fromJson<String>(json['note']),
      witnessName: serializer.fromJson<String>(json['witnessName']),
      witnessContact: serializer.fromJson<String>(json['witnessContact']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'rideId': serializer.toJson<String>(rideId),
      'kind': serializer.toJson<String>(
        $LocalLogEntriesTable.$converterkind.toJson(kind),
      ),
      'at': serializer.toJson<DateTime>(at),
      'lat': serializer.toJson<double?>(lat),
      'lng': serializer.toJson<double?>(lng),
      'accuracyM': serializer.toJson<double?>(accuracyM),
      'distanceM': serializer.toJson<double>(distanceM),
      'place': serializer.toJson<String>(place),
      'note': serializer.toJson<String>(note),
      'witnessName': serializer.toJson<String>(witnessName),
      'witnessContact': serializer.toJson<String>(witnessContact),
    };
  }

  LocalLogEntry copyWith({
    String? id,
    String? rideId,
    LogKind? kind,
    DateTime? at,
    Value<double?> lat = const Value.absent(),
    Value<double?> lng = const Value.absent(),
    Value<double?> accuracyM = const Value.absent(),
    double? distanceM,
    String? place,
    String? note,
    String? witnessName,
    String? witnessContact,
  }) => LocalLogEntry(
    id: id ?? this.id,
    rideId: rideId ?? this.rideId,
    kind: kind ?? this.kind,
    at: at ?? this.at,
    lat: lat.present ? lat.value : this.lat,
    lng: lng.present ? lng.value : this.lng,
    accuracyM: accuracyM.present ? accuracyM.value : this.accuracyM,
    distanceM: distanceM ?? this.distanceM,
    place: place ?? this.place,
    note: note ?? this.note,
    witnessName: witnessName ?? this.witnessName,
    witnessContact: witnessContact ?? this.witnessContact,
  );
  LocalLogEntry copyWithCompanion(LocalLogEntriesCompanion data) {
    return LocalLogEntry(
      id: data.id.present ? data.id.value : this.id,
      rideId: data.rideId.present ? data.rideId.value : this.rideId,
      kind: data.kind.present ? data.kind.value : this.kind,
      at: data.at.present ? data.at.value : this.at,
      lat: data.lat.present ? data.lat.value : this.lat,
      lng: data.lng.present ? data.lng.value : this.lng,
      accuracyM: data.accuracyM.present ? data.accuracyM.value : this.accuracyM,
      distanceM: data.distanceM.present ? data.distanceM.value : this.distanceM,
      place: data.place.present ? data.place.value : this.place,
      note: data.note.present ? data.note.value : this.note,
      witnessName: data.witnessName.present
          ? data.witnessName.value
          : this.witnessName,
      witnessContact: data.witnessContact.present
          ? data.witnessContact.value
          : this.witnessContact,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalLogEntry(')
          ..write('id: $id, ')
          ..write('rideId: $rideId, ')
          ..write('kind: $kind, ')
          ..write('at: $at, ')
          ..write('lat: $lat, ')
          ..write('lng: $lng, ')
          ..write('accuracyM: $accuracyM, ')
          ..write('distanceM: $distanceM, ')
          ..write('place: $place, ')
          ..write('note: $note, ')
          ..write('witnessName: $witnessName, ')
          ..write('witnessContact: $witnessContact')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    rideId,
    kind,
    at,
    lat,
    lng,
    accuracyM,
    distanceM,
    place,
    note,
    witnessName,
    witnessContact,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalLogEntry &&
          other.id == this.id &&
          other.rideId == this.rideId &&
          other.kind == this.kind &&
          other.at == this.at &&
          other.lat == this.lat &&
          other.lng == this.lng &&
          other.accuracyM == this.accuracyM &&
          other.distanceM == this.distanceM &&
          other.place == this.place &&
          other.note == this.note &&
          other.witnessName == this.witnessName &&
          other.witnessContact == this.witnessContact);
}

class LocalLogEntriesCompanion extends UpdateCompanion<LocalLogEntry> {
  final Value<String> id;
  final Value<String> rideId;
  final Value<LogKind> kind;
  final Value<DateTime> at;
  final Value<double?> lat;
  final Value<double?> lng;
  final Value<double?> accuracyM;
  final Value<double> distanceM;
  final Value<String> place;
  final Value<String> note;
  final Value<String> witnessName;
  final Value<String> witnessContact;
  final Value<int> rowid;
  const LocalLogEntriesCompanion({
    this.id = const Value.absent(),
    this.rideId = const Value.absent(),
    this.kind = const Value.absent(),
    this.at = const Value.absent(),
    this.lat = const Value.absent(),
    this.lng = const Value.absent(),
    this.accuracyM = const Value.absent(),
    this.distanceM = const Value.absent(),
    this.place = const Value.absent(),
    this.note = const Value.absent(),
    this.witnessName = const Value.absent(),
    this.witnessContact = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalLogEntriesCompanion.insert({
    required String id,
    required String rideId,
    required LogKind kind,
    required DateTime at,
    this.lat = const Value.absent(),
    this.lng = const Value.absent(),
    this.accuracyM = const Value.absent(),
    required double distanceM,
    this.place = const Value.absent(),
    this.note = const Value.absent(),
    this.witnessName = const Value.absent(),
    this.witnessContact = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       rideId = Value(rideId),
       kind = Value(kind),
       at = Value(at),
       distanceM = Value(distanceM);
  static Insertable<LocalLogEntry> custom({
    Expression<String>? id,
    Expression<String>? rideId,
    Expression<String>? kind,
    Expression<DateTime>? at,
    Expression<double>? lat,
    Expression<double>? lng,
    Expression<double>? accuracyM,
    Expression<double>? distanceM,
    Expression<String>? place,
    Expression<String>? note,
    Expression<String>? witnessName,
    Expression<String>? witnessContact,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (rideId != null) 'ride_id': rideId,
      if (kind != null) 'kind': kind,
      if (at != null) 'at': at,
      if (lat != null) 'lat': lat,
      if (lng != null) 'lng': lng,
      if (accuracyM != null) 'accuracy_m': accuracyM,
      if (distanceM != null) 'distance_m': distanceM,
      if (place != null) 'place': place,
      if (note != null) 'note': note,
      if (witnessName != null) 'witness_name': witnessName,
      if (witnessContact != null) 'witness_contact': witnessContact,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalLogEntriesCompanion copyWith({
    Value<String>? id,
    Value<String>? rideId,
    Value<LogKind>? kind,
    Value<DateTime>? at,
    Value<double?>? lat,
    Value<double?>? lng,
    Value<double?>? accuracyM,
    Value<double>? distanceM,
    Value<String>? place,
    Value<String>? note,
    Value<String>? witnessName,
    Value<String>? witnessContact,
    Value<int>? rowid,
  }) {
    return LocalLogEntriesCompanion(
      id: id ?? this.id,
      rideId: rideId ?? this.rideId,
      kind: kind ?? this.kind,
      at: at ?? this.at,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      accuracyM: accuracyM ?? this.accuracyM,
      distanceM: distanceM ?? this.distanceM,
      place: place ?? this.place,
      note: note ?? this.note,
      witnessName: witnessName ?? this.witnessName,
      witnessContact: witnessContact ?? this.witnessContact,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (rideId.present) {
      map['ride_id'] = Variable<String>(rideId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(
        $LocalLogEntriesTable.$converterkind.toSql(kind.value),
      );
    }
    if (at.present) {
      map['at'] = Variable<DateTime>(at.value);
    }
    if (lat.present) {
      map['lat'] = Variable<double>(lat.value);
    }
    if (lng.present) {
      map['lng'] = Variable<double>(lng.value);
    }
    if (accuracyM.present) {
      map['accuracy_m'] = Variable<double>(accuracyM.value);
    }
    if (distanceM.present) {
      map['distance_m'] = Variable<double>(distanceM.value);
    }
    if (place.present) {
      map['place'] = Variable<String>(place.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (witnessName.present) {
      map['witness_name'] = Variable<String>(witnessName.value);
    }
    if (witnessContact.present) {
      map['witness_contact'] = Variable<String>(witnessContact.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalLogEntriesCompanion(')
          ..write('id: $id, ')
          ..write('rideId: $rideId, ')
          ..write('kind: $kind, ')
          ..write('at: $at, ')
          ..write('lat: $lat, ')
          ..write('lng: $lng, ')
          ..write('accuracyM: $accuracyM, ')
          ..write('distanceM: $distanceM, ')
          ..write('place: $place, ')
          ..write('note: $note, ')
          ..write('witnessName: $witnessName, ')
          ..write('witnessContact: $witnessContact, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalBikesTable extends LocalBikes
    with TableInfo<$LocalBikesTable, LocalBike> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalBikesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _brandMeta = const VerificationMeta('brand');
  @override
  late final GeneratedColumn<String> brand = GeneratedColumn<String>(
    'brand',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _modelMeta = const VerificationMeta('model');
  @override
  late final GeneratedColumn<String> model = GeneratedColumn<String>(
    'model',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _nicknameMeta = const VerificationMeta(
    'nickname',
  );
  @override
  late final GeneratedColumn<String> nickname = GeneratedColumn<String>(
    'nickname',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _photoMeta = const VerificationMeta('photo');
  @override
  late final GeneratedColumn<Uint8List> photo = GeneratedColumn<Uint8List>(
    'photo',
    aliasedName,
    true,
    type: DriftSqlType.blob,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _photoPathMeta = const VerificationMeta(
    'photoPath',
  );
  @override
  late final GeneratedColumn<String> photoPath = GeneratedColumn<String>(
    'photo_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isDefaultMeta = const VerificationMeta(
    'isDefault',
  );
  @override
  late final GeneratedColumn<bool> isDefault = GeneratedColumn<bool>(
    'is_default',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_default" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _serviceJsonMeta = const VerificationMeta(
    'serviceJson',
  );
  @override
  late final GeneratedColumn<String> serviceJson = GeneratedColumn<String>(
    'service_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _dirtyMeta = const VerificationMeta('dirty');
  @override
  late final GeneratedColumn<bool> dirty = GeneratedColumn<bool>(
    'dirty',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("dirty" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _photoDirtyMeta = const VerificationMeta(
    'photoDirty',
  );
  @override
  late final GeneratedColumn<bool> photoDirty = GeneratedColumn<bool>(
    'photo_dirty',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("photo_dirty" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    userId,
    type,
    brand,
    model,
    nickname,
    photo,
    photoPath,
    isDefault,
    serviceJson,
    deleted,
    dirty,
    photoDirty,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_bikes';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalBike> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('brand')) {
      context.handle(
        _brandMeta,
        brand.isAcceptableOrUnknown(data['brand']!, _brandMeta),
      );
    }
    if (data.containsKey('model')) {
      context.handle(
        _modelMeta,
        model.isAcceptableOrUnknown(data['model']!, _modelMeta),
      );
    }
    if (data.containsKey('nickname')) {
      context.handle(
        _nicknameMeta,
        nickname.isAcceptableOrUnknown(data['nickname']!, _nicknameMeta),
      );
    }
    if (data.containsKey('photo')) {
      context.handle(
        _photoMeta,
        photo.isAcceptableOrUnknown(data['photo']!, _photoMeta),
      );
    }
    if (data.containsKey('photo_path')) {
      context.handle(
        _photoPathMeta,
        photoPath.isAcceptableOrUnknown(data['photo_path']!, _photoPathMeta),
      );
    }
    if (data.containsKey('is_default')) {
      context.handle(
        _isDefaultMeta,
        isDefault.isAcceptableOrUnknown(data['is_default']!, _isDefaultMeta),
      );
    }
    if (data.containsKey('service_json')) {
      context.handle(
        _serviceJsonMeta,
        serviceJson.isAcceptableOrUnknown(
          data['service_json']!,
          _serviceJsonMeta,
        ),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('dirty')) {
      context.handle(
        _dirtyMeta,
        dirty.isAcceptableOrUnknown(data['dirty']!, _dirtyMeta),
      );
    }
    if (data.containsKey('photo_dirty')) {
      context.handle(
        _photoDirtyMeta,
        photoDirty.isAcceptableOrUnknown(data['photo_dirty']!, _photoDirtyMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalBike map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalBike(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      brand: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}brand'],
      )!,
      model: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}model'],
      )!,
      nickname: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nickname'],
      )!,
      photo: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}photo'],
      ),
      photoPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}photo_path'],
      ),
      isDefault: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_default'],
      )!,
      serviceJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}service_json'],
      ),
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      dirty: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}dirty'],
      )!,
      photoDirty: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}photo_dirty'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LocalBikesTable createAlias(String alias) {
    return $LocalBikesTable(attachedDatabase, alias);
  }
}

class LocalBike extends DataClass implements Insertable<LocalBike> {
  final String id;
  final String userId;

  /// `BikeType.name`: road, gravel, mtb, hybrid, tt, ebike, fixie,
  /// folding, kids, other.
  final String type;
  final String brand;
  final String model;
  final String nickname;

  /// The rider's own photo, small JPEG. Null: the built-in drawing.
  final Uint8List? photo;

  /// Where the photo is in Storage (`bike-photos/{user}/{bike}.jpg`); null
  /// while not uploaded.
  final String? photoPath;
  final bool isDefault;

  /// Service reminders the rider changed, as JSON (`ServicePlan`); null: the
  /// usual ones.
  final String? serviceJson;

  /// Removed by the rider; kept until the server knows, then deleted.
  final bool deleted;

  /// Changed here and not yet on the server.
  final bool dirty;
  final bool photoDirty;
  final DateTime createdAt;
  final DateTime updatedAt;
  const LocalBike({
    required this.id,
    required this.userId,
    required this.type,
    required this.brand,
    required this.model,
    required this.nickname,
    this.photo,
    this.photoPath,
    required this.isDefault,
    this.serviceJson,
    required this.deleted,
    required this.dirty,
    required this.photoDirty,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['user_id'] = Variable<String>(userId);
    map['type'] = Variable<String>(type);
    map['brand'] = Variable<String>(brand);
    map['model'] = Variable<String>(model);
    map['nickname'] = Variable<String>(nickname);
    if (!nullToAbsent || photo != null) {
      map['photo'] = Variable<Uint8List>(photo);
    }
    if (!nullToAbsent || photoPath != null) {
      map['photo_path'] = Variable<String>(photoPath);
    }
    map['is_default'] = Variable<bool>(isDefault);
    if (!nullToAbsent || serviceJson != null) {
      map['service_json'] = Variable<String>(serviceJson);
    }
    map['deleted'] = Variable<bool>(deleted);
    map['dirty'] = Variable<bool>(dirty);
    map['photo_dirty'] = Variable<bool>(photoDirty);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  LocalBikesCompanion toCompanion(bool nullToAbsent) {
    return LocalBikesCompanion(
      id: Value(id),
      userId: Value(userId),
      type: Value(type),
      brand: Value(brand),
      model: Value(model),
      nickname: Value(nickname),
      photo: photo == null && nullToAbsent
          ? const Value.absent()
          : Value(photo),
      photoPath: photoPath == null && nullToAbsent
          ? const Value.absent()
          : Value(photoPath),
      isDefault: Value(isDefault),
      serviceJson: serviceJson == null && nullToAbsent
          ? const Value.absent()
          : Value(serviceJson),
      deleted: Value(deleted),
      dirty: Value(dirty),
      photoDirty: Value(photoDirty),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory LocalBike.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalBike(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['userId']),
      type: serializer.fromJson<String>(json['type']),
      brand: serializer.fromJson<String>(json['brand']),
      model: serializer.fromJson<String>(json['model']),
      nickname: serializer.fromJson<String>(json['nickname']),
      photo: serializer.fromJson<Uint8List?>(json['photo']),
      photoPath: serializer.fromJson<String?>(json['photoPath']),
      isDefault: serializer.fromJson<bool>(json['isDefault']),
      serviceJson: serializer.fromJson<String?>(json['serviceJson']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      dirty: serializer.fromJson<bool>(json['dirty']),
      photoDirty: serializer.fromJson<bool>(json['photoDirty']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'userId': serializer.toJson<String>(userId),
      'type': serializer.toJson<String>(type),
      'brand': serializer.toJson<String>(brand),
      'model': serializer.toJson<String>(model),
      'nickname': serializer.toJson<String>(nickname),
      'photo': serializer.toJson<Uint8List?>(photo),
      'photoPath': serializer.toJson<String?>(photoPath),
      'isDefault': serializer.toJson<bool>(isDefault),
      'serviceJson': serializer.toJson<String?>(serviceJson),
      'deleted': serializer.toJson<bool>(deleted),
      'dirty': serializer.toJson<bool>(dirty),
      'photoDirty': serializer.toJson<bool>(photoDirty),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  LocalBike copyWith({
    String? id,
    String? userId,
    String? type,
    String? brand,
    String? model,
    String? nickname,
    Value<Uint8List?> photo = const Value.absent(),
    Value<String?> photoPath = const Value.absent(),
    bool? isDefault,
    Value<String?> serviceJson = const Value.absent(),
    bool? deleted,
    bool? dirty,
    bool? photoDirty,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => LocalBike(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    type: type ?? this.type,
    brand: brand ?? this.brand,
    model: model ?? this.model,
    nickname: nickname ?? this.nickname,
    photo: photo.present ? photo.value : this.photo,
    photoPath: photoPath.present ? photoPath.value : this.photoPath,
    isDefault: isDefault ?? this.isDefault,
    serviceJson: serviceJson.present ? serviceJson.value : this.serviceJson,
    deleted: deleted ?? this.deleted,
    dirty: dirty ?? this.dirty,
    photoDirty: photoDirty ?? this.photoDirty,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  LocalBike copyWithCompanion(LocalBikesCompanion data) {
    return LocalBike(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      type: data.type.present ? data.type.value : this.type,
      brand: data.brand.present ? data.brand.value : this.brand,
      model: data.model.present ? data.model.value : this.model,
      nickname: data.nickname.present ? data.nickname.value : this.nickname,
      photo: data.photo.present ? data.photo.value : this.photo,
      photoPath: data.photoPath.present ? data.photoPath.value : this.photoPath,
      isDefault: data.isDefault.present ? data.isDefault.value : this.isDefault,
      serviceJson: data.serviceJson.present
          ? data.serviceJson.value
          : this.serviceJson,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      dirty: data.dirty.present ? data.dirty.value : this.dirty,
      photoDirty: data.photoDirty.present
          ? data.photoDirty.value
          : this.photoDirty,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalBike(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('type: $type, ')
          ..write('brand: $brand, ')
          ..write('model: $model, ')
          ..write('nickname: $nickname, ')
          ..write('photo: $photo, ')
          ..write('photoPath: $photoPath, ')
          ..write('isDefault: $isDefault, ')
          ..write('serviceJson: $serviceJson, ')
          ..write('deleted: $deleted, ')
          ..write('dirty: $dirty, ')
          ..write('photoDirty: $photoDirty, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    userId,
    type,
    brand,
    model,
    nickname,
    $driftBlobEquality.hash(photo),
    photoPath,
    isDefault,
    serviceJson,
    deleted,
    dirty,
    photoDirty,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalBike &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.type == this.type &&
          other.brand == this.brand &&
          other.model == this.model &&
          other.nickname == this.nickname &&
          $driftBlobEquality.equals(other.photo, this.photo) &&
          other.photoPath == this.photoPath &&
          other.isDefault == this.isDefault &&
          other.serviceJson == this.serviceJson &&
          other.deleted == this.deleted &&
          other.dirty == this.dirty &&
          other.photoDirty == this.photoDirty &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class LocalBikesCompanion extends UpdateCompanion<LocalBike> {
  final Value<String> id;
  final Value<String> userId;
  final Value<String> type;
  final Value<String> brand;
  final Value<String> model;
  final Value<String> nickname;
  final Value<Uint8List?> photo;
  final Value<String?> photoPath;
  final Value<bool> isDefault;
  final Value<String?> serviceJson;
  final Value<bool> deleted;
  final Value<bool> dirty;
  final Value<bool> photoDirty;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const LocalBikesCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.type = const Value.absent(),
    this.brand = const Value.absent(),
    this.model = const Value.absent(),
    this.nickname = const Value.absent(),
    this.photo = const Value.absent(),
    this.photoPath = const Value.absent(),
    this.isDefault = const Value.absent(),
    this.serviceJson = const Value.absent(),
    this.deleted = const Value.absent(),
    this.dirty = const Value.absent(),
    this.photoDirty = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalBikesCompanion.insert({
    required String id,
    required String userId,
    required String type,
    this.brand = const Value.absent(),
    this.model = const Value.absent(),
    this.nickname = const Value.absent(),
    this.photo = const Value.absent(),
    this.photoPath = const Value.absent(),
    this.isDefault = const Value.absent(),
    this.serviceJson = const Value.absent(),
    this.deleted = const Value.absent(),
    this.dirty = const Value.absent(),
    this.photoDirty = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       userId = Value(userId),
       type = Value(type),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<LocalBike> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? type,
    Expression<String>? brand,
    Expression<String>? model,
    Expression<String>? nickname,
    Expression<Uint8List>? photo,
    Expression<String>? photoPath,
    Expression<bool>? isDefault,
    Expression<String>? serviceJson,
    Expression<bool>? deleted,
    Expression<bool>? dirty,
    Expression<bool>? photoDirty,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (type != null) 'type': type,
      if (brand != null) 'brand': brand,
      if (model != null) 'model': model,
      if (nickname != null) 'nickname': nickname,
      if (photo != null) 'photo': photo,
      if (photoPath != null) 'photo_path': photoPath,
      if (isDefault != null) 'is_default': isDefault,
      if (serviceJson != null) 'service_json': serviceJson,
      if (deleted != null) 'deleted': deleted,
      if (dirty != null) 'dirty': dirty,
      if (photoDirty != null) 'photo_dirty': photoDirty,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalBikesCompanion copyWith({
    Value<String>? id,
    Value<String>? userId,
    Value<String>? type,
    Value<String>? brand,
    Value<String>? model,
    Value<String>? nickname,
    Value<Uint8List?>? photo,
    Value<String?>? photoPath,
    Value<bool>? isDefault,
    Value<String?>? serviceJson,
    Value<bool>? deleted,
    Value<bool>? dirty,
    Value<bool>? photoDirty,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return LocalBikesCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      type: type ?? this.type,
      brand: brand ?? this.brand,
      model: model ?? this.model,
      nickname: nickname ?? this.nickname,
      photo: photo ?? this.photo,
      photoPath: photoPath ?? this.photoPath,
      isDefault: isDefault ?? this.isDefault,
      serviceJson: serviceJson ?? this.serviceJson,
      deleted: deleted ?? this.deleted,
      dirty: dirty ?? this.dirty,
      photoDirty: photoDirty ?? this.photoDirty,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (brand.present) {
      map['brand'] = Variable<String>(brand.value);
    }
    if (model.present) {
      map['model'] = Variable<String>(model.value);
    }
    if (nickname.present) {
      map['nickname'] = Variable<String>(nickname.value);
    }
    if (photo.present) {
      map['photo'] = Variable<Uint8List>(photo.value);
    }
    if (photoPath.present) {
      map['photo_path'] = Variable<String>(photoPath.value);
    }
    if (isDefault.present) {
      map['is_default'] = Variable<bool>(isDefault.value);
    }
    if (serviceJson.present) {
      map['service_json'] = Variable<String>(serviceJson.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (dirty.present) {
      map['dirty'] = Variable<bool>(dirty.value);
    }
    if (photoDirty.present) {
      map['photo_dirty'] = Variable<bool>(photoDirty.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalBikesCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('type: $type, ')
          ..write('brand: $brand, ')
          ..write('model: $model, ')
          ..write('nickname: $nickname, ')
          ..write('photo: $photo, ')
          ..write('photoPath: $photoPath, ')
          ..write('isDefault: $isDefault, ')
          ..write('serviceJson: $serviceJson, ')
          ..write('deleted: $deleted, ')
          ..write('dirty: $dirty, ')
          ..write('photoDirty: $photoDirty, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalRoadNotesTable extends LocalRoadNotes
    with TableInfo<$LocalRoadNotesTable, LocalRoadNote> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalRoadNotesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<RoadNoteKind, String> kind =
      GeneratedColumn<String>(
        'kind',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<RoadNoteKind>($LocalRoadNotesTable.$converterkind);
  static const VerificationMeta _latMeta = const VerificationMeta('lat');
  @override
  late final GeneratedColumn<double> lat = GeneratedColumn<double>(
    'lat',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lngMeta = const VerificationMeta('lng');
  @override
  late final GeneratedColumn<double> lng = GeneratedColumn<double>(
    'lng',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _notedAtMeta = const VerificationMeta(
    'notedAt',
  );
  @override
  late final GeneratedColumn<DateTime> notedAt = GeneratedColumn<DateTime>(
    'noted_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _expiresAtMeta = const VerificationMeta(
    'expiresAt',
  );
  @override
  late final GeneratedColumn<DateTime> expiresAt = GeneratedColumn<DateTime>(
    'expires_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _mineMeta = const VerificationMeta('mine');
  @override
  late final GeneratedColumn<bool> mine = GeneratedColumn<bool>(
    'mine',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("mine" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  late final GeneratedColumnWithTypeConverter<RoadNoteChange?, String> change =
      GeneratedColumn<String>(
        'change',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      ).withConverter<RoadNoteChange?>($LocalRoadNotesTable.$converterchangen);
  @override
  List<GeneratedColumn> get $columns => [
    id,
    userId,
    kind,
    lat,
    lng,
    notedAt,
    expiresAt,
    mine,
    change,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_road_notes';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalRoadNote> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('lat')) {
      context.handle(
        _latMeta,
        lat.isAcceptableOrUnknown(data['lat']!, _latMeta),
      );
    } else if (isInserting) {
      context.missing(_latMeta);
    }
    if (data.containsKey('lng')) {
      context.handle(
        _lngMeta,
        lng.isAcceptableOrUnknown(data['lng']!, _lngMeta),
      );
    } else if (isInserting) {
      context.missing(_lngMeta);
    }
    if (data.containsKey('noted_at')) {
      context.handle(
        _notedAtMeta,
        notedAt.isAcceptableOrUnknown(data['noted_at']!, _notedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_notedAtMeta);
    }
    if (data.containsKey('expires_at')) {
      context.handle(
        _expiresAtMeta,
        expiresAt.isAcceptableOrUnknown(data['expires_at']!, _expiresAtMeta),
      );
    } else if (isInserting) {
      context.missing(_expiresAtMeta);
    }
    if (data.containsKey('mine')) {
      context.handle(
        _mineMeta,
        mine.isAcceptableOrUnknown(data['mine']!, _mineMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id, userId};
  @override
  LocalRoadNote map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalRoadNote(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      kind: $LocalRoadNotesTable.$converterkind.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}kind'],
        )!,
      ),
      lat: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}lat'],
      )!,
      lng: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}lng'],
      )!,
      notedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}noted_at'],
      )!,
      expiresAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}expires_at'],
      )!,
      mine: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}mine'],
      )!,
      change: $LocalRoadNotesTable.$converterchangen.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}change'],
        ),
      ),
    );
  }

  @override
  $LocalRoadNotesTable createAlias(String alias) {
    return $LocalRoadNotesTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<RoadNoteKind, String, String> $converterkind =
      const EnumNameConverter<RoadNoteKind>(RoadNoteKind.values);
  static JsonTypeConverter2<RoadNoteChange, String, String> $converterchange =
      const EnumNameConverter<RoadNoteChange>(RoadNoteChange.values);
  static JsonTypeConverter2<RoadNoteChange?, String?, String?>
  $converterchangen = JsonTypeConverter2.asNullable($converterchange);
}

class LocalRoadNote extends DataClass implements Insertable<LocalRoadNote> {
  final String id;

  /// Whose copy this is, not who wrote it: the server never says that.
  final String userId;
  final RoadNoteKind kind;
  final double lat;
  final double lng;
  final DateTime notedAt;
  final DateTime expiresAt;
  final bool mine;

  /// What the server hasn't been told yet; null when it knows everything.
  final RoadNoteChange? change;
  const LocalRoadNote({
    required this.id,
    required this.userId,
    required this.kind,
    required this.lat,
    required this.lng,
    required this.notedAt,
    required this.expiresAt,
    required this.mine,
    this.change,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['user_id'] = Variable<String>(userId);
    {
      map['kind'] = Variable<String>(
        $LocalRoadNotesTable.$converterkind.toSql(kind),
      );
    }
    map['lat'] = Variable<double>(lat);
    map['lng'] = Variable<double>(lng);
    map['noted_at'] = Variable<DateTime>(notedAt);
    map['expires_at'] = Variable<DateTime>(expiresAt);
    map['mine'] = Variable<bool>(mine);
    if (!nullToAbsent || change != null) {
      map['change'] = Variable<String>(
        $LocalRoadNotesTable.$converterchangen.toSql(change),
      );
    }
    return map;
  }

  LocalRoadNotesCompanion toCompanion(bool nullToAbsent) {
    return LocalRoadNotesCompanion(
      id: Value(id),
      userId: Value(userId),
      kind: Value(kind),
      lat: Value(lat),
      lng: Value(lng),
      notedAt: Value(notedAt),
      expiresAt: Value(expiresAt),
      mine: Value(mine),
      change: change == null && nullToAbsent
          ? const Value.absent()
          : Value(change),
    );
  }

  factory LocalRoadNote.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalRoadNote(
      id: serializer.fromJson<String>(json['id']),
      userId: serializer.fromJson<String>(json['userId']),
      kind: $LocalRoadNotesTable.$converterkind.fromJson(
        serializer.fromJson<String>(json['kind']),
      ),
      lat: serializer.fromJson<double>(json['lat']),
      lng: serializer.fromJson<double>(json['lng']),
      notedAt: serializer.fromJson<DateTime>(json['notedAt']),
      expiresAt: serializer.fromJson<DateTime>(json['expiresAt']),
      mine: serializer.fromJson<bool>(json['mine']),
      change: $LocalRoadNotesTable.$converterchangen.fromJson(
        serializer.fromJson<String?>(json['change']),
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'userId': serializer.toJson<String>(userId),
      'kind': serializer.toJson<String>(
        $LocalRoadNotesTable.$converterkind.toJson(kind),
      ),
      'lat': serializer.toJson<double>(lat),
      'lng': serializer.toJson<double>(lng),
      'notedAt': serializer.toJson<DateTime>(notedAt),
      'expiresAt': serializer.toJson<DateTime>(expiresAt),
      'mine': serializer.toJson<bool>(mine),
      'change': serializer.toJson<String?>(
        $LocalRoadNotesTable.$converterchangen.toJson(change),
      ),
    };
  }

  LocalRoadNote copyWith({
    String? id,
    String? userId,
    RoadNoteKind? kind,
    double? lat,
    double? lng,
    DateTime? notedAt,
    DateTime? expiresAt,
    bool? mine,
    Value<RoadNoteChange?> change = const Value.absent(),
  }) => LocalRoadNote(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    kind: kind ?? this.kind,
    lat: lat ?? this.lat,
    lng: lng ?? this.lng,
    notedAt: notedAt ?? this.notedAt,
    expiresAt: expiresAt ?? this.expiresAt,
    mine: mine ?? this.mine,
    change: change.present ? change.value : this.change,
  );
  LocalRoadNote copyWithCompanion(LocalRoadNotesCompanion data) {
    return LocalRoadNote(
      id: data.id.present ? data.id.value : this.id,
      userId: data.userId.present ? data.userId.value : this.userId,
      kind: data.kind.present ? data.kind.value : this.kind,
      lat: data.lat.present ? data.lat.value : this.lat,
      lng: data.lng.present ? data.lng.value : this.lng,
      notedAt: data.notedAt.present ? data.notedAt.value : this.notedAt,
      expiresAt: data.expiresAt.present ? data.expiresAt.value : this.expiresAt,
      mine: data.mine.present ? data.mine.value : this.mine,
      change: data.change.present ? data.change.value : this.change,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalRoadNote(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('kind: $kind, ')
          ..write('lat: $lat, ')
          ..write('lng: $lng, ')
          ..write('notedAt: $notedAt, ')
          ..write('expiresAt: $expiresAt, ')
          ..write('mine: $mine, ')
          ..write('change: $change')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, userId, kind, lat, lng, notedAt, expiresAt, mine, change);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalRoadNote &&
          other.id == this.id &&
          other.userId == this.userId &&
          other.kind == this.kind &&
          other.lat == this.lat &&
          other.lng == this.lng &&
          other.notedAt == this.notedAt &&
          other.expiresAt == this.expiresAt &&
          other.mine == this.mine &&
          other.change == this.change);
}

class LocalRoadNotesCompanion extends UpdateCompanion<LocalRoadNote> {
  final Value<String> id;
  final Value<String> userId;
  final Value<RoadNoteKind> kind;
  final Value<double> lat;
  final Value<double> lng;
  final Value<DateTime> notedAt;
  final Value<DateTime> expiresAt;
  final Value<bool> mine;
  final Value<RoadNoteChange?> change;
  final Value<int> rowid;
  const LocalRoadNotesCompanion({
    this.id = const Value.absent(),
    this.userId = const Value.absent(),
    this.kind = const Value.absent(),
    this.lat = const Value.absent(),
    this.lng = const Value.absent(),
    this.notedAt = const Value.absent(),
    this.expiresAt = const Value.absent(),
    this.mine = const Value.absent(),
    this.change = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalRoadNotesCompanion.insert({
    required String id,
    required String userId,
    required RoadNoteKind kind,
    required double lat,
    required double lng,
    required DateTime notedAt,
    required DateTime expiresAt,
    this.mine = const Value.absent(),
    this.change = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       userId = Value(userId),
       kind = Value(kind),
       lat = Value(lat),
       lng = Value(lng),
       notedAt = Value(notedAt),
       expiresAt = Value(expiresAt);
  static Insertable<LocalRoadNote> custom({
    Expression<String>? id,
    Expression<String>? userId,
    Expression<String>? kind,
    Expression<double>? lat,
    Expression<double>? lng,
    Expression<DateTime>? notedAt,
    Expression<DateTime>? expiresAt,
    Expression<bool>? mine,
    Expression<String>? change,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (userId != null) 'user_id': userId,
      if (kind != null) 'kind': kind,
      if (lat != null) 'lat': lat,
      if (lng != null) 'lng': lng,
      if (notedAt != null) 'noted_at': notedAt,
      if (expiresAt != null) 'expires_at': expiresAt,
      if (mine != null) 'mine': mine,
      if (change != null) 'change': change,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalRoadNotesCompanion copyWith({
    Value<String>? id,
    Value<String>? userId,
    Value<RoadNoteKind>? kind,
    Value<double>? lat,
    Value<double>? lng,
    Value<DateTime>? notedAt,
    Value<DateTime>? expiresAt,
    Value<bool>? mine,
    Value<RoadNoteChange?>? change,
    Value<int>? rowid,
  }) {
    return LocalRoadNotesCompanion(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      kind: kind ?? this.kind,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      notedAt: notedAt ?? this.notedAt,
      expiresAt: expiresAt ?? this.expiresAt,
      mine: mine ?? this.mine,
      change: change ?? this.change,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(
        $LocalRoadNotesTable.$converterkind.toSql(kind.value),
      );
    }
    if (lat.present) {
      map['lat'] = Variable<double>(lat.value);
    }
    if (lng.present) {
      map['lng'] = Variable<double>(lng.value);
    }
    if (notedAt.present) {
      map['noted_at'] = Variable<DateTime>(notedAt.value);
    }
    if (expiresAt.present) {
      map['expires_at'] = Variable<DateTime>(expiresAt.value);
    }
    if (mine.present) {
      map['mine'] = Variable<bool>(mine.value);
    }
    if (change.present) {
      map['change'] = Variable<String>(
        $LocalRoadNotesTable.$converterchangen.toSql(change.value),
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalRoadNotesCompanion(')
          ..write('id: $id, ')
          ..write('userId: $userId, ')
          ..write('kind: $kind, ')
          ..write('lat: $lat, ')
          ..write('lng: $lng, ')
          ..write('notedAt: $notedAt, ')
          ..write('expiresAt: $expiresAt, ')
          ..write('mine: $mine, ')
          ..write('change: $change, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $LocalRidesTable localRides = $LocalRidesTable(this);
  late final $LocalPointsTable localPoints = $LocalPointsTable(this);
  late final $LocalSharesTable localShares = $LocalSharesTable(this);
  late final $OutboxTable outbox = $OutboxTable(this);
  late final $LocalLogEntriesTable localLogEntries = $LocalLogEntriesTable(
    this,
  );
  late final $LocalBikesTable localBikes = $LocalBikesTable(this);
  late final $LocalRoadNotesTable localRoadNotes = $LocalRoadNotesTable(this);
  late final Index localPointsUploadIdx = Index(
    'local_points_upload_idx',
    'CREATE INDEX local_points_upload_idx ON local_points (upload_state, recorded_at)',
  );
  late final Index localPointsRideIdx = Index(
    'local_points_ride_idx',
    'CREATE INDEX local_points_ride_idx ON local_points (ride_id, recorded_at)',
  );
  late final Index localLogRideIdx = Index(
    'local_log_ride_idx',
    'CREATE INDEX local_log_ride_idx ON local_log_entries (ride_id, at)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    localRides,
    localPoints,
    localShares,
    outbox,
    localLogEntries,
    localBikes,
    localRoadNotes,
    localPointsUploadIdx,
    localPointsRideIdx,
    localLogRideIdx,
  ];
}

typedef $$LocalRidesTableCreateCompanionBuilder = LocalRidesCompanion Function({
  required String id,
  Value<String?> userId,
  required RideStatus status,
  required DateTime startedAt,
  Value<DateTime?> endedAt,
  Value<String?> summaryJson,
  Value<String> pausesJson,
  Value<String?> attempt,
  Value<String?> title,
  Value<String?> bikeId,
  Value<bool> reachedSafely,
  Value<bool> discoveryEnabled,
  Value<SyncState> syncState,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$LocalRidesTableUpdateCompanionBuilder = LocalRidesCompanion Function({
  Value<String> id,
  Value<String?> userId,
  Value<RideStatus> status,
  Value<DateTime> startedAt,
  Value<DateTime?> endedAt,
  Value<String?> summaryJson,
  Value<String> pausesJson,
  Value<String?> attempt,
  Value<String?> title,
  Value<String?> bikeId,
  Value<bool> reachedSafely,
  Value<bool> discoveryEnabled,
  Value<SyncState> syncState,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

final class $$LocalRidesTableReferences
    extends BaseReferences<_$AppDatabase, $LocalRidesTable, LocalRide> {
  $$LocalRidesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$LocalPointsTable, List<LocalPoint>>
  _localPointsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.localPoints,
    aliasName: 'local_rides__id__local_points__ride_id',
  );

  $$LocalPointsTableProcessedTableManager get localPointsRefs {
    final manager = $$LocalPointsTableTableManager(
      $_db,
      $_db.localPoints,
    ).filter((f) => f.rideId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_localPointsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$LocalLogEntriesTable, List<LocalLogEntry>>
  _localLogEntriesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.localLogEntries,
    aliasName: 'local_rides__id__local_log_entries__ride_id',
  );

  $$LocalLogEntriesTableProcessedTableManager get localLogEntriesRefs {
    final manager = $$LocalLogEntriesTableTableManager(
      $_db,
      $_db.localLogEntries,
    ).filter((f) => f.rideId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _localLogEntriesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$LocalRidesTableFilterComposer
    extends Composer<_$AppDatabase, $LocalRidesTable> {
  $$LocalRidesTableFilterComposer({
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

  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<RideStatus, RideStatus, String> get status =>
      $composableBuilder(
        column: $table.status,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get endedAt => $composableBuilder(
    column: $table.endedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get summaryJson => $composableBuilder(
    column: $table.summaryJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pausesJson => $composableBuilder(
    column: $table.pausesJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get attempt => $composableBuilder(
    column: $table.attempt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bikeId => $composableBuilder(
    column: $table.bikeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get reachedSafely => $composableBuilder(
    column: $table.reachedSafely,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get discoveryEnabled => $composableBuilder(
    column: $table.discoveryEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<SyncState, SyncState, String> get syncState =>
      $composableBuilder(
        column: $table.syncState,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> localPointsRefs(
    Expression<bool> Function($$LocalPointsTableFilterComposer f) f,
  ) {
    final $$LocalPointsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.localPoints,
      getReferencedColumn: (t) => t.rideId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalPointsTableFilterComposer(
            $db: $db,
            $table: $db.localPoints,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> localLogEntriesRefs(
    Expression<bool> Function($$LocalLogEntriesTableFilterComposer f) f,
  ) {
    final $$LocalLogEntriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.localLogEntries,
      getReferencedColumn: (t) => t.rideId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalLogEntriesTableFilterComposer(
            $db: $db,
            $table: $db.localLogEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$LocalRidesTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalRidesTable> {
  $$LocalRidesTableOrderingComposer({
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

  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get endedAt => $composableBuilder(
    column: $table.endedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get summaryJson => $composableBuilder(
    column: $table.summaryJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pausesJson => $composableBuilder(
    column: $table.pausesJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get attempt => $composableBuilder(
    column: $table.attempt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bikeId => $composableBuilder(
    column: $table.bikeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get reachedSafely => $composableBuilder(
    column: $table.reachedSafely,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get discoveryEnabled => $composableBuilder(
    column: $table.discoveryEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get syncState => $composableBuilder(
    column: $table.syncState,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalRidesTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalRidesTable> {
  $$LocalRidesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumnWithTypeConverter<RideStatus, String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get endedAt =>
      $composableBuilder(column: $table.endedAt, builder: (column) => column);

  GeneratedColumn<String> get summaryJson => $composableBuilder(
    column: $table.summaryJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get pausesJson => $composableBuilder(
    column: $table.pausesJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get attempt =>
      $composableBuilder(column: $table.attempt, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get bikeId =>
      $composableBuilder(column: $table.bikeId, builder: (column) => column);

  GeneratedColumn<bool> get reachedSafely => $composableBuilder(
    column: $table.reachedSafely,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get discoveryEnabled => $composableBuilder(
    column: $table.discoveryEnabled,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<SyncState, String> get syncState =>
      $composableBuilder(column: $table.syncState, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  Expression<T> localPointsRefs<T extends Object>(
    Expression<T> Function($$LocalPointsTableAnnotationComposer a) f,
  ) {
    final $$LocalPointsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.localPoints,
      getReferencedColumn: (t) => t.rideId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalPointsTableAnnotationComposer(
            $db: $db,
            $table: $db.localPoints,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> localLogEntriesRefs<T extends Object>(
    Expression<T> Function($$LocalLogEntriesTableAnnotationComposer a) f,
  ) {
    final $$LocalLogEntriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.localLogEntries,
      getReferencedColumn: (t) => t.rideId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalLogEntriesTableAnnotationComposer(
            $db: $db,
            $table: $db.localLogEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$LocalRidesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalRidesTable,
          LocalRide,
          $$LocalRidesTableFilterComposer,
          $$LocalRidesTableOrderingComposer,
          $$LocalRidesTableAnnotationComposer,
          $$LocalRidesTableCreateCompanionBuilder,
          $$LocalRidesTableUpdateCompanionBuilder,
          (LocalRide, $$LocalRidesTableReferences),
          LocalRide,
          PrefetchHooks Function({
            bool localPointsRefs,
            bool localLogEntriesRefs,
          })
        > {
  $$LocalRidesTableTableManager(_$AppDatabase db, $LocalRidesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalRidesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalRidesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalRidesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> userId = const Value.absent(),
                Value<RideStatus> status = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<DateTime?> endedAt = const Value.absent(),
                Value<String?> summaryJson = const Value.absent(),
                Value<String> pausesJson = const Value.absent(),
                Value<String?> attempt = const Value.absent(),
                Value<String?> title = const Value.absent(),
                Value<String?> bikeId = const Value.absent(),
                Value<bool> reachedSafely = const Value.absent(),
                Value<bool> discoveryEnabled = const Value.absent(),
                Value<SyncState> syncState = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalRidesCompanion(
                id: id,
                userId: userId,
                status: status,
                startedAt: startedAt,
                endedAt: endedAt,
                summaryJson: summaryJson,
                pausesJson: pausesJson,
                attempt: attempt,
                title: title,
                bikeId: bikeId,
                reachedSafely: reachedSafely,
                discoveryEnabled: discoveryEnabled,
                syncState: syncState,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> userId = const Value.absent(),
                required RideStatus status,
                required DateTime startedAt,
                Value<DateTime?> endedAt = const Value.absent(),
                Value<String?> summaryJson = const Value.absent(),
                Value<String> pausesJson = const Value.absent(),
                Value<String?> attempt = const Value.absent(),
                Value<String?> title = const Value.absent(),
                Value<String?> bikeId = const Value.absent(),
                Value<bool> reachedSafely = const Value.absent(),
                Value<bool> discoveryEnabled = const Value.absent(),
                Value<SyncState> syncState = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalRidesCompanion.insert(
                id: id,
                userId: userId,
                status: status,
                startedAt: startedAt,
                endedAt: endedAt,
                summaryJson: summaryJson,
                pausesJson: pausesJson,
                attempt: attempt,
                title: title,
                bikeId: bikeId,
                reachedSafely: reachedSafely,
                discoveryEnabled: discoveryEnabled,
                syncState: syncState,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalRidesTable, LocalRide>(table),
                  $$LocalRidesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({localPointsRefs = false, localLogEntriesRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (localPointsRefs) db.localPoints,
                    if (localLogEntriesRefs) db.localLogEntries,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (localPointsRefs)
                        await $_getPrefetchedDataByColumns<
                          LocalRide,
                          $LocalRidesTable,
                          LocalPoint,
                          $LocalPointsTable
                        >(
                          currentTable: table,
                          referencedTable: $$LocalRidesTableReferences
                              ._localPointsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$LocalRidesTableReferences(
                                db,
                                table,
                                p0,
                              ).localPointsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'ride_id',
                          typedResults: items,
                        ),
                      if (localLogEntriesRefs)
                        await $_getPrefetchedDataByColumns<
                          LocalRide,
                          $LocalRidesTable,
                          LocalLogEntry,
                          $LocalLogEntriesTable
                        >(
                          currentTable: table,
                          referencedTable: $$LocalRidesTableReferences
                              ._localLogEntriesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$LocalRidesTableReferences(
                                db,
                                table,
                                p0,
                              ).localLogEntriesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'ride_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$LocalRidesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalRidesTable,
      LocalRide,
      $$LocalRidesTableFilterComposer,
      $$LocalRidesTableOrderingComposer,
      $$LocalRidesTableAnnotationComposer,
      $$LocalRidesTableCreateCompanionBuilder,
      $$LocalRidesTableUpdateCompanionBuilder,
      (LocalRide, $$LocalRidesTableReferences),
      LocalRide,
      PrefetchHooks Function({bool localPointsRefs, bool localLogEntriesRefs})
    >;
typedef $$LocalPointsTableCreateCompanionBuilder =
    LocalPointsCompanion Function({
      required String id,
      required String rideId,
      required DateTime recordedAt,
      required double lat,
      required double lng,
      required double accuracyM,
      Value<double?> altitudeM,
      Value<double?> speedMps,
      Value<double?> headingDeg,
      required String source,
      Value<UploadState> uploadState,
      Value<int> attemptCount,
      Value<DateTime?> inflightSince,
      Value<int> rowid,
    });
typedef $$LocalPointsTableUpdateCompanionBuilder =
    LocalPointsCompanion Function({
      Value<String> id,
      Value<String> rideId,
      Value<DateTime> recordedAt,
      Value<double> lat,
      Value<double> lng,
      Value<double> accuracyM,
      Value<double?> altitudeM,
      Value<double?> speedMps,
      Value<double?> headingDeg,
      Value<String> source,
      Value<UploadState> uploadState,
      Value<int> attemptCount,
      Value<DateTime?> inflightSince,
      Value<int> rowid,
    });

final class $$LocalPointsTableReferences
    extends BaseReferences<_$AppDatabase, $LocalPointsTable, LocalPoint> {
  $$LocalPointsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $LocalRidesTable _rideIdTable(_$AppDatabase db) =>
      db.localRides.createAlias('local_points__ride_id__local_rides__id');

  $$LocalRidesTableProcessedTableManager get rideId {
    final $_column = $_itemColumn<String>('ride_id')!;

    final manager = $$LocalRidesTableTableManager(
      $_db,
      $_db.localRides,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_rideIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$LocalPointsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalPointsTable> {
  $$LocalPointsTableFilterComposer({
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

  ColumnFilters<DateTime> get recordedAt => $composableBuilder(
    column: $table.recordedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get lat => $composableBuilder(
    column: $table.lat,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get lng => $composableBuilder(
    column: $table.lng,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get accuracyM => $composableBuilder(
    column: $table.accuracyM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get altitudeM => $composableBuilder(
    column: $table.altitudeM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get speedMps => $composableBuilder(
    column: $table.speedMps,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get headingDeg => $composableBuilder(
    column: $table.headingDeg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<UploadState, UploadState, String>
  get uploadState => $composableBuilder(
    column: $table.uploadState,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get inflightSince => $composableBuilder(
    column: $table.inflightSince,
    builder: (column) => ColumnFilters(column),
  );

  $$LocalRidesTableFilterComposer get rideId {
    final $$LocalRidesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.rideId,
      referencedTable: $db.localRides,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalRidesTableFilterComposer(
            $db: $db,
            $table: $db.localRides,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LocalPointsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalPointsTable> {
  $$LocalPointsTableOrderingComposer({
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

  ColumnOrderings<DateTime> get recordedAt => $composableBuilder(
    column: $table.recordedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get lat => $composableBuilder(
    column: $table.lat,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get lng => $composableBuilder(
    column: $table.lng,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get accuracyM => $composableBuilder(
    column: $table.accuracyM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get altitudeM => $composableBuilder(
    column: $table.altitudeM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get speedMps => $composableBuilder(
    column: $table.speedMps,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get headingDeg => $composableBuilder(
    column: $table.headingDeg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get uploadState => $composableBuilder(
    column: $table.uploadState,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get inflightSince => $composableBuilder(
    column: $table.inflightSince,
    builder: (column) => ColumnOrderings(column),
  );

  $$LocalRidesTableOrderingComposer get rideId {
    final $$LocalRidesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.rideId,
      referencedTable: $db.localRides,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalRidesTableOrderingComposer(
            $db: $db,
            $table: $db.localRides,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LocalPointsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalPointsTable> {
  $$LocalPointsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get recordedAt => $composableBuilder(
    column: $table.recordedAt,
    builder: (column) => column,
  );

  GeneratedColumn<double> get lat =>
      $composableBuilder(column: $table.lat, builder: (column) => column);

  GeneratedColumn<double> get lng =>
      $composableBuilder(column: $table.lng, builder: (column) => column);

  GeneratedColumn<double> get accuracyM =>
      $composableBuilder(column: $table.accuracyM, builder: (column) => column);

  GeneratedColumn<double> get altitudeM =>
      $composableBuilder(column: $table.altitudeM, builder: (column) => column);

  GeneratedColumn<double> get speedMps =>
      $composableBuilder(column: $table.speedMps, builder: (column) => column);

  GeneratedColumn<double> get headingDeg => $composableBuilder(
    column: $table.headingDeg,
    builder: (column) => column,
  );

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumnWithTypeConverter<UploadState, String> get uploadState =>
      $composableBuilder(
        column: $table.uploadState,
        builder: (column) => column,
      );

  GeneratedColumn<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get inflightSince => $composableBuilder(
    column: $table.inflightSince,
    builder: (column) => column,
  );

  $$LocalRidesTableAnnotationComposer get rideId {
    final $$LocalRidesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.rideId,
      referencedTable: $db.localRides,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalRidesTableAnnotationComposer(
            $db: $db,
            $table: $db.localRides,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LocalPointsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalPointsTable,
          LocalPoint,
          $$LocalPointsTableFilterComposer,
          $$LocalPointsTableOrderingComposer,
          $$LocalPointsTableAnnotationComposer,
          $$LocalPointsTableCreateCompanionBuilder,
          $$LocalPointsTableUpdateCompanionBuilder,
          (LocalPoint, $$LocalPointsTableReferences),
          LocalPoint,
          PrefetchHooks Function({bool rideId})
        > {
  $$LocalPointsTableTableManager(_$AppDatabase db, $LocalPointsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalPointsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalPointsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalPointsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> rideId = const Value.absent(),
                Value<DateTime> recordedAt = const Value.absent(),
                Value<double> lat = const Value.absent(),
                Value<double> lng = const Value.absent(),
                Value<double> accuracyM = const Value.absent(),
                Value<double?> altitudeM = const Value.absent(),
                Value<double?> speedMps = const Value.absent(),
                Value<double?> headingDeg = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<UploadState> uploadState = const Value.absent(),
                Value<int> attemptCount = const Value.absent(),
                Value<DateTime?> inflightSince = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalPointsCompanion(
                id: id,
                rideId: rideId,
                recordedAt: recordedAt,
                lat: lat,
                lng: lng,
                accuracyM: accuracyM,
                altitudeM: altitudeM,
                speedMps: speedMps,
                headingDeg: headingDeg,
                source: source,
                uploadState: uploadState,
                attemptCount: attemptCount,
                inflightSince: inflightSince,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String rideId,
                required DateTime recordedAt,
                required double lat,
                required double lng,
                required double accuracyM,
                Value<double?> altitudeM = const Value.absent(),
                Value<double?> speedMps = const Value.absent(),
                Value<double?> headingDeg = const Value.absent(),
                required String source,
                Value<UploadState> uploadState = const Value.absent(),
                Value<int> attemptCount = const Value.absent(),
                Value<DateTime?> inflightSince = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalPointsCompanion.insert(
                id: id,
                rideId: rideId,
                recordedAt: recordedAt,
                lat: lat,
                lng: lng,
                accuracyM: accuracyM,
                altitudeM: altitudeM,
                speedMps: speedMps,
                headingDeg: headingDeg,
                source: source,
                uploadState: uploadState,
                attemptCount: attemptCount,
                inflightSince: inflightSince,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalPointsTable, LocalPoint>(table),
                  $$LocalPointsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({rideId = false}) {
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
                    if (rideId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.rideId,
                        referencedTable: $$LocalPointsTableReferences
                            ._rideIdTable(db),
                        referencedColumn: $$LocalPointsTableReferences
                            ._rideIdTable(db)
                            .id,
                      ) as T;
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

typedef $$LocalPointsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalPointsTable,
      LocalPoint,
      $$LocalPointsTableFilterComposer,
      $$LocalPointsTableOrderingComposer,
      $$LocalPointsTableAnnotationComposer,
      $$LocalPointsTableCreateCompanionBuilder,
      $$LocalPointsTableUpdateCompanionBuilder,
      (LocalPoint, $$LocalPointsTableReferences),
      LocalPoint,
      PrefetchHooks Function({bool rideId})
    >;
typedef $$LocalSharesTableCreateCompanionBuilder =
    LocalSharesCompanion Function({
      required String id,
      required String userId,
      required String token,
      Value<String?> rideId,
      required ShareLength length,
      required bool showName,
      required bool showNumbers,
      required bool showRoute,
      Value<bool> showArrival,
      required DateTime createdAt,
      required DateTime expiresAt,
      Value<bool> synced,
      Value<bool> stopped,
      Value<int> rowid,
    });
typedef $$LocalSharesTableUpdateCompanionBuilder =
    LocalSharesCompanion Function({
      Value<String> id,
      Value<String> userId,
      Value<String> token,
      Value<String?> rideId,
      Value<ShareLength> length,
      Value<bool> showName,
      Value<bool> showNumbers,
      Value<bool> showRoute,
      Value<bool> showArrival,
      Value<DateTime> createdAt,
      Value<DateTime> expiresAt,
      Value<bool> synced,
      Value<bool> stopped,
      Value<int> rowid,
    });

class $$LocalSharesTableFilterComposer
    extends Composer<_$AppDatabase, $LocalSharesTable> {
  $$LocalSharesTableFilterComposer({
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

  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get token => $composableBuilder(
    column: $table.token,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rideId => $composableBuilder(
    column: $table.rideId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<ShareLength, ShareLength, String> get length =>
      $composableBuilder(
        column: $table.length,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<bool> get showName => $composableBuilder(
    column: $table.showName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get showNumbers => $composableBuilder(
    column: $table.showNumbers,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get showRoute => $composableBuilder(
    column: $table.showRoute,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get showArrival => $composableBuilder(
    column: $table.showArrival,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get expiresAt => $composableBuilder(
    column: $table.expiresAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get synced => $composableBuilder(
    column: $table.synced,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get stopped => $composableBuilder(
    column: $table.stopped,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalSharesTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalSharesTable> {
  $$LocalSharesTableOrderingComposer({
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

  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get token => $composableBuilder(
    column: $table.token,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rideId => $composableBuilder(
    column: $table.rideId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get length => $composableBuilder(
    column: $table.length,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get showName => $composableBuilder(
    column: $table.showName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get showNumbers => $composableBuilder(
    column: $table.showNumbers,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get showRoute => $composableBuilder(
    column: $table.showRoute,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get showArrival => $composableBuilder(
    column: $table.showArrival,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get expiresAt => $composableBuilder(
    column: $table.expiresAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get synced => $composableBuilder(
    column: $table.synced,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get stopped => $composableBuilder(
    column: $table.stopped,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalSharesTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalSharesTable> {
  $$LocalSharesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get token =>
      $composableBuilder(column: $table.token, builder: (column) => column);

  GeneratedColumn<String> get rideId =>
      $composableBuilder(column: $table.rideId, builder: (column) => column);

  GeneratedColumnWithTypeConverter<ShareLength, String> get length =>
      $composableBuilder(column: $table.length, builder: (column) => column);

  GeneratedColumn<bool> get showName =>
      $composableBuilder(column: $table.showName, builder: (column) => column);

  GeneratedColumn<bool> get showNumbers => $composableBuilder(
    column: $table.showNumbers,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get showRoute =>
      $composableBuilder(column: $table.showRoute, builder: (column) => column);

  GeneratedColumn<bool> get showArrival => $composableBuilder(
    column: $table.showArrival,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get expiresAt =>
      $composableBuilder(column: $table.expiresAt, builder: (column) => column);

  GeneratedColumn<bool> get synced =>
      $composableBuilder(column: $table.synced, builder: (column) => column);

  GeneratedColumn<bool> get stopped =>
      $composableBuilder(column: $table.stopped, builder: (column) => column);
}

class $$LocalSharesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalSharesTable,
          LocalShare,
          $$LocalSharesTableFilterComposer,
          $$LocalSharesTableOrderingComposer,
          $$LocalSharesTableAnnotationComposer,
          $$LocalSharesTableCreateCompanionBuilder,
          $$LocalSharesTableUpdateCompanionBuilder,
          (
            LocalShare,
            BaseReferences<_$AppDatabase, $LocalSharesTable, LocalShare>,
          ),
          LocalShare,
          PrefetchHooks Function()
        > {
  $$LocalSharesTableTableManager(_$AppDatabase db, $LocalSharesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalSharesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalSharesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalSharesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> userId = const Value.absent(),
                Value<String> token = const Value.absent(),
                Value<String?> rideId = const Value.absent(),
                Value<ShareLength> length = const Value.absent(),
                Value<bool> showName = const Value.absent(),
                Value<bool> showNumbers = const Value.absent(),
                Value<bool> showRoute = const Value.absent(),
                Value<bool> showArrival = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> expiresAt = const Value.absent(),
                Value<bool> synced = const Value.absent(),
                Value<bool> stopped = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalSharesCompanion(
                id: id,
                userId: userId,
                token: token,
                rideId: rideId,
                length: length,
                showName: showName,
                showNumbers: showNumbers,
                showRoute: showRoute,
                showArrival: showArrival,
                createdAt: createdAt,
                expiresAt: expiresAt,
                synced: synced,
                stopped: stopped,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String userId,
                required String token,
                Value<String?> rideId = const Value.absent(),
                required ShareLength length,
                required bool showName,
                required bool showNumbers,
                required bool showRoute,
                Value<bool> showArrival = const Value.absent(),
                required DateTime createdAt,
                required DateTime expiresAt,
                Value<bool> synced = const Value.absent(),
                Value<bool> stopped = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalSharesCompanion.insert(
                id: id,
                userId: userId,
                token: token,
                rideId: rideId,
                length: length,
                showName: showName,
                showNumbers: showNumbers,
                showRoute: showRoute,
                showArrival: showArrival,
                createdAt: createdAt,
                expiresAt: expiresAt,
                synced: synced,
                stopped: stopped,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalSharesTable, LocalShare>(table),
                  BaseReferences<_$AppDatabase, $LocalSharesTable, LocalShare>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalSharesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalSharesTable,
      LocalShare,
      $$LocalSharesTableFilterComposer,
      $$LocalSharesTableOrderingComposer,
      $$LocalSharesTableAnnotationComposer,
      $$LocalSharesTableCreateCompanionBuilder,
      $$LocalSharesTableUpdateCompanionBuilder,
      (
        LocalShare,
        BaseReferences<_$AppDatabase, $LocalSharesTable, LocalShare>,
      ),
      LocalShare,
      PrefetchHooks Function()
    >;
typedef $$OutboxTableCreateCompanionBuilder = OutboxCompanion Function({
  Value<int> id,
  required String kind,
  required String payloadJson,
  Value<int> priority,
  Value<int> attempts,
  required DateTime nextAttemptAt,
  required DateTime createdAt,
});
typedef $$OutboxTableUpdateCompanionBuilder = OutboxCompanion Function({
  Value<int> id,
  Value<String> kind,
  Value<String> payloadJson,
  Value<int> priority,
  Value<int> attempts,
  Value<DateTime> nextAttemptAt,
  Value<DateTime> createdAt,
});

class $$OutboxTableFilterComposer
    extends Composer<_$AppDatabase, $OutboxTable> {
  $$OutboxTableFilterComposer({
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

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get priority => $composableBuilder(
    column: $table.priority,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get nextAttemptAt => $composableBuilder(
    column: $table.nextAttemptAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$OutboxTableOrderingComposer
    extends Composer<_$AppDatabase, $OutboxTable> {
  $$OutboxTableOrderingComposer({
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

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get priority => $composableBuilder(
    column: $table.priority,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get nextAttemptAt => $composableBuilder(
    column: $table.nextAttemptAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OutboxTableAnnotationComposer
    extends Composer<_$AppDatabase, $OutboxTable> {
  $$OutboxTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get priority =>
      $composableBuilder(column: $table.priority, builder: (column) => column);

  GeneratedColumn<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => column);

  GeneratedColumn<DateTime> get nextAttemptAt => $composableBuilder(
    column: $table.nextAttemptAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$OutboxTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $OutboxTable,
          OutboxItem,
          $$OutboxTableFilterComposer,
          $$OutboxTableOrderingComposer,
          $$OutboxTableAnnotationComposer,
          $$OutboxTableCreateCompanionBuilder,
          $$OutboxTableUpdateCompanionBuilder,
          (OutboxItem, BaseReferences<_$AppDatabase, $OutboxTable, OutboxItem>),
          OutboxItem,
          PrefetchHooks Function()
        > {
  $$OutboxTableTableManager(_$AppDatabase db, $OutboxTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OutboxTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OutboxTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OutboxTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> priority = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<DateTime> nextAttemptAt = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
              }) => OutboxCompanion(
                id: id,
                kind: kind,
                payloadJson: payloadJson,
                priority: priority,
                attempts: attempts,
                nextAttemptAt: nextAttemptAt,
                createdAt: createdAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String kind,
                required String payloadJson,
                Value<int> priority = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                required DateTime nextAttemptAt,
                required DateTime createdAt,
              }) => OutboxCompanion.insert(
                id: id,
                kind: kind,
                payloadJson: payloadJson,
                priority: priority,
                attempts: attempts,
                nextAttemptAt: nextAttemptAt,
                createdAt: createdAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$OutboxTable, OutboxItem>(table),
                  BaseReferences<_$AppDatabase, $OutboxTable, OutboxItem>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OutboxTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $OutboxTable,
      OutboxItem,
      $$OutboxTableFilterComposer,
      $$OutboxTableOrderingComposer,
      $$OutboxTableAnnotationComposer,
      $$OutboxTableCreateCompanionBuilder,
      $$OutboxTableUpdateCompanionBuilder,
      (OutboxItem, BaseReferences<_$AppDatabase, $OutboxTable, OutboxItem>),
      OutboxItem,
      PrefetchHooks Function()
    >;
typedef $$LocalLogEntriesTableCreateCompanionBuilder =
    LocalLogEntriesCompanion Function({
      required String id,
      required String rideId,
      required LogKind kind,
      required DateTime at,
      Value<double?> lat,
      Value<double?> lng,
      Value<double?> accuracyM,
      required double distanceM,
      Value<String> place,
      Value<String> note,
      Value<String> witnessName,
      Value<String> witnessContact,
      Value<int> rowid,
    });
typedef $$LocalLogEntriesTableUpdateCompanionBuilder =
    LocalLogEntriesCompanion Function({
      Value<String> id,
      Value<String> rideId,
      Value<LogKind> kind,
      Value<DateTime> at,
      Value<double?> lat,
      Value<double?> lng,
      Value<double?> accuracyM,
      Value<double> distanceM,
      Value<String> place,
      Value<String> note,
      Value<String> witnessName,
      Value<String> witnessContact,
      Value<int> rowid,
    });

final class $$LocalLogEntriesTableReferences
    extends
        BaseReferences<_$AppDatabase, $LocalLogEntriesTable, LocalLogEntry> {
  $$LocalLogEntriesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $LocalRidesTable _rideIdTable(_$AppDatabase db) =>
      db.localRides.createAlias('local_log_entries__ride_id__local_rides__id');

  $$LocalRidesTableProcessedTableManager get rideId {
    final $_column = $_itemColumn<String>('ride_id')!;

    final manager = $$LocalRidesTableTableManager(
      $_db,
      $_db.localRides,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_rideIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$LocalLogEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $LocalLogEntriesTable> {
  $$LocalLogEntriesTableFilterComposer({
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

  ColumnWithTypeConverterFilters<LogKind, LogKind, String> get kind =>
      $composableBuilder(
        column: $table.kind,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<DateTime> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get lat => $composableBuilder(
    column: $table.lat,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get lng => $composableBuilder(
    column: $table.lng,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get accuracyM => $composableBuilder(
    column: $table.accuracyM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get distanceM => $composableBuilder(
    column: $table.distanceM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get place => $composableBuilder(
    column: $table.place,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get witnessName => $composableBuilder(
    column: $table.witnessName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get witnessContact => $composableBuilder(
    column: $table.witnessContact,
    builder: (column) => ColumnFilters(column),
  );

  $$LocalRidesTableFilterComposer get rideId {
    final $$LocalRidesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.rideId,
      referencedTable: $db.localRides,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalRidesTableFilterComposer(
            $db: $db,
            $table: $db.localRides,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LocalLogEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalLogEntriesTable> {
  $$LocalLogEntriesTableOrderingComposer({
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

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get lat => $composableBuilder(
    column: $table.lat,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get lng => $composableBuilder(
    column: $table.lng,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get accuracyM => $composableBuilder(
    column: $table.accuracyM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get distanceM => $composableBuilder(
    column: $table.distanceM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get place => $composableBuilder(
    column: $table.place,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get witnessName => $composableBuilder(
    column: $table.witnessName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get witnessContact => $composableBuilder(
    column: $table.witnessContact,
    builder: (column) => ColumnOrderings(column),
  );

  $$LocalRidesTableOrderingComposer get rideId {
    final $$LocalRidesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.rideId,
      referencedTable: $db.localRides,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalRidesTableOrderingComposer(
            $db: $db,
            $table: $db.localRides,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LocalLogEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalLogEntriesTable> {
  $$LocalLogEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumnWithTypeConverter<LogKind, String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<DateTime> get at =>
      $composableBuilder(column: $table.at, builder: (column) => column);

  GeneratedColumn<double> get lat =>
      $composableBuilder(column: $table.lat, builder: (column) => column);

  GeneratedColumn<double> get lng =>
      $composableBuilder(column: $table.lng, builder: (column) => column);

  GeneratedColumn<double> get accuracyM =>
      $composableBuilder(column: $table.accuracyM, builder: (column) => column);

  GeneratedColumn<double> get distanceM =>
      $composableBuilder(column: $table.distanceM, builder: (column) => column);

  GeneratedColumn<String> get place =>
      $composableBuilder(column: $table.place, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<String> get witnessName => $composableBuilder(
    column: $table.witnessName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get witnessContact => $composableBuilder(
    column: $table.witnessContact,
    builder: (column) => column,
  );

  $$LocalRidesTableAnnotationComposer get rideId {
    final $$LocalRidesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.rideId,
      referencedTable: $db.localRides,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalRidesTableAnnotationComposer(
            $db: $db,
            $table: $db.localRides,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LocalLogEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalLogEntriesTable,
          LocalLogEntry,
          $$LocalLogEntriesTableFilterComposer,
          $$LocalLogEntriesTableOrderingComposer,
          $$LocalLogEntriesTableAnnotationComposer,
          $$LocalLogEntriesTableCreateCompanionBuilder,
          $$LocalLogEntriesTableUpdateCompanionBuilder,
          (LocalLogEntry, $$LocalLogEntriesTableReferences),
          LocalLogEntry,
          PrefetchHooks Function({bool rideId})
        > {
  $$LocalLogEntriesTableTableManager(
    _$AppDatabase db,
    $LocalLogEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalLogEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalLogEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalLogEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> rideId = const Value.absent(),
                Value<LogKind> kind = const Value.absent(),
                Value<DateTime> at = const Value.absent(),
                Value<double?> lat = const Value.absent(),
                Value<double?> lng = const Value.absent(),
                Value<double?> accuracyM = const Value.absent(),
                Value<double> distanceM = const Value.absent(),
                Value<String> place = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<String> witnessName = const Value.absent(),
                Value<String> witnessContact = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalLogEntriesCompanion(
                id: id,
                rideId: rideId,
                kind: kind,
                at: at,
                lat: lat,
                lng: lng,
                accuracyM: accuracyM,
                distanceM: distanceM,
                place: place,
                note: note,
                witnessName: witnessName,
                witnessContact: witnessContact,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String rideId,
                required LogKind kind,
                required DateTime at,
                Value<double?> lat = const Value.absent(),
                Value<double?> lng = const Value.absent(),
                Value<double?> accuracyM = const Value.absent(),
                required double distanceM,
                Value<String> place = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<String> witnessName = const Value.absent(),
                Value<String> witnessContact = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalLogEntriesCompanion.insert(
                id: id,
                rideId: rideId,
                kind: kind,
                at: at,
                lat: lat,
                lng: lng,
                accuracyM: accuracyM,
                distanceM: distanceM,
                place: place,
                note: note,
                witnessName: witnessName,
                witnessContact: witnessContact,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalLogEntriesTable, LocalLogEntry>(table),
                  $$LocalLogEntriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({rideId = false}) {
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
                    if (rideId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.rideId,
                        referencedTable: $$LocalLogEntriesTableReferences
                            ._rideIdTable(db),
                        referencedColumn: $$LocalLogEntriesTableReferences
                            ._rideIdTable(db)
                            .id,
                      ) as T;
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

typedef $$LocalLogEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalLogEntriesTable,
      LocalLogEntry,
      $$LocalLogEntriesTableFilterComposer,
      $$LocalLogEntriesTableOrderingComposer,
      $$LocalLogEntriesTableAnnotationComposer,
      $$LocalLogEntriesTableCreateCompanionBuilder,
      $$LocalLogEntriesTableUpdateCompanionBuilder,
      (LocalLogEntry, $$LocalLogEntriesTableReferences),
      LocalLogEntry,
      PrefetchHooks Function({bool rideId})
    >;
typedef $$LocalBikesTableCreateCompanionBuilder = LocalBikesCompanion Function({
  required String id,
  required String userId,
  required String type,
  Value<String> brand,
  Value<String> model,
  Value<String> nickname,
  Value<Uint8List?> photo,
  Value<String?> photoPath,
  Value<bool> isDefault,
  Value<String?> serviceJson,
  Value<bool> deleted,
  Value<bool> dirty,
  Value<bool> photoDirty,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$LocalBikesTableUpdateCompanionBuilder = LocalBikesCompanion Function({
  Value<String> id,
  Value<String> userId,
  Value<String> type,
  Value<String> brand,
  Value<String> model,
  Value<String> nickname,
  Value<Uint8List?> photo,
  Value<String?> photoPath,
  Value<bool> isDefault,
  Value<String?> serviceJson,
  Value<bool> deleted,
  Value<bool> dirty,
  Value<bool> photoDirty,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$LocalBikesTableFilterComposer
    extends Composer<_$AppDatabase, $LocalBikesTable> {
  $$LocalBikesTableFilterComposer({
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

  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get brand => $composableBuilder(
    column: $table.brand,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get model => $composableBuilder(
    column: $table.model,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nickname => $composableBuilder(
    column: $table.nickname,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get photo => $composableBuilder(
    column: $table.photo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get photoPath => $composableBuilder(
    column: $table.photoPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDefault => $composableBuilder(
    column: $table.isDefault,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serviceJson => $composableBuilder(
    column: $table.serviceJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get photoDirty => $composableBuilder(
    column: $table.photoDirty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalBikesTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalBikesTable> {
  $$LocalBikesTableOrderingComposer({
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

  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get brand => $composableBuilder(
    column: $table.brand,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get model => $composableBuilder(
    column: $table.model,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nickname => $composableBuilder(
    column: $table.nickname,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get photo => $composableBuilder(
    column: $table.photo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get photoPath => $composableBuilder(
    column: $table.photoPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDefault => $composableBuilder(
    column: $table.isDefault,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serviceJson => $composableBuilder(
    column: $table.serviceJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get dirty => $composableBuilder(
    column: $table.dirty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get photoDirty => $composableBuilder(
    column: $table.photoDirty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalBikesTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalBikesTable> {
  $$LocalBikesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get brand =>
      $composableBuilder(column: $table.brand, builder: (column) => column);

  GeneratedColumn<String> get model =>
      $composableBuilder(column: $table.model, builder: (column) => column);

  GeneratedColumn<String> get nickname =>
      $composableBuilder(column: $table.nickname, builder: (column) => column);

  GeneratedColumn<Uint8List> get photo =>
      $composableBuilder(column: $table.photo, builder: (column) => column);

  GeneratedColumn<String> get photoPath =>
      $composableBuilder(column: $table.photoPath, builder: (column) => column);

  GeneratedColumn<bool> get isDefault =>
      $composableBuilder(column: $table.isDefault, builder: (column) => column);

  GeneratedColumn<String> get serviceJson => $composableBuilder(
    column: $table.serviceJson,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<bool> get dirty =>
      $composableBuilder(column: $table.dirty, builder: (column) => column);

  GeneratedColumn<bool> get photoDirty => $composableBuilder(
    column: $table.photoDirty,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$LocalBikesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalBikesTable,
          LocalBike,
          $$LocalBikesTableFilterComposer,
          $$LocalBikesTableOrderingComposer,
          $$LocalBikesTableAnnotationComposer,
          $$LocalBikesTableCreateCompanionBuilder,
          $$LocalBikesTableUpdateCompanionBuilder,
          (
            LocalBike,
            BaseReferences<_$AppDatabase, $LocalBikesTable, LocalBike>,
          ),
          LocalBike,
          PrefetchHooks Function()
        > {
  $$LocalBikesTableTableManager(_$AppDatabase db, $LocalBikesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalBikesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalBikesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalBikesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> userId = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<String> brand = const Value.absent(),
                Value<String> model = const Value.absent(),
                Value<String> nickname = const Value.absent(),
                Value<Uint8List?> photo = const Value.absent(),
                Value<String?> photoPath = const Value.absent(),
                Value<bool> isDefault = const Value.absent(),
                Value<String?> serviceJson = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                Value<bool> photoDirty = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalBikesCompanion(
                id: id,
                userId: userId,
                type: type,
                brand: brand,
                model: model,
                nickname: nickname,
                photo: photo,
                photoPath: photoPath,
                isDefault: isDefault,
                serviceJson: serviceJson,
                deleted: deleted,
                dirty: dirty,
                photoDirty: photoDirty,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String userId,
                required String type,
                Value<String> brand = const Value.absent(),
                Value<String> model = const Value.absent(),
                Value<String> nickname = const Value.absent(),
                Value<Uint8List?> photo = const Value.absent(),
                Value<String?> photoPath = const Value.absent(),
                Value<bool> isDefault = const Value.absent(),
                Value<String?> serviceJson = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<bool> dirty = const Value.absent(),
                Value<bool> photoDirty = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LocalBikesCompanion.insert(
                id: id,
                userId: userId,
                type: type,
                brand: brand,
                model: model,
                nickname: nickname,
                photo: photo,
                photoPath: photoPath,
                isDefault: isDefault,
                serviceJson: serviceJson,
                deleted: deleted,
                dirty: dirty,
                photoDirty: photoDirty,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalBikesTable, LocalBike>(table),
                  BaseReferences<_$AppDatabase, $LocalBikesTable, LocalBike>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalBikesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalBikesTable,
      LocalBike,
      $$LocalBikesTableFilterComposer,
      $$LocalBikesTableOrderingComposer,
      $$LocalBikesTableAnnotationComposer,
      $$LocalBikesTableCreateCompanionBuilder,
      $$LocalBikesTableUpdateCompanionBuilder,
      (LocalBike, BaseReferences<_$AppDatabase, $LocalBikesTable, LocalBike>),
      LocalBike,
      PrefetchHooks Function()
    >;
typedef $$LocalRoadNotesTableCreateCompanionBuilder =
    LocalRoadNotesCompanion Function({
      required String id,
      required String userId,
      required RoadNoteKind kind,
      required double lat,
      required double lng,
      required DateTime notedAt,
      required DateTime expiresAt,
      Value<bool> mine,
      Value<RoadNoteChange?> change,
      Value<int> rowid,
    });
typedef $$LocalRoadNotesTableUpdateCompanionBuilder =
    LocalRoadNotesCompanion Function({
      Value<String> id,
      Value<String> userId,
      Value<RoadNoteKind> kind,
      Value<double> lat,
      Value<double> lng,
      Value<DateTime> notedAt,
      Value<DateTime> expiresAt,
      Value<bool> mine,
      Value<RoadNoteChange?> change,
      Value<int> rowid,
    });

class $$LocalRoadNotesTableFilterComposer
    extends Composer<_$AppDatabase, $LocalRoadNotesTable> {
  $$LocalRoadNotesTableFilterComposer({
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

  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<RoadNoteKind, RoadNoteKind, String> get kind =>
      $composableBuilder(
        column: $table.kind,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<double> get lat => $composableBuilder(
    column: $table.lat,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get lng => $composableBuilder(
    column: $table.lng,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get notedAt => $composableBuilder(
    column: $table.notedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get expiresAt => $composableBuilder(
    column: $table.expiresAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get mine => $composableBuilder(
    column: $table.mine,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<RoadNoteChange?, RoadNoteChange, String>
  get change => $composableBuilder(
    column: $table.change,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );
}

class $$LocalRoadNotesTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalRoadNotesTable> {
  $$LocalRoadNotesTableOrderingComposer({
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

  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get lat => $composableBuilder(
    column: $table.lat,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get lng => $composableBuilder(
    column: $table.lng,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get notedAt => $composableBuilder(
    column: $table.notedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get expiresAt => $composableBuilder(
    column: $table.expiresAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get mine => $composableBuilder(
    column: $table.mine,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get change => $composableBuilder(
    column: $table.change,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalRoadNotesTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalRoadNotesTable> {
  $$LocalRoadNotesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumnWithTypeConverter<RoadNoteKind, String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<double> get lat =>
      $composableBuilder(column: $table.lat, builder: (column) => column);

  GeneratedColumn<double> get lng =>
      $composableBuilder(column: $table.lng, builder: (column) => column);

  GeneratedColumn<DateTime> get notedAt =>
      $composableBuilder(column: $table.notedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get expiresAt =>
      $composableBuilder(column: $table.expiresAt, builder: (column) => column);

  GeneratedColumn<bool> get mine =>
      $composableBuilder(column: $table.mine, builder: (column) => column);

  GeneratedColumnWithTypeConverter<RoadNoteChange?, String> get change =>
      $composableBuilder(column: $table.change, builder: (column) => column);
}

class $$LocalRoadNotesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalRoadNotesTable,
          LocalRoadNote,
          $$LocalRoadNotesTableFilterComposer,
          $$LocalRoadNotesTableOrderingComposer,
          $$LocalRoadNotesTableAnnotationComposer,
          $$LocalRoadNotesTableCreateCompanionBuilder,
          $$LocalRoadNotesTableUpdateCompanionBuilder,
          (
            LocalRoadNote,
            BaseReferences<_$AppDatabase, $LocalRoadNotesTable, LocalRoadNote>,
          ),
          LocalRoadNote,
          PrefetchHooks Function()
        > {
  $$LocalRoadNotesTableTableManager(
    _$AppDatabase db,
    $LocalRoadNotesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalRoadNotesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalRoadNotesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalRoadNotesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> userId = const Value.absent(),
                Value<RoadNoteKind> kind = const Value.absent(),
                Value<double> lat = const Value.absent(),
                Value<double> lng = const Value.absent(),
                Value<DateTime> notedAt = const Value.absent(),
                Value<DateTime> expiresAt = const Value.absent(),
                Value<bool> mine = const Value.absent(),
                Value<RoadNoteChange?> change = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalRoadNotesCompanion(
                id: id,
                userId: userId,
                kind: kind,
                lat: lat,
                lng: lng,
                notedAt: notedAt,
                expiresAt: expiresAt,
                mine: mine,
                change: change,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String userId,
                required RoadNoteKind kind,
                required double lat,
                required double lng,
                required DateTime notedAt,
                required DateTime expiresAt,
                Value<bool> mine = const Value.absent(),
                Value<RoadNoteChange?> change = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalRoadNotesCompanion.insert(
                id: id,
                userId: userId,
                kind: kind,
                lat: lat,
                lng: lng,
                notedAt: notedAt,
                expiresAt: expiresAt,
                mine: mine,
                change: change,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalRoadNotesTable, LocalRoadNote>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $LocalRoadNotesTable,
                    LocalRoadNote
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalRoadNotesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalRoadNotesTable,
      LocalRoadNote,
      $$LocalRoadNotesTableFilterComposer,
      $$LocalRoadNotesTableOrderingComposer,
      $$LocalRoadNotesTableAnnotationComposer,
      $$LocalRoadNotesTableCreateCompanionBuilder,
      $$LocalRoadNotesTableUpdateCompanionBuilder,
      (
        LocalRoadNote,
        BaseReferences<_$AppDatabase, $LocalRoadNotesTable, LocalRoadNote>,
      ),
      LocalRoadNote,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$LocalRidesTableTableManager get localRides =>
      $$LocalRidesTableTableManager(_db, _db.localRides);
  $$LocalPointsTableTableManager get localPoints =>
      $$LocalPointsTableTableManager(_db, _db.localPoints);
  $$LocalSharesTableTableManager get localShares =>
      $$LocalSharesTableTableManager(_db, _db.localShares);
  $$OutboxTableTableManager get outbox =>
      $$OutboxTableTableManager(_db, _db.outbox);
  $$LocalLogEntriesTableTableManager get localLogEntries =>
      $$LocalLogEntriesTableTableManager(_db, _db.localLogEntries);
  $$LocalBikesTableTableManager get localBikes =>
      $$LocalBikesTableTableManager(_db, _db.localBikes);
  $$LocalRoadNotesTableTableManager get localRoadNotes =>
      $$LocalRoadNotesTableTableManager(_db, _db.localRoadNotes);
}
