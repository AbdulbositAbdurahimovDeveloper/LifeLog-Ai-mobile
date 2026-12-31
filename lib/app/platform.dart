import 'package:flutter/foundation.dart';

/// iPhone'da Liquid Glass ko'rinishi, Android'da avvalgi Material.
bool get liquidGlass => defaultTargetPlatform == TargetPlatform.iOS;
