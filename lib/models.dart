import 'package:flutter/material.dart';

/// سواق: كل واحد له مميزات مختلفة (المضاعفات بالنسبة للسواق العادي = 1.0)
class Driver {
  final String name;
  final String desc;
  final double topSpeed; // أقصى سرعة
  final double accel; // التسارع
  final double handling; // التحكم في الدركسيون
  final double tips; // مضاعف البقشيش
  final double extraTime; // ثواني زيادة (في البداية وفي كل مشوار)
  final int skinV; // لون البشرة (ARGB int)
  final int shirtV; // لون الهدوم
  final int hatV; // لون الطاقية / الإيشارب
  final bool female; // صوت السواق (أنثى؟)

  const Driver({
    required this.name,
    required this.desc,
    required this.topSpeed,
    required this.accel,
    required this.handling,
    required this.tips,
    required this.extraTime,
    required this.skinV,
    required this.shirtV,
    required this.hatV,
    this.female = false,
  });

  Color get skin => Color(skinV);
  Color get shirt => Color(shirtV);
  Color get hat => Color(hatV);
}

const List<Driver> drivers = [
  Driver(
    name: 'عم سيد',
    desc: 'سواق قديم ومتوازن في كل حاجة.. اختيار آمن',
    topSpeed: 1.0,
    accel: 1.0,
    handling: 1.0,
    tips: 1.0,
    extraTime: 0,
    skinV: 0xFFC68642,
    shirtV: 0xFF546E7A,
    hatV: 0xFFFFFFFF,
  ),
  Driver(
    name: 'أبو حميد',
    desc: 'سريع زي الصاروخ.. بس الدركسيون تقيل شوية',
    topSpeed: 1.2,
    accel: 1.1,
    handling: 0.8,
    tips: 1.0,
    extraTime: 0,
    skinV: 0xFFB07D54,
    shirtV: 0xFFB71C1C,
    hatV: 0xFF212121,
  ),
  Driver(
    name: 'ريم',
    desc: 'شاطرة في التحكم وبتاخد بقشيش أكتر من الزباين',
    topSpeed: 1.0,
    accel: 1.05,
    handling: 1.2,
    tips: 1.5,
    extraTime: 0,
    skinV: 0xFFFFCC9B,
    shirtV: 0xFF7B1FA2,
    hatV: 0xFFEC407A,
    female: true,
  ),
  Driver(
    name: 'كابتن توتو',
    desc: 'بياخد وقت زيادة في أول اللعبة وفي كل مشوار',
    topSpeed: 0.95,
    accel: 1.0,
    handling: 1.0,
    tips: 1.0,
    extraTime: 4,
    skinV: 0xFFE0AC69,
    shirtV: 0xFFF9A825,
    hatV: 0xFF1565C0,
  ),
  Driver(
    name: 'الأسطى كيشو',
    desc: 'بيطلع من الصفر للسرعة في ثواني',
    topSpeed: 0.9,
    accel: 1.3,
    handling: 1.1,
    tips: 1.1,
    extraTime: 0,
    skinV: 0xFFA1887F,
    shirtV: 0xFF2E7D32,
    hatV: 0xFFFF6F00,
  ),
];

class TukColor {
  final String name;
  final Color color;
  const TukColor(this.name, this.color);
}

const List<TukColor> tukColors = [
  TukColor('أصفر', Color(0xFFFFC107)),
  TukColor('أحمر', Color(0xFFE53935)),
  TukColor('أزرق', Color(0xFF1E88E5)),
  TukColor('أخضر', Color(0xFF43A047)),
  TukColor('برتقالي', Color(0xFFFB8C00)),
  TukColor('بنفسجي', Color(0xFF8E24AA)),
  TukColor('وردي', Color(0xFFEC407A)),
  TukColor('تركواز', Color(0xFF00ACC1)),
  TukColor('أسود', Color(0xFF37474F)),
];

/// شكل التوكتوك (موديل 3D)
class TukModel {
  final String id;
  final String name;
  final String sprite; // اسم الصور في assets/sprites
  const TukModel(this.id, this.name, this.sprite);
}

const List<TukModel> tukModels = [
  TukModel('ape', 'أبي (أسود وأصفر)', 'ape'),
  TukModel('classic', 'كلاسيك', 'tuk'),
];
