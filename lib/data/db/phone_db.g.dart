// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'phone_db.dart';

// ignore_for_file: type=lint
class $PhoneAssetsTable extends PhoneAssets
    with TableInfo<$PhoneAssetsTable, PhoneAsset> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PhoneAssetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _folderIdMeta = const VerificationMeta(
    'folderId',
  );
  @override
  late final GeneratedColumn<String> folderId = GeneratedColumn<String>(
    'folder_id',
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
  static const VerificationMeta _modifiedAtMeta = const VerificationMeta(
    'modifiedAt',
  );
  @override
  late final GeneratedColumn<DateTime> modifiedAt = GeneratedColumn<DateTime>(
    'modified_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isVideoMeta = const VerificationMeta(
    'isVideo',
  );
  @override
  late final GeneratedColumn<bool> isVideo = GeneratedColumn<bool>(
    'is_video',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_video" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _sizeBytesMeta = const VerificationMeta(
    'sizeBytes',
  );
  @override
  late final GeneratedColumn<int> sizeBytes = GeneratedColumn<int>(
    'size_bytes',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _checksumMeta = const VerificationMeta(
    'checksum',
  );
  @override
  late final GeneratedColumn<String> checksum = GeneratedColumn<String>(
    'checksum',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<BackupState, int> state =
      GeneratedColumn<int>(
        'state',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<BackupState>($PhoneAssetsTable.$converterstate);
  static const VerificationMeta _remoteIdMeta = const VerificationMeta(
    'remoteId',
  );
  @override
  late final GeneratedColumn<String> remoteId = GeneratedColumn<String>(
    'remote_id',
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
  static const VerificationMeta _triesMeta = const VerificationMeta('tries');
  @override
  late final GeneratedColumn<int> tries = GeneratedColumn<int>(
    'tries',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _doneAtMeta = const VerificationMeta('doneAt');
  @override
  late final GeneratedColumn<DateTime> doneAt = GeneratedColumn<DateTime>(
    'done_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    folderId,
    name,
    createdAt,
    modifiedAt,
    isVideo,
    durationMs,
    sizeBytes,
    checksum,
    state,
    remoteId,
    error,
    tries,
    doneAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'phone_assets';
  @override
  VerificationContext validateIntegrity(
    Insertable<PhoneAsset> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('folder_id')) {
      context.handle(
        _folderIdMeta,
        folderId.isAcceptableOrUnknown(data['folder_id']!, _folderIdMeta),
      );
    } else if (isInserting) {
      context.missing(_folderIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('modified_at')) {
      context.handle(
        _modifiedAtMeta,
        modifiedAt.isAcceptableOrUnknown(data['modified_at']!, _modifiedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_modifiedAtMeta);
    }
    if (data.containsKey('is_video')) {
      context.handle(
        _isVideoMeta,
        isVideo.isAcceptableOrUnknown(data['is_video']!, _isVideoMeta),
      );
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    if (data.containsKey('size_bytes')) {
      context.handle(
        _sizeBytesMeta,
        sizeBytes.isAcceptableOrUnknown(data['size_bytes']!, _sizeBytesMeta),
      );
    }
    if (data.containsKey('checksum')) {
      context.handle(
        _checksumMeta,
        checksum.isAcceptableOrUnknown(data['checksum']!, _checksumMeta),
      );
    }
    if (data.containsKey('remote_id')) {
      context.handle(
        _remoteIdMeta,
        remoteId.isAcceptableOrUnknown(data['remote_id']!, _remoteIdMeta),
      );
    }
    if (data.containsKey('error')) {
      context.handle(
        _errorMeta,
        error.isAcceptableOrUnknown(data['error']!, _errorMeta),
      );
    }
    if (data.containsKey('tries')) {
      context.handle(
        _triesMeta,
        tries.isAcceptableOrUnknown(data['tries']!, _triesMeta),
      );
    }
    if (data.containsKey('done_at')) {
      context.handle(
        _doneAtMeta,
        doneAt.isAcceptableOrUnknown(data['done_at']!, _doneAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PhoneAsset map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PhoneAsset(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      folderId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}folder_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      modifiedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}modified_at'],
      )!,
      isVideo: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_video'],
      )!,
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      sizeBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size_bytes'],
      ),
      checksum: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}checksum'],
      ),
      state: $PhoneAssetsTable.$converterstate.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}state'],
        )!,
      ),
      remoteId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}remote_id'],
      ),
      error: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error'],
      ),
      tries: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}tries'],
      )!,
      doneAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}done_at'],
      ),
    );
  }

  @override
  $PhoneAssetsTable createAlias(String alias) {
    return $PhoneAssetsTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<BackupState, int, int> $converterstate =
      const EnumIndexConverter<BackupState>(BackupState.values);
}

