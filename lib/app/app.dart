import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:own/app/auth_gate.dart';
import 'package:own/core/theme.dart';
import 'package:own/core/notice.dart';

class AdminApp extends StatelessWidget {
  const AdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'Techtonic Admin',
      debugShowCheckedModeBanner: false,
      theme: appTheme,
      customTransition: PageFade(),
      transitionDuration: PageFade.duration,
      builder: (context, page) => NoticeHost(child: page!),
      home: const AuthGate(),
    );
  }
}
