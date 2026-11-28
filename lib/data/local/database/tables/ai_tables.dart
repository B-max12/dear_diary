import 'package:drift/drift.dart';

import 'table_mixins.dart';

/// Chatbot conversations (grouping for ai_messages).
class AiConversations extends Table with JournalColumns {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get title => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Individual chat messages. role: user | assistant | system.
@TableIndex(name: 'idx_ai_messages_conversation', columns: {#conversationId})
class AiMessages extends Table with JournalColumns {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get conversationId => text()();
  TextColumn get role => text()();
  TextColumn get content => text()();
  TextColumn get metadata => text().withDefault(const Constant('{}'))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Cached AI summaries (daily / weekly / monthly) — spec §93 caching.
class AiSummaries extends Table with JournalColumns {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  /// 'daily' | 'weekly' | 'monthly'
  TextColumn get summaryType => text()();
  /// ISO yyyy-MM-dd.
  TextColumn get periodStart => text()();
  /// ISO yyyy-MM-dd.
  TextColumn get periodEnd => text()();
  TextColumn get content => text()();
  TextColumn get provider => text().nullable()();
  TextColumn get model => text().nullable()();
  /// Latest source-entry updated_at covered (cache invalidation key).
  DateTimeColumn get sourceUpdatedAt => dateTime().nullable()();
  TextColumn get metadata => text().withDefault(const Constant('{}'))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Long-term observations — observations, NOT facts (spec §90).
class AiInsights extends Table with JournalColumns {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get topic => text()();
  IntColumn get frequency => integer().nullable()();
  TextColumn get period => text().nullable()();
  RealColumn get confidence => real().nullable()();
  TextColumn get metadata => text().withDefault(const Constant('{}'))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Chunked entry embeddings for semantic search (Task 19).
/// `embedding` is a JSON array of floats locally; vector(1536) in Postgres.
class Embeddings extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get entryId => text()();
  IntColumn get chunkId => integer().withDefault(const Constant(0))();
  TextColumn get chunkText => text()();
  TextColumn get embedding => text().nullable()();
  TextColumn get model =>
      text().withDefault(const Constant('text-embedding-3-small'))();
  DateTimeColumn get contentVersion => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}
