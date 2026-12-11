import 'package:circle_nav_bar/circle_nav_bar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:snowbill/providers/snowball_provider.dart';
import 'package:snowbill/widgets/debt_list_screen.dart';
import 'package:snowbill/widgets/graph_screen.dart';
import 'package:snowbill/widgets/payment_check_in.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SnowballProvider()),
      ],
      builder: (context, child) {
        return const MyApp();
      },
    ),
  );
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  int tabIndex = 0;
  Future<bool>? initLocalStorage;

  @override
  void initState() {
    WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
      setState(() {
        initLocalStorage = Provider.of<SnowballProvider>(context, listen: false).init();
      });
    });
    super.initState();
  }

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    Color background = const Color.fromRGBO(38, 42, 62, 1);
    Color accentColor = const Color.fromRGBO(89, 207, 206, 1);
    const Color surface = Color.fromRGBO(52, 56, 76, 1);
    return FutureBuilder(
      future: initLocalStorage,
      builder: (context, AsyncSnapshot<bool> asyncSnapshot) {
        if (asyncSnapshot.connectionState == ConnectionState.done && asyncSnapshot.hasData) {
          return MaterialApp(
            title: 'Snowbill',
            theme: ThemeData(
              brightness: Brightness.dark,
              scaffoldBackgroundColor: background,
              cardColor: surface,
              // A dark scheme built from the app's own colors. Copying the
              // default scheme made Material 3 cards and sheets render light.
              colorScheme: ColorScheme.dark(
                primary: accentColor,
                onPrimary: background,
                secondary: accentColor,
                onSecondary: background,
                surface: background,
                onSurface: Colors.white,
                onSurfaceVariant: Colors.white70,
                surfaceContainerLowest: background,
                surfaceContainerLow: surface,
                surfaceContainer: surface,
                surfaceContainerHigh: surface,
                surfaceContainerHighest: surface,
                outline: Colors.white24,
                outlineVariant: Colors.white12,
                error: Colors.redAccent,
              ),
              cardTheme: CardThemeData(
                color: surface,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              bottomSheetTheme: BottomSheetThemeData(
                backgroundColor: background,
                surfaceTintColor: Colors.transparent,
                showDragHandle: true,
                dragHandleColor: Colors.white24,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
              ),
              elevatedButtonTheme: ElevatedButtonThemeData(
                style: ButtonStyle(
                  backgroundColor: WidgetStateColor.resolveWith((states) {
                    return accentColor;
                  }),
                ),
              ),
              textTheme: TextTheme(
                titleMedium: TextStyle(
                  color: accentColor,
                ),
                titleLarge: TextStyle(
                  color: accentColor,
                ),
                bodyLarge: TextStyle(
                  color: accentColor,
                ),
                bodyMedium: TextStyle(
                  color: accentColor,
                ),
                bodySmall: TextStyle(
                  color: accentColor,
                ),
              ),
            ),
            home: PaymentCheckIn(
              child: Scaffold(
                backgroundColor: background,
                body: tabIndex == 0 ? const DebtListScreen() : const GraphScreen(),
                bottomNavigationBar: CircleNavBar(
                  activeIcons: [
                    Icon(
                      Icons.attach_money,
                      color: accentColor,
                    ),
                    if (Provider.of<SnowballProvider>(context).snowball.debts.isNotEmpty)
                      Icon(
                        Icons.bar_chart_sharp,
                        color: accentColor,
                      ),
                  ],
                  inactiveIcons: [
                    Text(
                      "Debt",
                      style: TextStyle(
                        color: accentColor,
                      ),
                    ),
                    if (Provider.of<SnowballProvider>(context).snowball.debts.isNotEmpty)
                      Text(
                        "Breakdown",
                        style: TextStyle(
                          color: accentColor,
                        ),
                      ),
                  ],
                  color: surface,
                  height: 60,
                  circleWidth: 60,
                  activeIndex: tabIndex,
                  onTap: (val) {
                    setState(() {
                      tabIndex = val;
                    });
                  },
                  cornerRadius: const BorderRadius.only(
                    topLeft: Radius.circular(8),
                    topRight: Radius.circular(8),
                    bottomRight: Radius.circular(24),
                    bottomLeft: Radius.circular(24),
                  ),
                  shadowColor: Colors.transparent,
                  elevation: 10,
                ),
              ),
            ),
          );
        }
        return const SizedBox.shrink();
      },
    );
  }
}
