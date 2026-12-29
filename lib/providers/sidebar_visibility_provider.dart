import 'dart:convert';

// ignore: depend_on_referenced_packages
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/sidebar_section.dart';
import '../services/site_context.dart';
import '../services/site_data_lifecycle.dart';
import 'theme_provider.dart';

/// 侧边栏（分类页 / 标签页）各区块及条目的自定义显示配置。
class SidebarVisibilityConfig {
  const SidebarVisibilityConfig({
    this.showNewSectionButton = true,
    this.showPinnedCategories = true,
    this.showAllCategories = true,
    this.showTagSearch = true,
    this.showTagGroupNav = true,
    this.hiddenSectionIds = const {},
    this.hiddenLinkKeys = const {},
    this.hiddenCategoryIds = const {},
    this.hiddenTagGroupKeys = const {},
    this.hiddenTagNames = const {},
  });

  /// 分类页：是否显示「+ 新建分区」按钮
  final bool showNewSectionButton;

  /// 分类页：是否显示「我的分类」收藏区
  final bool showPinnedCategories;

  /// 分类页：是否显示「全部分类」区
  final bool showAllCategories;

  /// 标签页：是否显示顶部「搜索标签...」搜索框
  final bool showTagSearch;

  /// 标签页：是否显示顶部分组导航条
  final bool showTagGroupNav;

  /// 隐藏的自定义分区 ID（如「资源」分区等）
  final Set<int> hiddenSectionIds;

  /// 隐藏的自定义分区链接 Key（由 [linkKey] 生成）
  final Set<String> hiddenLinkKeys;

  /// 隐藏的分类 ID（含父分类与子分类）
  final Set<int> hiddenCategoryIds;

  /// 隐藏的标签分组 Key（由 [tagGroupKey] 生成）
  final Set<String> hiddenTagGroupKeys;

  /// 隐藏的具体标签名（`TagInfo.name`）
  final Set<String> hiddenTagNames;

  /// 生成分区内单条链接的稳定 Key
  static String linkKey(int sectionId, SidebarSectionLink link) {
    if (link.id != null) {
      return 's:$sectionId:id:${link.id}';
    }
    return 's:$sectionId:nv:${link.name}|${link.value}';
  }

  /// 生成标签分组的稳定 Key（未分组使用固定占位 Key）
  static String tagGroupKey(String? groupName) {
    if (groupName == null || groupName.isEmpty) {
      return '__other__';
    }
    return groupName;
  }

  bool isSectionVisible(int sectionId) => !hiddenSectionIds.contains(sectionId);

  bool isLinkVisible(int sectionId, SidebarSectionLink link) =>
      !hiddenLinkKeys.contains(linkKey(sectionId, link));

  bool isCategoryVisible(int categoryId) =>
      !hiddenCategoryIds.contains(categoryId);

  bool isTagGroupVisible(String? groupName) =>
      !hiddenTagGroupKeys.contains(tagGroupKey(groupName));

  bool isTagVisible(String tagName) => !hiddenTagNames.contains(tagName);

  /// 当前是否存在任意隐藏项
  bool get hasAnyHidden =>
      !showNewSectionButton ||
      !showPinnedCategories ||
      !showAllCategories ||
      !showTagSearch ||
      !showTagGroupNav ||
      hiddenSectionIds.isNotEmpty ||
      hiddenLinkKeys.isNotEmpty ||
      hiddenCategoryIds.isNotEmpty ||
      hiddenTagGroupKeys.isNotEmpty ||
      hiddenTagNames.isNotEmpty;

  SidebarVisibilityConfig copyWith({
    bool? showNewSectionButton,
    bool? showPinnedCategories,
    bool? showAllCategories,
    bool? showTagSearch,
    bool? showTagGroupNav,
    Set<int>? hiddenSectionIds,
    Set<String>? hiddenLinkKeys,
    Set<int>? hiddenCategoryIds,
    Set<String>? hiddenTagGroupKeys,
    Set<String>? hiddenTagNames,
  }) {
    return SidebarVisibilityConfig(
      showNewSectionButton: showNewSectionButton ?? this.showNewSectionButton,
      showPinnedCategories: showPinnedCategories ?? this.showPinnedCategories,
      showAllCategories: showAllCategories ?? this.showAllCategories,
      showTagSearch: showTagSearch ?? this.showTagSearch,
      showTagGroupNav: showTagGroupNav ?? this.showTagGroupNav,
      hiddenSectionIds: hiddenSectionIds ?? this.hiddenSectionIds,
      hiddenLinkKeys: hiddenLinkKeys ?? this.hiddenLinkKeys,
      hiddenCategoryIds: hiddenCategoryIds ?? this.hiddenCategoryIds,
      hiddenTagGroupKeys: hiddenTagGroupKeys ?? this.hiddenTagGroupKeys,
      hiddenTagNames: hiddenTagNames ?? this.hiddenTagNames,
    );
  }

  Map<String, dynamic> toJson() => {
        'showNewSectionButton': showNewSectionButton,
        'showPinnedCategories': showPinnedCategories,
        'showAllCategories': showAllCategories,
        'showTagSearch': showTagSearch,
        'showTagGroupNav': showTagGroupNav,
        'hiddenSectionIds': hiddenSectionIds.toList(),
        'hiddenLinkKeys': hiddenLinkKeys.toList(),
        'hiddenCategoryIds': hiddenCategoryIds.toList(),
        'hiddenTagGroupKeys': hiddenTagGroupKeys.toList(),
        'hiddenTagNames': hiddenTagNames.toList(),
      };

