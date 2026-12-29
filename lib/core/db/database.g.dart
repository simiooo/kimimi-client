// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $HostProfilesTable extends HostProfiles
    with TableInfo<$HostProfilesTable, HostProfileRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HostProfilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _hostIdMeta = const VerificationMeta('hostId');
  @override
  late final GeneratedColumn<String> hostId = GeneratedColumn<String>(
    'host_id',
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
  static const VerificationMeta _modeMeta = const VerificationMeta('mode');
  @override
  late final GeneratedColumn<String> mode = GeneratedColumn<String>(
    'mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lanBaseUrlMeta = const VerificationMeta(
    'lanBaseUrl',
  );
  @override
  late final GeneratedColumn<String> lanBaseUrl = GeneratedColumn<String>(
    'lan_base_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _publicBaseUrlMeta = const VerificationMeta(
    'publicBaseUrl',
  );
  @override
  late final GeneratedColumn<String> publicBaseUrl = GeneratedColumn<String>(
    'public_base_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _activeBaseUrlMeta = const VerificationMeta(
    'activeBaseUrl',
  );
  @override
  late final GeneratedColumn<String> activeBaseUrl = GeneratedColumn<String>(
    'active_base_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _gatewayInstanceIdMeta = const VerificationMeta(
    'gatewayInstanceId',
  );
  @override
  late final GeneratedColumn<String> gatewayInstanceId =
      GeneratedColumn<String>(
        'gateway_instance_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pinnedMeta = const VerificationMeta('pinned');
  @override
  late final GeneratedColumn<bool> pinned = GeneratedColumn<bool>(
    'pinned',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("pinned" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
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
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    hostId,
    name,
    mode,
    lanBaseUrl,
    publicBaseUrl,
    activeBaseUrl,
    gatewayInstanceId,
    serverId,
    pinned,
    enabled,
    createdAtMs,
    updatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'host_profiles';
  @override
  VerificationContext validateIntegrity(
    Insertable<HostProfileRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('host_id')) {
      context.handle(
        _hostIdMeta,
        hostId.isAcceptableOrUnknown(data['host_id']!, _hostIdMeta),
      );
    } else if (isInserting) {
      context.missing(_hostIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('mode')) {
      context.handle(
        _modeMeta,
        mode.isAcceptableOrUnknown(data['mode']!, _modeMeta),
      );
    } else if (isInserting) {
      context.missing(_modeMeta);
    }
    if (data.containsKey('lan_base_url')) {
      context.handle(
        _lanBaseUrlMeta,
        lanBaseUrl.isAcceptableOrUnknown(
          data['lan_base_url']!,
          _lanBaseUrlMeta,
        ),
      );
    }
    if (data.containsKey('public_base_url')) {
      context.handle(
        _publicBaseUrlMeta,
        publicBaseUrl.isAcceptableOrUnknown(
          data['public_base_url']!,
          _publicBaseUrlMeta,
        ),
      );
    }
    if (data.containsKey('active_base_url')) {
      context.handle(
        _activeBaseUrlMeta,
        activeBaseUrl.isAcceptableOrUnknown(
          data['active_base_url']!,
          _activeBaseUrlMeta,
        ),
      );
    }
    if (data.containsKey('gateway_instance_id')) {
      context.handle(
        _gatewayInstanceIdMeta,
        gatewayInstanceId.isAcceptableOrUnknown(
          data['gateway_instance_id']!,
          _gatewayInstanceIdMeta,
        ),
      );
    }
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    }
    if (data.containsKey('pinned')) {
      context.handle(
        _pinnedMeta,
        pinned.isAcceptableOrUnknown(data['pinned']!, _pinnedMeta),
      );
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {hostId};
  @override
  HostProfileRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return HostProfileRow(
      hostId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}host_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      mode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mode'],
      )!,
      lanBaseUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lan_base_url'],
      ),
      publicBaseUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}public_base_url'],
      ),
      activeBaseUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}active_base_url'],
      ),
      gatewayInstanceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}gateway_instance_id'],
      ),
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      ),
      pinned: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}pinned'],
      )!,
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $HostProfilesTable createAlias(String alias) {
    return $HostProfilesTable(attachedDatabase, alias);
  }
}

class HostProfileRow extends DataClass implements Insertable<HostProfileRow> {
  final String hostId;
  final String name;

