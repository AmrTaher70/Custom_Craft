import 'package:custom_craft/core/config.dart';
import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/features/start/splash_screen.dart';
import 'package:custom_craft/models/design_model.dart';
import 'package:custom_craft/models/design_sync.dart';
import 'package:custom_craft/models/location_model.dart';
import 'package:custom_craft/models/saved_designs_model.dart';
import 'package:custom_craft/services/account_service.dart';
import 'package:custom_craft/services/api_client.dart';
import 'package:custom_craft/services/cloud_designs.dart';
import 'package:custom_craft/services/design_storage.dart';
import 'package:custom_craft/services/ai_service.dart';
import 'package:custom_craft/services/device_location.dart';
import 'package:custom_craft/services/feedback_service.dart';
import 'package:custom_craft/services/picture_saver.dart';
import 'package:custom_craft/services/print_shop_directory.dart';
import 'package:custom_craft/services/session.dart';
import 'package:custom_craft/services/shop_search.dart';
import 'package:custom_craft/studio/model/studio_model.dart';
import 'package:custom_craft/studio/render/product_renderer.dart';
import 'package:custom_craft/studio/render/lazy_renderer.dart';
import 'package:custom_craft/widgets/phone_frame.dart';
import 'package:custom_craft/widgets/preview_bar.dart';
import 'package:device_preview/device_preview.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

void main() {
  runApp(
    DevicePreview(
      // The phone preview is a development tool, so released apps leave it out.
      enabled: kDebugMode,
      builder: (_) => CustomCraftApp(
        session: Session(),
        storage: HiveDesignStorage(),
      ),
    ),
  );
}

class CustomCraftApp extends StatelessWidget {
  const CustomCraftApp({
    super.key,
    required this.session,
    required this.storage,
    this.accountService,
    this.aiService,
    this.feedbackService,
    this.cloudDesigns,
    this.shopSearch,
    this.printShops,
    this.deviceLocation = const DeviceLocation(),
    this.pictureSaver = const PictureSaver(),
    this.createRenderer = LazyRenderer.new,
    this.home = const SplashScreen(),
  });

  final Session session;
  final DesignStorage storage;
  final AccountService? accountService;
  final AiService? aiService;
  final FeedbackService? feedbackService;
  final CloudDesigns? cloudDesigns;
  final ShopSearch? shopSearch;
  final PrintShopDirectory? printShops;
  final DeviceLocation deviceLocation;
  final PictureSaver pictureSaver;
  final ProductRenderer Function() createRenderer;
  final Widget home;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: session),
        Provider(
          create: (_) =>
              accountService ?? AccountService(ApiClient(session), session),
        ),
        Provider(create: (_) => aiService ?? AiService()),
        Provider(create: (_) => feedbackService ?? FeedbackService()),
        Provider(create: (_) => pictureSaver),
        Provider(create: (_) => shopSearch ?? ShopSearch()),
        Provider(create: (_) => printShops ?? PrintShopDirectory.standard()),
        Provider.value(value: deviceLocation),
        ChangeNotifierProxyProvider<Session, LocationModel>(
          create: (_) => LocationModel(),
          update: (_, session, location) =>
              location!..showPlaceOf(session.userName),
        ),
        ChangeNotifierProvider(create: (_) => DesignModel()),
        ChangeNotifierProvider(create: (_) => StudioModel()),
        Provider<ProductRenderer Function()>.value(value: createRenderer),
        ChangeNotifierProxyProvider<Session, SavedDesignsModel>(
          create: (_) => SavedDesignsModel(storage),
          update: (_, session, designs) =>
              designs!..showDesignsOf(session.userName),
        ),
        ChangeNotifierProxyProvider<Session, DesignSync>(
          lazy: false,
          create: (context) {
            final studio = context.read<StudioModel>();
            return DesignSync(
              designs: context.read<SavedDesignsModel>(),
              storage: storage,
              cloud: cloudDesigns ??
                  (CloudDesigns.isSetUp
                      ? CloudDesigns(ApiClient(session))
                      : null),
              isBeingEdited: (id) =>
                  studio.openId == id && (studio.isShown || !studio.isSaved),
              onReplace: (id) {
                if (studio.openId == id) studio.clear();
              },
            );
          },
          update: (_, session, sync) => sync!..onLogin(),
        ),
      ],
      child: MaterialApp(
        title: 'Custom Craft',
        debugShowCheckedModeBanner: false,
        navigatorKey: PreviewBar.navigator,
        theme: buildAppTheme(),
        // A mouse can also drag the rows that scroll sideways.
        scrollBehavior: const MaterialScrollBehavior().copyWith(
          dragDevices: PointerDeviceKind.values.toSet(),
        ),
        locale: DevicePreview.locale(context),
        builder: (context, child) => DevicePreview.appBuilder(
          context,
          // For pages that do not say so themselves. The bar of a preview is dark.
          AnnotatedRegion(
            value: AppConfig.isPreview
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark,
            child: AppConfig.isPreview ? PreviewBar(child: child!) : child!,
          ),
        ),
        home: framed(home),
      ),
    );
  }
}
