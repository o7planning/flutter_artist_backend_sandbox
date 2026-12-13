import 'package:drift/drift.dart';

import 'package:drift/drift.dart';

class DriftFilterParser {
  final GeneratedDatabase db;

  DriftFilterParser(this.db);

  // Added fieldToColumnMap as a parameter to allow context-specific mapping
  Expression<bool> parse(
    Map<String, dynamic> json,
    Map<String, GeneratedColumn> fieldToColumnMap,
  ) {
    // Unfiltered normalized JSON (`{}`)
    if (json.isEmpty) {
      return const Constant(true);
    }

    // Contradiction normalized JSON (`{"operator": "contradiction"}`)
    if (json['operator'] == 'contradiction') {
      return const Constant(false);
    }

    if (json.containsKey('connector')) {
      final String connector = json['connector'];
      final List conditions = json['conditions'] ?? const [];

      final parsedList = conditions
          .map((c) => parse(c as Map<String, dynamic>, fieldToColumnMap))
          .toList();

      if (parsedList.isEmpty) return const Constant(true);

      if (connector == 'AND') {
        return parsedList.reduce((v, e) => v & e);
      } else {
        return parsedList.reduce((v, e) => v | e);
      }
    } else {
      return _buildLeafCondition(json, fieldToColumnMap);
    }
  }

  Expression<bool> _buildLeafCondition(
    Map<String, dynamic> leaf,
    Map<String, GeneratedColumn> fieldToColumnMap,
  ) {
    final String? fieldName = leaf['field'];
    final String? operatorText = leaf['operator'];
    final dynamic value = leaf['value'];

    if (fieldName == null || operatorText == null) {
      return const Constant(true);
    }

    // Get the specific column for this context (Employee, Song, etc.)
    final column = fieldToColumnMap[fieldName];
    if (column == null) return const Constant(true);

    // Unary operators do not carry a `value` field in Normalized JSON
    const unaryOperators = {
      'isNull',
      'isNotNull',
      'isEmpty',
      'isNotEmpty',
      'isEmptyOrNull',
      'isNotEmptyOrNull',
    };
    if (value == null && !unaryOperators.contains(operatorText)) {
      return const Constant(true);
    }

    return _applyOperator(column, operatorText, value);
  }

  /// Coerces raw JSON primitive values (e.g. ISO date strings) into the Dart
  /// type expected by [col] (such as [DateTime] for [DateTimeColumn]).
  dynamic _coerceValue(GeneratedColumn col, dynamic raw) {
    if (raw == null) return null;
    if (col is DateTimeColumn) {
      if (raw is DateTime) return raw;
      if (raw is String) return DateTime.tryParse(raw);
      if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
    }
    return raw;
  }

  Expression<bool> _applyOperator(
    GeneratedColumn col,
    String op,
    dynamic rawVal,
  ) {
    // 1. Null & Emptiness Checks
    if (op == "isNull") {
      return col.isNull();
    }
    if (op == "isNotNull") {
      return col.isNotNull();
    }
    if (op == "isEmpty") {
      if (col is TextColumn) return col.isValue("");
      return col.isNull();
    }
    if (op == "isNotEmpty") {
      if (col is TextColumn) return col.isNotValue("");
      return col.isNotNull();
    }
    if (op == "isEmptyOrNull") {
      if (col is TextColumn) return col.isValue("") | col.isNull();
      return col.isNull();
    }
    if (op == "isNotEmptyOrNull") {
      if (col is TextColumn) return col.isNotValue("") & col.isNotNull();
      return col.isNotNull();
    }

    // 2. Range Operations (`between` / `notBetween`)
    if (op == "between" || op == "notBetween") {
      if (rawVal is List && rawVal.length == 2) {
        final dynamic start = _coerceValue(col, rawVal[0]);
        final dynamic end = _coerceValue(col, rawVal[1]);
        if (start is Comparable && end is Comparable) {
          final comparableCol = col as Expression<Comparable>;
          final Expression<bool> betweenExpr =
              comparableCol.isBiggerOrEqualValue(start) &
              comparableCol.isSmallerOrEqualValue(end);
          return op == "between" ? betweenExpr : betweenExpr.not();
        }
      }
      return const Constant(true);
    }

    // 3. Collection Operations (`in` / `notIn`)
    if (op == "in" || op == "notIn") {
      if (rawVal is List && rawVal.isNotEmpty) {
        final coercedItems = rawVal
            .map((e) => _coerceValue(col, e))
            .whereType<Object>()
            .toList();
        if (coercedItems.isEmpty) return const Constant(true);
        return op == "in" ? col.isIn(coercedItems) : col.isNotIn(coercedItems);
      }
      return const Constant(true);
    }

    final dynamic val = _coerceValue(col, rawVal);

    // 4. Equality & Inequality
    if (op == "equalTo") return col.isValue(val);
    if (op == "notEqualTo") return col.isNotValue(val);

    // 5. Comparison Operators
    if (val is Comparable) {
      final comparableCol = col as Expression<Comparable>;
      if (op == "greaterThan") return comparableCol.isBiggerThanValue(val);
      if (op == "greaterThanOrEqualTo") {
        return comparableCol.isBiggerOrEqualValue(val);
      }
      if (op == "lessThan") return comparableCol.isSmallerThanValue(val);
      if (op == "lessThanOrEqualTo") {
        return comparableCol.isSmallerOrEqualValue(val);
      }
    }

    // 6. String Operations (Custom Logic using lower() and like)
    if (col is TextColumn) {
      final String sVal = val?.toString() ?? "";
      if (sVal.isEmpty) return const Constant(true);

      final strCol = col as Expression<String>;
      if (op == "contains") return strCol.like('%$sVal%');
      if (op == "containsIgnoreCase") {
        return strCol.lower().like('%${sVal.toLowerCase()}%');
      }
      if (op == "startsWith") return strCol.like('$sVal%');
      if (op == "startsWithIgnoreCase") {
        return strCol.lower().like('${sVal.toLowerCase()}%');
      }
      if (op == "endsWith") return strCol.like('%$sVal');
      if (op == "endsWithIgnoreCase") {
        return strCol.lower().like('%${sVal.toLowerCase()}');
      }
    }

    return const Constant(true);
  }
}
