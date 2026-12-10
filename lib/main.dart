import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'data/tree_repository.dart';
import 'screens/home_screen.dart';
import 'state/family_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final repo = await HiveTreeRepository.open();
  final store = FamilyStore(repo);
  await store.load();
  runApp(ChangeNotifierProvider.value(value: store, child: const ArvoreApp()));
}

class ArvoreApp extends StatelessWidget {
  const ArvoreApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF2E7D5B);
    return MaterialApp(
      title: 'Árvore Genealógica',
      debugShowCheckedModeBanner: false,
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        colorSchemeSeed: seed,
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorSchemeSeed: seed,
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}