  /// `gateway` 或 `direct`。
  final String mode;
  final String? lanBaseUrl;
  final String? publicBaseUrl;
  final String? activeBaseUrl;
  final String? gatewayInstanceId;
  final String? serverId;
  final bool pinned;
  final bool enabled;
  final int createdAtMs;
  final int updatedAtMs;
  const HostProfileRow({
    required this.hostId,
    required this.name,
    required this.mode,
    this.lanBaseUrl,
    this.publicBaseUrl,
    this.activeBaseUrl,
    this.gatewayInstanceId,
    this.serverId,
    required this.pinned,
    required this.enabled,
    required this.createdAtMs,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['host_id'] = Variable<String>(hostId);
    map['name'] = Variable<String>(name);
    map['mode'] = Variable<String>(mode);
    if (!nullToAbsent || lanBaseUrl != null) {
      map['lan_base_url'] = Variable<String>(lanBaseUrl);
    }
    if (!nullToAbsent || publicBaseUrl != null) {
      map['public_base_url'] = Variable<String>(publicBaseUrl);
    }
    if (!nullToAbsent || activeBaseUrl != null) {
      map['active_base_url'] = Variable<String>(activeBaseUrl);
    }
    if (!nullToAbsent || gatewayInstanceId != null) {
      map['gateway_instance_id'] = Variable<String>(gatewayInstanceId);
    }
    if (!nullToAbsent || serverId != null) {
      map['server_id'] = Variable<String>(serverId);
    }
    map['pinned'] = Variable<bool>(pinned);
    map['enabled'] = Variable<bool>(enabled);
    map['created_at_ms'] = Variable<int>(createdAtMs);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  HostProfilesCompanion toCompanion(bool nullToAbsent) {
    return HostProfilesCompanion(
      hostId: Value(hostId),
      name: Value(name),
      mode: Value(mode),
      lanBaseUrl: lanBaseUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(lanBaseUrl),
      publicBaseUrl: publicBaseUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(publicBaseUrl),
      activeBaseUrl: activeBaseUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(activeBaseUrl),
      gatewayInstanceId: gatewayInstanceId == null && nullToAbsent
          ? const Value.absent()
          : Value(gatewayInstanceId),
      serverId: serverId == null && nullToAbsent
          ? const Value.absent()
          : Value(serverId),
      pinned: Value(pinned),
      enabled: Value(enabled),
      createdAtMs: Value(createdAtMs),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory HostProfileRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return HostProfileRow(
      hostId: serializer.fromJson<String>(json['hostId']),
      name: serializer.fromJson<String>(json['name']),
      mode: serializer.fromJson<String>(json['mode']),
      lanBaseUrl: serializer.fromJson<String?>(json['lanBaseUrl']),
      publicBaseUrl: serializer.fromJson<String?>(json['publicBaseUrl']),
      activeBaseUrl: serializer.fromJson<String?>(json['activeBaseUrl']),
      gatewayInstanceId: serializer.fromJson<String?>(
        json['gatewayInstanceId'],
      ),
      serverId: serializer.fromJson<String?>(json['serverId']),
      pinned: serializer.fromJson<bool>(json['pinned']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'hostId': serializer.toJson<String>(hostId),
      'name': serializer.toJson<String>(name),
      'mode': serializer.toJson<String>(mode),
      'lanBaseUrl': serializer.toJson<String?>(lanBaseUrl),
      'publicBaseUrl': serializer.toJson<String?>(publicBaseUrl),
      'activeBaseUrl': serializer.toJson<String?>(activeBaseUrl),
      'gatewayInstanceId': serializer.toJson<String?>(gatewayInstanceId),
      'serverId': serializer.toJson<String?>(serverId),
      'pinned': serializer.toJson<bool>(pinned),
      'enabled': serializer.toJson<bool>(enabled),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  HostProfileRow copyWith({
    String? hostId,
    String? name,
    String? mode,
    Value<String?> lanBaseUrl = const Value.absent(),
    Value<String?> publicBaseUrl = const Value.absent(),
    Value<String?> activeBaseUrl = const Value.absent(),
    Value<String?> gatewayInstanceId = const Value.absent(),
    Value<String?> serverId = const Value.absent(),
    bool? pinned,
    bool? enabled,
    int? createdAtMs,
    int? updatedAtMs,
  }) => HostProfileRow(
    hostId: hostId ?? this.hostId,
    name: name ?? this.name,
    mode: mode ?? this.mode,
    lanBaseUrl: lanBaseUrl.present ? lanBaseUrl.value : this.lanBaseUrl,
    publicBaseUrl: publicBaseUrl.present
        ? publicBaseUrl.value
        : this.publicBaseUrl,
    activeBaseUrl: activeBaseUrl.present
        ? activeBaseUrl.value
        : this.activeBaseUrl,
    gatewayInstanceId: gatewayInstanceId.present
        ? gatewayInstanceId.value
        : this.gatewayInstanceId,
    serverId: serverId.present ? serverId.value : this.serverId,
    pinned: pinned ?? this.pinned,
    enabled: enabled ?? this.enabled,
    createdAtMs: createdAtMs ?? this.createdAtMs,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  HostProfileRow copyWithCompanion(HostProfilesCompanion data) {
    return HostProfileRow(
      hostId: data.hostId.present ? data.hostId.value : this.hostId,
      name: data.name.present ? data.name.value : this.name,
      mode: data.mode.present ? data.mode.value : this.mode,
      lanBaseUrl: data.lanBaseUrl.present
          ? data.lanBaseUrl.value
          : this.lanBaseUrl,
      publicBaseUrl: data.publicBaseUrl.present
          ? data.publicBaseUrl.value
          : this.publicBaseUrl,
      activeBaseUrl: data.activeBaseUrl.present
          ? data.activeBaseUrl.value
          : this.activeBaseUrl,
      gatewayInstanceId: data.gatewayInstanceId.present
          ? data.gatewayInstanceId.value
          : this.gatewayInstanceId,
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      pinned: data.pinned.present ? data.pinned.value : this.pinned,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('HostProfileRow(')
          ..write('hostId: $hostId, ')
          ..write('name: $name, ')
          ..write('mode: $mode, ')
          ..write('lanBaseUrl: $lanBaseUrl, ')
          ..write('publicBaseUrl: $publicBaseUrl, ')
          ..write('activeBaseUrl: $activeBaseUrl, ')
          ..write('gatewayInstanceId: $gatewayInstanceId, ')
          ..write('serverId: $serverId, ')
          ..write('pinned: $pinned, ')
          ..write('enabled: $enabled, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    hostId,
    name,
    mode,
    lanBaseUrl,
    publicBaseUrl,
    activeBaseUrl,
    gatewayInstanceId,
    serverId,
    pinned,
    enabled,
    createdAtMs,
    updatedAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is HostProfileRow &&
          other.hostId == this.hostId &&
          other.name == this.name &&
          other.mode == this.mode &&
          other.lanBaseUrl == this.lanBaseUrl &&
          other.publicBaseUrl == this.publicBaseUrl &&
          other.activeBaseUrl == this.activeBaseUrl &&
          other.gatewayInstanceId == this.gatewayInstanceId &&
          other.serverId == this.serverId &&
          other.pinned == this.pinned &&
          other.enabled == this.enabled &&
          other.createdAtMs == this.createdAtMs &&
          other.updatedAtMs == this.updatedAtMs);
}

class HostProfilesCompanion extends UpdateCompanion<HostProfileRow> {
  final Value<String> hostId;
  final Value<String> name;
  final Value<String> mode;
  final Value<String?> lanBaseUrl;
  final Value<String?> publicBaseUrl;
  final Value<String?> activeBaseUrl;
  final Value<String?> gatewayInstanceId;
  final Value<String?> serverId;
  final Value<bool> pinned;
  final Value<bool> enabled;
  final Value<int> createdAtMs;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const HostProfilesCompanion({
    this.hostId = const Value.absent(),
    this.name = const Value.absent(),
    this.mode = const Value.absent(),
    this.lanBaseUrl = const Value.absent(),
    this.publicBaseUrl = const Value.absent(),
    this.activeBaseUrl = const Value.absent(),
    this.gatewayInstanceId = const Value.absent(),
    this.serverId = const Value.absent(),
    this.pinned = const Value.absent(),
    this.enabled = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  HostProfilesCompanion.insert({
    required String hostId,
    required String name,
    required String mode,
    this.lanBaseUrl = const Value.absent(),
    this.publicBaseUrl = const Value.absent(),
    this.activeBaseUrl = const Value.absent(),
    this.gatewayInstanceId = const Value.absent(),
    this.serverId = const Value.absent(),
    this.pinned = const Value.absent(),
    this.enabled = const Value.absent(),
    required int createdAtMs,
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : hostId = Value(hostId),
       name = Value(name),
       mode = Value(mode),
       createdAtMs = Value(createdAtMs),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<HostProfileRow> custom({
    Expression<String>? hostId,
    Expression<String>? name,
    Expression<String>? mode,
    Expression<String>? lanBaseUrl,
    Expression<String>? publicBaseUrl,
    Expression<String>? activeBaseUrl,
    Expression<String>? gatewayInstanceId,
    Expression<String>? serverId,
    Expression<bool>? pinned,
    Expression<bool>? enabled,
    Expression<int>? createdAtMs,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (hostId != null) 'host_id': hostId,
      if (name != null) 'name': name,
      if (mode != null) 'mode': mode,
      if (lanBaseUrl != null) 'lan_base_url': lanBaseUrl,
      if (publicBaseUrl != null) 'public_base_url': publicBaseUrl,
      if (activeBaseUrl != null) 'active_base_url': activeBaseUrl,
      if (gatewayInstanceId != null) 'gateway_instance_id': gatewayInstanceId,
      if (serverId != null) 'server_id': serverId,
      if (pinned != null) 'pinned': pinned,
      if (enabled != null) 'enabled': enabled,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  HostProfilesCompanion copyWith({
    Value<String>? hostId,
    Value<String>? name,
    Value<String>? mode,
    Value<String?>? lanBaseUrl,
    Value<String?>? publicBaseUrl,
    Value<String?>? activeBaseUrl,
    Value<String?>? gatewayInstanceId,
    Value<String?>? serverId,
    Value<bool>? pinned,
    Value<bool>? enabled,
    Value<int>? createdAtMs,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return HostProfilesCompanion(
      hostId: hostId ?? this.hostId,
      name: name ?? this.name,
      mode: mode ?? this.mode,
      lanBaseUrl: lanBaseUrl ?? this.lanBaseUrl,
      publicBaseUrl: publicBaseUrl ?? this.publicBaseUrl,
      activeBaseUrl: activeBaseUrl ?? this.activeBaseUrl,
      gatewayInstanceId: gatewayInstanceId ?? this.gatewayInstanceId,
      serverId: serverId ?? this.serverId,
      pinned: pinned ?? this.pinned,
      enabled: enabled ?? this.enabled,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (hostId.present) {
      map['host_id'] = Variable<String>(hostId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (mode.present) {
      map['mode'] = Variable<String>(mode.value);
    }
    if (lanBaseUrl.present) {
      map['lan_base_url'] = Variable<String>(lanBaseUrl.value);
    }
    if (publicBaseUrl.present) {
      map['public_base_url'] = Variable<String>(publicBaseUrl.value);
    }
    if (activeBaseUrl.present) {
      map['active_base_url'] = Variable<String>(activeBaseUrl.value);
    }
    if (gatewayInstanceId.present) {
      map['gateway_instance_id'] = Variable<String>(gatewayInstanceId.value);
    }
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (pinned.present) {
      map['pinned'] = Variable<bool>(pinned.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HostProfilesCompanion(')
          ..write('hostId: $hostId, ')
          ..write('name: $name, ')
          ..write('mode: $mode, ')
          ..write('lanBaseUrl: $lanBaseUrl, ')
          ..write('publicBaseUrl: $publicBaseUrl, ')
          ..write('activeBaseUrl: $activeBaseUrl, ')
          ..write('gatewayInstanceId: $gatewayInstanceId, ')
          ..write('serverId: $serverId, ')
          ..write('pinned: $pinned, ')
          ..write('enabled: $enabled, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ComposerStatesTable extends ComposerStates
    with TableInfo<$ComposerStatesTable, ComposerStateRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ComposerStatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _hostIdMeta = const VerificationMeta('hostId');
  @override
  late final GeneratedColumn<String> hostId = GeneratedColumn<String>(
    'host_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ownerUserKeyMeta = const VerificationMeta(
    'ownerUserKey',
  );
  @override
  late final GeneratedColumn<String> ownerUserKey = GeneratedColumn<String>(
    'owner_user_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scopeKeyMeta = const VerificationMeta(
    'scopeKey',
  );
  @override
  late final GeneratedColumn<String> scopeKey = GeneratedColumn<String>(
    'scope_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _roomKeyMeta = const VerificationMeta(
    'roomKey',
  );
  @override
  late final GeneratedColumn<String> roomKey = GeneratedColumn<String>(
    'room_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _snapshotBlobMeta = const VerificationMeta(
    'snapshotBlob',
  );
  @override
  late final GeneratedColumn<Uint8List> snapshotBlob =
      GeneratedColumn<Uint8List>(
        'snapshot_blob',
        aliasedName,
        false,
        type: DriftSqlType.blob,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _plainTextPreviewMeta = const VerificationMeta(
    'plainTextPreview',
  );
  @override
  late final GeneratedColumn<String> plainTextPreview = GeneratedColumn<String>(
    'plain_text_preview',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _selectionBaseMeta = const VerificationMeta(
    'selectionBase',
  );
  @override
  late final GeneratedColumn<int> selectionBase = GeneratedColumn<int>(
    'selection_base',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _selectionExtentMeta = const VerificationMeta(
    'selectionExtent',
  );
  @override
  late final GeneratedColumn<int> selectionExtent = GeneratedColumn<int>(
    'selection_extent',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _stagedAttachmentsJsonMeta =
      const VerificationMeta('stagedAttachmentsJson');
  @override
  late final GeneratedColumn<String> stagedAttachmentsJson =
      GeneratedColumn<String>(
        'staged_attachments_json',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _stagedConfigJsonMeta = const VerificationMeta(
    'stagedConfigJson',
  );
  @override
  late final GeneratedColumn<String> stagedConfigJson = GeneratedColumn<String>(
    'staged_config_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _modeMeta = const VerificationMeta('mode');
  @override
  late final GeneratedColumn<String> mode = GeneratedColumn<String>(
    'mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('personal'),
  );
  static const VerificationMeta _pendingRemoteMeta = const VerificationMeta(
    'pendingRemote',
  );
  @override
  late final GeneratedColumn<bool> pendingRemote = GeneratedColumn<bool>(
    'pending_remote',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("pending_remote" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _archivedBoundSessionIdMeta =
      const VerificationMeta('archivedBoundSessionId');
  @override
  late final GeneratedColumn<String> archivedBoundSessionId =
      GeneratedColumn<String>(
        'archived_bound_session_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _localRevMeta = const VerificationMeta(
    'localRev',
  );
  @override
  late final GeneratedColumn<int> localRev = GeneratedColumn<int>(
    'local_rev',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    hostId,
    ownerUserKey,
    scopeKey,
    roomKey,
    snapshotBlob,
    plainTextPreview,
    selectionBase,
    selectionExtent,
    stagedAttachmentsJson,
    stagedConfigJson,
    mode,
    pendingRemote,
    archivedBoundSessionId,
    createdAtMs,
    updatedAtMs,
    localRev,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'composer_states';
  @override
  VerificationContext validateIntegrity(
    Insertable<ComposerStateRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('host_id')) {
      context.handle(
        _hostIdMeta,
        hostId.isAcceptableOrUnknown(data['host_id']!, _hostIdMeta),
      );
    } else if (isInserting) {
      context.missing(_hostIdMeta);
    }
    if (data.containsKey('owner_user_key')) {
      context.handle(
        _ownerUserKeyMeta,
        ownerUserKey.isAcceptableOrUnknown(
          data['owner_user_key']!,
          _ownerUserKeyMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_ownerUserKeyMeta);
    }
    if (data.containsKey('scope_key')) {
      context.handle(
        _scopeKeyMeta,
        scopeKey.isAcceptableOrUnknown(data['scope_key']!, _scopeKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_scopeKeyMeta);
    }
    if (data.containsKey('room_key')) {
      context.handle(
        _roomKeyMeta,
        roomKey.isAcceptableOrUnknown(data['room_key']!, _roomKeyMeta),
      );
    }
    if (data.containsKey('snapshot_blob')) {
      context.handle(
        _snapshotBlobMeta,
        snapshotBlob.isAcceptableOrUnknown(
          data['snapshot_blob']!,
          _snapshotBlobMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_snapshotBlobMeta);
    }
    if (data.containsKey('plain_text_preview')) {
      context.handle(
        _plainTextPreviewMeta,
        plainTextPreview.isAcceptableOrUnknown(
          data['plain_text_preview']!,
          _plainTextPreviewMeta,
        ),
      );
    }
    if (data.containsKey('selection_base')) {
      context.handle(
        _selectionBaseMeta,
        selectionBase.isAcceptableOrUnknown(
          data['selection_base']!,
          _selectionBaseMeta,
        ),
      );
    }
    if (data.containsKey('selection_extent')) {
      context.handle(
        _selectionExtentMeta,
        selectionExtent.isAcceptableOrUnknown(
          data['selection_extent']!,
          _selectionExtentMeta,
        ),
      );
    }
    if (data.containsKey('staged_attachments_json')) {
      context.handle(
        _stagedAttachmentsJsonMeta,
        stagedAttachmentsJson.isAcceptableOrUnknown(
          data['staged_attachments_json']!,
          _stagedAttachmentsJsonMeta,
        ),
      );
    }
    if (data.containsKey('staged_config_json')) {
      context.handle(
        _stagedConfigJsonMeta,
        stagedConfigJson.isAcceptableOrUnknown(
          data['staged_config_json']!,
          _stagedConfigJsonMeta,
        ),
      );
    }
    if (data.containsKey('mode')) {
      context.handle(
        _modeMeta,
        mode.isAcceptableOrUnknown(data['mode']!, _modeMeta),
      );
    }
    if (data.containsKey('pending_remote')) {
      context.handle(
        _pendingRemoteMeta,
        pendingRemote.isAcceptableOrUnknown(
          data['pending_remote']!,
          _pendingRemoteMeta,
        ),
      );
    }
    if (data.containsKey('archived_bound_session_id')) {
      context.handle(
        _archivedBoundSessionIdMeta,
        archivedBoundSessionId.isAcceptableOrUnknown(
          data['archived_bound_session_id']!,
          _archivedBoundSessionIdMeta,
        ),
      );
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    if (data.containsKey('local_rev')) {
      context.handle(
        _localRevMeta,
        localRev.isAcceptableOrUnknown(data['local_rev']!, _localRevMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {hostId, ownerUserKey, scopeKey};
  @override
  ComposerStateRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ComposerStateRow(
      hostId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}host_id'],
      )!,
      ownerUserKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_user_key'],
      )!,
      scopeKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scope_key'],
      )!,
      roomKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}room_key'],
      )!,
      snapshotBlob: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}snapshot_blob'],
      )!,
      plainTextPreview: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}plain_text_preview'],
      )!,
      selectionBase: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}selection_base'],
      ),
      selectionExtent: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}selection_extent'],
      ),
      stagedAttachmentsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}staged_attachments_json'],
      ),
      stagedConfigJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}staged_config_json'],
      ),
      mode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mode'],
      )!,
      pendingRemote: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}pending_remote'],
      )!,
      archivedBoundSessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}archived_bound_session_id'],
      ),
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
      localRev: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}local_rev'],
      )!,
    );
  }

  @override
  $ComposerStatesTable createAlias(String alias) {
    return $ComposerStatesTable(attachedDatabase, alias);
  }
}

class ComposerStateRow extends DataClass
    implements Insertable<ComposerStateRow> {
  final String hostId;
  final String ownerUserKey;
  final String scopeKey;

  /// 对应 Gateway CRDT 房间键：`personal:{user_id}:{scope_key}` /
  /// `shared:{scope_key}`。
  final String roomKey;
  final Uint8List snapshotBlob;
  final String plainTextPreview;
  final int? selectionBase;
  final int? selectionExtent;
  final String? stagedAttachmentsJson;
  final String? stagedConfigJson;

  /// `personal` 或 `shared`。
  final String mode;

  /// 是否有尚未同步/确认到 Gateway 的本地增量 update。
  final bool pendingRemote;

  /// 异地发送绑定正式会话后的归档标记（PLAN §6.4(G)(4)）。
  /// 非空表示该 `n:{workspace_id}:{draft_ulid}` 草稿已被合并到该正式会话，
  /// 不再单独出现在草稿列表，但不物理删除行。
  final String? archivedBoundSessionId;
  final int createdAtMs;
  final int updatedAtMs;
  final int localRev;
  const ComposerStateRow({
    required this.hostId,
    required this.ownerUserKey,
    required this.scopeKey,
    required this.roomKey,
    required this.snapshotBlob,
    required this.plainTextPreview,
    this.selectionBase,
    this.selectionExtent,
    this.stagedAttachmentsJson,
    this.stagedConfigJson,
    required this.mode,
    required this.pendingRemote,
    this.archivedBoundSessionId,
    required this.createdAtMs,
    required this.updatedAtMs,
    required this.localRev,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['host_id'] = Variable<String>(hostId);
    map['owner_user_key'] = Variable<String>(ownerUserKey);
    map['scope_key'] = Variable<String>(scopeKey);
    map['room_key'] = Variable<String>(roomKey);
    map['snapshot_blob'] = Variable<Uint8List>(snapshotBlob);
    map['plain_text_preview'] = Variable<String>(plainTextPreview);
    if (!nullToAbsent || selectionBase != null) {
      map['selection_base'] = Variable<int>(selectionBase);
    }
    if (!nullToAbsent || selectionExtent != null) {
      map['selection_extent'] = Variable<int>(selectionExtent);
    }
    if (!nullToAbsent || stagedAttachmentsJson != null) {
      map['staged_attachments_json'] = Variable<String>(stagedAttachmentsJson);
    }
    if (!nullToAbsent || stagedConfigJson != null) {
      map['staged_config_json'] = Variable<String>(stagedConfigJson);
    }
    map['mode'] = Variable<String>(mode);
    map['pending_remote'] = Variable<bool>(pendingRemote);
    if (!nullToAbsent || archivedBoundSessionId != null) {
      map['archived_bound_session_id'] = Variable<String>(
        archivedBoundSessionId,
      );
    }
    map['created_at_ms'] = Variable<int>(createdAtMs);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    map['local_rev'] = Variable<int>(localRev);
    return map;
  }

  ComposerStatesCompanion toCompanion(bool nullToAbsent) {
    return ComposerStatesCompanion(
      hostId: Value(hostId),
      ownerUserKey: Value(ownerUserKey),
      scopeKey: Value(scopeKey),
      roomKey: Value(roomKey),
      snapshotBlob: Value(snapshotBlob),
      plainTextPreview: Value(plainTextPreview),
      selectionBase: selectionBase == null && nullToAbsent
          ? const Value.absent()
          : Value(selectionBase),
      selectionExtent: selectionExtent == null && nullToAbsent
          ? const Value.absent()
          : Value(selectionExtent),
      stagedAttachmentsJson: stagedAttachmentsJson == null && nullToAbsent
          ? const Value.absent()
          : Value(stagedAttachmentsJson),
      stagedConfigJson: stagedConfigJson == null && nullToAbsent
          ? const Value.absent()
          : Value(stagedConfigJson),
      mode: Value(mode),
      pendingRemote: Value(pendingRemote),
      archivedBoundSessionId: archivedBoundSessionId == null && nullToAbsent
          ? const Value.absent()
          : Value(archivedBoundSessionId),
      createdAtMs: Value(createdAtMs),
      updatedAtMs: Value(updatedAtMs),
      localRev: Value(localRev),
    );
  }

  factory ComposerStateRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ComposerStateRow(
      hostId: serializer.fromJson<String>(json['hostId']),
      ownerUserKey: serializer.fromJson<String>(json['ownerUserKey']),
      scopeKey: serializer.fromJson<String>(json['scopeKey']),
      roomKey: serializer.fromJson<String>(json['roomKey']),
      snapshotBlob: serializer.fromJson<Uint8List>(json['snapshotBlob']),
      plainTextPreview: serializer.fromJson<String>(json['plainTextPreview']),
      selectionBase: serializer.fromJson<int?>(json['selectionBase']),
      selectionExtent: serializer.fromJson<int?>(json['selectionExtent']),
      stagedAttachmentsJson: serializer.fromJson<String?>(
        json['stagedAttachmentsJson'],
      ),
      stagedConfigJson: serializer.fromJson<String?>(json['stagedConfigJson']),
      mode: serializer.fromJson<String>(json['mode']),
      pendingRemote: serializer.fromJson<bool>(json['pendingRemote']),
      archivedBoundSessionId: serializer.fromJson<String?>(
        json['archivedBoundSessionId'],
      ),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
      localRev: serializer.fromJson<int>(json['localRev']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'hostId': serializer.toJson<String>(hostId),
      'ownerUserKey': serializer.toJson<String>(ownerUserKey),
      'scopeKey': serializer.toJson<String>(scopeKey),
      'roomKey': serializer.toJson<String>(roomKey),
      'snapshotBlob': serializer.toJson<Uint8List>(snapshotBlob),
      'plainTextPreview': serializer.toJson<String>(plainTextPreview),
      'selectionBase': serializer.toJson<int?>(selectionBase),
      'selectionExtent': serializer.toJson<int?>(selectionExtent),
      'stagedAttachmentsJson': serializer.toJson<String?>(
        stagedAttachmentsJson,
      ),
      'stagedConfigJson': serializer.toJson<String?>(stagedConfigJson),
      'mode': serializer.toJson<String>(mode),
      'pendingRemote': serializer.toJson<bool>(pendingRemote),
      'archivedBoundSessionId': serializer.toJson<String?>(
        archivedBoundSessionId,
      ),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
      'localRev': serializer.toJson<int>(localRev),
    };
  }

  ComposerStateRow copyWith({
    String? hostId,
    String? ownerUserKey,
    String? scopeKey,
    String? roomKey,
    Uint8List? snapshotBlob,
    String? plainTextPreview,
    Value<int?> selectionBase = const Value.absent(),
    Value<int?> selectionExtent = const Value.absent(),
    Value<String?> stagedAttachmentsJson = const Value.absent(),
    Value<String?> stagedConfigJson = const Value.absent(),
    String? mode,
    bool? pendingRemote,
    Value<String?> archivedBoundSessionId = const Value.absent(),
    int? createdAtMs,
    int? updatedAtMs,
    int? localRev,
  }) => ComposerStateRow(
    hostId: hostId ?? this.hostId,
    ownerUserKey: ownerUserKey ?? this.ownerUserKey,
    scopeKey: scopeKey ?? this.scopeKey,
    roomKey: roomKey ?? this.roomKey,
    snapshotBlob: snapshotBlob ?? this.snapshotBlob,
    plainTextPreview: plainTextPreview ?? this.plainTextPreview,
    selectionBase: selectionBase.present
        ? selectionBase.value
        : this.selectionBase,
    selectionExtent: selectionExtent.present
        ? selectionExtent.value
        : this.selectionExtent,
    stagedAttachmentsJson: stagedAttachmentsJson.present
        ? stagedAttachmentsJson.value
        : this.stagedAttachmentsJson,
    stagedConfigJson: stagedConfigJson.present
        ? stagedConfigJson.value
        : this.stagedConfigJson,
    mode: mode ?? this.mode,
    pendingRemote: pendingRemote ?? this.pendingRemote,
    archivedBoundSessionId: archivedBoundSessionId.present
        ? archivedBoundSessionId.value
        : this.archivedBoundSessionId,
    createdAtMs: createdAtMs ?? this.createdAtMs,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    localRev: localRev ?? this.localRev,
  );
  ComposerStateRow copyWithCompanion(ComposerStatesCompanion data) {
    return ComposerStateRow(
      hostId: data.hostId.present ? data.hostId.value : this.hostId,
      ownerUserKey: data.ownerUserKey.present
          ? data.ownerUserKey.value
          : this.ownerUserKey,
      scopeKey: data.scopeKey.present ? data.scopeKey.value : this.scopeKey,
      roomKey: data.roomKey.present ? data.roomKey.value : this.roomKey,
      snapshotBlob: data.snapshotBlob.present
          ? data.snapshotBlob.value
          : this.snapshotBlob,
      plainTextPreview: data.plainTextPreview.present
          ? data.plainTextPreview.value
          : this.plainTextPreview,
      selectionBase: data.selectionBase.present
          ? data.selectionBase.value
          : this.selectionBase,
      selectionExtent: data.selectionExtent.present
          ? data.selectionExtent.value
          : this.selectionExtent,
      stagedAttachmentsJson: data.stagedAttachmentsJson.present
          ? data.stagedAttachmentsJson.value
          : this.stagedAttachmentsJson,
      stagedConfigJson: data.stagedConfigJson.present
          ? data.stagedConfigJson.value
          : this.stagedConfigJson,
      mode: data.mode.present ? data.mode.value : this.mode,
      pendingRemote: data.pendingRemote.present
          ? data.pendingRemote.value
          : this.pendingRemote,
      archivedBoundSessionId: data.archivedBoundSessionId.present
          ? data.archivedBoundSessionId.value
          : this.archivedBoundSessionId,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
      localRev: data.localRev.present ? data.localRev.value : this.localRev,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ComposerStateRow(')
          ..write('hostId: $hostId, ')
          ..write('ownerUserKey: $ownerUserKey, ')
          ..write('scopeKey: $scopeKey, ')
          ..write('roomKey: $roomKey, ')
          ..write('snapshotBlob: $snapshotBlob, ')
          ..write('plainTextPreview: $plainTextPreview, ')
          ..write('selectionBase: $selectionBase, ')
          ..write('selectionExtent: $selectionExtent, ')
          ..write('stagedAttachmentsJson: $stagedAttachmentsJson, ')
          ..write('stagedConfigJson: $stagedConfigJson, ')
          ..write('mode: $mode, ')
          ..write('pendingRemote: $pendingRemote, ')
          ..write('archivedBoundSessionId: $archivedBoundSessionId, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('localRev: $localRev')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    hostId,
    ownerUserKey,
    scopeKey,
    roomKey,
    $driftBlobEquality.hash(snapshotBlob),
    plainTextPreview,
    selectionBase,
    selectionExtent,
    stagedAttachmentsJson,
    stagedConfigJson,
    mode,
    pendingRemote,
    archivedBoundSessionId,
    createdAtMs,
    updatedAtMs,
    localRev,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ComposerStateRow &&
          other.hostId == this.hostId &&
          other.ownerUserKey == this.ownerUserKey &&
          other.scopeKey == this.scopeKey &&
          other.roomKey == this.roomKey &&
          $driftBlobEquality.equals(other.snapshotBlob, this.snapshotBlob) &&
          other.plainTextPreview == this.plainTextPreview &&
          other.selectionBase == this.selectionBase &&
          other.selectionExtent == this.selectionExtent &&
          other.stagedAttachmentsJson == this.stagedAttachmentsJson &&
          other.stagedConfigJson == this.stagedConfigJson &&
          other.mode == this.mode &&
          other.pendingRemote == this.pendingRemote &&
          other.archivedBoundSessionId == this.archivedBoundSessionId &&
          other.createdAtMs == this.createdAtMs &&
          other.updatedAtMs == this.updatedAtMs &&
          other.localRev == this.localRev);
}

class ComposerStatesCompanion extends UpdateCompanion<ComposerStateRow> {
  final Value<String> hostId;
  final Value<String> ownerUserKey;
  final Value<String> scopeKey;
  final Value<String> roomKey;
  final Value<Uint8List> snapshotBlob;
  final Value<String> plainTextPreview;
  final Value<int?> selectionBase;
  final Value<int?> selectionExtent;
  final Value<String?> stagedAttachmentsJson;
  final Value<String?> stagedConfigJson;
  final Value<String> mode;
  final Value<bool> pendingRemote;
  final Value<String?> archivedBoundSessionId;
  final Value<int> createdAtMs;
  final Value<int> updatedAtMs;
  final Value<int> localRev;
  final Value<int> rowid;
  const ComposerStatesCompanion({
    this.hostId = const Value.absent(),
    this.ownerUserKey = const Value.absent(),
    this.scopeKey = const Value.absent(),
    this.roomKey = const Value.absent(),
    this.snapshotBlob = const Value.absent(),
    this.plainTextPreview = const Value.absent(),
    this.selectionBase = const Value.absent(),
    this.selectionExtent = const Value.absent(),
    this.stagedAttachmentsJson = const Value.absent(),
    this.stagedConfigJson = const Value.absent(),
    this.mode = const Value.absent(),
    this.pendingRemote = const Value.absent(),
    this.archivedBoundSessionId = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.localRev = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ComposerStatesCompanion.insert({
    required String hostId,
    required String ownerUserKey,
    required String scopeKey,
    this.roomKey = const Value.absent(),
    required Uint8List snapshotBlob,
    this.plainTextPreview = const Value.absent(),
    this.selectionBase = const Value.absent(),
    this.selectionExtent = const Value.absent(),
    this.stagedAttachmentsJson = const Value.absent(),
    this.stagedConfigJson = const Value.absent(),
    this.mode = const Value.absent(),
    this.pendingRemote = const Value.absent(),
    this.archivedBoundSessionId = const Value.absent(),
    required int createdAtMs,
    required int updatedAtMs,
    this.localRev = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : hostId = Value(hostId),
       ownerUserKey = Value(ownerUserKey),
       scopeKey = Value(scopeKey),
       snapshotBlob = Value(snapshotBlob),
       createdAtMs = Value(createdAtMs),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<ComposerStateRow> custom({
    Expression<String>? hostId,
    Expression<String>? ownerUserKey,
    Expression<String>? scopeKey,
    Expression<String>? roomKey,
    Expression<Uint8List>? snapshotBlob,
    Expression<String>? plainTextPreview,
    Expression<int>? selectionBase,
    Expression<int>? selectionExtent,
    Expression<String>? stagedAttachmentsJson,
    Expression<String>? stagedConfigJson,
    Expression<String>? mode,
    Expression<bool>? pendingRemote,
    Expression<String>? archivedBoundSessionId,
    Expression<int>? createdAtMs,
    Expression<int>? updatedAtMs,
    Expression<int>? localRev,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (hostId != null) 'host_id': hostId,
      if (ownerUserKey != null) 'owner_user_key': ownerUserKey,
      if (scopeKey != null) 'scope_key': scopeKey,
      if (roomKey != null) 'room_key': roomKey,
      if (snapshotBlob != null) 'snapshot_blob': snapshotBlob,
      if (plainTextPreview != null) 'plain_text_preview': plainTextPreview,
      if (selectionBase != null) 'selection_base': selectionBase,
      if (selectionExtent != null) 'selection_extent': selectionExtent,
      if (stagedAttachmentsJson != null)
        'staged_attachments_json': stagedAttachmentsJson,
      if (stagedConfigJson != null) 'staged_config_json': stagedConfigJson,
      if (mode != null) 'mode': mode,
      if (pendingRemote != null) 'pending_remote': pendingRemote,
      if (archivedBoundSessionId != null)
        'archived_bound_session_id': archivedBoundSessionId,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (localRev != null) 'local_rev': localRev,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ComposerStatesCompanion copyWith({
    Value<String>? hostId,
    Value<String>? ownerUserKey,
    Value<String>? scopeKey,
    Value<String>? roomKey,
    Value<Uint8List>? snapshotBlob,
    Value<String>? plainTextPreview,
    Value<int?>? selectionBase,
    Value<int?>? selectionExtent,
    Value<String?>? stagedAttachmentsJson,
    Value<String?>? stagedConfigJson,
    Value<String>? mode,
    Value<bool>? pendingRemote,
    Value<String?>? archivedBoundSessionId,
    Value<int>? createdAtMs,
    Value<int>? updatedAtMs,
    Value<int>? localRev,
    Value<int>? rowid,
  }) {
    return ComposerStatesCompanion(
      hostId: hostId ?? this.hostId,
      ownerUserKey: ownerUserKey ?? this.ownerUserKey,
      scopeKey: scopeKey ?? this.scopeKey,
      roomKey: roomKey ?? this.roomKey,
      snapshotBlob: snapshotBlob ?? this.snapshotBlob,
      plainTextPreview: plainTextPreview ?? this.plainTextPreview,
      selectionBase: selectionBase ?? this.selectionBase,
      selectionExtent: selectionExtent ?? this.selectionExtent,
      stagedAttachmentsJson:
          stagedAttachmentsJson ?? this.stagedAttachmentsJson,
      stagedConfigJson: stagedConfigJson ?? this.stagedConfigJson,
      mode: mode ?? this.mode,
      pendingRemote: pendingRemote ?? this.pendingRemote,
      archivedBoundSessionId:
          archivedBoundSessionId ?? this.archivedBoundSessionId,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      localRev: localRev ?? this.localRev,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (hostId.present) {
      map['host_id'] = Variable<String>(hostId.value);
    }
    if (ownerUserKey.present) {
      map['owner_user_key'] = Variable<String>(ownerUserKey.value);
    }
    if (scopeKey.present) {
      map['scope_key'] = Variable<String>(scopeKey.value);
    }
    if (roomKey.present) {
      map['room_key'] = Variable<String>(roomKey.value);
    }
    if (snapshotBlob.present) {
      map['snapshot_blob'] = Variable<Uint8List>(snapshotBlob.value);
    }
    if (plainTextPreview.present) {
      map['plain_text_preview'] = Variable<String>(plainTextPreview.value);
    }
    if (selectionBase.present) {
      map['selection_base'] = Variable<int>(selectionBase.value);
    }
    if (selectionExtent.present) {
      map['selection_extent'] = Variable<int>(selectionExtent.value);
    }
    if (stagedAttachmentsJson.present) {
      map['staged_attachments_json'] = Variable<String>(
        stagedAttachmentsJson.value,
      );
    }
    if (stagedConfigJson.present) {
      map['staged_config_json'] = Variable<String>(stagedConfigJson.value);
    }
    if (mode.present) {
      map['mode'] = Variable<String>(mode.value);
    }
    if (pendingRemote.present) {
      map['pending_remote'] = Variable<bool>(pendingRemote.value);
    }
    if (archivedBoundSessionId.present) {
      map['archived_bound_session_id'] = Variable<String>(
        archivedBoundSessionId.value,
      );
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (localRev.present) {
      map['local_rev'] = Variable<int>(localRev.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ComposerStatesCompanion(')
          ..write('hostId: $hostId, ')
          ..write('ownerUserKey: $ownerUserKey, ')
          ..write('scopeKey: $scopeKey, ')
          ..write('roomKey: $roomKey, ')
          ..write('snapshotBlob: $snapshotBlob, ')
          ..write('plainTextPreview: $plainTextPreview, ')
          ..write('selectionBase: $selectionBase, ')
          ..write('selectionExtent: $selectionExtent, ')
          ..write('stagedAttachmentsJson: $stagedAttachmentsJson, ')
          ..write('stagedConfigJson: $stagedConfigJson, ')
          ..write('mode: $mode, ')
          ..write('pendingRemote: $pendingRemote, ')
          ..write('archivedBoundSessionId: $archivedBoundSessionId, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('localRev: $localRev, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ComposerLocalUpdatesTable extends ComposerLocalUpdates
    with TableInfo<$ComposerLocalUpdatesTable, ComposerLocalUpdateRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ComposerLocalUpdatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _seqMeta = const VerificationMeta('seq');
  @override
  late final GeneratedColumn<int> seq = GeneratedColumn<int>(
    'seq',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _hostIdMeta = const VerificationMeta('hostId');
  @override
  late final GeneratedColumn<String> hostId = GeneratedColumn<String>(
    'host_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ownerUserKeyMeta = const VerificationMeta(
    'ownerUserKey',
  );
  @override
  late final GeneratedColumn<String> ownerUserKey = GeneratedColumn<String>(
    'owner_user_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scopeKeyMeta = const VerificationMeta(
    'scopeKey',
  );
  @override
  late final GeneratedColumn<String> scopeKey = GeneratedColumn<String>(
    'scope_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updateBlobMeta = const VerificationMeta(
    'updateBlob',
  );
  @override
  late final GeneratedColumn<Uint8List> updateBlob = GeneratedColumn<Uint8List>(
    'update_blob',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    seq,
    hostId,
    ownerUserKey,
    scopeKey,
    updateBlob,
    createdAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'composer_local_updates';
  @override
  VerificationContext validateIntegrity(
    Insertable<ComposerLocalUpdateRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('seq')) {
      context.handle(
        _seqMeta,
        seq.isAcceptableOrUnknown(data['seq']!, _seqMeta),
      );
    }
    if (data.containsKey('host_id')) {
      context.handle(
        _hostIdMeta,
        hostId.isAcceptableOrUnknown(data['host_id']!, _hostIdMeta),
      );
    } else if (isInserting) {
      context.missing(_hostIdMeta);
    }
    if (data.containsKey('owner_user_key')) {
      context.handle(
        _ownerUserKeyMeta,
        ownerUserKey.isAcceptableOrUnknown(
          data['owner_user_key']!,
          _ownerUserKeyMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_ownerUserKeyMeta);
    }
    if (data.containsKey('scope_key')) {
      context.handle(
        _scopeKeyMeta,
        scopeKey.isAcceptableOrUnknown(data['scope_key']!, _scopeKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_scopeKeyMeta);
    }
    if (data.containsKey('update_blob')) {
      context.handle(
        _updateBlobMeta,
        updateBlob.isAcceptableOrUnknown(data['update_blob']!, _updateBlobMeta),
      );
    } else if (isInserting) {
      context.missing(_updateBlobMeta);
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {seq};
  @override
  ComposerLocalUpdateRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ComposerLocalUpdateRow(
      seq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seq'],
      )!,
      hostId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}host_id'],
      )!,
      ownerUserKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_user_key'],
      )!,
      scopeKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scope_key'],
      )!,
      updateBlob: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}update_blob'],
      )!,
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
    );
  }

  @override
  $ComposerLocalUpdatesTable createAlias(String alias) {
    return $ComposerLocalUpdatesTable(attachedDatabase, alias);
  }
}

class ComposerLocalUpdateRow extends DataClass
    implements Insertable<ComposerLocalUpdateRow> {
  final int seq;
  final String hostId;
  final String ownerUserKey;
  final String scopeKey;
  final Uint8List updateBlob;
  final int createdAtMs;
  const ComposerLocalUpdateRow({
    required this.seq,
    required this.hostId,
    required this.ownerUserKey,
    required this.scopeKey,
    required this.updateBlob,
    required this.createdAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['seq'] = Variable<int>(seq);
    map['host_id'] = Variable<String>(hostId);
    map['owner_user_key'] = Variable<String>(ownerUserKey);
    map['scope_key'] = Variable<String>(scopeKey);
    map['update_blob'] = Variable<Uint8List>(updateBlob);
    map['created_at_ms'] = Variable<int>(createdAtMs);
    return map;
  }

  ComposerLocalUpdatesCompanion toCompanion(bool nullToAbsent) {
    return ComposerLocalUpdatesCompanion(
      seq: Value(seq),
      hostId: Value(hostId),
      ownerUserKey: Value(ownerUserKey),
      scopeKey: Value(scopeKey),
      updateBlob: Value(updateBlob),
      createdAtMs: Value(createdAtMs),
    );
  }

  factory ComposerLocalUpdateRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ComposerLocalUpdateRow(
      seq: serializer.fromJson<int>(json['seq']),
      hostId: serializer.fromJson<String>(json['hostId']),
      ownerUserKey: serializer.fromJson<String>(json['ownerUserKey']),
      scopeKey: serializer.fromJson<String>(json['scopeKey']),
      updateBlob: serializer.fromJson<Uint8List>(json['updateBlob']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'seq': serializer.toJson<int>(seq),
      'hostId': serializer.toJson<String>(hostId),
      'ownerUserKey': serializer.toJson<String>(ownerUserKey),
      'scopeKey': serializer.toJson<String>(scopeKey),
      'updateBlob': serializer.toJson<Uint8List>(updateBlob),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
    };
  }

  ComposerLocalUpdateRow copyWith({
    int? seq,
    String? hostId,
    String? ownerUserKey,
    String? scopeKey,
    Uint8List? updateBlob,
    int? createdAtMs,
  }) => ComposerLocalUpdateRow(
    seq: seq ?? this.seq,
    hostId: hostId ?? this.hostId,
    ownerUserKey: ownerUserKey ?? this.ownerUserKey,
    scopeKey: scopeKey ?? this.scopeKey,
    updateBlob: updateBlob ?? this.updateBlob,
    createdAtMs: createdAtMs ?? this.createdAtMs,
  );
  ComposerLocalUpdateRow copyWithCompanion(ComposerLocalUpdatesCompanion data) {
    return ComposerLocalUpdateRow(
      seq: data.seq.present ? data.seq.value : this.seq,
      hostId: data.hostId.present ? data.hostId.value : this.hostId,
      ownerUserKey: data.ownerUserKey.present
          ? data.ownerUserKey.value
          : this.ownerUserKey,
      scopeKey: data.scopeKey.present ? data.scopeKey.value : this.scopeKey,
      updateBlob: data.updateBlob.present
          ? data.updateBlob.value
          : this.updateBlob,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ComposerLocalUpdateRow(')
          ..write('seq: $seq, ')
          ..write('hostId: $hostId, ')
          ..write('ownerUserKey: $ownerUserKey, ')
          ..write('scopeKey: $scopeKey, ')
          ..write('updateBlob: $updateBlob, ')
          ..write('createdAtMs: $createdAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    seq,
    hostId,
    ownerUserKey,
    scopeKey,
    $driftBlobEquality.hash(updateBlob),
    createdAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ComposerLocalUpdateRow &&
          other.seq == this.seq &&
          other.hostId == this.hostId &&
          other.ownerUserKey == this.ownerUserKey &&
          other.scopeKey == this.scopeKey &&
          $driftBlobEquality.equals(other.updateBlob, this.updateBlob) &&
          other.createdAtMs == this.createdAtMs);
}

class ComposerLocalUpdatesCompanion
    extends UpdateCompanion<ComposerLocalUpdateRow> {
  final Value<int> seq;
  final Value<String> hostId;
  final Value<String> ownerUserKey;
  final Value<String> scopeKey;
  final Value<Uint8List> updateBlob;
  final Value<int> createdAtMs;
  const ComposerLocalUpdatesCompanion({
    this.seq = const Value.absent(),
    this.hostId = const Value.absent(),
    this.ownerUserKey = const Value.absent(),
    this.scopeKey = const Value.absent(),
    this.updateBlob = const Value.absent(),
    this.createdAtMs = const Value.absent(),
  });
  ComposerLocalUpdatesCompanion.insert({
    this.seq = const Value.absent(),
    required String hostId,
    required String ownerUserKey,
    required String scopeKey,
    required Uint8List updateBlob,
    required int createdAtMs,
  }) : hostId = Value(hostId),
       ownerUserKey = Value(ownerUserKey),
       scopeKey = Value(scopeKey),
       updateBlob = Value(updateBlob),
       createdAtMs = Value(createdAtMs);
  static Insertable<ComposerLocalUpdateRow> custom({
    Expression<int>? seq,
    Expression<String>? hostId,
    Expression<String>? ownerUserKey,
    Expression<String>? scopeKey,
    Expression<Uint8List>? updateBlob,
    Expression<int>? createdAtMs,
  }) {
    return RawValuesInsertable({
      if (seq != null) 'seq': seq,
      if (hostId != null) 'host_id': hostId,
      if (ownerUserKey != null) 'owner_user_key': ownerUserKey,
      if (scopeKey != null) 'scope_key': scopeKey,
      if (updateBlob != null) 'update_blob': updateBlob,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
    });
  }

  ComposerLocalUpdatesCompanion copyWith({
    Value<int>? seq,
    Value<String>? hostId,
    Value<String>? ownerUserKey,
    Value<String>? scopeKey,
    Value<Uint8List>? updateBlob,
    Value<int>? createdAtMs,
  }) {
    return ComposerLocalUpdatesCompanion(
      seq: seq ?? this.seq,
      hostId: hostId ?? this.hostId,
      ownerUserKey: ownerUserKey ?? this.ownerUserKey,
      scopeKey: scopeKey ?? this.scopeKey,
      updateBlob: updateBlob ?? this.updateBlob,
      createdAtMs: createdAtMs ?? this.createdAtMs,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (seq.present) {
      map['seq'] = Variable<int>(seq.value);
    }
    if (hostId.present) {
      map['host_id'] = Variable<String>(hostId.value);
    }
    if (ownerUserKey.present) {
      map['owner_user_key'] = Variable<String>(ownerUserKey.value);
    }
    if (scopeKey.present) {
      map['scope_key'] = Variable<String>(scopeKey.value);
    }
    if (updateBlob.present) {
      map['update_blob'] = Variable<Uint8List>(updateBlob.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ComposerLocalUpdatesCompanion(')
          ..write('seq: $seq, ')
          ..write('hostId: $hostId, ')
          ..write('ownerUserKey: $ownerUserKey, ')
          ..write('scopeKey: $scopeKey, ')
          ..write('updateBlob: $updateBlob, ')
          ..write('createdAtMs: $createdAtMs')
          ..write(')'))
        .toString();
  }
}

class $DraftAttachmentFilesTable extends DraftAttachmentFiles
    with TableInfo<$DraftAttachmentFilesTable, DraftAttachmentFileRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DraftAttachmentFilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _hostIdMeta = const VerificationMeta('hostId');
  @override
  late final GeneratedColumn<String> hostId = GeneratedColumn<String>(
    'host_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ownerUserKeyMeta = const VerificationMeta(
    'ownerUserKey',
  );
  @override
  late final GeneratedColumn<String> ownerUserKey = GeneratedColumn<String>(
    'owner_user_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scopeKeyMeta = const VerificationMeta(
    'scopeKey',
  );
  @override
  late final GeneratedColumn<String> scopeKey = GeneratedColumn<String>(
    'scope_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _attIdMeta = const VerificationMeta('attId');
  @override
  late final GeneratedColumn<String> attId = GeneratedColumn<String>(
    'att_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originalLocalPathMeta = const VerificationMeta(
    'originalLocalPath',
  );
  @override
  late final GeneratedColumn<String> originalLocalPath =
      GeneratedColumn<String>(
        'original_local_path',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _editedLocalPathMeta = const VerificationMeta(
    'editedLocalPath',
  );
  @override
  late final GeneratedColumn<String> editedLocalPath = GeneratedColumn<String>(
    'edited_local_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _thumbLocalPathMeta = const VerificationMeta(
    'thumbLocalPath',
  );
  @override
  late final GeneratedColumn<String> thumbLocalPath = GeneratedColumn<String>(
    'thumb_local_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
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
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _customNameMeta = const VerificationMeta(
    'customName',
  );
  @override
  late final GeneratedColumn<String> customName = GeneratedColumn<String>(
    'custom_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _mimeTypeMeta = const VerificationMeta(
    'mimeType',
  );
  @override
  late final GeneratedColumn<String> mimeType = GeneratedColumn<String>(
    'mime_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sizeMeta = const VerificationMeta('size');
  @override
  late final GeneratedColumn<int> size = GeneratedColumn<int>(
    'size',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _widthMeta = const VerificationMeta('width');
  @override
  late final GeneratedColumn<int> width = GeneratedColumn<int>(
    'width',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _heightMeta = const VerificationMeta('height');
  @override
  late final GeneratedColumn<int> height = GeneratedColumn<int>(
    'height',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _exifOrientedMeta = const VerificationMeta(
    'exifOriented',
  );
  @override
  late final GeneratedColumn<bool> exifOriented = GeneratedColumn<bool>(
    'exif_oriented',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("exif_oriented" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _compressedMeta = const VerificationMeta(
    'compressed',
  );
  @override
  late final GeneratedColumn<bool> compressed = GeneratedColumn<bool>(
    'compressed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("compressed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _clientFileIdMeta = const VerificationMeta(
    'clientFileId',
  );
  @override
  late final GeneratedColumn<String> clientFileId = GeneratedColumn<String>(
    'client_file_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _uploadStateMeta = const VerificationMeta(
    'uploadState',
  );
  @override
  late final GeneratedColumn<String> uploadState = GeneratedColumn<String>(
    'upload_state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _upstreamFileIdMeta = const VerificationMeta(
    'upstreamFileId',
  );
  @override
  late final GeneratedColumn<String> upstreamFileId = GeneratedColumn<String>(
    'upstream_file_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _expiresAtMsMeta = const VerificationMeta(
    'expiresAtMs',
  );
  @override
  late final GeneratedColumn<int> expiresAtMs = GeneratedColumn<int>(
    'expires_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    hostId,
    ownerUserKey,
    scopeKey,
    attId,
    originalLocalPath,
    editedLocalPath,
    thumbLocalPath,
    kind,
    name,
    customName,
    mimeType,
    size,
    width,
    height,
    exifOriented,
    compressed,
    clientFileId,
    uploadState,
    upstreamFileId,
    expiresAtMs,
    updatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'draft_attachment_files';
  @override
  VerificationContext validateIntegrity(
    Insertable<DraftAttachmentFileRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('host_id')) {
      context.handle(
        _hostIdMeta,
        hostId.isAcceptableOrUnknown(data['host_id']!, _hostIdMeta),
      );
    } else if (isInserting) {
      context.missing(_hostIdMeta);
    }
    if (data.containsKey('owner_user_key')) {
      context.handle(
        _ownerUserKeyMeta,
        ownerUserKey.isAcceptableOrUnknown(
          data['owner_user_key']!,
          _ownerUserKeyMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_ownerUserKeyMeta);
    }
    if (data.containsKey('scope_key')) {
      context.handle(
        _scopeKeyMeta,
        scopeKey.isAcceptableOrUnknown(data['scope_key']!, _scopeKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_scopeKeyMeta);
    }
    if (data.containsKey('att_id')) {
      context.handle(
        _attIdMeta,
        attId.isAcceptableOrUnknown(data['att_id']!, _attIdMeta),
      );
    } else if (isInserting) {
      context.missing(_attIdMeta);
    }
    if (data.containsKey('original_local_path')) {
      context.handle(
        _originalLocalPathMeta,
        originalLocalPath.isAcceptableOrUnknown(
          data['original_local_path']!,
          _originalLocalPathMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_originalLocalPathMeta);
    }
    if (data.containsKey('edited_local_path')) {
      context.handle(
        _editedLocalPathMeta,
        editedLocalPath.isAcceptableOrUnknown(
          data['edited_local_path']!,
          _editedLocalPathMeta,
        ),
      );
    }
    if (data.containsKey('thumb_local_path')) {
      context.handle(
        _thumbLocalPathMeta,
        thumbLocalPath.isAcceptableOrUnknown(
          data['thumb_local_path']!,
          _thumbLocalPathMeta,
        ),
      );
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('custom_name')) {
      context.handle(
        _customNameMeta,
        customName.isAcceptableOrUnknown(data['custom_name']!, _customNameMeta),
      );
    }
    if (data.containsKey('mime_type')) {
      context.handle(
        _mimeTypeMeta,
        mimeType.isAcceptableOrUnknown(data['mime_type']!, _mimeTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_mimeTypeMeta);
    }
    if (data.containsKey('size')) {
      context.handle(
        _sizeMeta,
        size.isAcceptableOrUnknown(data['size']!, _sizeMeta),
      );
    } else if (isInserting) {
      context.missing(_sizeMeta);
    }
    if (data.containsKey('width')) {
      context.handle(
        _widthMeta,
        width.isAcceptableOrUnknown(data['width']!, _widthMeta),
      );
    }
    if (data.containsKey('height')) {
      context.handle(
        _heightMeta,
        height.isAcceptableOrUnknown(data['height']!, _heightMeta),
      );
    }
    if (data.containsKey('exif_oriented')) {
      context.handle(
        _exifOrientedMeta,
        exifOriented.isAcceptableOrUnknown(
          data['exif_oriented']!,
          _exifOrientedMeta,
        ),
      );
    }
    if (data.containsKey('compressed')) {
      context.handle(
        _compressedMeta,
        compressed.isAcceptableOrUnknown(data['compressed']!, _compressedMeta),
      );
    }
    if (data.containsKey('client_file_id')) {
      context.handle(
        _clientFileIdMeta,
        clientFileId.isAcceptableOrUnknown(
          data['client_file_id']!,
          _clientFileIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_clientFileIdMeta);
    }
    if (data.containsKey('upload_state')) {
      context.handle(
        _uploadStateMeta,
        uploadState.isAcceptableOrUnknown(
          data['upload_state']!,
          _uploadStateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_uploadStateMeta);
    }
    if (data.containsKey('upstream_file_id')) {
      context.handle(
        _upstreamFileIdMeta,
        upstreamFileId.isAcceptableOrUnknown(
          data['upstream_file_id']!,
          _upstreamFileIdMeta,
        ),
      );
    }
    if (data.containsKey('expires_at_ms')) {
      context.handle(
        _expiresAtMsMeta,
        expiresAtMs.isAcceptableOrUnknown(
          data['expires_at_ms']!,
          _expiresAtMsMeta,
        ),
      );
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {
    hostId,
    ownerUserKey,
    scopeKey,
    attId,
  };
  @override
  DraftAttachmentFileRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DraftAttachmentFileRow(
      hostId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}host_id'],
      )!,
      ownerUserKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_user_key'],
      )!,
      scopeKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scope_key'],
      )!,
      attId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}att_id'],
      )!,
      originalLocalPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}original_local_path'],
      )!,
      editedLocalPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}edited_local_path'],
      ),
      thumbLocalPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}thumb_local_path'],
      ),
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      customName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}custom_name'],
      ),
      mimeType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mime_type'],
      )!,
      size: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size'],
      )!,
      width: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}width'],
      ),
      height: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}height'],
      ),
      exifOriented: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}exif_oriented'],
      )!,
      compressed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}compressed'],
      )!,
      clientFileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}client_file_id'],
      )!,
      uploadState: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}upload_state'],
      )!,
      upstreamFileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}upstream_file_id'],
      ),
      expiresAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}expires_at_ms'],
      ),
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $DraftAttachmentFilesTable createAlias(String alias) {
    return $DraftAttachmentFilesTable(attachedDatabase, alias);
  }
}

class DraftAttachmentFileRow extends DataClass
    implements Insertable<DraftAttachmentFileRow> {
  final String hostId;
  final String ownerUserKey;
  final String scopeKey;
  final String attId;
  final String originalLocalPath;
  final String? editedLocalPath;
  final String? thumbLocalPath;

  /// `image` / `video` / `file`。
  final String kind;
  final String name;
  final String? customName;
  final String mimeType;
  final int size;
  final int? width;
  final int? height;
  final bool exifOriented;
  final bool compressed;

  /// 上传幂等键，杀进程重传保持不变。
  final String clientFileId;

  /// `local_only` / `uploading` / `ready_upstream` / `failed` / `missing_local`。
  final String uploadState;
  final String? upstreamFileId;
  final int? expiresAtMs;
  final int updatedAtMs;
  const DraftAttachmentFileRow({
    required this.hostId,
    required this.ownerUserKey,
    required this.scopeKey,
    required this.attId,
    required this.originalLocalPath,
    this.editedLocalPath,
    this.thumbLocalPath,
    required this.kind,
    required this.name,
    this.customName,
    required this.mimeType,
    required this.size,
    this.width,
    this.height,
    required this.exifOriented,
    required this.compressed,
    required this.clientFileId,
    required this.uploadState,
    this.upstreamFileId,
    this.expiresAtMs,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['host_id'] = Variable<String>(hostId);
    map['owner_user_key'] = Variable<String>(ownerUserKey);
    map['scope_key'] = Variable<String>(scopeKey);
    map['att_id'] = Variable<String>(attId);
    map['original_local_path'] = Variable<String>(originalLocalPath);
    if (!nullToAbsent || editedLocalPath != null) {
      map['edited_local_path'] = Variable<String>(editedLocalPath);
    }
    if (!nullToAbsent || thumbLocalPath != null) {
      map['thumb_local_path'] = Variable<String>(thumbLocalPath);
    }
    map['kind'] = Variable<String>(kind);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || customName != null) {
      map['custom_name'] = Variable<String>(customName);
    }
    map['mime_type'] = Variable<String>(mimeType);
    map['size'] = Variable<int>(size);
    if (!nullToAbsent || width != null) {
      map['width'] = Variable<int>(width);
    }
    if (!nullToAbsent || height != null) {
      map['height'] = Variable<int>(height);
    }
    map['exif_oriented'] = Variable<bool>(exifOriented);
    map['compressed'] = Variable<bool>(compressed);
    map['client_file_id'] = Variable<String>(clientFileId);
    map['upload_state'] = Variable<String>(uploadState);
    if (!nullToAbsent || upstreamFileId != null) {
      map['upstream_file_id'] = Variable<String>(upstreamFileId);
    }
    if (!nullToAbsent || expiresAtMs != null) {
      map['expires_at_ms'] = Variable<int>(expiresAtMs);
    }
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  DraftAttachmentFilesCompanion toCompanion(bool nullToAbsent) {
    return DraftAttachmentFilesCompanion(
      hostId: Value(hostId),
      ownerUserKey: Value(ownerUserKey),
      scopeKey: Value(scopeKey),
      attId: Value(attId),
      originalLocalPath: Value(originalLocalPath),
      editedLocalPath: editedLocalPath == null && nullToAbsent
          ? const Value.absent()
          : Value(editedLocalPath),
      thumbLocalPath: thumbLocalPath == null && nullToAbsent
          ? const Value.absent()
          : Value(thumbLocalPath),
      kind: Value(kind),
      name: Value(name),
      customName: customName == null && nullToAbsent
          ? const Value.absent()
          : Value(customName),
      mimeType: Value(mimeType),
      size: Value(size),
      width: width == null && nullToAbsent
          ? const Value.absent()
          : Value(width),
      height: height == null && nullToAbsent
          ? const Value.absent()
          : Value(height),
      exifOriented: Value(exifOriented),
      compressed: Value(compressed),
      clientFileId: Value(clientFileId),
      uploadState: Value(uploadState),
      upstreamFileId: upstreamFileId == null && nullToAbsent
          ? const Value.absent()
          : Value(upstreamFileId),
      expiresAtMs: expiresAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(expiresAtMs),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory DraftAttachmentFileRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DraftAttachmentFileRow(
      hostId: serializer.fromJson<String>(json['hostId']),
      ownerUserKey: serializer.fromJson<String>(json['ownerUserKey']),
      scopeKey: serializer.fromJson<String>(json['scopeKey']),
      attId: serializer.fromJson<String>(json['attId']),
      originalLocalPath: serializer.fromJson<String>(json['originalLocalPath']),
      editedLocalPath: serializer.fromJson<String?>(json['editedLocalPath']),
      thumbLocalPath: serializer.fromJson<String?>(json['thumbLocalPath']),
      kind: serializer.fromJson<String>(json['kind']),
      name: serializer.fromJson<String>(json['name']),
      customName: serializer.fromJson<String?>(json['customName']),
      mimeType: serializer.fromJson<String>(json['mimeType']),
      size: serializer.fromJson<int>(json['size']),
      width: serializer.fromJson<int?>(json['width']),
      height: serializer.fromJson<int?>(json['height']),
      exifOriented: serializer.fromJson<bool>(json['exifOriented']),
      compressed: serializer.fromJson<bool>(json['compressed']),
      clientFileId: serializer.fromJson<String>(json['clientFileId']),
      uploadState: serializer.fromJson<String>(json['uploadState']),
      upstreamFileId: serializer.fromJson<String?>(json['upstreamFileId']),
      expiresAtMs: serializer.fromJson<int?>(json['expiresAtMs']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'hostId': serializer.toJson<String>(hostId),
      'ownerUserKey': serializer.toJson<String>(ownerUserKey),
      'scopeKey': serializer.toJson<String>(scopeKey),
      'attId': serializer.toJson<String>(attId),
      'originalLocalPath': serializer.toJson<String>(originalLocalPath),
      'editedLocalPath': serializer.toJson<String?>(editedLocalPath),
      'thumbLocalPath': serializer.toJson<String?>(thumbLocalPath),
      'kind': serializer.toJson<String>(kind),
      'name': serializer.toJson<String>(name),
      'customName': serializer.toJson<String?>(customName),
      'mimeType': serializer.toJson<String>(mimeType),
      'size': serializer.toJson<int>(size),
      'width': serializer.toJson<int?>(width),
      'height': serializer.toJson<int?>(height),
      'exifOriented': serializer.toJson<bool>(exifOriented),
      'compressed': serializer.toJson<bool>(compressed),
      'clientFileId': serializer.toJson<String>(clientFileId),
      'uploadState': serializer.toJson<String>(uploadState),
      'upstreamFileId': serializer.toJson<String?>(upstreamFileId),
      'expiresAtMs': serializer.toJson<int?>(expiresAtMs),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  DraftAttachmentFileRow copyWith({
    String? hostId,
    String? ownerUserKey,
    String? scopeKey,
    String? attId,
    String? originalLocalPath,
    Value<String?> editedLocalPath = const Value.absent(),
    Value<String?> thumbLocalPath = const Value.absent(),
    String? kind,
    String? name,
    Value<String?> customName = const Value.absent(),
    String? mimeType,
    int? size,
    Value<int?> width = const Value.absent(),
    Value<int?> height = const Value.absent(),
    bool? exifOriented,
    bool? compressed,
    String? clientFileId,
    String? uploadState,
    Value<String?> upstreamFileId = const Value.absent(),
    Value<int?> expiresAtMs = const Value.absent(),
    int? updatedAtMs,
  }) => DraftAttachmentFileRow(
    hostId: hostId ?? this.hostId,
    ownerUserKey: ownerUserKey ?? this.ownerUserKey,
    scopeKey: scopeKey ?? this.scopeKey,
    attId: attId ?? this.attId,
    originalLocalPath: originalLocalPath ?? this.originalLocalPath,
    editedLocalPath: editedLocalPath.present
        ? editedLocalPath.value
        : this.editedLocalPath,
    thumbLocalPath: thumbLocalPath.present
        ? thumbLocalPath.value
        : this.thumbLocalPath,
    kind: kind ?? this.kind,
    name: name ?? this.name,
    customName: customName.present ? customName.value : this.customName,
    mimeType: mimeType ?? this.mimeType,
    size: size ?? this.size,
    width: width.present ? width.value : this.width,
    height: height.present ? height.value : this.height,
    exifOriented: exifOriented ?? this.exifOriented,
    compressed: compressed ?? this.compressed,
    clientFileId: clientFileId ?? this.clientFileId,
    uploadState: uploadState ?? this.uploadState,
    upstreamFileId: upstreamFileId.present
        ? upstreamFileId.value
        : this.upstreamFileId,
    expiresAtMs: expiresAtMs.present ? expiresAtMs.value : this.expiresAtMs,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  DraftAttachmentFileRow copyWithCompanion(DraftAttachmentFilesCompanion data) {
    return DraftAttachmentFileRow(
      hostId: data.hostId.present ? data.hostId.value : this.hostId,
      ownerUserKey: data.ownerUserKey.present
          ? data.ownerUserKey.value
          : this.ownerUserKey,
      scopeKey: data.scopeKey.present ? data.scopeKey.value : this.scopeKey,
      attId: data.attId.present ? data.attId.value : this.attId,
      originalLocalPath: data.originalLocalPath.present
          ? data.originalLocalPath.value
          : this.originalLocalPath,
      editedLocalPath: data.editedLocalPath.present
          ? data.editedLocalPath.value
          : this.editedLocalPath,
      thumbLocalPath: data.thumbLocalPath.present
          ? data.thumbLocalPath.value
          : this.thumbLocalPath,
      kind: data.kind.present ? data.kind.value : this.kind,
      name: data.name.present ? data.name.value : this.name,
      customName: data.customName.present
          ? data.customName.value
          : this.customName,
      mimeType: data.mimeType.present ? data.mimeType.value : this.mimeType,
      size: data.size.present ? data.size.value : this.size,
      width: data.width.present ? data.width.value : this.width,
      height: data.height.present ? data.height.value : this.height,
      exifOriented: data.exifOriented.present
          ? data.exifOriented.value
          : this.exifOriented,
      compressed: data.compressed.present
          ? data.compressed.value
          : this.compressed,
      clientFileId: data.clientFileId.present
          ? data.clientFileId.value
          : this.clientFileId,
      uploadState: data.uploadState.present
          ? data.uploadState.value
          : this.uploadState,
      upstreamFileId: data.upstreamFileId.present
          ? data.upstreamFileId.value
          : this.upstreamFileId,
      expiresAtMs: data.expiresAtMs.present
          ? data.expiresAtMs.value
          : this.expiresAtMs,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DraftAttachmentFileRow(')
          ..write('hostId: $hostId, ')
          ..write('ownerUserKey: $ownerUserKey, ')
          ..write('scopeKey: $scopeKey, ')
          ..write('attId: $attId, ')
          ..write('originalLocalPath: $originalLocalPath, ')
          ..write('editedLocalPath: $editedLocalPath, ')
          ..write('thumbLocalPath: $thumbLocalPath, ')
          ..write('kind: $kind, ')
          ..write('name: $name, ')
          ..write('customName: $customName, ')
          ..write('mimeType: $mimeType, ')
          ..write('size: $size, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('exifOriented: $exifOriented, ')
          ..write('compressed: $compressed, ')
          ..write('clientFileId: $clientFileId, ')
          ..write('uploadState: $uploadState, ')
          ..write('upstreamFileId: $upstreamFileId, ')
          ..write('expiresAtMs: $expiresAtMs, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    hostId,
    ownerUserKey,
    scopeKey,
    attId,
    originalLocalPath,
    editedLocalPath,
    thumbLocalPath,
    kind,
    name,
    customName,
    mimeType,
    size,
    width,
    height,
    exifOriented,
    compressed,
    clientFileId,
    uploadState,
    upstreamFileId,
    expiresAtMs,
    updatedAtMs,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DraftAttachmentFileRow &&
          other.hostId == this.hostId &&
          other.ownerUserKey == this.ownerUserKey &&
          other.scopeKey == this.scopeKey &&
          other.attId == this.attId &&
          other.originalLocalPath == this.originalLocalPath &&
          other.editedLocalPath == this.editedLocalPath &&
          other.thumbLocalPath == this.thumbLocalPath &&
          other.kind == this.kind &&
          other.name == this.name &&
          other.customName == this.customName &&
          other.mimeType == this.mimeType &&
          other.size == this.size &&
          other.width == this.width &&
          other.height == this.height &&
          other.exifOriented == this.exifOriented &&
          other.compressed == this.compressed &&
          other.clientFileId == this.clientFileId &&
          other.uploadState == this.uploadState &&
          other.upstreamFileId == this.upstreamFileId &&
          other.expiresAtMs == this.expiresAtMs &&
          other.updatedAtMs == this.updatedAtMs);
}

class DraftAttachmentFilesCompanion
    extends UpdateCompanion<DraftAttachmentFileRow> {
  final Value<String> hostId;
  final Value<String> ownerUserKey;
  final Value<String> scopeKey;
  final Value<String> attId;
  final Value<String> originalLocalPath;
  final Value<String?> editedLocalPath;
  final Value<String?> thumbLocalPath;
  final Value<String> kind;
  final Value<String> name;
  final Value<String?> customName;
  final Value<String> mimeType;
  final Value<int> size;
  final Value<int?> width;
  final Value<int?> height;
  final Value<bool> exifOriented;
  final Value<bool> compressed;
  final Value<String> clientFileId;
  final Value<String> uploadState;
  final Value<String?> upstreamFileId;
  final Value<int?> expiresAtMs;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const DraftAttachmentFilesCompanion({
    this.hostId = const Value.absent(),
    this.ownerUserKey = const Value.absent(),
    this.scopeKey = const Value.absent(),
    this.attId = const Value.absent(),
    this.originalLocalPath = const Value.absent(),
    this.editedLocalPath = const Value.absent(),
    this.thumbLocalPath = const Value.absent(),
    this.kind = const Value.absent(),
    this.name = const Value.absent(),
    this.customName = const Value.absent(),
    this.mimeType = const Value.absent(),
    this.size = const Value.absent(),
    this.width = const Value.absent(),
    this.height = const Value.absent(),
    this.exifOriented = const Value.absent(),
    this.compressed = const Value.absent(),
    this.clientFileId = const Value.absent(),
    this.uploadState = const Value.absent(),
    this.upstreamFileId = const Value.absent(),
    this.expiresAtMs = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DraftAttachmentFilesCompanion.insert({
    required String hostId,
    required String ownerUserKey,
    required String scopeKey,
    required String attId,
    required String originalLocalPath,
    this.editedLocalPath = const Value.absent(),
    this.thumbLocalPath = const Value.absent(),
    required String kind,
    required String name,
    this.customName = const Value.absent(),
    required String mimeType,
    required int size,
    this.width = const Value.absent(),
    this.height = const Value.absent(),
    this.exifOriented = const Value.absent(),
    this.compressed = const Value.absent(),
    required String clientFileId,
    required String uploadState,
    this.upstreamFileId = const Value.absent(),
    this.expiresAtMs = const Value.absent(),
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : hostId = Value(hostId),
       ownerUserKey = Value(ownerUserKey),
       scopeKey = Value(scopeKey),
       attId = Value(attId),
       originalLocalPath = Value(originalLocalPath),
       kind = Value(kind),
       name = Value(name),
       mimeType = Value(mimeType),
       size = Value(size),
       clientFileId = Value(clientFileId),
       uploadState = Value(uploadState),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<DraftAttachmentFileRow> custom({
    Expression<String>? hostId,
    Expression<String>? ownerUserKey,
    Expression<String>? scopeKey,
    Expression<String>? attId,
    Expression<String>? originalLocalPath,
    Expression<String>? editedLocalPath,
    Expression<String>? thumbLocalPath,
    Expression<String>? kind,
    Expression<String>? name,
    Expression<String>? customName,
    Expression<String>? mimeType,
    Expression<int>? size,
    Expression<int>? width,
    Expression<int>? height,
    Expression<bool>? exifOriented,
    Expression<bool>? compressed,
    Expression<String>? clientFileId,
    Expression<String>? uploadState,
    Expression<String>? upstreamFileId,
    Expression<int>? expiresAtMs,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (hostId != null) 'host_id': hostId,
      if (ownerUserKey != null) 'owner_user_key': ownerUserKey,
      if (scopeKey != null) 'scope_key': scopeKey,
      if (attId != null) 'att_id': attId,
      if (originalLocalPath != null) 'original_local_path': originalLocalPath,
      if (editedLocalPath != null) 'edited_local_path': editedLocalPath,
      if (thumbLocalPath != null) 'thumb_local_path': thumbLocalPath,
      if (kind != null) 'kind': kind,
      if (name != null) 'name': name,
      if (customName != null) 'custom_name': customName,
      if (mimeType != null) 'mime_type': mimeType,
      if (size != null) 'size': size,
      if (width != null) 'width': width,
      if (height != null) 'height': height,
      if (exifOriented != null) 'exif_oriented': exifOriented,
      if (compressed != null) 'compressed': compressed,
      if (clientFileId != null) 'client_file_id': clientFileId,
      if (uploadState != null) 'upload_state': uploadState,
      if (upstreamFileId != null) 'upstream_file_id': upstreamFileId,
      if (expiresAtMs != null) 'expires_at_ms': expiresAtMs,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DraftAttachmentFilesCompanion copyWith({
    Value<String>? hostId,
    Value<String>? ownerUserKey,
    Value<String>? scopeKey,
    Value<String>? attId,
    Value<String>? originalLocalPath,
    Value<String?>? editedLocalPath,
    Value<String?>? thumbLocalPath,
    Value<String>? kind,
    Value<String>? name,
    Value<String?>? customName,
    Value<String>? mimeType,
    Value<int>? size,
    Value<int?>? width,
    Value<int?>? height,
    Value<bool>? exifOriented,
    Value<bool>? compressed,
    Value<String>? clientFileId,
    Value<String>? uploadState,
    Value<String?>? upstreamFileId,
    Value<int?>? expiresAtMs,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return DraftAttachmentFilesCompanion(
      hostId: hostId ?? this.hostId,
      ownerUserKey: ownerUserKey ?? this.ownerUserKey,
      scopeKey: scopeKey ?? this.scopeKey,
      attId: attId ?? this.attId,
      originalLocalPath: originalLocalPath ?? this.originalLocalPath,
      editedLocalPath: editedLocalPath ?? this.editedLocalPath,
      thumbLocalPath: thumbLocalPath ?? this.thumbLocalPath,
      kind: kind ?? this.kind,
      name: name ?? this.name,
      customName: customName ?? this.customName,
      mimeType: mimeType ?? this.mimeType,
      size: size ?? this.size,
      width: width ?? this.width,
      height: height ?? this.height,
      exifOriented: exifOriented ?? this.exifOriented,
      compressed: compressed ?? this.compressed,
      clientFileId: clientFileId ?? this.clientFileId,
      uploadState: uploadState ?? this.uploadState,
      upstreamFileId: upstreamFileId ?? this.upstreamFileId,
      expiresAtMs: expiresAtMs ?? this.expiresAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (hostId.present) {
      map['host_id'] = Variable<String>(hostId.value);
    }
    if (ownerUserKey.present) {
      map['owner_user_key'] = Variable<String>(ownerUserKey.value);
    }
    if (scopeKey.present) {
      map['scope_key'] = Variable<String>(scopeKey.value);
    }
    if (attId.present) {
      map['att_id'] = Variable<String>(attId.value);
    }
    if (originalLocalPath.present) {
      map['original_local_path'] = Variable<String>(originalLocalPath.value);
    }
    if (editedLocalPath.present) {
      map['edited_local_path'] = Variable<String>(editedLocalPath.value);
    }
    if (thumbLocalPath.present) {
      map['thumb_local_path'] = Variable<String>(thumbLocalPath.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (customName.present) {
      map['custom_name'] = Variable<String>(customName.value);
    }
    if (mimeType.present) {
      map['mime_type'] = Variable<String>(mimeType.value);
    }
    if (size.present) {
      map['size'] = Variable<int>(size.value);
    }
    if (width.present) {
      map['width'] = Variable<int>(width.value);
    }
    if (height.present) {
      map['height'] = Variable<int>(height.value);
    }
    if (exifOriented.present) {
      map['exif_oriented'] = Variable<bool>(exifOriented.value);
    }
    if (compressed.present) {
      map['compressed'] = Variable<bool>(compressed.value);
    }
    if (clientFileId.present) {
      map['client_file_id'] = Variable<String>(clientFileId.value);
    }
    if (uploadState.present) {
      map['upload_state'] = Variable<String>(uploadState.value);
    }
    if (upstreamFileId.present) {
      map['upstream_file_id'] = Variable<String>(upstreamFileId.value);
    }
    if (expiresAtMs.present) {
      map['expires_at_ms'] = Variable<int>(expiresAtMs.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DraftAttachmentFilesCompanion(')
          ..write('hostId: $hostId, ')
          ..write('ownerUserKey: $ownerUserKey, ')
          ..write('scopeKey: $scopeKey, ')
          ..write('attId: $attId, ')
          ..write('originalLocalPath: $originalLocalPath, ')
          ..write('editedLocalPath: $editedLocalPath, ')
          ..write('thumbLocalPath: $thumbLocalPath, ')
          ..write('kind: $kind, ')
          ..write('name: $name, ')
          ..write('customName: $customName, ')
          ..write('mimeType: $mimeType, ')
          ..write('size: $size, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('exifOriented: $exifOriented, ')
          ..write('compressed: $compressed, ')
          ..write('clientFileId: $clientFileId, ')
          ..write('uploadState: $uploadState, ')
          ..write('upstreamFileId: $upstreamFileId, ')
          ..write('expiresAtMs: $expiresAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalOutboxTable extends LocalOutbox
    with TableInfo<$LocalOutboxTable, LocalOutboxRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalOutboxTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _hostIdMeta = const VerificationMeta('hostId');
  @override
  late final GeneratedColumn<String> hostId = GeneratedColumn<String>(
    'host_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _promptIdMeta = const VerificationMeta(
    'promptId',
  );
  @override
  late final GeneratedColumn<String> promptId = GeneratedColumn<String>(
    'prompt_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ownerUserKeyMeta = const VerificationMeta(
    'ownerUserKey',
  );
  @override
  late final GeneratedColumn<String> ownerUserKey = GeneratedColumn<String>(
    'owner_user_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scopeKeyMeta = const VerificationMeta(
    'scopeKey',
  );
  @override
  late final GeneratedColumn<String> scopeKey = GeneratedColumn<String>(
    'scope_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _firstPayloadSourceMeta =
      const VerificationMeta('firstPayloadSource');
  @override
  late final GeneratedColumn<String> firstPayloadSource =
      GeneratedColumn<String>(
        'first_payload_source',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _frozenPayloadJsonMeta = const VerificationMeta(
    'frozenPayloadJson',
  );
  @override
  late final GeneratedColumn<String> frozenPayloadJson =
      GeneratedColumn<String>(
        'frozen_payload_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _deliveryMeta = const VerificationMeta(
    'delivery',
  );
  @override
  late final GeneratedColumn<String> delivery = GeneratedColumn<String>(
    'delivery',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deliveryStateMeta = const VerificationMeta(
    'deliveryState',
  );
  @override
  late final GeneratedColumn<String> deliveryState = GeneratedColumn<String>(
    'delivery_state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastErrorCodeMeta = const VerificationMeta(
    'lastErrorCode',
  );
  @override
  late final GeneratedColumn<int> lastErrorCode = GeneratedColumn<int>(
    'last_error_code',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _jobIdMeta = const VerificationMeta('jobId');
  @override
  late final GeneratedColumn<String> jobId = GeneratedColumn<String>(
    'job_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    hostId,
    promptId,
    ownerUserKey,
    scopeKey,
    firstPayloadSource,
    frozenPayloadJson,
    delivery,
    deliveryState,
    lastErrorCode,
    jobId,
    createdAtMs,
    updatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_outbox';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalOutboxRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('host_id')) {
      context.handle(
        _hostIdMeta,
        hostId.isAcceptableOrUnknown(data['host_id']!, _hostIdMeta),
      );
    } else if (isInserting) {
      context.missing(_hostIdMeta);
    }
    if (data.containsKey('prompt_id')) {
      context.handle(
        _promptIdMeta,
        promptId.isAcceptableOrUnknown(data['prompt_id']!, _promptIdMeta),
      );
    } else if (isInserting) {
      context.missing(_promptIdMeta);
    }
    if (data.containsKey('owner_user_key')) {
      context.handle(
        _ownerUserKeyMeta,
        ownerUserKey.isAcceptableOrUnknown(
          data['owner_user_key']!,
          _ownerUserKeyMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_ownerUserKeyMeta);
    }
    if (data.containsKey('scope_key')) {
      context.handle(
        _scopeKeyMeta,
        scopeKey.isAcceptableOrUnknown(data['scope_key']!, _scopeKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_scopeKeyMeta);
    }
    if (data.containsKey('first_payload_source')) {
      context.handle(
        _firstPayloadSourceMeta,
        firstPayloadSource.isAcceptableOrUnknown(
          data['first_payload_source']!,
          _firstPayloadSourceMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_firstPayloadSourceMeta);
    }
    if (data.containsKey('frozen_payload_json')) {
      context.handle(
        _frozenPayloadJsonMeta,
        frozenPayloadJson.isAcceptableOrUnknown(
          data['frozen_payload_json']!,
          _frozenPayloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_frozenPayloadJsonMeta);
    }
    if (data.containsKey('delivery')) {
      context.handle(
        _deliveryMeta,
        delivery.isAcceptableOrUnknown(data['delivery']!, _deliveryMeta),
      );
    }
    if (data.containsKey('delivery_state')) {
      context.handle(
        _deliveryStateMeta,
        deliveryState.isAcceptableOrUnknown(
          data['delivery_state']!,
          _deliveryStateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_deliveryStateMeta);
    }
    if (data.containsKey('last_error_code')) {
      context.handle(
        _lastErrorCodeMeta,
        lastErrorCode.isAcceptableOrUnknown(
          data['last_error_code']!,
          _lastErrorCodeMeta,
        ),
      );
    }
    if (data.containsKey('job_id')) {
      context.handle(
        _jobIdMeta,
        jobId.isAcceptableOrUnknown(data['job_id']!, _jobIdMeta),
      );
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {hostId, promptId};
  @override
  LocalOutboxRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalOutboxRow(
      hostId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}host_id'],
      )!,
      promptId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}prompt_id'],
      )!,
      ownerUserKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_user_key'],
      )!,
      scopeKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scope_key'],
      )!,
      firstPayloadSource: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}first_payload_source'],
      )!,
      frozenPayloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}frozen_payload_json'],
      )!,
      delivery: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}delivery'],
      ),
      deliveryState: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}delivery_state'],
      )!,
      lastErrorCode: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_error_code'],
      ),
      jobId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}job_id'],
      ),
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $LocalOutboxTable createAlias(String alias) {
    return $LocalOutboxTable(attachedDatabase, alias);
  }
}

class LocalOutboxRow extends DataClass implements Insertable<LocalOutboxRow> {
  final String hostId;
  final String promptId;
  final String ownerUserKey;
  final String scopeKey;

  /// `consume_room` 或 `fixed_payload`。
  final String firstPayloadSource;

  /// 点击发送那一刻从本地 Y.Doc 计算出的固定 `{content, skills, delivery, agent_id}` 快照。
  final String frozenPayloadJson;

  /// 发送方式偏好：`queue` / `steer`，可空。
  final String? delivery;

  /// `queued_local` / `sending_to_gateway` / `accepted_by_gateway` /
  /// `submitted` / `failed` / `withdrawn`。
  final String deliveryState;
  final int? lastErrorCode;
  final String? jobId;
  final int createdAtMs;
  final int updatedAtMs;
  const LocalOutboxRow({
    required this.hostId,
    required this.promptId,
    required this.ownerUserKey,
    required this.scopeKey,
    required this.firstPayloadSource,
    required this.frozenPayloadJson,
    this.delivery,
    required this.deliveryState,
    this.lastErrorCode,
    this.jobId,
    required this.createdAtMs,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['host_id'] = Variable<String>(hostId);
    map['prompt_id'] = Variable<String>(promptId);
    map['owner_user_key'] = Variable<String>(ownerUserKey);
    map['scope_key'] = Variable<String>(scopeKey);
    map['first_payload_source'] = Variable<String>(firstPayloadSource);
    map['frozen_payload_json'] = Variable<String>(frozenPayloadJson);
    if (!nullToAbsent || delivery != null) {
      map['delivery'] = Variable<String>(delivery);
    }
    map['delivery_state'] = Variable<String>(deliveryState);
    if (!nullToAbsent || lastErrorCode != null) {
      map['last_error_code'] = Variable<int>(lastErrorCode);
    }
    if (!nullToAbsent || jobId != null) {
      map['job_id'] = Variable<String>(jobId);
    }
    map['created_at_ms'] = Variable<int>(createdAtMs);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  LocalOutboxCompanion toCompanion(bool nullToAbsent) {
    return LocalOutboxCompanion(
      hostId: Value(hostId),
      promptId: Value(promptId),
      ownerUserKey: Value(ownerUserKey),
      scopeKey: Value(scopeKey),
      firstPayloadSource: Value(firstPayloadSource),
      frozenPayloadJson: Value(frozenPayloadJson),
      delivery: delivery == null && nullToAbsent
          ? const Value.absent()
          : Value(delivery),
      deliveryState: Value(deliveryState),
      lastErrorCode: lastErrorCode == null && nullToAbsent
          ? const Value.absent()
          : Value(lastErrorCode),
      jobId: jobId == null && nullToAbsent
          ? const Value.absent()
          : Value(jobId),
      createdAtMs: Value(createdAtMs),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory LocalOutboxRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalOutboxRow(
      hostId: serializer.fromJson<String>(json['hostId']),
      promptId: serializer.fromJson<String>(json['promptId']),
      ownerUserKey: serializer.fromJson<String>(json['ownerUserKey']),
      scopeKey: serializer.fromJson<String>(json['scopeKey']),
      firstPayloadSource: serializer.fromJson<String>(
        json['firstPayloadSource'],
      ),
      frozenPayloadJson: serializer.fromJson<String>(json['frozenPayloadJson']),
      delivery: serializer.fromJson<String?>(json['delivery']),
      deliveryState: serializer.fromJson<String>(json['deliveryState']),
      lastErrorCode: serializer.fromJson<int?>(json['lastErrorCode']),
      jobId: serializer.fromJson<String?>(json['jobId']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'hostId': serializer.toJson<String>(hostId),
      'promptId': serializer.toJson<String>(promptId),
      'ownerUserKey': serializer.toJson<String>(ownerUserKey),
      'scopeKey': serializer.toJson<String>(scopeKey),
      'firstPayloadSource': serializer.toJson<String>(firstPayloadSource),
      'frozenPayloadJson': serializer.toJson<String>(frozenPayloadJson),
      'delivery': serializer.toJson<String?>(delivery),
      'deliveryState': serializer.toJson<String>(deliveryState),
      'lastErrorCode': serializer.toJson<int?>(lastErrorCode),
      'jobId': serializer.toJson<String?>(jobId),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  LocalOutboxRow copyWith({
    String? hostId,
    String? promptId,
    String? ownerUserKey,
    String? scopeKey,
    String? firstPayloadSource,
    String? frozenPayloadJson,
    Value<String?> delivery = const Value.absent(),
    String? deliveryState,
    Value<int?> lastErrorCode = const Value.absent(),
    Value<String?> jobId = const Value.absent(),
    int? createdAtMs,
    int? updatedAtMs,
  }) => LocalOutboxRow(
    hostId: hostId ?? this.hostId,
    promptId: promptId ?? this.promptId,
    ownerUserKey: ownerUserKey ?? this.ownerUserKey,
    scopeKey: scopeKey ?? this.scopeKey,
    firstPayloadSource: firstPayloadSource ?? this.firstPayloadSource,
    frozenPayloadJson: frozenPayloadJson ?? this.frozenPayloadJson,
    delivery: delivery.present ? delivery.value : this.delivery,
    deliveryState: deliveryState ?? this.deliveryState,
    lastErrorCode: lastErrorCode.present
        ? lastErrorCode.value
        : this.lastErrorCode,
    jobId: jobId.present ? jobId.value : this.jobId,
    createdAtMs: createdAtMs ?? this.createdAtMs,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  LocalOutboxRow copyWithCompanion(LocalOutboxCompanion data) {
    return LocalOutboxRow(
      hostId: data.hostId.present ? data.hostId.value : this.hostId,
      promptId: data.promptId.present ? data.promptId.value : this.promptId,
      ownerUserKey: data.ownerUserKey.present
          ? data.ownerUserKey.value
          : this.ownerUserKey,
      scopeKey: data.scopeKey.present ? data.scopeKey.value : this.scopeKey,
      firstPayloadSource: data.firstPayloadSource.present
          ? data.firstPayloadSource.value
          : this.firstPayloadSource,
      frozenPayloadJson: data.frozenPayloadJson.present
          ? data.frozenPayloadJson.value
          : this.frozenPayloadJson,
      delivery: data.delivery.present ? data.delivery.value : this.delivery,
      deliveryState: data.deliveryState.present
          ? data.deliveryState.value
          : this.deliveryState,
      lastErrorCode: data.lastErrorCode.present
          ? data.lastErrorCode.value
          : this.lastErrorCode,
      jobId: data.jobId.present ? data.jobId.value : this.jobId,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalOutboxRow(')
          ..write('hostId: $hostId, ')
          ..write('promptId: $promptId, ')
          ..write('ownerUserKey: $ownerUserKey, ')
          ..write('scopeKey: $scopeKey, ')
          ..write('firstPayloadSource: $firstPayloadSource, ')
          ..write('frozenPayloadJson: $frozenPayloadJson, ')
          ..write('delivery: $delivery, ')
          ..write('deliveryState: $deliveryState, ')
          ..write('lastErrorCode: $lastErrorCode, ')
          ..write('jobId: $jobId, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    hostId,
    promptId,
    ownerUserKey,
    scopeKey,
    firstPayloadSource,
    frozenPayloadJson,
    delivery,
    deliveryState,
    lastErrorCode,
    jobId,
    createdAtMs,
    updatedAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalOutboxRow &&
          other.hostId == this.hostId &&
          other.promptId == this.promptId &&
          other.ownerUserKey == this.ownerUserKey &&
          other.scopeKey == this.scopeKey &&
          other.firstPayloadSource == this.firstPayloadSource &&
          other.frozenPayloadJson == this.frozenPayloadJson &&
          other.delivery == this.delivery &&
          other.deliveryState == this.deliveryState &&
          other.lastErrorCode == this.lastErrorCode &&
          other.jobId == this.jobId &&
          other.createdAtMs == this.createdAtMs &&
          other.updatedAtMs == this.updatedAtMs);
}

class LocalOutboxCompanion extends UpdateCompanion<LocalOutboxRow> {
  final Value<String> hostId;
  final Value<String> promptId;
  final Value<String> ownerUserKey;
  final Value<String> scopeKey;
  final Value<String> firstPayloadSource;
  final Value<String> frozenPayloadJson;
  final Value<String?> delivery;
  final Value<String> deliveryState;
  final Value<int?> lastErrorCode;
  final Value<String?> jobId;
  final Value<int> createdAtMs;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const LocalOutboxCompanion({
    this.hostId = const Value.absent(),
    this.promptId = const Value.absent(),
    this.ownerUserKey = const Value.absent(),
    this.scopeKey = const Value.absent(),
    this.firstPayloadSource = const Value.absent(),
    this.frozenPayloadJson = const Value.absent(),
    this.delivery = const Value.absent(),
    this.deliveryState = const Value.absent(),
    this.lastErrorCode = const Value.absent(),
    this.jobId = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalOutboxCompanion.insert({
    required String hostId,
    required String promptId,
    required String ownerUserKey,
    required String scopeKey,
    required String firstPayloadSource,
    required String frozenPayloadJson,
    this.delivery = const Value.absent(),
    required String deliveryState,
    this.lastErrorCode = const Value.absent(),
    this.jobId = const Value.absent(),
    required int createdAtMs,
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : hostId = Value(hostId),
       promptId = Value(promptId),
       ownerUserKey = Value(ownerUserKey),
       scopeKey = Value(scopeKey),
       firstPayloadSource = Value(firstPayloadSource),
       frozenPayloadJson = Value(frozenPayloadJson),
       deliveryState = Value(deliveryState),
       createdAtMs = Value(createdAtMs),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<LocalOutboxRow> custom({
    Expression<String>? hostId,
    Expression<String>? promptId,
    Expression<String>? ownerUserKey,
    Expression<String>? scopeKey,
    Expression<String>? firstPayloadSource,
    Expression<String>? frozenPayloadJson,
    Expression<String>? delivery,
    Expression<String>? deliveryState,
    Expression<int>? lastErrorCode,
    Expression<String>? jobId,
    Expression<int>? createdAtMs,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (hostId != null) 'host_id': hostId,
      if (promptId != null) 'prompt_id': promptId,
      if (ownerUserKey != null) 'owner_user_key': ownerUserKey,
      if (scopeKey != null) 'scope_key': scopeKey,
      if (firstPayloadSource != null)
        'first_payload_source': firstPayloadSource,
      if (frozenPayloadJson != null) 'frozen_payload_json': frozenPayloadJson,
      if (delivery != null) 'delivery': delivery,
      if (deliveryState != null) 'delivery_state': deliveryState,
      if (lastErrorCode != null) 'last_error_code': lastErrorCode,
      if (jobId != null) 'job_id': jobId,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalOutboxCompanion copyWith({
    Value<String>? hostId,
    Value<String>? promptId,
    Value<String>? ownerUserKey,
    Value<String>? scopeKey,
    Value<String>? firstPayloadSource,
    Value<String>? frozenPayloadJson,
    Value<String?>? delivery,
    Value<String>? deliveryState,
    Value<int?>? lastErrorCode,
    Value<String?>? jobId,
    Value<int>? createdAtMs,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return LocalOutboxCompanion(
      hostId: hostId ?? this.hostId,
      promptId: promptId ?? this.promptId,
      ownerUserKey: ownerUserKey ?? this.ownerUserKey,
      scopeKey: scopeKey ?? this.scopeKey,
      firstPayloadSource: firstPayloadSource ?? this.firstPayloadSource,
      frozenPayloadJson: frozenPayloadJson ?? this.frozenPayloadJson,
      delivery: delivery ?? this.delivery,
      deliveryState: deliveryState ?? this.deliveryState,
      lastErrorCode: lastErrorCode ?? this.lastErrorCode,
      jobId: jobId ?? this.jobId,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (hostId.present) {
      map['host_id'] = Variable<String>(hostId.value);
    }
    if (promptId.present) {
      map['prompt_id'] = Variable<String>(promptId.value);
    }
    if (ownerUserKey.present) {
      map['owner_user_key'] = Variable<String>(ownerUserKey.value);
    }
    if (scopeKey.present) {
      map['scope_key'] = Variable<String>(scopeKey.value);
    }
    if (firstPayloadSource.present) {
      map['first_payload_source'] = Variable<String>(firstPayloadSource.value);
    }
    if (frozenPayloadJson.present) {
      map['frozen_payload_json'] = Variable<String>(frozenPayloadJson.value);
    }
    if (delivery.present) {
      map['delivery'] = Variable<String>(delivery.value);
    }
    if (deliveryState.present) {
      map['delivery_state'] = Variable<String>(deliveryState.value);
    }
    if (lastErrorCode.present) {
      map['last_error_code'] = Variable<int>(lastErrorCode.value);
    }
    if (jobId.present) {
      map['job_id'] = Variable<String>(jobId.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalOutboxCompanion(')
          ..write('hostId: $hostId, ')
          ..write('promptId: $promptId, ')
          ..write('ownerUserKey: $ownerUserKey, ')
          ..write('scopeKey: $scopeKey, ')
          ..write('firstPayloadSource: $firstPayloadSource, ')
          ..write('frozenPayloadJson: $frozenPayloadJson, ')
          ..write('delivery: $delivery, ')
          ..write('deliveryState: $deliveryState, ')
          ..write('lastErrorCode: $lastErrorCode, ')
          ..write('jobId: $jobId, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $UserLocalSettingsTable extends UserLocalSettings
    with TableInfo<$UserLocalSettingsTable, UserLocalSettingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $UserLocalSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ownerUserKeyMeta = const VerificationMeta(
    'ownerUserKey',
  );
  @override
  late final GeneratedColumn<String> ownerUserKey = GeneratedColumn<String>(
    'owner_user_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hostIdMeta = const VerificationMeta('hostId');
  @override
  late final GeneratedColumn<String> hostId = GeneratedColumn<String>(
    'host_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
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
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    key,
    ownerUserKey,
    hostId,
    value,
    updatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'user_local_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<UserLocalSettingRow> instance, {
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
    if (data.containsKey('owner_user_key')) {
      context.handle(
        _ownerUserKeyMeta,
        ownerUserKey.isAcceptableOrUnknown(
          data['owner_user_key']!,
          _ownerUserKeyMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_ownerUserKeyMeta);
    }
    if (data.containsKey('host_id')) {
      context.handle(
        _hostIdMeta,
        hostId.isAcceptableOrUnknown(data['host_id']!, _hostIdMeta),
      );
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key, ownerUserKey, hostId};
  @override
  UserLocalSettingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return UserLocalSettingRow(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      ownerUserKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_user_key'],
      )!,
      hostId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}host_id'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $UserLocalSettingsTable createAlias(String alias) {
    return $UserLocalSettingsTable(attachedDatabase, alias);
  }
}

class UserLocalSettingRow extends DataClass
    implements Insertable<UserLocalSettingRow> {
  final String key;
  final String ownerUserKey;
  final String hostId;
  final String value;
  final int updatedAtMs;
  const UserLocalSettingRow({
    required this.key,
    required this.ownerUserKey,
    required this.hostId,
    required this.value,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['owner_user_key'] = Variable<String>(ownerUserKey);
    map['host_id'] = Variable<String>(hostId);
    map['value'] = Variable<String>(value);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  UserLocalSettingsCompanion toCompanion(bool nullToAbsent) {
    return UserLocalSettingsCompanion(
      key: Value(key),
      ownerUserKey: Value(ownerUserKey),
      hostId: Value(hostId),
      value: Value(value),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory UserLocalSettingRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return UserLocalSettingRow(
      key: serializer.fromJson<String>(json['key']),
      ownerUserKey: serializer.fromJson<String>(json['ownerUserKey']),
      hostId: serializer.fromJson<String>(json['hostId']),
      value: serializer.fromJson<String>(json['value']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'ownerUserKey': serializer.toJson<String>(ownerUserKey),
      'hostId': serializer.toJson<String>(hostId),
      'value': serializer.toJson<String>(value),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  UserLocalSettingRow copyWith({
    String? key,
    String? ownerUserKey,
    String? hostId,
    String? value,
    int? updatedAtMs,
  }) => UserLocalSettingRow(
    key: key ?? this.key,
    ownerUserKey: ownerUserKey ?? this.ownerUserKey,
    hostId: hostId ?? this.hostId,
    value: value ?? this.value,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  UserLocalSettingRow copyWithCompanion(UserLocalSettingsCompanion data) {
    return UserLocalSettingRow(
      key: data.key.present ? data.key.value : this.key,
      ownerUserKey: data.ownerUserKey.present
          ? data.ownerUserKey.value
          : this.ownerUserKey,
      hostId: data.hostId.present ? data.hostId.value : this.hostId,
      value: data.value.present ? data.value.value : this.value,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('UserLocalSettingRow(')
          ..write('key: $key, ')
          ..write('ownerUserKey: $ownerUserKey, ')
          ..write('hostId: $hostId, ')
          ..write('value: $value, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(key, ownerUserKey, hostId, value, updatedAtMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UserLocalSettingRow &&
          other.key == this.key &&
          other.ownerUserKey == this.ownerUserKey &&
          other.hostId == this.hostId &&
          other.value == this.value &&
          other.updatedAtMs == this.updatedAtMs);
}

class UserLocalSettingsCompanion extends UpdateCompanion<UserLocalSettingRow> {
  final Value<String> key;
  final Value<String> ownerUserKey;
  final Value<String> hostId;
  final Value<String> value;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const UserLocalSettingsCompanion({
    this.key = const Value.absent(),
    this.ownerUserKey = const Value.absent(),
    this.hostId = const Value.absent(),
    this.value = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  UserLocalSettingsCompanion.insert({
    required String key,
    required String ownerUserKey,
    this.hostId = const Value.absent(),
    required String value,
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       ownerUserKey = Value(ownerUserKey),
       value = Value(value),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<UserLocalSettingRow> custom({
    Expression<String>? key,
    Expression<String>? ownerUserKey,
    Expression<String>? hostId,
    Expression<String>? value,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (ownerUserKey != null) 'owner_user_key': ownerUserKey,
      if (hostId != null) 'host_id': hostId,
      if (value != null) 'value': value,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  UserLocalSettingsCompanion copyWith({
    Value<String>? key,
    Value<String>? ownerUserKey,
    Value<String>? hostId,
    Value<String>? value,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return UserLocalSettingsCompanion(
      key: key ?? this.key,
      ownerUserKey: ownerUserKey ?? this.ownerUserKey,
      hostId: hostId ?? this.hostId,
      value: value ?? this.value,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (ownerUserKey.present) {
      map['owner_user_key'] = Variable<String>(ownerUserKey.value);
    }
    if (hostId.present) {
      map['host_id'] = Variable<String>(hostId.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UserLocalSettingsCompanion(')
          ..write('key: $key, ')
          ..write('ownerUserKey: $ownerUserKey, ')
          ..write('hostId: $hostId, ')
          ..write('value: $value, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalReadCursorsTable extends LocalReadCursors
    with TableInfo<$LocalReadCursorsTable, LocalReadCursorRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalReadCursorsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _hostIdMeta = const VerificationMeta('hostId');
  @override
  late final GeneratedColumn<String> hostId = GeneratedColumn<String>(
    'host_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ownerUserKeyMeta = const VerificationMeta(
    'ownerUserKey',
  );
  @override
  late final GeneratedColumn<String> ownerUserKey = GeneratedColumn<String>(
    'owner_user_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _agentIdMeta = const VerificationMeta(
    'agentId',
  );
  @override
  late final GeneratedColumn<String> agentId = GeneratedColumn<String>(
    'agent_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cursorMeta = const VerificationMeta('cursor');
  @override
  late final GeneratedColumn<String> cursor = GeneratedColumn<String>(
    'cursor',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _headMarkerJsonMeta = const VerificationMeta(
    'headMarkerJson',
  );
  @override
  late final GeneratedColumn<String> headMarkerJson = GeneratedColumn<String>(
    'head_marker_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    hostId,
    ownerUserKey,
    sessionId,
    agentId,
    cursor,
    headMarkerJson,
    updatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_read_cursors';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalReadCursorRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('host_id')) {
      context.handle(
        _hostIdMeta,
        hostId.isAcceptableOrUnknown(data['host_id']!, _hostIdMeta),
      );
    } else if (isInserting) {
      context.missing(_hostIdMeta);
    }
    if (data.containsKey('owner_user_key')) {
      context.handle(
        _ownerUserKeyMeta,
        ownerUserKey.isAcceptableOrUnknown(
          data['owner_user_key']!,
          _ownerUserKeyMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_ownerUserKeyMeta);
    }
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('agent_id')) {
      context.handle(
        _agentIdMeta,
        agentId.isAcceptableOrUnknown(data['agent_id']!, _agentIdMeta),
      );
    } else if (isInserting) {
      context.missing(_agentIdMeta);
    }
    if (data.containsKey('cursor')) {
      context.handle(
        _cursorMeta,
        cursor.isAcceptableOrUnknown(data['cursor']!, _cursorMeta),
      );
    } else if (isInserting) {
      context.missing(_cursorMeta);
    }
    if (data.containsKey('head_marker_json')) {
      context.handle(
        _headMarkerJsonMeta,
        headMarkerJson.isAcceptableOrUnknown(
          data['head_marker_json']!,
          _headMarkerJsonMeta,
        ),
      );
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {
    hostId,
    ownerUserKey,
    sessionId,
    agentId,
  };
  @override
  LocalReadCursorRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalReadCursorRow(
      hostId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}host_id'],
      )!,
      ownerUserKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_user_key'],
      )!,
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}session_id'],
      )!,
      agentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}agent_id'],
      )!,
      cursor: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cursor'],
      )!,
      headMarkerJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}head_marker_json'],
      ),
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $LocalReadCursorsTable createAlias(String alias) {
    return $LocalReadCursorsTable(attachedDatabase, alias);
  }
}

class LocalReadCursorRow extends DataClass
    implements Insertable<LocalReadCursorRow> {
  final String hostId;
  final String ownerUserKey;
  final String sessionId;
  final String agentId;
  final String cursor;
  final String? headMarkerJson;
  final int updatedAtMs;
  const LocalReadCursorRow({
    required this.hostId,
    required this.ownerUserKey,
    required this.sessionId,
    required this.agentId,
    required this.cursor,
    this.headMarkerJson,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['host_id'] = Variable<String>(hostId);
    map['owner_user_key'] = Variable<String>(ownerUserKey);
    map['session_id'] = Variable<String>(sessionId);
    map['agent_id'] = Variable<String>(agentId);
    map['cursor'] = Variable<String>(cursor);
    if (!nullToAbsent || headMarkerJson != null) {
      map['head_marker_json'] = Variable<String>(headMarkerJson);
    }
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  LocalReadCursorsCompanion toCompanion(bool nullToAbsent) {
    return LocalReadCursorsCompanion(
      hostId: Value(hostId),
      ownerUserKey: Value(ownerUserKey),
      sessionId: Value(sessionId),
      agentId: Value(agentId),
      cursor: Value(cursor),
      headMarkerJson: headMarkerJson == null && nullToAbsent
          ? const Value.absent()
          : Value(headMarkerJson),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory LocalReadCursorRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalReadCursorRow(
      hostId: serializer.fromJson<String>(json['hostId']),
      ownerUserKey: serializer.fromJson<String>(json['ownerUserKey']),
      sessionId: serializer.fromJson<String>(json['sessionId']),
      agentId: serializer.fromJson<String>(json['agentId']),
      cursor: serializer.fromJson<String>(json['cursor']),
      headMarkerJson: serializer.fromJson<String?>(json['headMarkerJson']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'hostId': serializer.toJson<String>(hostId),
      'ownerUserKey': serializer.toJson<String>(ownerUserKey),
      'sessionId': serializer.toJson<String>(sessionId),
      'agentId': serializer.toJson<String>(agentId),
      'cursor': serializer.toJson<String>(cursor),
      'headMarkerJson': serializer.toJson<String?>(headMarkerJson),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  LocalReadCursorRow copyWith({
    String? hostId,
    String? ownerUserKey,
    String? sessionId,
    String? agentId,
    String? cursor,
    Value<String?> headMarkerJson = const Value.absent(),
    int? updatedAtMs,
  }) => LocalReadCursorRow(
    hostId: hostId ?? this.hostId,
    ownerUserKey: ownerUserKey ?? this.ownerUserKey,
    sessionId: sessionId ?? this.sessionId,
    agentId: agentId ?? this.agentId,
    cursor: cursor ?? this.cursor,
    headMarkerJson: headMarkerJson.present
        ? headMarkerJson.value
        : this.headMarkerJson,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  LocalReadCursorRow copyWithCompanion(LocalReadCursorsCompanion data) {
    return LocalReadCursorRow(
      hostId: data.hostId.present ? data.hostId.value : this.hostId,
      ownerUserKey: data.ownerUserKey.present
          ? data.ownerUserKey.value
          : this.ownerUserKey,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      agentId: data.agentId.present ? data.agentId.value : this.agentId,
      cursor: data.cursor.present ? data.cursor.value : this.cursor,
      headMarkerJson: data.headMarkerJson.present
          ? data.headMarkerJson.value
          : this.headMarkerJson,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalReadCursorRow(')
          ..write('hostId: $hostId, ')
          ..write('ownerUserKey: $ownerUserKey, ')
          ..write('sessionId: $sessionId, ')
          ..write('agentId: $agentId, ')
          ..write('cursor: $cursor, ')
          ..write('headMarkerJson: $headMarkerJson, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    hostId,
    ownerUserKey,
    sessionId,
    agentId,
    cursor,
    headMarkerJson,
    updatedAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalReadCursorRow &&
          other.hostId == this.hostId &&
          other.ownerUserKey == this.ownerUserKey &&
          other.sessionId == this.sessionId &&
          other.agentId == this.agentId &&
          other.cursor == this.cursor &&
          other.headMarkerJson == this.headMarkerJson &&
          other.updatedAtMs == this.updatedAtMs);
}

class LocalReadCursorsCompanion extends UpdateCompanion<LocalReadCursorRow> {
  final Value<String> hostId;
  final Value<String> ownerUserKey;
  final Value<String> sessionId;
  final Value<String> agentId;
  final Value<String> cursor;
  final Value<String?> headMarkerJson;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const LocalReadCursorsCompanion({
    this.hostId = const Value.absent(),
    this.ownerUserKey = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.agentId = const Value.absent(),
    this.cursor = const Value.absent(),
    this.headMarkerJson = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalReadCursorsCompanion.insert({
    required String hostId,
    required String ownerUserKey,
    required String sessionId,
    required String agentId,
    required String cursor,
    this.headMarkerJson = const Value.absent(),
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : hostId = Value(hostId),
       ownerUserKey = Value(ownerUserKey),
       sessionId = Value(sessionId),
       agentId = Value(agentId),
       cursor = Value(cursor),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<LocalReadCursorRow> custom({
    Expression<String>? hostId,
    Expression<String>? ownerUserKey,
    Expression<String>? sessionId,
    Expression<String>? agentId,
    Expression<String>? cursor,
    Expression<String>? headMarkerJson,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (hostId != null) 'host_id': hostId,
      if (ownerUserKey != null) 'owner_user_key': ownerUserKey,
      if (sessionId != null) 'session_id': sessionId,
      if (agentId != null) 'agent_id': agentId,
      if (cursor != null) 'cursor': cursor,
      if (headMarkerJson != null) 'head_marker_json': headMarkerJson,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalReadCursorsCompanion copyWith({
    Value<String>? hostId,
    Value<String>? ownerUserKey,
    Value<String>? sessionId,
    Value<String>? agentId,
    Value<String>? cursor,
    Value<String?>? headMarkerJson,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return LocalReadCursorsCompanion(
      hostId: hostId ?? this.hostId,
      ownerUserKey: ownerUserKey ?? this.ownerUserKey,
      sessionId: sessionId ?? this.sessionId,
      agentId: agentId ?? this.agentId,
      cursor: cursor ?? this.cursor,
      headMarkerJson: headMarkerJson ?? this.headMarkerJson,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (hostId.present) {
      map['host_id'] = Variable<String>(hostId.value);
    }
    if (ownerUserKey.present) {
      map['owner_user_key'] = Variable<String>(ownerUserKey.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (agentId.present) {
      map['agent_id'] = Variable<String>(agentId.value);
    }
    if (cursor.present) {
      map['cursor'] = Variable<String>(cursor.value);
    }
    if (headMarkerJson.present) {
      map['head_marker_json'] = Variable<String>(headMarkerJson.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalReadCursorsCompanion(')
          ..write('hostId: $hostId, ')
          ..write('ownerUserKey: $ownerUserKey, ')
          ..write('sessionId: $sessionId, ')
          ..write('agentId: $agentId, ')
          ..write('cursor: $cursor, ')
          ..write('headMarkerJson: $headMarkerJson, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CachedProjectsTable extends CachedProjects
    with TableInfo<$CachedProjectsTable, CachedProjectRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedProjectsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _hostIdMeta = const VerificationMeta('hostId');
  @override
  late final GeneratedColumn<String> hostId = GeneratedColumn<String>(
    'host_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _workspaceIdMeta = const VerificationMeta(
    'workspaceId',
  );
  @override
  late final GeneratedColumn<String> workspaceId = GeneratedColumn<String>(
    'workspace_id',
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
  static const VerificationMeta _listRevMeta = const VerificationMeta(
    'listRev',
  );
  @override
  late final GeneratedColumn<int> listRev = GeneratedColumn<int>(
    'list_rev',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    hostId,
    workspaceId,
    payloadJson,
    listRev,
    updatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_projects';
  @override
  VerificationContext validateIntegrity(
    Insertable<CachedProjectRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('host_id')) {
      context.handle(
        _hostIdMeta,
        hostId.isAcceptableOrUnknown(data['host_id']!, _hostIdMeta),
      );
    } else if (isInserting) {
      context.missing(_hostIdMeta);
    }
    if (data.containsKey('workspace_id')) {
      context.handle(
        _workspaceIdMeta,
        workspaceId.isAcceptableOrUnknown(
          data['workspace_id']!,
          _workspaceIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_workspaceIdMeta);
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
    if (data.containsKey('list_rev')) {
      context.handle(
        _listRevMeta,
        listRev.isAcceptableOrUnknown(data['list_rev']!, _listRevMeta),
      );
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {hostId, workspaceId};
  @override
  CachedProjectRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedProjectRow(
      hostId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}host_id'],
      )!,
      workspaceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}workspace_id'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      listRev: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}list_rev'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $CachedProjectsTable createAlias(String alias) {
    return $CachedProjectsTable(attachedDatabase, alias);
  }
}

class CachedProjectRow extends DataClass
    implements Insertable<CachedProjectRow> {
  final String hostId;
  final String workspaceId;
  final String payloadJson;
  final int listRev;
  final int updatedAtMs;
  const CachedProjectRow({
    required this.hostId,
    required this.workspaceId,
    required this.payloadJson,
    required this.listRev,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['host_id'] = Variable<String>(hostId);
    map['workspace_id'] = Variable<String>(workspaceId);
    map['payload_json'] = Variable<String>(payloadJson);
    map['list_rev'] = Variable<int>(listRev);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  CachedProjectsCompanion toCompanion(bool nullToAbsent) {
    return CachedProjectsCompanion(
      hostId: Value(hostId),
      workspaceId: Value(workspaceId),
      payloadJson: Value(payloadJson),
      listRev: Value(listRev),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory CachedProjectRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedProjectRow(
      hostId: serializer.fromJson<String>(json['hostId']),
      workspaceId: serializer.fromJson<String>(json['workspaceId']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      listRev: serializer.fromJson<int>(json['listRev']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'hostId': serializer.toJson<String>(hostId),
      'workspaceId': serializer.toJson<String>(workspaceId),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'listRev': serializer.toJson<int>(listRev),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  CachedProjectRow copyWith({
    String? hostId,
    String? workspaceId,
    String? payloadJson,
    int? listRev,
    int? updatedAtMs,
  }) => CachedProjectRow(
    hostId: hostId ?? this.hostId,
    workspaceId: workspaceId ?? this.workspaceId,
    payloadJson: payloadJson ?? this.payloadJson,
    listRev: listRev ?? this.listRev,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  CachedProjectRow copyWithCompanion(CachedProjectsCompanion data) {
    return CachedProjectRow(
      hostId: data.hostId.present ? data.hostId.value : this.hostId,
      workspaceId: data.workspaceId.present
          ? data.workspaceId.value
          : this.workspaceId,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      listRev: data.listRev.present ? data.listRev.value : this.listRev,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedProjectRow(')
          ..write('hostId: $hostId, ')
          ..write('workspaceId: $workspaceId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('listRev: $listRev, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(hostId, workspaceId, payloadJson, listRev, updatedAtMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedProjectRow &&
          other.hostId == this.hostId &&
          other.workspaceId == this.workspaceId &&
          other.payloadJson == this.payloadJson &&
          other.listRev == this.listRev &&
          other.updatedAtMs == this.updatedAtMs);
}

class CachedProjectsCompanion extends UpdateCompanion<CachedProjectRow> {
  final Value<String> hostId;
  final Value<String> workspaceId;
  final Value<String> payloadJson;
  final Value<int> listRev;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const CachedProjectsCompanion({
    this.hostId = const Value.absent(),
    this.workspaceId = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.listRev = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedProjectsCompanion.insert({
    required String hostId,
    required String workspaceId,
    required String payloadJson,
    this.listRev = const Value.absent(),
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : hostId = Value(hostId),
       workspaceId = Value(workspaceId),
       payloadJson = Value(payloadJson),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<CachedProjectRow> custom({
    Expression<String>? hostId,
    Expression<String>? workspaceId,
    Expression<String>? payloadJson,
    Expression<int>? listRev,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (hostId != null) 'host_id': hostId,
      if (workspaceId != null) 'workspace_id': workspaceId,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (listRev != null) 'list_rev': listRev,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedProjectsCompanion copyWith({
    Value<String>? hostId,
    Value<String>? workspaceId,
    Value<String>? payloadJson,
    Value<int>? listRev,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return CachedProjectsCompanion(
      hostId: hostId ?? this.hostId,
      workspaceId: workspaceId ?? this.workspaceId,
      payloadJson: payloadJson ?? this.payloadJson,
      listRev: listRev ?? this.listRev,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (hostId.present) {
      map['host_id'] = Variable<String>(hostId.value);
    }
    if (workspaceId.present) {
      map['workspace_id'] = Variable<String>(workspaceId.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (listRev.present) {
      map['list_rev'] = Variable<int>(listRev.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedProjectsCompanion(')
          ..write('hostId: $hostId, ')
          ..write('workspaceId: $workspaceId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('listRev: $listRev, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CachedSessionsTable extends CachedSessions
    with TableInfo<$CachedSessionsTable, CachedSessionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedSessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _hostIdMeta = const VerificationMeta('hostId');
  @override
  late final GeneratedColumn<String> hostId = GeneratedColumn<String>(
    'host_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _workspaceIdMeta = const VerificationMeta(
    'workspaceId',
  );
  @override
  late final GeneratedColumn<String> workspaceId = GeneratedColumn<String>(
    'workspace_id',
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
  static const VerificationMeta _listRevMeta = const VerificationMeta(
    'listRev',
  );
  @override
  late final GeneratedColumn<int> listRev = GeneratedColumn<int>(
    'list_rev',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    hostId,
    sessionId,
    workspaceId,
    title,
    payloadJson,
    listRev,
    updatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<CachedSessionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('host_id')) {
      context.handle(
        _hostIdMeta,
        hostId.isAcceptableOrUnknown(data['host_id']!, _hostIdMeta),
      );
    } else if (isInserting) {
      context.missing(_hostIdMeta);
    }
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('workspace_id')) {
      context.handle(
        _workspaceIdMeta,
        workspaceId.isAcceptableOrUnknown(
          data['workspace_id']!,
          _workspaceIdMeta,
        ),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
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
    if (data.containsKey('list_rev')) {
      context.handle(
        _listRevMeta,
        listRev.isAcceptableOrUnknown(data['list_rev']!, _listRevMeta),
      );
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {hostId, sessionId};
  @override
  CachedSessionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedSessionRow(
      hostId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}host_id'],
      )!,
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}session_id'],
      )!,
      workspaceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}workspace_id'],
      ),
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      ),
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      listRev: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}list_rev'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $CachedSessionsTable createAlias(String alias) {
    return $CachedSessionsTable(attachedDatabase, alias);
  }
}

class CachedSessionRow extends DataClass
    implements Insertable<CachedSessionRow> {
  final String hostId;
  final String sessionId;
  final String? workspaceId;
  final String? title;
  final String payloadJson;
  final int listRev;
  final int updatedAtMs;
  const CachedSessionRow({
    required this.hostId,
    required this.sessionId,
    this.workspaceId,
    this.title,
    required this.payloadJson,
    required this.listRev,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['host_id'] = Variable<String>(hostId);
    map['session_id'] = Variable<String>(sessionId);
    if (!nullToAbsent || workspaceId != null) {
      map['workspace_id'] = Variable<String>(workspaceId);
    }
    if (!nullToAbsent || title != null) {
      map['title'] = Variable<String>(title);
    }
    map['payload_json'] = Variable<String>(payloadJson);
    map['list_rev'] = Variable<int>(listRev);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  CachedSessionsCompanion toCompanion(bool nullToAbsent) {
    return CachedSessionsCompanion(
      hostId: Value(hostId),
      sessionId: Value(sessionId),
      workspaceId: workspaceId == null && nullToAbsent
          ? const Value.absent()
          : Value(workspaceId),
      title: title == null && nullToAbsent
          ? const Value.absent()
          : Value(title),
      payloadJson: Value(payloadJson),
      listRev: Value(listRev),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory CachedSessionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedSessionRow(
      hostId: serializer.fromJson<String>(json['hostId']),
      sessionId: serializer.fromJson<String>(json['sessionId']),
      workspaceId: serializer.fromJson<String?>(json['workspaceId']),
      title: serializer.fromJson<String?>(json['title']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      listRev: serializer.fromJson<int>(json['listRev']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'hostId': serializer.toJson<String>(hostId),
      'sessionId': serializer.toJson<String>(sessionId),
      'workspaceId': serializer.toJson<String?>(workspaceId),
      'title': serializer.toJson<String?>(title),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'listRev': serializer.toJson<int>(listRev),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  CachedSessionRow copyWith({
    String? hostId,
    String? sessionId,
    Value<String?> workspaceId = const Value.absent(),
    Value<String?> title = const Value.absent(),
    String? payloadJson,
    int? listRev,
    int? updatedAtMs,
  }) => CachedSessionRow(
    hostId: hostId ?? this.hostId,
    sessionId: sessionId ?? this.sessionId,
    workspaceId: workspaceId.present ? workspaceId.value : this.workspaceId,
    title: title.present ? title.value : this.title,
    payloadJson: payloadJson ?? this.payloadJson,
    listRev: listRev ?? this.listRev,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  CachedSessionRow copyWithCompanion(CachedSessionsCompanion data) {
    return CachedSessionRow(
      hostId: data.hostId.present ? data.hostId.value : this.hostId,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      workspaceId: data.workspaceId.present
          ? data.workspaceId.value
          : this.workspaceId,
      title: data.title.present ? data.title.value : this.title,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      listRev: data.listRev.present ? data.listRev.value : this.listRev,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedSessionRow(')
          ..write('hostId: $hostId, ')
          ..write('sessionId: $sessionId, ')
          ..write('workspaceId: $workspaceId, ')
          ..write('title: $title, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('listRev: $listRev, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    hostId,
    sessionId,
    workspaceId,
    title,
    payloadJson,
    listRev,
    updatedAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedSessionRow &&
          other.hostId == this.hostId &&
          other.sessionId == this.sessionId &&
          other.workspaceId == this.workspaceId &&
          other.title == this.title &&
          other.payloadJson == this.payloadJson &&
          other.listRev == this.listRev &&
          other.updatedAtMs == this.updatedAtMs);
}

class CachedSessionsCompanion extends UpdateCompanion<CachedSessionRow> {
  final Value<String> hostId;
  final Value<String> sessionId;
  final Value<String?> workspaceId;
  final Value<String?> title;
  final Value<String> payloadJson;
  final Value<int> listRev;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const CachedSessionsCompanion({
    this.hostId = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.workspaceId = const Value.absent(),
    this.title = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.listRev = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedSessionsCompanion.insert({
    required String hostId,
    required String sessionId,
    this.workspaceId = const Value.absent(),
    this.title = const Value.absent(),
    required String payloadJson,
    this.listRev = const Value.absent(),
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : hostId = Value(hostId),
       sessionId = Value(sessionId),
       payloadJson = Value(payloadJson),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<CachedSessionRow> custom({
    Expression<String>? hostId,
    Expression<String>? sessionId,
    Expression<String>? workspaceId,
    Expression<String>? title,
    Expression<String>? payloadJson,
    Expression<int>? listRev,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (hostId != null) 'host_id': hostId,
      if (sessionId != null) 'session_id': sessionId,
      if (workspaceId != null) 'workspace_id': workspaceId,
      if (title != null) 'title': title,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (listRev != null) 'list_rev': listRev,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedSessionsCompanion copyWith({
    Value<String>? hostId,
    Value<String>? sessionId,
    Value<String?>? workspaceId,
    Value<String?>? title,
    Value<String>? payloadJson,
    Value<int>? listRev,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return CachedSessionsCompanion(
      hostId: hostId ?? this.hostId,
      sessionId: sessionId ?? this.sessionId,
      workspaceId: workspaceId ?? this.workspaceId,
      title: title ?? this.title,
      payloadJson: payloadJson ?? this.payloadJson,
      listRev: listRev ?? this.listRev,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (hostId.present) {
      map['host_id'] = Variable<String>(hostId.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (workspaceId.present) {
      map['workspace_id'] = Variable<String>(workspaceId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (listRev.present) {
      map['list_rev'] = Variable<int>(listRev.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedSessionsCompanion(')
          ..write('hostId: $hostId, ')
          ..write('sessionId: $sessionId, ')
          ..write('workspaceId: $workspaceId, ')
          ..write('title: $title, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('listRev: $listRev, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CachedTurnsTable extends CachedTurns
    with TableInfo<$CachedTurnsTable, CachedTurnRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedTurnsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _hostIdMeta = const VerificationMeta('hostId');
  @override
  late final GeneratedColumn<String> hostId = GeneratedColumn<String>(
    'host_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _agentIdMeta = const VerificationMeta(
    'agentId',
  );
  @override
  late final GeneratedColumn<String> agentId = GeneratedColumn<String>(
    'agent_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _turnIdMeta = const VerificationMeta('turnId');
  @override
  late final GeneratedColumn<String> turnId = GeneratedColumn<String>(
    'turn_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ordinalMeta = const VerificationMeta(
    'ordinal',
  );
  @override
  late final GeneratedColumn<int> ordinal = GeneratedColumn<int>(
    'ordinal',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _turnNumberMeta = const VerificationMeta(
    'turnNumber',
  );
  @override
  late final GeneratedColumn<int> turnNumber = GeneratedColumn<int>(
    'turn_number',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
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
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    hostId,
    sessionId,
    agentId,
    turnId,
    ordinal,
    turnNumber,
    payloadJson,
    updatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_turns';
  @override
  VerificationContext validateIntegrity(
    Insertable<CachedTurnRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('host_id')) {
      context.handle(
        _hostIdMeta,
        hostId.isAcceptableOrUnknown(data['host_id']!, _hostIdMeta),
      );
    } else if (isInserting) {
      context.missing(_hostIdMeta);
    }
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('agent_id')) {
      context.handle(
        _agentIdMeta,
        agentId.isAcceptableOrUnknown(data['agent_id']!, _agentIdMeta),
      );
    } else if (isInserting) {
      context.missing(_agentIdMeta);
    }
    if (data.containsKey('turn_id')) {
      context.handle(
        _turnIdMeta,
        turnId.isAcceptableOrUnknown(data['turn_id']!, _turnIdMeta),
      );
    } else if (isInserting) {
      context.missing(_turnIdMeta);
    }
    if (data.containsKey('ordinal')) {
      context.handle(
        _ordinalMeta,
        ordinal.isAcceptableOrUnknown(data['ordinal']!, _ordinalMeta),
      );
    } else if (isInserting) {
      context.missing(_ordinalMeta);
    }
    if (data.containsKey('turn_number')) {
      context.handle(
        _turnNumberMeta,
        turnNumber.isAcceptableOrUnknown(data['turn_number']!, _turnNumberMeta),
      );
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
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {hostId, sessionId, agentId, turnId};
  @override
  CachedTurnRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedTurnRow(
      hostId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}host_id'],
      )!,
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}session_id'],
      )!,
      agentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}agent_id'],
      )!,
      turnId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}turn_id'],
      )!,
      ordinal: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ordinal'],
      )!,
      turnNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}turn_number'],
      ),
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $CachedTurnsTable createAlias(String alias) {
    return $CachedTurnsTable(attachedDatabase, alias);
  }
}

class CachedTurnRow extends DataClass implements Insertable<CachedTurnRow> {
  final String hostId;
  final String sessionId;
  final String agentId;
  final String turnId;
  final int ordinal;
  final int? turnNumber;
  final String payloadJson;
  final int updatedAtMs;
  const CachedTurnRow({
    required this.hostId,
    required this.sessionId,
    required this.agentId,
    required this.turnId,
    required this.ordinal,
    this.turnNumber,
    required this.payloadJson,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['host_id'] = Variable<String>(hostId);
    map['session_id'] = Variable<String>(sessionId);
    map['agent_id'] = Variable<String>(agentId);
    map['turn_id'] = Variable<String>(turnId);
    map['ordinal'] = Variable<int>(ordinal);
    if (!nullToAbsent || turnNumber != null) {
      map['turn_number'] = Variable<int>(turnNumber);
    }
    map['payload_json'] = Variable<String>(payloadJson);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  CachedTurnsCompanion toCompanion(bool nullToAbsent) {
    return CachedTurnsCompanion(
      hostId: Value(hostId),
      sessionId: Value(sessionId),
      agentId: Value(agentId),
      turnId: Value(turnId),
      ordinal: Value(ordinal),
      turnNumber: turnNumber == null && nullToAbsent
          ? const Value.absent()
          : Value(turnNumber),
      payloadJson: Value(payloadJson),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory CachedTurnRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedTurnRow(
      hostId: serializer.fromJson<String>(json['hostId']),
      sessionId: serializer.fromJson<String>(json['sessionId']),
      agentId: serializer.fromJson<String>(json['agentId']),
      turnId: serializer.fromJson<String>(json['turnId']),
      ordinal: serializer.fromJson<int>(json['ordinal']),
      turnNumber: serializer.fromJson<int?>(json['turnNumber']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'hostId': serializer.toJson<String>(hostId),
      'sessionId': serializer.toJson<String>(sessionId),
      'agentId': serializer.toJson<String>(agentId),
      'turnId': serializer.toJson<String>(turnId),
      'ordinal': serializer.toJson<int>(ordinal),
      'turnNumber': serializer.toJson<int?>(turnNumber),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  CachedTurnRow copyWith({
    String? hostId,
    String? sessionId,
    String? agentId,
    String? turnId,
    int? ordinal,
    Value<int?> turnNumber = const Value.absent(),
    String? payloadJson,
    int? updatedAtMs,
  }) => CachedTurnRow(
    hostId: hostId ?? this.hostId,
    sessionId: sessionId ?? this.sessionId,
    agentId: agentId ?? this.agentId,
    turnId: turnId ?? this.turnId,
    ordinal: ordinal ?? this.ordinal,
    turnNumber: turnNumber.present ? turnNumber.value : this.turnNumber,
    payloadJson: payloadJson ?? this.payloadJson,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  CachedTurnRow copyWithCompanion(CachedTurnsCompanion data) {
    return CachedTurnRow(
      hostId: data.hostId.present ? data.hostId.value : this.hostId,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      agentId: data.agentId.present ? data.agentId.value : this.agentId,
      turnId: data.turnId.present ? data.turnId.value : this.turnId,
      ordinal: data.ordinal.present ? data.ordinal.value : this.ordinal,
      turnNumber: data.turnNumber.present
          ? data.turnNumber.value
          : this.turnNumber,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedTurnRow(')
          ..write('hostId: $hostId, ')
          ..write('sessionId: $sessionId, ')
          ..write('agentId: $agentId, ')
          ..write('turnId: $turnId, ')
          ..write('ordinal: $ordinal, ')
          ..write('turnNumber: $turnNumber, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    hostId,
    sessionId,
    agentId,
    turnId,
    ordinal,
    turnNumber,
    payloadJson,
    updatedAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedTurnRow &&
          other.hostId == this.hostId &&
          other.sessionId == this.sessionId &&
          other.agentId == this.agentId &&
          other.turnId == this.turnId &&
          other.ordinal == this.ordinal &&
          other.turnNumber == this.turnNumber &&
          other.payloadJson == this.payloadJson &&
          other.updatedAtMs == this.updatedAtMs);
}

class CachedTurnsCompanion extends UpdateCompanion<CachedTurnRow> {
  final Value<String> hostId;
  final Value<String> sessionId;
  final Value<String> agentId;
  final Value<String> turnId;
  final Value<int> ordinal;
  final Value<int?> turnNumber;
  final Value<String> payloadJson;
  final Value<int> updatedAtMs;
  final Value<int> rowid;
  const CachedTurnsCompanion({
    this.hostId = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.agentId = const Value.absent(),
    this.turnId = const Value.absent(),
    this.ordinal = const Value.absent(),
    this.turnNumber = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedTurnsCompanion.insert({
    required String hostId,
    required String sessionId,
    required String agentId,
    required String turnId,
    required int ordinal,
    this.turnNumber = const Value.absent(),
    required String payloadJson,
    required int updatedAtMs,
    this.rowid = const Value.absent(),
  }) : hostId = Value(hostId),
       sessionId = Value(sessionId),
       agentId = Value(agentId),
       turnId = Value(turnId),
       ordinal = Value(ordinal),
       payloadJson = Value(payloadJson),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<CachedTurnRow> custom({
    Expression<String>? hostId,
    Expression<String>? sessionId,
    Expression<String>? agentId,
    Expression<String>? turnId,
    Expression<int>? ordinal,
    Expression<int>? turnNumber,
    Expression<String>? payloadJson,
    Expression<int>? updatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (hostId != null) 'host_id': hostId,
      if (sessionId != null) 'session_id': sessionId,
      if (agentId != null) 'agent_id': agentId,
      if (turnId != null) 'turn_id': turnId,
      if (ordinal != null) 'ordinal': ordinal,
      if (turnNumber != null) 'turn_number': turnNumber,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedTurnsCompanion copyWith({
    Value<String>? hostId,
    Value<String>? sessionId,
    Value<String>? agentId,
    Value<String>? turnId,
    Value<int>? ordinal,
    Value<int?>? turnNumber,
    Value<String>? payloadJson,
    Value<int>? updatedAtMs,
    Value<int>? rowid,
  }) {
    return CachedTurnsCompanion(
      hostId: hostId ?? this.hostId,
      sessionId: sessionId ?? this.sessionId,
      agentId: agentId ?? this.agentId,
      turnId: turnId ?? this.turnId,
      ordinal: ordinal ?? this.ordinal,
      turnNumber: turnNumber ?? this.turnNumber,
      payloadJson: payloadJson ?? this.payloadJson,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (hostId.present) {
      map['host_id'] = Variable<String>(hostId.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (agentId.present) {
      map['agent_id'] = Variable<String>(agentId.value);
    }
    if (turnId.present) {
      map['turn_id'] = Variable<String>(turnId.value);
    }
    if (ordinal.present) {
      map['ordinal'] = Variable<int>(ordinal.value);
    }
    if (turnNumber.present) {
      map['turn_number'] = Variable<int>(turnNumber.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedTurnsCompanion(')
          ..write('hostId: $hostId, ')
          ..write('sessionId: $sessionId, ')
          ..write('agentId: $agentId, ')
          ..write('turnId: $turnId, ')
          ..write('ordinal: $ordinal, ')
          ..write('turnNumber: $turnNumber, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $HostProfilesTable hostProfiles = $HostProfilesTable(this);
  late final $ComposerStatesTable composerStates = $ComposerStatesTable(this);
  late final $ComposerLocalUpdatesTable composerLocalUpdates =
      $ComposerLocalUpdatesTable(this);
  late final $DraftAttachmentFilesTable draftAttachmentFiles =
      $DraftAttachmentFilesTable(this);
  late final $LocalOutboxTable localOutbox = $LocalOutboxTable(this);
  late final $UserLocalSettingsTable userLocalSettings =
      $UserLocalSettingsTable(this);
  late final $LocalReadCursorsTable localReadCursors = $LocalReadCursorsTable(
    this,
  );
  late final $CachedProjectsTable cachedProjects = $CachedProjectsTable(this);
  late final $CachedSessionsTable cachedSessions = $CachedSessionsTable(this);
  late final $CachedTurnsTable cachedTurns = $CachedTurnsTable(this);
  late final Index idxComposerLocalUpdatesScopeSeq = Index(
    'idx_composer_local_updates_scope_seq',
    'CREATE INDEX idx_composer_local_updates_scope_seq ON composer_local_updates (host_id, owner_user_key, scope_key, seq)',
  );
  late final Index idxLocalOutboxHostStateCreated = Index(
    'idx_local_outbox_host_state_created',
    'CREATE INDEX idx_local_outbox_host_state_created ON local_outbox (host_id, delivery_state, created_at_ms)',
  );
  late final Index idxCachedSessionsHostWorkspace = Index(
    'idx_cached_sessions_host_workspace',
    'CREATE INDEX idx_cached_sessions_host_workspace ON cached_sessions (host_id, workspace_id)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    hostProfiles,
    composerStates,
    composerLocalUpdates,
    draftAttachmentFiles,
    localOutbox,
    userLocalSettings,
    localReadCursors,
    cachedProjects,
    cachedSessions,
    cachedTurns,
    idxComposerLocalUpdatesScopeSeq,
    idxLocalOutboxHostStateCreated,
    idxCachedSessionsHostWorkspace,
  ];
}

typedef $$HostProfilesTableCreateCompanionBuilder =
    HostProfilesCompanion Function({
      required String hostId,
      required String name,
      required String mode,
      Value<String?> lanBaseUrl,
      Value<String?> publicBaseUrl,
      Value<String?> activeBaseUrl,
      Value<String?> gatewayInstanceId,
      Value<String?> serverId,
      Value<bool> pinned,
      Value<bool> enabled,
      required int createdAtMs,
      required int updatedAtMs,
      Value<int> rowid,
    });
typedef $$HostProfilesTableUpdateCompanionBuilder =
    HostProfilesCompanion Function({
      Value<String> hostId,
      Value<String> name,
      Value<String> mode,
      Value<String?> lanBaseUrl,
      Value<String?> publicBaseUrl,
      Value<String?> activeBaseUrl,
      Value<String?> gatewayInstanceId,
      Value<String?> serverId,
      Value<bool> pinned,
      Value<bool> enabled,
      Value<int> createdAtMs,
      Value<int> updatedAtMs,
      Value<int> rowid,
    });

class $$HostProfilesTableFilterComposer
    extends Composer<_$AppDatabase, $HostProfilesTable> {
  $$HostProfilesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get hostId => $composableBuilder(
    column: $table.hostId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lanBaseUrl => $composableBuilder(
    column: $table.lanBaseUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get publicBaseUrl => $composableBuilder(
    column: $table.publicBaseUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get activeBaseUrl => $composableBuilder(
    column: $table.activeBaseUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get gatewayInstanceId => $composableBuilder(
    column: $table.gatewayInstanceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get pinned => $composableBuilder(
    column: $table.pinned,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$HostProfilesTableOrderingComposer
    extends Composer<_$AppDatabase, $HostProfilesTable> {
  $$HostProfilesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get hostId => $composableBuilder(
    column: $table.hostId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lanBaseUrl => $composableBuilder(
    column: $table.lanBaseUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get publicBaseUrl => $composableBuilder(
    column: $table.publicBaseUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get activeBaseUrl => $composableBuilder(
    column: $table.activeBaseUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get gatewayInstanceId => $composableBuilder(
    column: $table.gatewayInstanceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get pinned => $composableBuilder(
    column: $table.pinned,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$HostProfilesTableAnnotationComposer
    extends Composer<_$AppDatabase, $HostProfilesTable> {
  $$HostProfilesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get hostId =>
      $composableBuilder(column: $table.hostId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get mode =>
      $composableBuilder(column: $table.mode, builder: (column) => column);

  GeneratedColumn<String> get lanBaseUrl => $composableBuilder(
    column: $table.lanBaseUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get publicBaseUrl => $composableBuilder(
    column: $table.publicBaseUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get activeBaseUrl => $composableBuilder(
    column: $table.activeBaseUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get gatewayInstanceId => $composableBuilder(
    column: $table.gatewayInstanceId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<bool> get pinned =>
      $composableBuilder(column: $table.pinned, builder: (column) => column);

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );
}

class $$HostProfilesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $HostProfilesTable,
          HostProfileRow,
          $$HostProfilesTableFilterComposer,
          $$HostProfilesTableOrderingComposer,
          $$HostProfilesTableAnnotationComposer,
          $$HostProfilesTableCreateCompanionBuilder,
          $$HostProfilesTableUpdateCompanionBuilder,
          (
            HostProfileRow,
            BaseReferences<_$AppDatabase, $HostProfilesTable, HostProfileRow>,
          ),
          HostProfileRow,
          PrefetchHooks Function()
        > {
  $$HostProfilesTableTableManager(_$AppDatabase db, $HostProfilesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HostProfilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HostProfilesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$HostProfilesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> hostId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> mode = const Value.absent(),
                Value<String?> lanBaseUrl = const Value.absent(),
                Value<String?> publicBaseUrl = const Value.absent(),
                Value<String?> activeBaseUrl = const Value.absent(),
                Value<String?> gatewayInstanceId = const Value.absent(),
                Value<String?> serverId = const Value.absent(),
                Value<bool> pinned = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => HostProfilesCompanion(
                hostId: hostId,
                name: name,
                mode: mode,
                lanBaseUrl: lanBaseUrl,
                publicBaseUrl: publicBaseUrl,
                activeBaseUrl: activeBaseUrl,
                gatewayInstanceId: gatewayInstanceId,
                serverId: serverId,
                pinned: pinned,
                enabled: enabled,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String hostId,
                required String name,
                required String mode,
                Value<String?> lanBaseUrl = const Value.absent(),
                Value<String?> publicBaseUrl = const Value.absent(),
                Value<String?> activeBaseUrl = const Value.absent(),
                Value<String?> gatewayInstanceId = const Value.absent(),
                Value<String?> serverId = const Value.absent(),
                Value<bool> pinned = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                required int createdAtMs,
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => HostProfilesCompanion.insert(
                hostId: hostId,
                name: name,
                mode: mode,
                lanBaseUrl: lanBaseUrl,
                publicBaseUrl: publicBaseUrl,
                activeBaseUrl: activeBaseUrl,
                gatewayInstanceId: gatewayInstanceId,
                serverId: serverId,
                pinned: pinned,
                enabled: enabled,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$HostProfilesTable, HostProfileRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $HostProfilesTable,
                    HostProfileRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$HostProfilesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $HostProfilesTable,
      HostProfileRow,
      $$HostProfilesTableFilterComposer,
      $$HostProfilesTableOrderingComposer,
      $$HostProfilesTableAnnotationComposer,
      $$HostProfilesTableCreateCompanionBuilder,
      $$HostProfilesTableUpdateCompanionBuilder,
      (
        HostProfileRow,
        BaseReferences<_$AppDatabase, $HostProfilesTable, HostProfileRow>,
      ),
      HostProfileRow,
      PrefetchHooks Function()
    >;
typedef $$ComposerStatesTableCreateCompanionBuilder =
    ComposerStatesCompanion Function({
      required String hostId,
      required String ownerUserKey,
      required String scopeKey,
      Value<String> roomKey,
      required Uint8List snapshotBlob,
      Value<String> plainTextPreview,
      Value<int?> selectionBase,
      Value<int?> selectionExtent,
      Value<String?> stagedAttachmentsJson,
      Value<String?> stagedConfigJson,
      Value<String> mode,
      Value<bool> pendingRemote,
      Value<String?> archivedBoundSessionId,
      required int createdAtMs,
      required int updatedAtMs,
      Value<int> localRev,
      Value<int> rowid,
    });
typedef $$ComposerStatesTableUpdateCompanionBuilder =
    ComposerStatesCompanion Function({
      Value<String> hostId,
      Value<String> ownerUserKey,
      Value<String> scopeKey,
      Value<String> roomKey,
      Value<Uint8List> snapshotBlob,
      Value<String> plainTextPreview,
      Value<int?> selectionBase,
      Value<int?> selectionExtent,
      Value<String?> stagedAttachmentsJson,
      Value<String?> stagedConfigJson,
      Value<String> mode,
      Value<bool> pendingRemote,
      Value<String?> archivedBoundSessionId,
      Value<int> createdAtMs,
      Value<int> updatedAtMs,
      Value<int> localRev,
      Value<int> rowid,
    });

class $$ComposerStatesTableFilterComposer
    extends Composer<_$AppDatabase, $ComposerStatesTable> {
  $$ComposerStatesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get hostId => $composableBuilder(
    column: $table.hostId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerUserKey => $composableBuilder(
    column: $table.ownerUserKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scopeKey => $composableBuilder(
    column: $table.scopeKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get roomKey => $composableBuilder(
    column: $table.roomKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get snapshotBlob => $composableBuilder(
    column: $table.snapshotBlob,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get plainTextPreview => $composableBuilder(
    column: $table.plainTextPreview,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get selectionBase => $composableBuilder(
    column: $table.selectionBase,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get selectionExtent => $composableBuilder(
    column: $table.selectionExtent,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get stagedAttachmentsJson => $composableBuilder(
    column: $table.stagedAttachmentsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get stagedConfigJson => $composableBuilder(
    column: $table.stagedConfigJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get pendingRemote => $composableBuilder(
    column: $table.pendingRemote,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get archivedBoundSessionId => $composableBuilder(
    column: $table.archivedBoundSessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get localRev => $composableBuilder(
    column: $table.localRev,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ComposerStatesTableOrderingComposer
    extends Composer<_$AppDatabase, $ComposerStatesTable> {
  $$ComposerStatesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get hostId => $composableBuilder(
    column: $table.hostId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerUserKey => $composableBuilder(
    column: $table.ownerUserKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scopeKey => $composableBuilder(
    column: $table.scopeKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get roomKey => $composableBuilder(
    column: $table.roomKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get snapshotBlob => $composableBuilder(
    column: $table.snapshotBlob,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get plainTextPreview => $composableBuilder(
    column: $table.plainTextPreview,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get selectionBase => $composableBuilder(
    column: $table.selectionBase,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get selectionExtent => $composableBuilder(
    column: $table.selectionExtent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get stagedAttachmentsJson => $composableBuilder(
    column: $table.stagedAttachmentsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get stagedConfigJson => $composableBuilder(
    column: $table.stagedConfigJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get pendingRemote => $composableBuilder(
    column: $table.pendingRemote,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get archivedBoundSessionId => $composableBuilder(
    column: $table.archivedBoundSessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get localRev => $composableBuilder(
    column: $table.localRev,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ComposerStatesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ComposerStatesTable> {
  $$ComposerStatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get hostId =>
      $composableBuilder(column: $table.hostId, builder: (column) => column);

  GeneratedColumn<String> get ownerUserKey => $composableBuilder(
    column: $table.ownerUserKey,
    builder: (column) => column,
  );

  GeneratedColumn<String> get scopeKey =>
      $composableBuilder(column: $table.scopeKey, builder: (column) => column);

  GeneratedColumn<String> get roomKey =>
      $composableBuilder(column: $table.roomKey, builder: (column) => column);

  GeneratedColumn<Uint8List> get snapshotBlob => $composableBuilder(
    column: $table.snapshotBlob,
    builder: (column) => column,
  );

  GeneratedColumn<String> get plainTextPreview => $composableBuilder(
    column: $table.plainTextPreview,
    builder: (column) => column,
  );

  GeneratedColumn<int> get selectionBase => $composableBuilder(
    column: $table.selectionBase,
    builder: (column) => column,
  );

  GeneratedColumn<int> get selectionExtent => $composableBuilder(
    column: $table.selectionExtent,
    builder: (column) => column,
  );

  GeneratedColumn<String> get stagedAttachmentsJson => $composableBuilder(
    column: $table.stagedAttachmentsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get stagedConfigJson => $composableBuilder(
    column: $table.stagedConfigJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get mode =>
      $composableBuilder(column: $table.mode, builder: (column) => column);

  GeneratedColumn<bool> get pendingRemote => $composableBuilder(
    column: $table.pendingRemote,
    builder: (column) => column,
  );

  GeneratedColumn<String> get archivedBoundSessionId => $composableBuilder(
    column: $table.archivedBoundSessionId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get localRev =>
      $composableBuilder(column: $table.localRev, builder: (column) => column);
}

class $$ComposerStatesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ComposerStatesTable,
          ComposerStateRow,
          $$ComposerStatesTableFilterComposer,
          $$ComposerStatesTableOrderingComposer,
          $$ComposerStatesTableAnnotationComposer,
          $$ComposerStatesTableCreateCompanionBuilder,
          $$ComposerStatesTableUpdateCompanionBuilder,
          (
            ComposerStateRow,
            BaseReferences<
              _$AppDatabase,
              $ComposerStatesTable,
              ComposerStateRow
            >,
          ),
          ComposerStateRow,
          PrefetchHooks Function()
        > {
  $$ComposerStatesTableTableManager(
    _$AppDatabase db,
    $ComposerStatesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ComposerStatesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ComposerStatesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ComposerStatesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> hostId = const Value.absent(),
                Value<String> ownerUserKey = const Value.absent(),
                Value<String> scopeKey = const Value.absent(),
                Value<String> roomKey = const Value.absent(),
                Value<Uint8List> snapshotBlob = const Value.absent(),
                Value<String> plainTextPreview = const Value.absent(),
                Value<int?> selectionBase = const Value.absent(),
                Value<int?> selectionExtent = const Value.absent(),
                Value<String?> stagedAttachmentsJson = const Value.absent(),
                Value<String?> stagedConfigJson = const Value.absent(),
                Value<String> mode = const Value.absent(),
                Value<bool> pendingRemote = const Value.absent(),
                Value<String?> archivedBoundSessionId = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> localRev = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ComposerStatesCompanion(
                hostId: hostId,
                ownerUserKey: ownerUserKey,
                scopeKey: scopeKey,
                roomKey: roomKey,
                snapshotBlob: snapshotBlob,
                plainTextPreview: plainTextPreview,
                selectionBase: selectionBase,
                selectionExtent: selectionExtent,
                stagedAttachmentsJson: stagedAttachmentsJson,
                stagedConfigJson: stagedConfigJson,
                mode: mode,
                pendingRemote: pendingRemote,
                archivedBoundSessionId: archivedBoundSessionId,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                localRev: localRev,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String hostId,
                required String ownerUserKey,
                required String scopeKey,
                Value<String> roomKey = const Value.absent(),
                required Uint8List snapshotBlob,
                Value<String> plainTextPreview = const Value.absent(),
                Value<int?> selectionBase = const Value.absent(),
                Value<int?> selectionExtent = const Value.absent(),
                Value<String?> stagedAttachmentsJson = const Value.absent(),
                Value<String?> stagedConfigJson = const Value.absent(),
                Value<String> mode = const Value.absent(),
                Value<bool> pendingRemote = const Value.absent(),
                Value<String?> archivedBoundSessionId = const Value.absent(),
                required int createdAtMs,
                required int updatedAtMs,
                Value<int> localRev = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ComposerStatesCompanion.insert(
                hostId: hostId,
                ownerUserKey: ownerUserKey,
                scopeKey: scopeKey,
                roomKey: roomKey,
                snapshotBlob: snapshotBlob,
                plainTextPreview: plainTextPreview,
                selectionBase: selectionBase,
                selectionExtent: selectionExtent,
                stagedAttachmentsJson: stagedAttachmentsJson,
                stagedConfigJson: stagedConfigJson,
                mode: mode,
                pendingRemote: pendingRemote,
                archivedBoundSessionId: archivedBoundSessionId,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                localRev: localRev,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ComposerStatesTable, ComposerStateRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ComposerStatesTable,
                    ComposerStateRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ComposerStatesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ComposerStatesTable,
      ComposerStateRow,
      $$ComposerStatesTableFilterComposer,
      $$ComposerStatesTableOrderingComposer,
      $$ComposerStatesTableAnnotationComposer,
      $$ComposerStatesTableCreateCompanionBuilder,
      $$ComposerStatesTableUpdateCompanionBuilder,
      (
        ComposerStateRow,
        BaseReferences<_$AppDatabase, $ComposerStatesTable, ComposerStateRow>,
      ),
      ComposerStateRow,
      PrefetchHooks Function()
    >;
typedef $$ComposerLocalUpdatesTableCreateCompanionBuilder =
    ComposerLocalUpdatesCompanion Function({
      Value<int> seq,
      required String hostId,
      required String ownerUserKey,
      required String scopeKey,
      required Uint8List updateBlob,
      required int createdAtMs,
    });
typedef $$ComposerLocalUpdatesTableUpdateCompanionBuilder =
    ComposerLocalUpdatesCompanion Function({
      Value<int> seq,
      Value<String> hostId,
      Value<String> ownerUserKey,
      Value<String> scopeKey,
      Value<Uint8List> updateBlob,
      Value<int> createdAtMs,
    });

class $$ComposerLocalUpdatesTableFilterComposer
    extends Composer<_$AppDatabase, $ComposerLocalUpdatesTable> {
  $$ComposerLocalUpdatesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hostId => $composableBuilder(
    column: $table.hostId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerUserKey => $composableBuilder(
    column: $table.ownerUserKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scopeKey => $composableBuilder(
    column: $table.scopeKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get updateBlob => $composableBuilder(
    column: $table.updateBlob,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ComposerLocalUpdatesTableOrderingComposer
    extends Composer<_$AppDatabase, $ComposerLocalUpdatesTable> {
  $$ComposerLocalUpdatesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hostId => $composableBuilder(
    column: $table.hostId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerUserKey => $composableBuilder(
    column: $table.ownerUserKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scopeKey => $composableBuilder(
    column: $table.scopeKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get updateBlob => $composableBuilder(
    column: $table.updateBlob,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ComposerLocalUpdatesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ComposerLocalUpdatesTable> {
  $$ComposerLocalUpdatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get seq =>
      $composableBuilder(column: $table.seq, builder: (column) => column);

  GeneratedColumn<String> get hostId =>
      $composableBuilder(column: $table.hostId, builder: (column) => column);

  GeneratedColumn<String> get ownerUserKey => $composableBuilder(
    column: $table.ownerUserKey,
    builder: (column) => column,
  );

  GeneratedColumn<String> get scopeKey =>
      $composableBuilder(column: $table.scopeKey, builder: (column) => column);

  GeneratedColumn<Uint8List> get updateBlob => $composableBuilder(
    column: $table.updateBlob,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );
}

class $$ComposerLocalUpdatesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ComposerLocalUpdatesTable,
          ComposerLocalUpdateRow,
          $$ComposerLocalUpdatesTableFilterComposer,
          $$ComposerLocalUpdatesTableOrderingComposer,
          $$ComposerLocalUpdatesTableAnnotationComposer,
          $$ComposerLocalUpdatesTableCreateCompanionBuilder,
          $$ComposerLocalUpdatesTableUpdateCompanionBuilder,
          (
            ComposerLocalUpdateRow,
            BaseReferences<
              _$AppDatabase,
              $ComposerLocalUpdatesTable,
              ComposerLocalUpdateRow
            >,
          ),
          ComposerLocalUpdateRow,
          PrefetchHooks Function()
        > {
  $$ComposerLocalUpdatesTableTableManager(
    _$AppDatabase db,
    $ComposerLocalUpdatesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ComposerLocalUpdatesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ComposerLocalUpdatesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$ComposerLocalUpdatesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> seq = const Value.absent(),
                Value<String> hostId = const Value.absent(),
                Value<String> ownerUserKey = const Value.absent(),
                Value<String> scopeKey = const Value.absent(),
                Value<Uint8List> updateBlob = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
              }) => ComposerLocalUpdatesCompanion(
                seq: seq,
                hostId: hostId,
                ownerUserKey: ownerUserKey,
                scopeKey: scopeKey,
                updateBlob: updateBlob,
                createdAtMs: createdAtMs,
              ),
          createCompanionCallback:
              ({
                Value<int> seq = const Value.absent(),
                required String hostId,
                required String ownerUserKey,
                required String scopeKey,
                required Uint8List updateBlob,
                required int createdAtMs,
              }) => ComposerLocalUpdatesCompanion.insert(
                seq: seq,
                hostId: hostId,
                ownerUserKey: ownerUserKey,
                scopeKey: scopeKey,
                updateBlob: updateBlob,
                createdAtMs: createdAtMs,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $ComposerLocalUpdatesTable,
                    ComposerLocalUpdateRow
                  >(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ComposerLocalUpdatesTable,
                    ComposerLocalUpdateRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ComposerLocalUpdatesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ComposerLocalUpdatesTable,
      ComposerLocalUpdateRow,
      $$ComposerLocalUpdatesTableFilterComposer,
      $$ComposerLocalUpdatesTableOrderingComposer,
      $$ComposerLocalUpdatesTableAnnotationComposer,
      $$ComposerLocalUpdatesTableCreateCompanionBuilder,
      $$ComposerLocalUpdatesTableUpdateCompanionBuilder,
      (
        ComposerLocalUpdateRow,
        BaseReferences<
          _$AppDatabase,
          $ComposerLocalUpdatesTable,
          ComposerLocalUpdateRow
        >,
      ),
      ComposerLocalUpdateRow,
      PrefetchHooks Function()
    >;
typedef $$DraftAttachmentFilesTableCreateCompanionBuilder =
    DraftAttachmentFilesCompanion Function({
      required String hostId,
      required String ownerUserKey,
      required String scopeKey,
      required String attId,
      required String originalLocalPath,
      Value<String?> editedLocalPath,
      Value<String?> thumbLocalPath,
      required String kind,
      required String name,
      Value<String?> customName,
      required String mimeType,
      required int size,
      Value<int?> width,
      Value<int?> height,
      Value<bool> exifOriented,
      Value<bool> compressed,
      required String clientFileId,
      required String uploadState,
      Value<String?> upstreamFileId,
      Value<int?> expiresAtMs,
      required int updatedAtMs,
      Value<int> rowid,
    });
typedef $$DraftAttachmentFilesTableUpdateCompanionBuilder =
    DraftAttachmentFilesCompanion Function({
      Value<String> hostId,
      Value<String> ownerUserKey,
      Value<String> scopeKey,
      Value<String> attId,
      Value<String> originalLocalPath,
      Value<String?> editedLocalPath,
      Value<String?> thumbLocalPath,
      Value<String> kind,
      Value<String> name,
      Value<String?> customName,
      Value<String> mimeType,
      Value<int> size,
      Value<int?> width,
      Value<int?> height,
      Value<bool> exifOriented,
      Value<bool> compressed,
      Value<String> clientFileId,
      Value<String> uploadState,
      Value<String?> upstreamFileId,
      Value<int?> expiresAtMs,
      Value<int> updatedAtMs,
      Value<int> rowid,
    });

class $$DraftAttachmentFilesTableFilterComposer
    extends Composer<_$AppDatabase, $DraftAttachmentFilesTable> {
  $$DraftAttachmentFilesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get hostId => $composableBuilder(
    column: $table.hostId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerUserKey => $composableBuilder(
    column: $table.ownerUserKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scopeKey => $composableBuilder(
    column: $table.scopeKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get attId => $composableBuilder(
    column: $table.attId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get originalLocalPath => $composableBuilder(
    column: $table.originalLocalPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get editedLocalPath => $composableBuilder(
    column: $table.editedLocalPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get thumbLocalPath => $composableBuilder(
    column: $table.thumbLocalPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get customName => $composableBuilder(
    column: $table.customName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mimeType => $composableBuilder(
    column: $table.mimeType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get exifOriented => $composableBuilder(
    column: $table.exifOriented,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get compressed => $composableBuilder(
    column: $table.compressed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get clientFileId => $composableBuilder(
    column: $table.clientFileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get uploadState => $composableBuilder(
    column: $table.uploadState,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get upstreamFileId => $composableBuilder(
    column: $table.upstreamFileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get expiresAtMs => $composableBuilder(
    column: $table.expiresAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DraftAttachmentFilesTableOrderingComposer
    extends Composer<_$AppDatabase, $DraftAttachmentFilesTable> {
  $$DraftAttachmentFilesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get hostId => $composableBuilder(
    column: $table.hostId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerUserKey => $composableBuilder(
    column: $table.ownerUserKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scopeKey => $composableBuilder(
    column: $table.scopeKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get attId => $composableBuilder(
    column: $table.attId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get originalLocalPath => $composableBuilder(
    column: $table.originalLocalPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get editedLocalPath => $composableBuilder(
    column: $table.editedLocalPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get thumbLocalPath => $composableBuilder(
    column: $table.thumbLocalPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get customName => $composableBuilder(
    column: $table.customName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mimeType => $composableBuilder(
    column: $table.mimeType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get exifOriented => $composableBuilder(
    column: $table.exifOriented,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get compressed => $composableBuilder(
    column: $table.compressed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get clientFileId => $composableBuilder(
    column: $table.clientFileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get uploadState => $composableBuilder(
    column: $table.uploadState,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get upstreamFileId => $composableBuilder(
    column: $table.upstreamFileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get expiresAtMs => $composableBuilder(
    column: $table.expiresAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DraftAttachmentFilesTableAnnotationComposer
    extends Composer<_$AppDatabase, $DraftAttachmentFilesTable> {
  $$DraftAttachmentFilesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get hostId =>
      $composableBuilder(column: $table.hostId, builder: (column) => column);

  GeneratedColumn<String> get ownerUserKey => $composableBuilder(
    column: $table.ownerUserKey,
    builder: (column) => column,
  );

  GeneratedColumn<String> get scopeKey =>
      $composableBuilder(column: $table.scopeKey, builder: (column) => column);

  GeneratedColumn<String> get attId =>
      $composableBuilder(column: $table.attId, builder: (column) => column);

  GeneratedColumn<String> get originalLocalPath => $composableBuilder(
    column: $table.originalLocalPath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get editedLocalPath => $composableBuilder(
    column: $table.editedLocalPath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get thumbLocalPath => $composableBuilder(
    column: $table.thumbLocalPath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get customName => $composableBuilder(
    column: $table.customName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get mimeType =>
      $composableBuilder(column: $table.mimeType, builder: (column) => column);

  GeneratedColumn<int> get size =>
      $composableBuilder(column: $table.size, builder: (column) => column);

  GeneratedColumn<int> get width =>
      $composableBuilder(column: $table.width, builder: (column) => column);

  GeneratedColumn<int> get height =>
      $composableBuilder(column: $table.height, builder: (column) => column);

  GeneratedColumn<bool> get exifOriented => $composableBuilder(
    column: $table.exifOriented,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get compressed => $composableBuilder(
    column: $table.compressed,
    builder: (column) => column,
  );

  GeneratedColumn<String> get clientFileId => $composableBuilder(
    column: $table.clientFileId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get uploadState => $composableBuilder(
    column: $table.uploadState,
    builder: (column) => column,
  );

  GeneratedColumn<String> get upstreamFileId => $composableBuilder(
    column: $table.upstreamFileId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get expiresAtMs => $composableBuilder(
    column: $table.expiresAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );
}

class $$DraftAttachmentFilesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DraftAttachmentFilesTable,
          DraftAttachmentFileRow,
          $$DraftAttachmentFilesTableFilterComposer,
          $$DraftAttachmentFilesTableOrderingComposer,
          $$DraftAttachmentFilesTableAnnotationComposer,
          $$DraftAttachmentFilesTableCreateCompanionBuilder,
          $$DraftAttachmentFilesTableUpdateCompanionBuilder,
          (
            DraftAttachmentFileRow,
            BaseReferences<
              _$AppDatabase,
              $DraftAttachmentFilesTable,
              DraftAttachmentFileRow
            >,
          ),
          DraftAttachmentFileRow,
          PrefetchHooks Function()
        > {
  $$DraftAttachmentFilesTableTableManager(
    _$AppDatabase db,
    $DraftAttachmentFilesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DraftAttachmentFilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DraftAttachmentFilesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$DraftAttachmentFilesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> hostId = const Value.absent(),
                Value<String> ownerUserKey = const Value.absent(),
                Value<String> scopeKey = const Value.absent(),
                Value<String> attId = const Value.absent(),
                Value<String> originalLocalPath = const Value.absent(),
                Value<String?> editedLocalPath = const Value.absent(),
                Value<String?> thumbLocalPath = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> customName = const Value.absent(),
                Value<String> mimeType = const Value.absent(),
                Value<int> size = const Value.absent(),
                Value<int?> width = const Value.absent(),
                Value<int?> height = const Value.absent(),
                Value<bool> exifOriented = const Value.absent(),
                Value<bool> compressed = const Value.absent(),
                Value<String> clientFileId = const Value.absent(),
                Value<String> uploadState = const Value.absent(),
                Value<String?> upstreamFileId = const Value.absent(),
                Value<int?> expiresAtMs = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DraftAttachmentFilesCompanion(
                hostId: hostId,
                ownerUserKey: ownerUserKey,
                scopeKey: scopeKey,
                attId: attId,
                originalLocalPath: originalLocalPath,
                editedLocalPath: editedLocalPath,
                thumbLocalPath: thumbLocalPath,
                kind: kind,
                name: name,
                customName: customName,
                mimeType: mimeType,
                size: size,
                width: width,
                height: height,
                exifOriented: exifOriented,
                compressed: compressed,
                clientFileId: clientFileId,
                uploadState: uploadState,
                upstreamFileId: upstreamFileId,
                expiresAtMs: expiresAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String hostId,
                required String ownerUserKey,
                required String scopeKey,
                required String attId,
                required String originalLocalPath,
                Value<String?> editedLocalPath = const Value.absent(),
                Value<String?> thumbLocalPath = const Value.absent(),
                required String kind,
                required String name,
                Value<String?> customName = const Value.absent(),
                required String mimeType,
                required int size,
                Value<int?> width = const Value.absent(),
                Value<int?> height = const Value.absent(),
                Value<bool> exifOriented = const Value.absent(),
                Value<bool> compressed = const Value.absent(),
                required String clientFileId,
                required String uploadState,
                Value<String?> upstreamFileId = const Value.absent(),
                Value<int?> expiresAtMs = const Value.absent(),
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => DraftAttachmentFilesCompanion.insert(
                hostId: hostId,
                ownerUserKey: ownerUserKey,
                scopeKey: scopeKey,
                attId: attId,
                originalLocalPath: originalLocalPath,
                editedLocalPath: editedLocalPath,
                thumbLocalPath: thumbLocalPath,
                kind: kind,
                name: name,
                customName: customName,
                mimeType: mimeType,
                size: size,
                width: width,
                height: height,
                exifOriented: exifOriented,
                compressed: compressed,
                clientFileId: clientFileId,
                uploadState: uploadState,
                upstreamFileId: upstreamFileId,
                expiresAtMs: expiresAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $DraftAttachmentFilesTable,
                    DraftAttachmentFileRow
                  >(table),
                  BaseReferences<
                    _$AppDatabase,
                    $DraftAttachmentFilesTable,
                    DraftAttachmentFileRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DraftAttachmentFilesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DraftAttachmentFilesTable,
      DraftAttachmentFileRow,
      $$DraftAttachmentFilesTableFilterComposer,
      $$DraftAttachmentFilesTableOrderingComposer,
      $$DraftAttachmentFilesTableAnnotationComposer,
      $$DraftAttachmentFilesTableCreateCompanionBuilder,
      $$DraftAttachmentFilesTableUpdateCompanionBuilder,
      (
        DraftAttachmentFileRow,
        BaseReferences<
          _$AppDatabase,
          $DraftAttachmentFilesTable,
          DraftAttachmentFileRow
        >,
      ),
      DraftAttachmentFileRow,
      PrefetchHooks Function()
    >;
typedef $$LocalOutboxTableCreateCompanionBuilder =
    LocalOutboxCompanion Function({
      required String hostId,
      required String promptId,
      required String ownerUserKey,
      required String scopeKey,
      required String firstPayloadSource,
      required String frozenPayloadJson,
      Value<String?> delivery,
      required String deliveryState,
      Value<int?> lastErrorCode,
      Value<String?> jobId,
      required int createdAtMs,
      required int updatedAtMs,
      Value<int> rowid,
    });
typedef $$LocalOutboxTableUpdateCompanionBuilder =
    LocalOutboxCompanion Function({
      Value<String> hostId,
      Value<String> promptId,
      Value<String> ownerUserKey,
      Value<String> scopeKey,
      Value<String> firstPayloadSource,
      Value<String> frozenPayloadJson,
      Value<String?> delivery,
      Value<String> deliveryState,
      Value<int?> lastErrorCode,
      Value<String?> jobId,
      Value<int> createdAtMs,
      Value<int> updatedAtMs,
      Value<int> rowid,
    });

class $$LocalOutboxTableFilterComposer
    extends Composer<_$AppDatabase, $LocalOutboxTable> {
  $$LocalOutboxTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get hostId => $composableBuilder(
    column: $table.hostId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get promptId => $composableBuilder(
    column: $table.promptId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerUserKey => $composableBuilder(
    column: $table.ownerUserKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scopeKey => $composableBuilder(
    column: $table.scopeKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get firstPayloadSource => $composableBuilder(
    column: $table.firstPayloadSource,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get frozenPayloadJson => $composableBuilder(
    column: $table.frozenPayloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get delivery => $composableBuilder(
    column: $table.delivery,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deliveryState => $composableBuilder(
    column: $table.deliveryState,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastErrorCode => $composableBuilder(
    column: $table.lastErrorCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get jobId => $composableBuilder(
    column: $table.jobId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalOutboxTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalOutboxTable> {
  $$LocalOutboxTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get hostId => $composableBuilder(
    column: $table.hostId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get promptId => $composableBuilder(
    column: $table.promptId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerUserKey => $composableBuilder(
    column: $table.ownerUserKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scopeKey => $composableBuilder(
    column: $table.scopeKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get firstPayloadSource => $composableBuilder(
    column: $table.firstPayloadSource,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get frozenPayloadJson => $composableBuilder(
    column: $table.frozenPayloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get delivery => $composableBuilder(
    column: $table.delivery,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deliveryState => $composableBuilder(
    column: $table.deliveryState,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastErrorCode => $composableBuilder(
    column: $table.lastErrorCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get jobId => $composableBuilder(
    column: $table.jobId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalOutboxTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalOutboxTable> {
  $$LocalOutboxTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get hostId =>
      $composableBuilder(column: $table.hostId, builder: (column) => column);

  GeneratedColumn<String> get promptId =>
      $composableBuilder(column: $table.promptId, builder: (column) => column);

  GeneratedColumn<String> get ownerUserKey => $composableBuilder(
    column: $table.ownerUserKey,
    builder: (column) => column,
  );

  GeneratedColumn<String> get scopeKey =>
      $composableBuilder(column: $table.scopeKey, builder: (column) => column);

  GeneratedColumn<String> get firstPayloadSource => $composableBuilder(
    column: $table.firstPayloadSource,
    builder: (column) => column,
  );

  GeneratedColumn<String> get frozenPayloadJson => $composableBuilder(
    column: $table.frozenPayloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get delivery =>
      $composableBuilder(column: $table.delivery, builder: (column) => column);

  GeneratedColumn<String> get deliveryState => $composableBuilder(
    column: $table.deliveryState,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastErrorCode => $composableBuilder(
    column: $table.lastErrorCode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get jobId =>
      $composableBuilder(column: $table.jobId, builder: (column) => column);

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );
}

class $$LocalOutboxTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalOutboxTable,
          LocalOutboxRow,
          $$LocalOutboxTableFilterComposer,
          $$LocalOutboxTableOrderingComposer,
          $$LocalOutboxTableAnnotationComposer,
          $$LocalOutboxTableCreateCompanionBuilder,
          $$LocalOutboxTableUpdateCompanionBuilder,
          (
            LocalOutboxRow,
            BaseReferences<_$AppDatabase, $LocalOutboxTable, LocalOutboxRow>,
          ),
          LocalOutboxRow,
          PrefetchHooks Function()
        > {
  $$LocalOutboxTableTableManager(_$AppDatabase db, $LocalOutboxTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalOutboxTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalOutboxTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalOutboxTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> hostId = const Value.absent(),
                Value<String> promptId = const Value.absent(),
                Value<String> ownerUserKey = const Value.absent(),
                Value<String> scopeKey = const Value.absent(),
                Value<String> firstPayloadSource = const Value.absent(),
                Value<String> frozenPayloadJson = const Value.absent(),
                Value<String?> delivery = const Value.absent(),
                Value<String> deliveryState = const Value.absent(),
                Value<int?> lastErrorCode = const Value.absent(),
                Value<String?> jobId = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalOutboxCompanion(
                hostId: hostId,
                promptId: promptId,
                ownerUserKey: ownerUserKey,
                scopeKey: scopeKey,
                firstPayloadSource: firstPayloadSource,
                frozenPayloadJson: frozenPayloadJson,
                delivery: delivery,
                deliveryState: deliveryState,
                lastErrorCode: lastErrorCode,
                jobId: jobId,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String hostId,
                required String promptId,
                required String ownerUserKey,
                required String scopeKey,
                required String firstPayloadSource,
                required String frozenPayloadJson,
                Value<String?> delivery = const Value.absent(),
                required String deliveryState,
                Value<int?> lastErrorCode = const Value.absent(),
                Value<String?> jobId = const Value.absent(),
                required int createdAtMs,
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => LocalOutboxCompanion.insert(
                hostId: hostId,
                promptId: promptId,
                ownerUserKey: ownerUserKey,
                scopeKey: scopeKey,
                firstPayloadSource: firstPayloadSource,
                frozenPayloadJson: frozenPayloadJson,
                delivery: delivery,
                deliveryState: deliveryState,
                lastErrorCode: lastErrorCode,
                jobId: jobId,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalOutboxTable, LocalOutboxRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $LocalOutboxTable,
                    LocalOutboxRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalOutboxTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalOutboxTable,
      LocalOutboxRow,
      $$LocalOutboxTableFilterComposer,
      $$LocalOutboxTableOrderingComposer,
      $$LocalOutboxTableAnnotationComposer,
      $$LocalOutboxTableCreateCompanionBuilder,
      $$LocalOutboxTableUpdateCompanionBuilder,
      (
        LocalOutboxRow,
        BaseReferences<_$AppDatabase, $LocalOutboxTable, LocalOutboxRow>,
      ),
      LocalOutboxRow,
      PrefetchHooks Function()
    >;
typedef $$UserLocalSettingsTableCreateCompanionBuilder =
    UserLocalSettingsCompanion Function({
      required String key,
      required String ownerUserKey,
      Value<String> hostId,
      required String value,
      required int updatedAtMs,
      Value<int> rowid,
    });
typedef $$UserLocalSettingsTableUpdateCompanionBuilder =
    UserLocalSettingsCompanion Function({
      Value<String> key,
      Value<String> ownerUserKey,
      Value<String> hostId,
      Value<String> value,
      Value<int> updatedAtMs,
      Value<int> rowid,
    });

class $$UserLocalSettingsTableFilterComposer
    extends Composer<_$AppDatabase, $UserLocalSettingsTable> {
  $$UserLocalSettingsTableFilterComposer({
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

  ColumnFilters<String> get ownerUserKey => $composableBuilder(
    column: $table.ownerUserKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hostId => $composableBuilder(
    column: $table.hostId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$UserLocalSettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $UserLocalSettingsTable> {
  $$UserLocalSettingsTableOrderingComposer({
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

  ColumnOrderings<String> get ownerUserKey => $composableBuilder(
    column: $table.ownerUserKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hostId => $composableBuilder(
    column: $table.hostId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$UserLocalSettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $UserLocalSettingsTable> {
  $$UserLocalSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get ownerUserKey => $composableBuilder(
    column: $table.ownerUserKey,
    builder: (column) => column,
  );

  GeneratedColumn<String> get hostId =>
      $composableBuilder(column: $table.hostId, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );
}

class $$UserLocalSettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $UserLocalSettingsTable,
          UserLocalSettingRow,
          $$UserLocalSettingsTableFilterComposer,
          $$UserLocalSettingsTableOrderingComposer,
          $$UserLocalSettingsTableAnnotationComposer,
          $$UserLocalSettingsTableCreateCompanionBuilder,
          $$UserLocalSettingsTableUpdateCompanionBuilder,
          (
            UserLocalSettingRow,
            BaseReferences<
              _$AppDatabase,
              $UserLocalSettingsTable,
              UserLocalSettingRow
            >,
          ),
          UserLocalSettingRow,
          PrefetchHooks Function()
        > {
  $$UserLocalSettingsTableTableManager(
    _$AppDatabase db,
    $UserLocalSettingsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$UserLocalSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$UserLocalSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$UserLocalSettingsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> ownerUserKey = const Value.absent(),
                Value<String> hostId = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UserLocalSettingsCompanion(
                key: key,
                ownerUserKey: ownerUserKey,
                hostId: hostId,
                value: value,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                required String ownerUserKey,
                Value<String> hostId = const Value.absent(),
                required String value,
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => UserLocalSettingsCompanion.insert(
                key: key,
                ownerUserKey: ownerUserKey,
                hostId: hostId,
                value: value,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$UserLocalSettingsTable, UserLocalSettingRow>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $UserLocalSettingsTable,
                    UserLocalSettingRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$UserLocalSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $UserLocalSettingsTable,
      UserLocalSettingRow,
      $$UserLocalSettingsTableFilterComposer,
      $$UserLocalSettingsTableOrderingComposer,
      $$UserLocalSettingsTableAnnotationComposer,
      $$UserLocalSettingsTableCreateCompanionBuilder,
      $$UserLocalSettingsTableUpdateCompanionBuilder,
      (
        UserLocalSettingRow,
        BaseReferences<
          _$AppDatabase,
          $UserLocalSettingsTable,
          UserLocalSettingRow
        >,
      ),
      UserLocalSettingRow,
      PrefetchHooks Function()
    >;
typedef $$LocalReadCursorsTableCreateCompanionBuilder =
    LocalReadCursorsCompanion Function({
      required String hostId,
      required String ownerUserKey,
      required String sessionId,
      required String agentId,
      required String cursor,
      Value<String?> headMarkerJson,
      required int updatedAtMs,
      Value<int> rowid,
    });
typedef $$LocalReadCursorsTableUpdateCompanionBuilder =
    LocalReadCursorsCompanion Function({
      Value<String> hostId,
      Value<String> ownerUserKey,
      Value<String> sessionId,
      Value<String> agentId,
      Value<String> cursor,
      Value<String?> headMarkerJson,
      Value<int> updatedAtMs,
      Value<int> rowid,
    });

class $$LocalReadCursorsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalReadCursorsTable> {
  $$LocalReadCursorsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get hostId => $composableBuilder(
    column: $table.hostId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerUserKey => $composableBuilder(
    column: $table.ownerUserKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get agentId => $composableBuilder(
    column: $table.agentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cursor => $composableBuilder(
    column: $table.cursor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get headMarkerJson => $composableBuilder(
    column: $table.headMarkerJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalReadCursorsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalReadCursorsTable> {
  $$LocalReadCursorsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get hostId => $composableBuilder(
    column: $table.hostId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerUserKey => $composableBuilder(
    column: $table.ownerUserKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get agentId => $composableBuilder(
    column: $table.agentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cursor => $composableBuilder(
    column: $table.cursor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get headMarkerJson => $composableBuilder(
    column: $table.headMarkerJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalReadCursorsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalReadCursorsTable> {
  $$LocalReadCursorsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get hostId =>
      $composableBuilder(column: $table.hostId, builder: (column) => column);

  GeneratedColumn<String> get ownerUserKey => $composableBuilder(
    column: $table.ownerUserKey,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<String> get agentId =>
      $composableBuilder(column: $table.agentId, builder: (column) => column);

  GeneratedColumn<String> get cursor =>
      $composableBuilder(column: $table.cursor, builder: (column) => column);

  GeneratedColumn<String> get headMarkerJson => $composableBuilder(
    column: $table.headMarkerJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );
}

class $$LocalReadCursorsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalReadCursorsTable,
          LocalReadCursorRow,
          $$LocalReadCursorsTableFilterComposer,
          $$LocalReadCursorsTableOrderingComposer,
          $$LocalReadCursorsTableAnnotationComposer,
          $$LocalReadCursorsTableCreateCompanionBuilder,
          $$LocalReadCursorsTableUpdateCompanionBuilder,
          (
            LocalReadCursorRow,
            BaseReferences<
              _$AppDatabase,
              $LocalReadCursorsTable,
              LocalReadCursorRow
            >,
          ),
          LocalReadCursorRow,
          PrefetchHooks Function()
        > {
  $$LocalReadCursorsTableTableManager(
    _$AppDatabase db,
    $LocalReadCursorsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalReadCursorsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalReadCursorsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalReadCursorsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> hostId = const Value.absent(),
                Value<String> ownerUserKey = const Value.absent(),
                Value<String> sessionId = const Value.absent(),
                Value<String> agentId = const Value.absent(),
                Value<String> cursor = const Value.absent(),
                Value<String?> headMarkerJson = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalReadCursorsCompanion(
                hostId: hostId,
                ownerUserKey: ownerUserKey,
                sessionId: sessionId,
                agentId: agentId,
                cursor: cursor,
                headMarkerJson: headMarkerJson,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String hostId,
                required String ownerUserKey,
                required String sessionId,
                required String agentId,
                required String cursor,
                Value<String?> headMarkerJson = const Value.absent(),
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => LocalReadCursorsCompanion.insert(
                hostId: hostId,
                ownerUserKey: ownerUserKey,
                sessionId: sessionId,
                agentId: agentId,
                cursor: cursor,
                headMarkerJson: headMarkerJson,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalReadCursorsTable, LocalReadCursorRow>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $LocalReadCursorsTable,
                    LocalReadCursorRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalReadCursorsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalReadCursorsTable,
      LocalReadCursorRow,
      $$LocalReadCursorsTableFilterComposer,
      $$LocalReadCursorsTableOrderingComposer,
      $$LocalReadCursorsTableAnnotationComposer,
      $$LocalReadCursorsTableCreateCompanionBuilder,
      $$LocalReadCursorsTableUpdateCompanionBuilder,
      (
        LocalReadCursorRow,
        BaseReferences<
          _$AppDatabase,
          $LocalReadCursorsTable,
          LocalReadCursorRow
        >,
      ),
      LocalReadCursorRow,
      PrefetchHooks Function()
    >;
typedef $$CachedProjectsTableCreateCompanionBuilder =
    CachedProjectsCompanion Function({
      required String hostId,
      required String workspaceId,
      required String payloadJson,
      Value<int> listRev,
      required int updatedAtMs,
      Value<int> rowid,
    });
typedef $$CachedProjectsTableUpdateCompanionBuilder =
    CachedProjectsCompanion Function({
      Value<String> hostId,
      Value<String> workspaceId,
      Value<String> payloadJson,
      Value<int> listRev,
      Value<int> updatedAtMs,
      Value<int> rowid,
    });

class $$CachedProjectsTableFilterComposer
    extends Composer<_$AppDatabase, $CachedProjectsTable> {
  $$CachedProjectsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get hostId => $composableBuilder(
    column: $table.hostId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get workspaceId => $composableBuilder(
    column: $table.workspaceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get listRev => $composableBuilder(
    column: $table.listRev,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachedProjectsTableOrderingComposer
    extends Composer<_$AppDatabase, $CachedProjectsTable> {
  $$CachedProjectsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get hostId => $composableBuilder(
    column: $table.hostId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get workspaceId => $composableBuilder(
    column: $table.workspaceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get listRev => $composableBuilder(
    column: $table.listRev,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachedProjectsTableAnnotationComposer
    extends Composer<_$AppDatabase, $CachedProjectsTable> {
  $$CachedProjectsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get hostId =>
      $composableBuilder(column: $table.hostId, builder: (column) => column);

  GeneratedColumn<String> get workspaceId => $composableBuilder(
    column: $table.workspaceId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get listRev =>
      $composableBuilder(column: $table.listRev, builder: (column) => column);

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );
}

class $$CachedProjectsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CachedProjectsTable,
          CachedProjectRow,
          $$CachedProjectsTableFilterComposer,
          $$CachedProjectsTableOrderingComposer,
          $$CachedProjectsTableAnnotationComposer,
          $$CachedProjectsTableCreateCompanionBuilder,
          $$CachedProjectsTableUpdateCompanionBuilder,
          (
            CachedProjectRow,
            BaseReferences<
              _$AppDatabase,
              $CachedProjectsTable,
              CachedProjectRow
            >,
          ),
          CachedProjectRow,
          PrefetchHooks Function()
        > {
  $$CachedProjectsTableTableManager(
    _$AppDatabase db,
    $CachedProjectsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedProjectsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CachedProjectsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CachedProjectsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> hostId = const Value.absent(),
                Value<String> workspaceId = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> listRev = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedProjectsCompanion(
                hostId: hostId,
                workspaceId: workspaceId,
                payloadJson: payloadJson,
                listRev: listRev,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String hostId,
                required String workspaceId,
                required String payloadJson,
                Value<int> listRev = const Value.absent(),
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => CachedProjectsCompanion.insert(
                hostId: hostId,
                workspaceId: workspaceId,
                payloadJson: payloadJson,
                listRev: listRev,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CachedProjectsTable, CachedProjectRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $CachedProjectsTable,
                    CachedProjectRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedProjectsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CachedProjectsTable,
      CachedProjectRow,
      $$CachedProjectsTableFilterComposer,
      $$CachedProjectsTableOrderingComposer,
      $$CachedProjectsTableAnnotationComposer,
      $$CachedProjectsTableCreateCompanionBuilder,
      $$CachedProjectsTableUpdateCompanionBuilder,
      (
        CachedProjectRow,
        BaseReferences<_$AppDatabase, $CachedProjectsTable, CachedProjectRow>,
      ),
      CachedProjectRow,
      PrefetchHooks Function()
    >;
typedef $$CachedSessionsTableCreateCompanionBuilder =
    CachedSessionsCompanion Function({
      required String hostId,
      required String sessionId,
      Value<String?> workspaceId,
      Value<String?> title,
      required String payloadJson,
      Value<int> listRev,
      required int updatedAtMs,
      Value<int> rowid,
    });
typedef $$CachedSessionsTableUpdateCompanionBuilder =
    CachedSessionsCompanion Function({
      Value<String> hostId,
      Value<String> sessionId,
      Value<String?> workspaceId,
      Value<String?> title,
      Value<String> payloadJson,
      Value<int> listRev,
      Value<int> updatedAtMs,
      Value<int> rowid,
    });

class $$CachedSessionsTableFilterComposer
    extends Composer<_$AppDatabase, $CachedSessionsTable> {
  $$CachedSessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get hostId => $composableBuilder(
    column: $table.hostId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get workspaceId => $composableBuilder(
    column: $table.workspaceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get listRev => $composableBuilder(
    column: $table.listRev,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachedSessionsTableOrderingComposer
    extends Composer<_$AppDatabase, $CachedSessionsTable> {
  $$CachedSessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get hostId => $composableBuilder(
    column: $table.hostId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get workspaceId => $composableBuilder(
    column: $table.workspaceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get listRev => $composableBuilder(
    column: $table.listRev,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachedSessionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $CachedSessionsTable> {
  $$CachedSessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get hostId =>
      $composableBuilder(column: $table.hostId, builder: (column) => column);

  GeneratedColumn<String> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<String> get workspaceId => $composableBuilder(
    column: $table.workspaceId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get listRev =>
      $composableBuilder(column: $table.listRev, builder: (column) => column);

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );
}

class $$CachedSessionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CachedSessionsTable,
          CachedSessionRow,
          $$CachedSessionsTableFilterComposer,
          $$CachedSessionsTableOrderingComposer,
          $$CachedSessionsTableAnnotationComposer,
          $$CachedSessionsTableCreateCompanionBuilder,
          $$CachedSessionsTableUpdateCompanionBuilder,
          (
            CachedSessionRow,
            BaseReferences<
              _$AppDatabase,
              $CachedSessionsTable,
              CachedSessionRow
            >,
          ),
          CachedSessionRow,
          PrefetchHooks Function()
        > {
  $$CachedSessionsTableTableManager(
    _$AppDatabase db,
    $CachedSessionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedSessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CachedSessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CachedSessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> hostId = const Value.absent(),
                Value<String> sessionId = const Value.absent(),
                Value<String?> workspaceId = const Value.absent(),
                Value<String?> title = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> listRev = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedSessionsCompanion(
                hostId: hostId,
                sessionId: sessionId,
                workspaceId: workspaceId,
                title: title,
                payloadJson: payloadJson,
                listRev: listRev,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String hostId,
                required String sessionId,
                Value<String?> workspaceId = const Value.absent(),
                Value<String?> title = const Value.absent(),
                required String payloadJson,
                Value<int> listRev = const Value.absent(),
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => CachedSessionsCompanion.insert(
                hostId: hostId,
                sessionId: sessionId,
                workspaceId: workspaceId,
                title: title,
                payloadJson: payloadJson,
                listRev: listRev,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CachedSessionsTable, CachedSessionRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $CachedSessionsTable,
                    CachedSessionRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedSessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CachedSessionsTable,
      CachedSessionRow,
      $$CachedSessionsTableFilterComposer,
      $$CachedSessionsTableOrderingComposer,
      $$CachedSessionsTableAnnotationComposer,
      $$CachedSessionsTableCreateCompanionBuilder,
      $$CachedSessionsTableUpdateCompanionBuilder,
      (
        CachedSessionRow,
        BaseReferences<_$AppDatabase, $CachedSessionsTable, CachedSessionRow>,
      ),
      CachedSessionRow,
      PrefetchHooks Function()
    >;
typedef $$CachedTurnsTableCreateCompanionBuilder =
    CachedTurnsCompanion Function({
      required String hostId,
      required String sessionId,
      required String agentId,
      required String turnId,
      required int ordinal,
      Value<int?> turnNumber,
      required String payloadJson,
      required int updatedAtMs,
      Value<int> rowid,
    });
typedef $$CachedTurnsTableUpdateCompanionBuilder =
    CachedTurnsCompanion Function({
      Value<String> hostId,
      Value<String> sessionId,
      Value<String> agentId,
      Value<String> turnId,
      Value<int> ordinal,
      Value<int?> turnNumber,
      Value<String> payloadJson,
      Value<int> updatedAtMs,
      Value<int> rowid,
    });

class $$CachedTurnsTableFilterComposer
    extends Composer<_$AppDatabase, $CachedTurnsTable> {
  $$CachedTurnsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get hostId => $composableBuilder(
    column: $table.hostId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get agentId => $composableBuilder(
    column: $table.agentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get turnId => $composableBuilder(
    column: $table.turnId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ordinal => $composableBuilder(
    column: $table.ordinal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get turnNumber => $composableBuilder(
    column: $table.turnNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachedTurnsTableOrderingComposer
    extends Composer<_$AppDatabase, $CachedTurnsTable> {
  $$CachedTurnsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get hostId => $composableBuilder(
    column: $table.hostId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get agentId => $composableBuilder(
    column: $table.agentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get turnId => $composableBuilder(
    column: $table.turnId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ordinal => $composableBuilder(
    column: $table.ordinal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get turnNumber => $composableBuilder(
    column: $table.turnNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachedTurnsTableAnnotationComposer
    extends Composer<_$AppDatabase, $CachedTurnsTable> {
  $$CachedTurnsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get hostId =>
      $composableBuilder(column: $table.hostId, builder: (column) => column);

  GeneratedColumn<String> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<String> get agentId =>
      $composableBuilder(column: $table.agentId, builder: (column) => column);

  GeneratedColumn<String> get turnId =>
      $composableBuilder(column: $table.turnId, builder: (column) => column);

  GeneratedColumn<int> get ordinal =>
      $composableBuilder(column: $table.ordinal, builder: (column) => column);

  GeneratedColumn<int> get turnNumber => $composableBuilder(
    column: $table.turnNumber,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );
}

class $$CachedTurnsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CachedTurnsTable,
          CachedTurnRow,
          $$CachedTurnsTableFilterComposer,
          $$CachedTurnsTableOrderingComposer,
          $$CachedTurnsTableAnnotationComposer,
          $$CachedTurnsTableCreateCompanionBuilder,
          $$CachedTurnsTableUpdateCompanionBuilder,
          (
            CachedTurnRow,
            BaseReferences<_$AppDatabase, $CachedTurnsTable, CachedTurnRow>,
          ),
          CachedTurnRow,
          PrefetchHooks Function()
        > {
  $$CachedTurnsTableTableManager(_$AppDatabase db, $CachedTurnsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedTurnsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CachedTurnsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CachedTurnsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> hostId = const Value.absent(),
                Value<String> sessionId = const Value.absent(),
                Value<String> agentId = const Value.absent(),
                Value<String> turnId = const Value.absent(),
                Value<int> ordinal = const Value.absent(),
                Value<int?> turnNumber = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedTurnsCompanion(
                hostId: hostId,
                sessionId: sessionId,
                agentId: agentId,
                turnId: turnId,
                ordinal: ordinal,
                turnNumber: turnNumber,
                payloadJson: payloadJson,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String hostId,
                required String sessionId,
                required String agentId,
                required String turnId,
                required int ordinal,
                Value<int?> turnNumber = const Value.absent(),
                required String payloadJson,
                required int updatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => CachedTurnsCompanion.insert(
                hostId: hostId,
                sessionId: sessionId,
                agentId: agentId,
                turnId: turnId,
                ordinal: ordinal,
                turnNumber: turnNumber,
                payloadJson: payloadJson,
                updatedAtMs: updatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CachedTurnsTable, CachedTurnRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $CachedTurnsTable,
                    CachedTurnRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedTurnsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CachedTurnsTable,
      CachedTurnRow,
      $$CachedTurnsTableFilterComposer,
      $$CachedTurnsTableOrderingComposer,
      $$CachedTurnsTableAnnotationComposer,
      $$CachedTurnsTableCreateCompanionBuilder,
      $$CachedTurnsTableUpdateCompanionBuilder,
      (
        CachedTurnRow,
        BaseReferences<_$AppDatabase, $CachedTurnsTable, CachedTurnRow>,
      ),
      CachedTurnRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$HostProfilesTableTableManager get hostProfiles =>
      $$HostProfilesTableTableManager(_db, _db.hostProfiles);
  $$ComposerStatesTableTableManager get composerStates =>
      $$ComposerStatesTableTableManager(_db, _db.composerStates);
  $$ComposerLocalUpdatesTableTableManager get composerLocalUpdates =>
      $$ComposerLocalUpdatesTableTableManager(_db, _db.composerLocalUpdates);
  $$DraftAttachmentFilesTableTableManager get draftAttachmentFiles =>
      $$DraftAttachmentFilesTableTableManager(_db, _db.draftAttachmentFiles);
  $$LocalOutboxTableTableManager get localOutbox =>
      $$LocalOutboxTableTableManager(_db, _db.localOutbox);
  $$UserLocalSettingsTableTableManager get userLocalSettings =>
      $$UserLocalSettingsTableTableManager(_db, _db.userLocalSettings);
  $$LocalReadCursorsTableTableManager get localReadCursors =>
      $$LocalReadCursorsTableTableManager(_db, _db.localReadCursors);
  $$CachedProjectsTableTableManager get cachedProjects =>
      $$CachedProjectsTableTableManager(_db, _db.cachedProjects);
  $$CachedSessionsTableTableManager get cachedSessions =>
      $$CachedSessionsTableTableManager(_db, _db.cachedSessions);
  $$CachedTurnsTableTableManager get cachedTurns =>
      $$CachedTurnsTableTableManager(_db, _db.cachedTurns);
}
