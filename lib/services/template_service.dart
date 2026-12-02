import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// 话术模板存储服务
class TemplateService {
  static final TemplateService _instance = TemplateService._internal();
  factory TemplateService() => _instance;
  TemplateService._internal();

  static const String _templatesKey = 'reminderTemplates';
  static const String _fuzzyAmountKey = 'useFuzzyAmount';
  static const int maxTemplates = 20;
  static const String _catalogVersionKey = 'reminderTemplateCatalogVersion';
  static const int _catalogVersion = 2;

  /// 默认模板内容
  static const List<String> _legacyTemplates = [
    '嘿，{对方}，上次{事件}你给了{金额}，这次我家{我的事件}记得来哦～哈哈',
    '老朋友，上次{事件}{金额}，这次轮到我啦，期待你的心意！',
    '{对方}，上次{事件}{金额}，最近有空聚聚？顺便...',
  ];

  static const List<String> defaultStyles = [
    '温暖真诚',
    '轻松朋友',
    '简洁直接',
    '正式得体',
    '含蓄委婉',
    '俏皮幽默',
    '长辈亲友',
    '文艺雅致',
  ];

  static const List<String> defaultTemplates = [
    '{对方}，一直记得上次一起庆祝{事件}的热闹。这次我家{我的事件}，想邀请你来坐坐，见到你就很开心。',
    '{对方}，上次你的{事件}我没缺席，这回我家{我的事件}也给你留了位置！有空来聚聚，咱们好好聊聊～',
    '{对方}，我家准备办{我的事件}，想邀请你参加。方便时回我一声，我把时间地点发给你。',
    '{对方}，您好！家中将举办{我的事件}，诚邀您拨冗莅临。具体时间与地点稍后奉上，期待与您相聚。',
    '{对方}，最近家里有件喜事：{我的事件}。想起上次你的{事件}，很盼望再聚一聚，方便的话欢迎来。',
    '{对方}，聚会席位已为你预留！这次是我家{我的事件}，人到就热闹，故事和笑声都等你来添～',
    '{对方}，最近身体可好？家里要办{我的事件}，想请您来一起热闹热闹。路上不着急，方便时告诉我，我来安排。',
    '{对方}，人间好时节，正宜故人逢。家中将有{我的事件}，愿与你共赴一场欢喜，把久别的话慢慢说。',
  ];

  static String styleFor(String template, {int? index}) {
    final builtIn = defaultTemplates.indexOf(template);
    final legacy = _legacyTemplates.indexOf(template);
    if (legacy >= 0) return const ['熟人直说', '朋友打趣', '轻声提醒'][legacy];
    return builtIn < 0
        ? '自定义${index == null ? '' : ' ${index + 1}'}'
        : defaultStyles[builtIn];
  }

  /// 初始化默认模板（首次运行）
  Future<void> initDefaultTemplates() async {
    final prefs = await SharedPreferences.getInstance();
    if (!prefs.containsKey(_templatesKey)) {
      await prefs.setString(_templatesKey, jsonEncode(defaultTemplates));
      await prefs.setInt(_catalogVersionKey, _catalogVersion);
    }
  }

  /// 获取所有模板
  Future<List<String>> getTemplates() async {
    final prefs = await SharedPreferences.getInstance();
    final json = prefs.getString(_templatesKey);
    if (json == null) {
      // 如果没有模板，初始化默认模板
      await initDefaultTemplates();
      return List<String>.from(defaultTemplates);
    }
    final templates = (jsonDecode(json) as List<dynamic>).cast<String>();
    if ((prefs.getInt(_catalogVersionKey) ?? 0) < _catalogVersion) {
      // 仅升级一次；保留自定义内容和用户主动清空的列表。
      if (templates.isNotEmpty) {
        for (final template in defaultTemplates) {
          if (templates.length < maxTemplates &&
              !templates.contains(template)) {
            templates.add(template);
          }
        }
        await prefs.setString(_templatesKey, jsonEncode(templates));
      }
      await prefs.setInt(_catalogVersionKey, _catalogVersion);
    }
    return templates;
  }

  /// 保存模板列表，不静默截断用户内容。
  Future<void> saveTemplates(List<String> templates) async {
    final prefs = await SharedPreferences.getInstance();
    if (templates.length > maxTemplates) {
      throw const FormatException('最多可保存 20 个话术模板');
    }
    await prefs.setString(_templatesKey, jsonEncode(templates));
    await prefs.setInt(_catalogVersionKey, _catalogVersion);
  }

  /// 添加新模板
  Future<bool> addTemplate(String template) async {
    final templates = await getTemplates();
    if (templates.length >= maxTemplates) {
      return false; // 已达到最大数量
    }
    templates.add(template);
    await saveTemplates(templates);
    return true;
  }

  /// 更新模板
  Future<void> updateTemplate(int index, String template) async {
    final templates = await getTemplates();
    if (index >= 0 && index < templates.length) {
      templates[index] = template;
      await saveTemplates(templates);
    }
  }

  /// 删除模板
  Future<void> deleteTemplate(int index) async {
    final templates = await getTemplates();
    if (index >= 0 && index < templates.length) {
      templates.removeAt(index);
      await saveTemplates(templates);
    }
  }

  /// 重置为默认模板
  Future<void> resetToDefault() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_templatesKey, jsonEncode(defaultTemplates));
    await prefs.setInt(_catalogVersionKey, _catalogVersion);
  }

  /// 获取模糊金额设置
  Future<bool> getUseFuzzyAmount() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_fuzzyAmountKey) ?? false;
  }

  /// 设置模糊金额开关
  Future<void> setUseFuzzyAmount(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_fuzzyAmountKey, value);
  }
}
