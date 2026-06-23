class DnbNotebook {
  final String specVersion;
  final Map<String, String> metadata;
  final Map<String, String> kernel;
  final List<DnbCell> cells;

  DnbNotebook({
    this.specVersion = '1.0.0',
    this.metadata = const {
      'title': 'Untitled',
      'description': 'A new DartLab Notebook',
      'language': 'dart',
    },
    this.kernel = const {
      'name': 'dart',
      'displayName': 'Dart JIT',
    },
    required this.cells,
  });

  factory DnbNotebook.fromJson(Map<String, dynamic> json) {
    final specVersion = json['specVersion'] as String? ?? '1.0.0';
    final metadata = Map<String, String>.from(json['metadata'] as Map? ?? {});
    final kernel = Map<String, String>.from(json['kernel'] as Map? ?? {});
    final cellsList = json['cells'] as List? ?? [];
    final cells = cellsList.map((c) => DnbCell.fromJson(c as Map<String, dynamic>)).toList();

    return DnbNotebook(
      specVersion: specVersion,
      metadata: metadata,
      kernel: kernel,
      cells: cells,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'specVersion': specVersion,
      'metadata': metadata,
      'kernel': kernel,
      'cells': cells.map((c) => c.toJson()).toList(),
    };
  }

  DnbNotebook copyWith({
    String? specVersion,
    Map<String, String>? metadata,
    Map<String, String>? kernel,
    List<DnbCell>? cells,
  }) {
    return DnbNotebook(
      specVersion: specVersion ?? this.specVersion,
      metadata: metadata ?? this.metadata,
      kernel: kernel ?? this.kernel,
      cells: cells ?? this.cells,
    );
  }
}

class DnbCell {
  final String id;
  final String type; // 'code' or 'markdown'
  final String source;
  final int? executionCount;
  final int? executionTime;
  final List<DnbOutput> outputs;

  DnbCell({
    required this.id,
    required this.type,
    required this.source,
    this.executionCount,
    this.executionTime,
    this.outputs = const [],
  });

  factory DnbCell.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String;
    final type = json['type'] as String;
    final source = json['source'] as String? ?? '';
    final executionCount = json['executionCount'] as int?;
    final executionTime = json['executionTime'] as int?;
    final outputsList = json['outputs'] as List? ?? [];
    final outputs = outputsList.map((o) => DnbOutput.fromJson(o as Map<String, dynamic>)).toList();

    return DnbCell(
      id: id,
      type: type,
      source: source,
      executionCount: executionCount,
      executionTime: executionTime,
      outputs: outputs,
    );
  }

  Map<String, dynamic> toJson() {
    final result = <String, dynamic>{
      'id': id,
      'type': type,
      'source': source,
    };
    if (type == 'code') {
      result['executionCount'] = executionCount;
      result['executionTime'] = executionTime;
      result['outputs'] = outputs.map((o) => o.toJson()).toList();
    }
    return result;
  }

  DnbCell copyWith({
    String? id,
    String? type,
    String? source,
    int? executionCount,
    bool clearExecutionCount = false,
    int? executionTime,
    bool clearExecutionTime = false,
    List<DnbOutput>? outputs,
  }) {
    return DnbCell(
      id: id ?? this.id,
      type: type ?? this.type,
      source: source ?? this.source,
      executionCount: clearExecutionCount ? null : (executionCount ?? this.executionCount),
      executionTime: clearExecutionTime ? null : (executionTime ?? this.executionTime),
      outputs: outputs ?? this.outputs,
    );
  }
}

class DnbOutput {
  final String type; // 'stdout', 'stderr', 'error', 'rich'
  final String content;

  DnbOutput({
    required this.type,
    required this.content,
  });

  factory DnbOutput.fromJson(Map<String, dynamic> json) {
    return DnbOutput(
      type: json['type'] as String? ?? 'stdout',
      content: json['content'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'content': content,
    };
  }
}
