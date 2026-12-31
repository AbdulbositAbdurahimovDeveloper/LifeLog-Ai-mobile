import 'package:flutter/foundation.dart';

/// Liquid Glass ko'rinishi: iPhone va Android'da.
bool get liquidGlass =>
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.android;

/// Android'da shishaning yengil turi: arzonroq telefonda ham qotmasin.
bool get lightGlass => defaultTargetPlatform == TargetPlatform.android;
