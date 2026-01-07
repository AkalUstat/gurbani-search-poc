import 'package:flutter/material.dart';
import 'data/banidb.dart';
import 'ui/search_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final db = await BaniDB.instance;
  final repo = SqliteBaniDBRepo(db);

  runApp(MyApp(repo: repo));
}

class MyApp extends StatelessWidget {
  final SqliteBaniDBRepo repo;
  const MyApp({super.key, required this.repo});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(home: SearchPage(repo: repo));
  }
}
