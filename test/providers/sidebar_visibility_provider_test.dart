import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxdo/models/sidebar_section.dart';
import 'package:fluxdo/providers/sidebar_visibility_provider.dart';
import 'package:fluxdo/providers/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _createContainer({
  Map<String, Object> initialValues = const {},
}) async {
  SharedPreferences.setMockInitialValues(initialValues);
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('默认配置下所有侧边栏区块和条目均显示', () async {
    final container = await _createContainer();
    final cfg = container.read(sidebarVisibilityProvider);

    expect(cfg.showNewSectionButton, isTrue);
    expect(cfg.showPinnedCategories, isTrue);
    expect(cfg.showAllCategories, isTrue);
    expect(cfg.showTagSearch, isTrue);
    expect(cfg.showTagGroupNav, isTrue);
    expect(cfg.hasAnyHidden, isFalse);
    expect(cfg.isSectionVisible(1), isTrue);
    expect(cfg.isCategoryVisible(4), isTrue);
    expect(cfg.isTagGroupVisible('推广标签'), isTrue);
    expect(cfg.isTagGroupVisible(null), isTrue);
    expect(cfg.isTagVisible('高级推广'), isTrue);
  });

  test('支持对分区、分区链接、分类、标签分组、具体标签及模块开关独立隐藏与持久化恢复', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    final notifier = container.read(sidebarVisibilityProvider.notifier);
    const iosLink = SidebarSectionLink(
      id: 101,
      name: 'iOS App',
      value: 'https://apps.apple.com/example',
    );
    const noIdLink = SidebarSectionLink(
      name: 'More...',
      value: 'https://linux.do/more',
    );

    notifier.setShowNewSectionButton(false);
    notifier.setShowPinnedCategories(false);
    notifier.setShowAllCategories(false);
    notifier.setShowTagSearch(false);
    notifier.setShowTagGroupNav(false);
    notifier.setSectionVisible(7, false);
    notifier.setLinkVisible(7, iosLink, false);
    notifier.setLinkVisible(7, noIdLink, false);
    notifier.setCategoryVisible(42, false);
    notifier.setTagGroupVisible('推广标签', false);
    notifier.setTagGroupVisible(null, false);
    notifier.setTagVisible('NSFW', false);

    final updated = container.read(sidebarVisibilityProvider);
    expect(updated.hasAnyHidden, isTrue);
    expect(updated.showNewSectionButton, isFalse);
    expect(updated.showPinnedCategories, isFalse);
    expect(updated.showAllCategories, isFalse);
    expect(updated.showTagSearch, isFalse);
    expect(updated.showTagGroupNav, isFalse);
    expect(updated.isSectionVisible(7), isFalse);
    expect(updated.isSectionVisible(8), isTrue);
    expect(updated.isLinkVisible(7, iosLink), isFalse);
    expect(updated.isLinkVisible(7, noIdLink), isFalse);
    expect(updated.isCategoryVisible(42), isFalse);
    expect(updated.isCategoryVisible(43), isTrue);
    expect(updated.isTagGroupVisible('推广标签'), isFalse);
    expect(updated.isTagGroupVisible('特殊标签'), isTrue);
    expect(updated.isTagGroupVisible(null), isFalse);
    expect(updated.isTagVisible('NSFW'), isFalse);
    expect(updated.isTagVisible('原创'), isTrue);

    // 等待异步持久化完成后用新容器重建验证恢复
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final restoredContainer = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(restoredContainer.dispose);
    final restored = restoredContainer.read(sidebarVisibilityProvider);

    expect(restored.hasAnyHidden, isTrue);
    expect(restored.showNewSectionButton, isFalse);
    expect(restored.showTagSearch, isFalse);
    expect(restored.isSectionVisible(7), isFalse);
    expect(restored.isLinkVisible(7, iosLink), isFalse);
    expect(restored.isLinkVisible(7, noIdLink), isFalse);
    expect(restored.isCategoryVisible(42), isFalse);
    expect(restored.isTagGroupVisible('推广标签'), isFalse);
    expect(restored.isTagGroupVisible(null), isFalse);
    expect(restored.isTagVisible('NSFW'), isFalse);

    // 恢复全部显示
    restoredContainer.read(sidebarVisibilityProvider.notifier).resetAll();
    final reset = restoredContainer.read(sidebarVisibilityProvider);
    expect(reset.hasAnyHidden, isFalse);
    expect(reset.showNewSectionButton, isTrue);
    expect(reset.isSectionVisible(7), isTrue);
    expect(reset.isLinkVisible(7, iosLink), isTrue);
    expect(reset.isCategoryVisible(42), isTrue);
    expect(reset.isTagGroupVisible('推广标签'), isTrue);
    expect(reset.isTagVisible('NSFW'), isTrue);
  });
}
