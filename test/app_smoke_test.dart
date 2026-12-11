import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snowbill/main.dart';
import 'package:snowbill/providers/snowball_provider.dart';
import 'package:snowbill/providers/subscription_provider.dart';

void main() {
  testWidgets('app starts on the debt list with an empty snowball', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => SnowballProvider()),
          ChangeNotifierProvider(create: (_) => SubscriptionProvider()),
        ],
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Add a Debt'), findsOneWidget);
    // The chart tab only appears once a debt exists.
    expect(find.text('Breakdown'), findsNothing);
  });
}
