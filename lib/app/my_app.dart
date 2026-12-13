import 'package:flutter/material.dart';
import 'package:get/route_manager.dart';
import 'package:own/login/main_page.dart';

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'Techtonic.lk - Admin',
      debugShowCheckedModeBanner: false,
      home: const MainPage(),
    );
  }
}
