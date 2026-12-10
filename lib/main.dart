import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/local/app_database.dart';
import 'data/repository/sqflite_passage_repository.dart';
import 'data/source/passage_source.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final repository = SqflitePassageRepository(
    database: AppDatabase(),
    source: AssetPassageSource(),
  );
  runApp(ArabicReaderApp(repository: repository));
}