  factory SidebarVisibilityConfig.fromJson(Map<String, dynamic> json) {
    Set<int> parseIntSet(dynamic raw) {
      if (raw is! List) return const {};
      return raw
          .map((e) => e is int ? e : int.tryParse(e.toString()))
          .whereType<int>()
          .toSet();
    }

    Set<String> parseStringSet(dynamic raw) {
      if (raw is! List) return const {};
      return raw.whereType<String>().toSet();
    }

    return SidebarVisibilityConfig(
      showNewSectionButton: json['showNewSectionButton'] as bool? ?? true,
      showPinnedCategories: json['showPinnedCategories'] as bool? ?? true,
      showAllCategories: json['showAllCategories'] as bool? ?? true,
      showTagSearch: json['showTagSearch'] as bool? ?? true,
      showTagGroupNav: json['showTagGroupNav'] as bool? ?? true,
      hiddenSectionIds: parseIntSet(json['hiddenSectionIds']),
      hiddenLinkKeys: parseStringSet(json['hiddenLinkKeys']),
      hiddenCategoryIds: parseIntSet(json['hiddenCategoryIds']),
      hiddenTagGroupKeys: parseStringSet(json['hiddenTagGroupKeys']),
      hiddenTagNames: parseStringSet(json['hiddenTagNames']),
    );
  }
}

/// 侧边栏自定义显示状态管理（按站点隔离持久化）
class SidebarVisibilityNotifier extends StateNotifier<SidebarVisibilityConfig> {
  static String get _key => SiteContext.storageKey('sidebar_visibility_v1');
  final SharedPreferences _prefs;

  SidebarVisibilityNotifier(this._prefs) : super(_load(_prefs));

  static SidebarVisibilityConfig _load(SharedPreferences prefs) {
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) {
      return const SidebarVisibilityConfig();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return SidebarVisibilityConfig.fromJson(decoded);
      }
    } catch (_) {
      // 配置损坏时回退全显示默认态
    }
    return const SidebarVisibilityConfig();
  }

  void setShowNewSectionButton(bool visible) {
    if (state.showNewSectionButton == visible) return;
    state = state.copyWith(showNewSectionButton: visible);
    _save();
  }

  void setShowPinnedCategories(bool visible) {
    if (state.showPinnedCategories == visible) return;
    state = state.copyWith(showPinnedCategories: visible);
    _save();
  }

  void setShowAllCategories(bool visible) {
    if (state.showAllCategories == visible) return;
    state = state.copyWith(showAllCategories: visible);
    _save();
  }

  void setShowTagSearch(bool visible) {
    if (state.showTagSearch == visible) return;
    state = state.copyWith(showTagSearch: visible);
    _save();
  }

  void setShowTagGroupNav(bool visible) {
    if (state.showTagGroupNav == visible) return;
    state = state.copyWith(showTagGroupNav: visible);
    _save();
  }

  void setSectionVisible(int sectionId, bool visible) {
    final next = Set<int>.from(state.hiddenSectionIds);
    final changed = visible ? next.remove(sectionId) : next.add(sectionId);
    if (!changed) return;
    state = state.copyWith(hiddenSectionIds: next);
    _save();
  }

  void setLinkVisible(
    int sectionId,
    SidebarSectionLink link,
    bool visible,
  ) {
    final key = SidebarVisibilityConfig.linkKey(sectionId, link);
    final next = Set<String>.from(state.hiddenLinkKeys);
    final changed = visible ? next.remove(key) : next.add(key);
    if (!changed) return;
    state = state.copyWith(hiddenLinkKeys: next);
    _save();
  }

  void setCategoryVisible(int categoryId, bool visible) {
    final next = Set<int>.from(state.hiddenCategoryIds);
    final changed = visible ? next.remove(categoryId) : next.add(categoryId);
    if (!changed) return;
    state = state.copyWith(hiddenCategoryIds: next);
    _save();
  }

  void setTagGroupVisible(String? groupName, bool visible) {
    final key = SidebarVisibilityConfig.tagGroupKey(groupName);
    final next = Set<String>.from(state.hiddenTagGroupKeys);
    final changed = visible ? next.remove(key) : next.add(key);
    if (!changed) return;
    state = state.copyWith(hiddenTagGroupKeys: next);
    _save();
  }

  void setTagVisible(String tagName, bool visible) {
    final next = Set<String>.from(state.hiddenTagNames);
    final changed = visible ? next.remove(tagName) : next.add(tagName);
    if (!changed) return;
    state = state.copyWith(hiddenTagNames: next);
    _save();
  }

  void resetAll() {
    if (!state.hasAnyHidden) return;
    state = const SidebarVisibilityConfig();
    _save();
  }

  Future<void> _save() async {
    await _prefs.setString(_key, jsonEncode(state.toJson()));
  }
}

final sidebarVisibilityProvider = StateNotifierProvider<
    SidebarVisibilityNotifier, SidebarVisibilityConfig>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  final notifier = SidebarVisibilityNotifier(prefs);
  final unregister = SiteDataLifecycle.register(notifier._save);
  ref.onDispose(unregister);
  return notifier;
});
