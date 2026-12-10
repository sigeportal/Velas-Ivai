import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:get/get.dart';
import 'package:pdv_portal/Constants.dart';
import 'package:pdv_portal/Controller/Comanda.Controller.dart';
import 'package:pdv_portal/Controller/Config.Controller.dart';
import 'package:pdv_portal/Controller/Theme.Controller.dart';
import 'package:pdv_portal/Controller/usuario_controller.dart';
import 'package:pdv_portal/Pages/Login_page.dart';
import 'package:flutter/material.dart';
import 'package:pdv_portal/Pages/Principal_page.dart';
import 'package:pdv_portal/Pages/PrintersConfigPage.dart';
import 'package:provider/provider.dart';

import 'Controller/Tef/paygo_tefcontroller.dart';
import 'Pages/Payment_mode_page.dart';
import 'Pages/RelatorioComparativoEstoque_page.dart';
import 'Pages/CadastroProdutoRapido_page.dart';
import 'Services/OfflineSyncService.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inicializa o TefController com GetX
  Get.put(TefController());

  // Inicializa o motor de sincronização offline (PWA / Mobile)
  OfflineSyncService().inicializar();

  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider(
        create: (context) => ComandaController(),
      ),
      ChangeNotifierProvider(
        create: (context) => UsuarioController(),
      ),
      ChangeNotifierProvider(create: (context) => ThemeController())
    ],
    child: MyApp(),
  ));
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final themeController = Provider.of<ThemeController>(context);
    final config = ConfigController.instance;
    return AnimatedBuilder(
      animation: Listenable.merge([
        config.primaryColorHex,
        config.secondaryColorHex,
      ]),
      builder: (context, _) {
        return GetMaterialApp(
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [
            Locale('pt', 'BR'),
            Locale('en', 'US'),
          ],
          locale: const Locale('pt', 'BR'),
          onDispose: () {
            debugPrint("GetMaterialApp onDispose");
            Get.delete<TefController>();
          },
          initialBinding: BindingsBuilder(() {
            Get.put(TefController(), permanent: true);
          }),
          title: 'PDV PORTAL',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            useMaterial3: false,
            brightness:
                themeController.isDark ? Brightness.dark : Brightness.light,
            primaryColor: Constants.primaryColor,
            colorScheme: ColorScheme.fromSeed(
              seedColor: Constants.primaryColor,
              secondary: Constants.secondaryColor,
              brightness:
                  themeController.isDark ? Brightness.dark : Brightness.light,
            ),
            appBarTheme: AppBarTheme(
              color: themeController.isDark
                  ? Colors.black
                  : Constants.primaryColor,
              titleTextStyle: TextStyle(
                color: themeController.isDark ? Colors.white : Colors.black,
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
              centerTitle: true,
            ),
            visualDensity: VisualDensity.adaptivePlatformDensity,
            textTheme: TextTheme(
              displayLarge: TextStyle(
                fontSize: 20,
                color: themeController.isDark ? Colors.white : Colors.black,
                fontWeight: FontWeight.bold,
              ),
              displayMedium: TextStyle(
                fontSize: 20,
                color: themeController.isDark ? Colors.white : Colors.black,
                fontStyle: FontStyle.italic,
              ),
              displaySmall: TextStyle(
                fontSize: 20,
                color: themeController.isDark ? Colors.white : Colors.black,
                fontStyle: FontStyle.italic,
              ),
              bodyLarge: TextStyle(
                  fontSize: 20,
                  color: themeController.isDark ? Colors.white : Colors.black,
                  fontWeight: FontWeight.bold),
              bodyMedium: TextStyle(
                  fontSize: 20,
                  color: themeController.isDark ? Colors.white : Colors.black,
                  fontWeight: FontWeight.bold),
              bodySmall: TextStyle(
                fontSize: 20,
                color: themeController.isDark ? Colors.white : Colors.black,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
          initialRoute: '/login',
          getPages: [
            GetPage(
              name: '/login',
              page: () => LoginPage(),
            ),
            GetPage(
              name: '/principal',
              page: () => const PrincipalPage(paginas: Paginas.pedidosMobile),
            ),
            GetPage(
              name: '/pedidos-mobile',
              page: () => const PrincipalPage(paginas: Paginas.pedidosMobile),
            ),
            GetPage(
              name: '/payment_mode',
              page: () {
                final args = Get.arguments as Map<String, dynamic>;
                return PaymentModePage(
                  valorPagamento: args['valorPagamento'] as double,
                );
              },
            ),
            GetPage(
              name: '/configImpressoras',
              page: () => PrinterConfigPage(),
            ),
            GetPage(
              name: '/dashboard',
              page: () => PrincipalPage(paginas: Paginas.dashboard),
            ),
            GetPage(
              name: '/permissoes',
              page: () => PrincipalPage(paginas: Paginas.permissoes),
            ),
            GetPage(
              name: '/relatorio-comparativo-estoque',
              page: () => const RelatorioComparativoEstoquePage(),
            ),
            GetPage(
              name: '/relatorios-vendas',
              page: () => const PrincipalPage(paginas: Paginas.relatoriosVendas),
            ),
            GetPage(
              name: '/cadastro-produto-rapido',
              page: () => const CadastroProdutoRapidoPage(),
            ),
          ],
        );
      },
    );
  }
}
