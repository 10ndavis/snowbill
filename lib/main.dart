import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:snowbill/providers/snowball_provider.dart';
import 'package:snowbill/theme.dart';
import 'package:snowbill/widgets/breakdown_screen.dart';
import 'package:snowbill/widgets/payment_check_in.dart';
import 'package:snowbill/widgets/plan_screen.dart';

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
    const Color background = SnowbillColors.background;
    const Color accentColor = SnowbillColors.accent;
    const Color surface = SnowbillColors.surface;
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
              child: Builder(
                builder: (BuildContext context) {
                  final bool hasDebts = Provider.of<SnowballProvider>(context).snowball.debts.isNotEmpty;
                  final int shown = hasDebts ? tabIndex : 0;
                  return Scaffold(
                    backgroundColor: background,
                    body: shown == 0 ? const PlanScreen() : const BreakdownScreen(),
                    // The breakdown only means something once a debt exists.
                    bottomNavigationBar: hasDebts
                        ? NavigationBar(
                            backgroundColor: surface,
                            surfaceTintColor: Colors.transparent,
                            indicatorColor: accentColor.withValues(alpha: 0.18),
                            height: 64,
                            labelTextStyle: WidgetStateProperty.resolveWith(
                              (states) => TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: states.contains(WidgetState.selected) ? accentColor : Colors.white54,
                              ),
                            ),
                            selectedIndex: shown,
                            onDestinationSelected: (int index) => setState(() => tabIndex = index),
                            destinations: const [
                              NavigationDestination(
                                icon: Icon(Icons.ac_unit, color: Colors.white54),
                                selectedIcon: Icon(Icons.ac_unit, color: accentColor),
                                label: 'Plan',
                              ),
                              NavigationDestination(
                                icon: Icon(Icons.insights, color: Colors.white54),
                                selectedIcon: Icon(Icons.insights, color: accentColor),
                                label: 'Breakdown',
                              ),
                            ],
                          )
                        : null,
                  );
                },
              ),
            ),
          );
        }
        return const SizedBox.shrink();
      },
    );
  }
}