class PhoneAsset extends DataClass implements Insertable<PhoneAsset> {
  /// Android's id for it (MediaStore).
  final String id;
  final String folderId;
  final String name;
  final DateTime createdAt;
  final DateTime modifiedAt;
  final bool isVideo;
  final int durationMs;
  final int? sizeBytes;

  /// SHA-1 of the file, as hex. What Immich uses to spot duplicates.
  final String? checksum;
  final BackupState state;
  final String? remoteId;
  final String? error;
  final int tries;
  final DateTime? doneAt;
  const PhoneAsset({
    required this.id,
    required this.folderId,
    required this.name,
    required this.createdAt,
    required this.modifiedAt,
    required this.isVideo,
    required this.durationMs,
    this.sizeBytes,
    this.checksum,
    required this.state,
    this.remoteId,
    this.error,
    required this.tries,
    this.doneAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['folder_id'] = Variable<String>(folderId);
    map['name'] = Variable<String>(name);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['modified_at'] = Variable<DateTime>(modifiedAt);
    map['is_video'] = Variable<bool>(isVideo);
    map['duration_ms'] = Variable<int>(durationMs);
    if (!nullToAbsent || sizeBytes != null) {
      map['size_bytes'] = Variable<int>(sizeBytes);
    }
    if (!nullToAbsent || checksum != null) {
      map['checksum'] = Variable<String>(checksum);
    }
    {
      map['state'] = Variable<int>(
        $PhoneAssetsTable.$converterstate.toSql(state),
      );
    }
    if (!nullToAbsent || remoteId != null) {
      map['remote_id'] = Variable<String>(remoteId);
    }
    if (!nullToAbsent || error != null) {
      map['error'] = Variable<String>(error);
    }
    map['tries'] = Variable<int>(tries);
    if (!nullToAbsent || doneAt != null) {
      map['done_at'] = Variable<DateTime>(doneAt);
    }
    return map;
  }

  PhoneAssetsCompanion toCompanion(bool nullToAbsent) {
    return PhoneAssetsCompanion(
      id: Value(id),
      folderId: Value(folderId),
      name: Value(name),
      createdAt: Value(createdAt),
      modifiedAt: Value(modifiedAt),
      isVideo: Value(isVideo),
      durationMs: Value(durationMs),
      sizeBytes: sizeBytes == null && nullToAbsent
          ? const Value.absent()
          : Value(sizeBytes),
      checksum: checksum == null && nullToAbsent
          ? const Value.absent()
          : Value(checksum),
      state: Value(state),
      remoteId: remoteId == null && nullToAbsent
          ? const Value.absent()
          : Value(remoteId),
      error: error == null && nullToAbsent
          ? const Value.absent()
          : Value(error),
      tries: Value(tries),
      doneAt: doneAt == null && nullToAbsent
          ? const Value.absent()
          : Value(doneAt),
    );
  }

  factory PhoneAsset.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PhoneAsset(
      id: serializer.fromJson<String>(json['id']),
      folderId: serializer.fromJson<String>(json['folderId']),
      name: serializer.fromJson<String>(json['name']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      modifiedAt: serializer.fromJson<DateTime>(json['modifiedAt']),
      isVideo: serializer.fromJson<bool>(json['isVideo']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      sizeBytes: serializer.fromJson<int?>(json['sizeBytes']),
      checksum: serializer.fromJson<String?>(json['checksum']),
      state: $PhoneAssetsTable.$converterstate.fromJson(
        serializer.fromJson<int>(json['state']),
      ),
      remoteId: serializer.fromJson<String?>(json['remoteId']),
      error: serializer.fromJson<String?>(json['error']),
      tries: serializer.fromJson<int>(json['tries']),
      doneAt: serializer.fromJson<DateTime?>(json['doneAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'folderId': serializer.toJson<String>(folderId),
      'name': serializer.toJson<String>(name),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'modifiedAt': serializer.toJson<DateTime>(modifiedAt),
      'isVideo': serializer.toJson<bool>(isVideo),
      'durationMs': serializer.toJson<int>(durationMs),
      'sizeBytes': serializer.toJson<int?>(sizeBytes),
      'checksum': serializer.toJson<String?>(checksum),
      'state': serializer.toJson<int>(
        $PhoneAssetsTable.$converterstate.toJson(state),
      ),
      'remoteId': serializer.toJson<String?>(remoteId),
      'error': serializer.toJson<String?>(error),
      'tries': serializer.toJson<int>(tries),
      'doneAt': serializer.toJson<DateTime?>(doneAt),
    };
  }

  PhoneAsset copyWith({
    String? id,
    String? folderId,
    String? name,
    DateTime? createdAt,
    DateTime? modifiedAt,
    bool? isVideo,
    int? durationMs,
    Value<int?> sizeBytes = const Value.absent(),
    Value<String?> checksum = const Value.absent(),
    BackupState? state,
    Value<String?> remoteId = const Value.absent(),
    Value<String?> error = const Value.absent(),
    int? tries,
    Value<DateTime?> doneAt = const Value.absent(),
  }) => PhoneAsset(
    id: id ?? this.id,
    folderId: folderId ?? this.folderId,
    name: name ?? this.name,
    createdAt: createdAt ?? this.createdAt,
    modifiedAt: modifiedAt ?? this.modifiedAt,
    isVideo: isVideo ?? this.isVideo,
    durationMs: durationMs ?? this.durationMs,
    sizeBytes: sizeBytes.present ? sizeBytes.value : this.sizeBytes,
    checksum: checksum.present ? checksum.value : this.checksum,
    state: state ?? this.state,
    remoteId: remoteId.present ? remoteId.value : this.remoteId,
    error: error.present ? error.value : this.error,
    tries: tries ?? this.tries,
    doneAt: doneAt.present ? doneAt.value : this.doneAt,
  );
  PhoneAsset copyWithCompanion(PhoneAssetsCompanion data) {
    return PhoneAsset(
      id: data.id.present ? data.id.value : this.id,
      folderId: data.folderId.present ? data.folderId.value : this.folderId,
      name: data.name.present ? data.name.value : this.name,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      modifiedAt: data.modifiedAt.present
          ? data.modifiedAt.value
          : this.modifiedAt,
      isVideo: data.isVideo.present ? data.isVideo.value : this.isVideo,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      sizeBytes: data.sizeBytes.present ? data.sizeBytes.value : this.sizeBytes,
      checksum: data.checksum.present ? data.checksum.value : this.checksum,
      state: data.state.present ? data.state.value : this.state,
      remoteId: data.remoteId.present ? data.remoteId.value : this.remoteId,
      error: data.error.present ? data.error.value : this.error,
      tries: data.tries.present ? data.tries.value : this.tries,
      doneAt: data.doneAt.present ? data.doneAt.value : this.doneAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PhoneAsset(')
          ..write('id: $id, ')
          ..write('folderId: $folderId, ')
          ..write('name: $name, ')
          ..write('createdAt: $createdAt, ')
          ..write('modifiedAt: $modifiedAt, ')
          ..write('isVideo: $isVideo, ')
          ..write('durationMs: $durationMs, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('checksum: $checksum, ')
          ..write('state: $state, ')
          ..write('remoteId: $remoteId, ')
          ..write('error: $error, ')
          ..write('tries: $tries, ')
          ..write('doneAt: $doneAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    folderId,
    name,
    createdAt,
    modifiedAt,
    isVideo,
    durationMs,
    sizeBytes,
    checksum,
    state,
    remoteId,
    error,
    tries,
    doneAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PhoneAsset &&
          other.id == this.id &&
          other.folderId == this.folderId &&
          other.name == this.name &&
          other.createdAt == this.createdAt &&
          other.modifiedAt == this.modifiedAt &&
          other.isVideo == this.isVideo &&
          other.durationMs == this.durationMs &&
          other.sizeBytes == this.sizeBytes &&
          other.checksum == this.checksum &&
          other.state == this.state &&
          other.remoteId == this.remoteId &&
          other.error == this.error &&
          other.tries == this.tries &&
          other.doneAt == this.doneAt);
}

class PhoneAssetsCompanion extends UpdateCompanion<PhoneAsset> {
  final Value<String> id;
  final Value<String> folderId;
  final Value<String> name;
  final Value<DateTime> createdAt;
  final Value<DateTime> modifiedAt;
  final Value<bool> isVideo;
  final Value<int> durationMs;
  final Value<int?> sizeBytes;
  final Value<String?> checksum;
  final Value<BackupState> state;
  final Value<String?> remoteId;
  final Value<String?> error;
  final Value<int> tries;
  final Value<DateTime?> doneAt;
  final Value<int> rowid;
  const PhoneAssetsCompanion({
    this.id = const Value.absent(),
    this.folderId = const Value.absent(),
    this.name = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.modifiedAt = const Value.absent(),
    this.isVideo = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.sizeBytes = const Value.absent(),
    this.checksum = const Value.absent(),
    this.state = const Value.absent(),
    this.remoteId = const Value.absent(),
    this.error = const Value.absent(),
    this.tries = const Value.absent(),
    this.doneAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PhoneAssetsCompanion.insert({
    required String id,
    required String folderId,
    required String name,
    required DateTime createdAt,
    required DateTime modifiedAt,
    this.isVideo = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.sizeBytes = const Value.absent(),
    this.checksum = const Value.absent(),
    required BackupState state,
    this.remoteId = const Value.absent(),
    this.error = const Value.absent(),
    this.tries = const Value.absent(),
    this.doneAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       folderId = Value(folderId),
       name = Value(name),
       createdAt = Value(createdAt),
       modifiedAt = Value(modifiedAt),
       state = Value(state);
  static Insertable<PhoneAsset> custom({
    Expression<String>? id,
    Expression<String>? folderId,
    Expression<String>? name,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? modifiedAt,
    Expression<bool>? isVideo,
    Expression<int>? durationMs,
    Expression<int>? sizeBytes,
    Expression<String>? checksum,
    Expression<int>? state,
    Expression<String>? remoteId,
    Expression<String>? error,
    Expression<int>? tries,
    Expression<DateTime>? doneAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (folderId != null) 'folder_id': folderId,
      if (name != null) 'name': name,
      if (createdAt != null) 'created_at': createdAt,
      if (modifiedAt != null) 'modified_at': modifiedAt,
      if (isVideo != null) 'is_video': isVideo,
      if (durationMs != null) 'duration_ms': durationMs,
      if (sizeBytes != null) 'size_bytes': sizeBytes,
      if (checksum != null) 'checksum': checksum,
      if (state != null) 'state': state,
      if (remoteId != null) 'remote_id': remoteId,
      if (error != null) 'error': error,
      if (tries != null) 'tries': tries,
      if (doneAt != null) 'done_at': doneAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PhoneAssetsCompanion copyWith({
    Value<String>? id,
    Value<String>? folderId,
    Value<String>? name,
    Value<DateTime>? createdAt,
    Value<DateTime>? modifiedAt,
    Value<bool>? isVideo,
    Value<int>? durationMs,
    Value<int?>? sizeBytes,
    Value<String?>? checksum,
    Value<BackupState>? state,
    Value<String?>? remoteId,
    Value<String?>? error,
    Value<int>? tries,
    Value<DateTime?>? doneAt,
    Value<int>? rowid,
  }) {
    return PhoneAssetsCompanion(
      id: id ?? this.id,
      folderId: folderId ?? this.folderId,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
      modifiedAt: modifiedAt ?? this.modifiedAt,
      isVideo: isVideo ?? this.isVideo,
      durationMs: durationMs ?? this.durationMs,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      checksum: checksum ?? this.checksum,
      state: state ?? this.state,
      remoteId: remoteId ?? this.remoteId,
      error: error ?? this.error,
      tries: tries ?? this.tries,
      doneAt: doneAt ?? this.doneAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (folderId.present) {
      map['folder_id'] = Variable<String>(folderId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (modifiedAt.present) {
      map['modified_at'] = Variable<DateTime>(modifiedAt.value);
    }
    if (isVideo.present) {
      map['is_video'] = Variable<bool>(isVideo.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (sizeBytes.present) {
      map['size_bytes'] = Variable<int>(sizeBytes.value);
    }
    if (checksum.present) {
      map['checksum'] = Variable<String>(checksum.value);
    }
    if (state.present) {
      map['state'] = Variable<int>(
        $PhoneAssetsTable.$converterstate.toSql(state.value),
      );
    }
    if (remoteId.present) {
      map['remote_id'] = Variable<String>(remoteId.value);
    }
    if (error.present) {
      map['error'] = Variable<String>(error.value);
    }
    if (tries.present) {
      map['tries'] = Variable<int>(tries.value);
    }
    if (doneAt.present) {
      map['done_at'] = Variable<DateTime>(doneAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PhoneAssetsCompanion(')
          ..write('id: $id, ')
          ..write('folderId: $folderId, ')
          ..write('name: $name, ')
          ..write('createdAt: $createdAt, ')
          ..write('modifiedAt: $modifiedAt, ')
          ..write('isVideo: $isVideo, ')
          ..write('durationMs: $durationMs, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('checksum: $checksum, ')
          ..write('state: $state, ')
          ..write('remoteId: $remoteId, ')
          ..write('error: $error, ')
          ..write('tries: $tries, ')
          ..write('doneAt: $doneAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$PhoneDb extends GeneratedDatabase {
  _$PhoneDb(QueryExecutor e) : super(e);
  $PhoneDbManager get managers => $PhoneDbManager(this);
  late final $PhoneAssetsTable phoneAssets = $PhoneAssetsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [phoneAssets];
}

typedef $$PhoneAssetsTableCreateCompanionBuilder =
    PhoneAssetsCompanion Function({
      required String id,
      required String folderId,
      required String name,
      required DateTime createdAt,
      required DateTime modifiedAt,
      Value<bool> isVideo,
      Value<int> durationMs,
      Value<int?> sizeBytes,
      Value<String?> checksum,
      required BackupState state,
      Value<String?> remoteId,
      Value<String?> error,
      Value<int> tries,
      Value<DateTime?> doneAt,
      Value<int> rowid,
    });
typedef $$PhoneAssetsTableUpdateCompanionBuilder =
    PhoneAssetsCompanion Function({
      Value<String> id,
      Value<String> folderId,
      Value<String> name,
      Value<DateTime> createdAt,
      Value<DateTime> modifiedAt,
      Value<bool> isVideo,
      Value<int> durationMs,
      Value<int?> sizeBytes,
      Value<String?> checksum,
      Value<BackupState> state,
      Value<String?> remoteId,
      Value<String?> error,
      Value<int> tries,
      Value<DateTime?> doneAt,
      Value<int> rowid,
    });

class $$PhoneAssetsTableFilterComposer
    extends Composer<_$PhoneDb, $PhoneAssetsTable> {
  $$PhoneAssetsTableFilterComposer({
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

  ColumnFilters<String> get folderId => $composableBuilder(
    column: $table.folderId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get modifiedAt => $composableBuilder(
    column: $table.modifiedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isVideo => $composableBuilder(
    column: $table.isVideo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get checksum => $composableBuilder(
    column: $table.checksum,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<BackupState, BackupState, int> get state =>
      $composableBuilder(
        column: $table.state,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<String> get remoteId => $composableBuilder(
    column: $table.remoteId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get error => $composableBuilder(
    column: $table.error,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get tries => $composableBuilder(
    column: $table.tries,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get doneAt => $composableBuilder(
    column: $table.doneAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PhoneAssetsTableOrderingComposer
    extends Composer<_$PhoneDb, $PhoneAssetsTable> {
  $$PhoneAssetsTableOrderingComposer({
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

  ColumnOrderings<String> get folderId => $composableBuilder(
    column: $table.folderId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get modifiedAt => $composableBuilder(
    column: $table.modifiedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isVideo => $composableBuilder(
    column: $table.isVideo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get checksum => $composableBuilder(
    column: $table.checksum,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get remoteId => $composableBuilder(
    column: $table.remoteId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get error => $composableBuilder(
    column: $table.error,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get tries => $composableBuilder(
    column: $table.tries,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get doneAt => $composableBuilder(
    column: $table.doneAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PhoneAssetsTableAnnotationComposer
    extends Composer<_$PhoneDb, $PhoneAssetsTable> {
  $$PhoneAssetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get folderId =>
      $composableBuilder(column: $table.folderId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get modifiedAt => $composableBuilder(
    column: $table.modifiedAt,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isVideo =>
      $composableBuilder(column: $table.isVideo, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sizeBytes =>
      $composableBuilder(column: $table.sizeBytes, builder: (column) => column);

  GeneratedColumn<String> get checksum =>
      $composableBuilder(column: $table.checksum, builder: (column) => column);

  GeneratedColumnWithTypeConverter<BackupState, int> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);

  GeneratedColumn<String> get remoteId =>
      $composableBuilder(column: $table.remoteId, builder: (column) => column);

  GeneratedColumn<String> get error =>
      $composableBuilder(column: $table.error, builder: (column) => column);

  GeneratedColumn<int> get tries =>
      $composableBuilder(column: $table.tries, builder: (column) => column);

  GeneratedColumn<DateTime> get doneAt =>
      $composableBuilder(column: $table.doneAt, builder: (column) => column);
}

class $$PhoneAssetsTableTableManager
    extends
        RootTableManager<
          _$PhoneDb,
          $PhoneAssetsTable,
          PhoneAsset,
          $$PhoneAssetsTableFilterComposer,
          $$PhoneAssetsTableOrderingComposer,
          $$PhoneAssetsTableAnnotationComposer,
          $$PhoneAssetsTableCreateCompanionBuilder,
          $$PhoneAssetsTableUpdateCompanionBuilder,
          (
            PhoneAsset,
            BaseReferences<_$PhoneDb, $PhoneAssetsTable, PhoneAsset>,
          ),
          PhoneAsset,
          PrefetchHooks Function()
        > {
  $$PhoneAssetsTableTableManager(_$PhoneDb db, $PhoneAssetsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PhoneAssetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PhoneAssetsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PhoneAssetsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> folderId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> modifiedAt = const Value.absent(),
                Value<bool> isVideo = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<int?> sizeBytes = const Value.absent(),
                Value<String?> checksum = const Value.absent(),
                Value<BackupState> state = const Value.absent(),
                Value<String?> remoteId = const Value.absent(),
                Value<String?> error = const Value.absent(),
                Value<int> tries = const Value.absent(),
                Value<DateTime?> doneAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PhoneAssetsCompanion(
                id: id,
                folderId: folderId,
                name: name,
                createdAt: createdAt,
                modifiedAt: modifiedAt,
                isVideo: isVideo,
                durationMs: durationMs,
                sizeBytes: sizeBytes,
                checksum: checksum,
                state: state,
                remoteId: remoteId,
                error: error,
                tries: tries,
                doneAt: doneAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String folderId,
                required String name,
                required DateTime createdAt,
                required DateTime modifiedAt,
                Value<bool> isVideo = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<int?> sizeBytes = const Value.absent(),
                Value<String?> checksum = const Value.absent(),
                required BackupState state,
                Value<String?> remoteId = const Value.absent(),
                Value<String?> error = const Value.absent(),
                Value<int> tries = const Value.absent(),
                Value<DateTime?> doneAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PhoneAssetsCompanion.insert(
                id: id,
                folderId: folderId,
                name: name,
                createdAt: createdAt,
                modifiedAt: modifiedAt,
                isVideo: isVideo,
                durationMs: durationMs,
                sizeBytes: sizeBytes,
                checksum: checksum,
                state: state,
                remoteId: remoteId,
                error: error,
                tries: tries,
                doneAt: doneAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PhoneAssetsTable, PhoneAsset>(table),
                  BaseReferences<_$PhoneDb, $PhoneAssetsTable, PhoneAsset>(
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

typedef $$PhoneAssetsTableProcessedTableManager =
    ProcessedTableManager<
      _$PhoneDb,
      $PhoneAssetsTable,
      PhoneAsset,
      $$PhoneAssetsTableFilterComposer,
      $$PhoneAssetsTableOrderingComposer,
      $$PhoneAssetsTableAnnotationComposer,
      $$PhoneAssetsTableCreateCompanionBuilder,
      $$PhoneAssetsTableUpdateCompanionBuilder,
      (PhoneAsset, BaseReferences<_$PhoneDb, $PhoneAssetsTable, PhoneAsset>),
      PhoneAsset,
      PrefetchHooks Function()
    >;

class $PhoneDbManager {
  final _$PhoneDb _db;
  $PhoneDbManager(this._db);
  $$PhoneAssetsTableTableManager get phoneAssets =>
      $$PhoneAssetsTableTableManager(_db, _db.phoneAssets);
}
