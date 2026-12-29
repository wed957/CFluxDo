import 'package:app_icons/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3e_ui/m3e_ui.dart';

import '../models/category.dart';
import '../models/tag_search_result.dart';
import '../providers/discourse_providers.dart';
import '../providers/sidebar_sections_provider.dart';
import '../providers/sidebar_visibility_provider.dart';
import '../utils/number_utils.dart';
import 'sidebar_section_edit_page.dart' show SidebarLinkIcon;

/// 侧边栏自定义显示/隐藏设置页：
/// 覆盖分类页（资源等自定义分区及子链接、新建分区按钮、我的分类、全部分类及子分类）
/// 和标签页（搜索框、顶部分组导航栏、各标签分组及组内每个标签）。
class SidebarVisibilitySettingsPage extends ConsumerStatefulWidget {
  const SidebarVisibilitySettingsPage({super.key, this.initialTab = 0});

  /// 0 = 分类页，1 = 标签页
  final int initialTab;

  @override
  ConsumerState<SidebarVisibilitySettingsPage> createState() =>
      _SidebarVisibilitySettingsPageState();
}

class _SidebarVisibilitySettingsPageState
    extends ConsumerState<SidebarVisibilitySettingsPage> {
  final TextEditingController _tagFilterController = TextEditingController();
  String _tagFilter = '';
  final Set<String> _expandedTagGroups = {};

  @override
  void dispose() {
    _tagFilterController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visibility = ref.watch(sidebarVisibilityProvider);
    final notifier = ref.read(sidebarVisibilityProvider.notifier);

    return DefaultTabController(
      length: 2,
      initialIndex: widget.initialTab.clamp(0, 1),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('自定义侧边栏显示'),
          actions: [
            if (visibility.hasAnyHidden)
              TextButton(
                onPressed: () {
                  notifier.resetAll();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('已恢复全部显示'),
                      duration: Duration(seconds: 2),
                    ),
                  );
                },
                child: const Text('全部显示'),
              ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: '分类'),
              Tab(text: '标签'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildCategoriesTab(context, visibility, notifier),
            _buildTagsTab(context, visibility, notifier),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoriesTab(
    BuildContext context,
    SidebarVisibilityConfig visibility,
    SidebarVisibilityNotifier notifier,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final user = ref.watch(currentUserProvider).value;
    final sections = (ref.watch(sidebarSectionsProvider).value ?? const [])
        .where((s) => !s.isCommunity && s.links.isNotEmpty)
        .toList();
    final categoriesAsync = ref.watch(categoriesProvider);

    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        const _GroupHeader(title: '基础区块'),
        if (user != null)
          SwitchListTile(
            title: const Text('显示「新建分区」按钮'),
            value: visibility.showNewSectionButton,
            onChanged: notifier.setShowNewSectionButton,
          ),
        SwitchListTile(
          title: const Text('显示「我的分类」区'),
          subtitle: const Text('已收藏到顶部的分类列表'),
          value: visibility.showPinnedCategories,
          onChanged: notifier.setShowPinnedCategories,
        ),
        SwitchListTile(
          title: const Text('显示「全部分类」区'),
          value: visibility.showAllCategories,
          onChanged: notifier.setShowAllCategories,
        ),

        if (user != null && sections.isNotEmpty) ...[
          const Divider(height: 24),
          const _GroupHeader(title: '侧边栏分区与链接'),
          for (final section in sections) ...[
            () {
              final sectionVisible = visibility.isSectionVisible(section.id);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SwitchListTile(
                    title: Text(
                      section.title,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '共 ${section.links.length} 项 · 开关整个分区',
                      style: TextStyle(
                        fontSize: 12,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    value: sectionVisible,
                    onChanged: (v) => notifier.setSectionVisible(section.id, v),
                  ),
                  for (final link in section.links)
                    Opacity(
                      opacity: sectionVisible ? 1.0 : 0.45,
                      child: SwitchListTile(
                        contentPadding: const EdgeInsets.only(
                          left: 32,
                          right: 16,
                        ),
                        secondary: SizedBox(
                          width: 24,
                          child: Center(
                            child: SidebarLinkIcon(
                              link.icon,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        title: Text(
                          link.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        value: visibility.isLinkVisible(section.id, link),
                        onChanged: (v) =>
                            notifier.setLinkVisible(section.id, link, v),
                      ),
                    ),
                ],
              );
            }(),
          ],
        ],

        const Divider(height: 24),
        const _GroupHeader(title: '全部分类条目'),
        categoriesAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: LoadingSpinner()),
          ),
          error: (_, _) => const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('分类列表加载失败')),
          ),
          data: (categories) {
            final categoryMap = {for (final c in categories) c.id: c};
            final childrenOf = <int, List<Category>>{};
            final topLevel = <Category>[];
            for (final c in categories) {
              final parentId = c.parentCategoryId;
              if (parentId != null && categoryMap.containsKey(parentId)) {
                (childrenOf[parentId] ??= []).add(c);
              } else {
                topLevel.add(c);
              }
            }

            return Column(
              children: [
                for (final parent in topLevel) ...[
                  () {
                    final parentVisible = visibility.isCategoryVisible(
                      parent.id,
                    );
                    final children = childrenOf[parent.id] ?? const [];
                    return Column(
                      children: [
                        Opacity(
                          opacity: visibility.showAllCategories ? 1.0 : 0.45,
                          child: SwitchListTile(
                            secondary: _CategoryDot(hex: parent.color),
                            title: Text(
                              parent.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            value: parentVisible,
                            onChanged: (v) =>
                                notifier.setCategoryVisible(parent.id, v),
                          ),
                        ),
                        for (final child in children)
                          Opacity(
                            opacity:
                                (visibility.showAllCategories && parentVisible)
                                    ? 1.0
                                    : 0.45,
                            child: SwitchListTile(
                              contentPadding: const EdgeInsets.only(
                                left: 40,
                                right: 16,
                              ),
                              secondary: _CategoryDot(
                                hex: child.color,
                                size: 10,
                              ),
                              title: Text(child.name),
                              value: visibility.isCategoryVisible(child.id),
                              onChanged: (v) =>
                                  notifier.setCategoryVisible(child.id, v),
                            ),
                          ),
                      ],
                    );
                  }(),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildTagsTab(
    BuildContext context,
    SidebarVisibilityConfig visibility,
    SidebarVisibilityNotifier notifier,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final groupsAsync = ref.watch(siteTagGroupsProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: SizedBox(
            height: 40,
            child: TextField(
              controller: _tagFilterController,
              onChanged: (v) => setState(() => _tagFilter = v),
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                isDense: true,
                hintText: '搜索标签或分组...',
                prefixIcon: Icon(
                  Symbols.search_rounded,
                  size: 20,
                  color: colorScheme.onSurfaceVariant,
                ),
                suffixIcon: _tagFilter.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Symbols.close_rounded, size: 18),
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          _tagFilterController.clear();
                          setState(() => _tagFilter = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.5,
                ),
                contentPadding: EdgeInsets.zero,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: groupsAsync.when(
            loading: () => const Center(child: LoadingSpinner()),
            error: (_, _) => const Center(child: Text('标签列表加载失败')),
            data: (groups) {
              final query = _tagFilter.trim().toLowerCase();
              final filteredGroups = <SiteTagGroup>[];
              for (final group in groups) {
                final groupLabel = (group.name ?? '其他标签').toLowerCase();
                if (query.isEmpty || groupLabel.contains(query)) {
                  filteredGroups.add(group);
                } else {
                  final matchedTags = group.tags
                      .where(
                        (t) =>
                            t.name.toLowerCase().contains(query) ||
                            t.text.toLowerCase().contains(query),
                      )
                      .toList();
                  if (matchedTags.isNotEmpty) {
                    filteredGroups.add(
                      SiteTagGroup(name: group.name, tags: matchedTags),
                    );
                  }
                }
              }

              return ListView(
                padding: const EdgeInsets.only(bottom: 32),
                children: [
                  if (query.isEmpty) ...[
                    const _GroupHeader(title: '基础区块'),
                    SwitchListTile(
                      title: const Text('显示标签搜索框'),
                      value: visibility.showTagSearch,
                      onChanged: notifier.setShowTagSearch,
                    ),
                    SwitchListTile(
                      title: const Text('显示顶部分组导航栏'),
                      subtitle: const Text('横向分组快捷跳转条'),
                      value: visibility.showTagGroupNav,
                      onChanged: notifier.setShowTagGroupNav,
                    ),
                    const Divider(height: 24),
                  ],
                  const _GroupHeader(title: '标签分组与标签'),
                  if (filteredGroups.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: Text('没有匹配的标签')),
                    ),
                  for (final group in filteredGroups) ...[
                    () {
                      final groupKey = SidebarVisibilityConfig.tagGroupKey(
                        group.name,
                      );
                      final groupTitle = group.name ?? '其他标签';
                      final groupVisible = visibility.isTagGroupVisible(
                        group.name,
                      );
                      final expanded =
                          query.isNotEmpty ||
                          _expandedTagGroups.contains(groupKey);
                      final visibleTagCount = group.tags
                          .where((t) => visibility.isTagVisible(t.name))
                          .length;

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          InkWell(
                            onTap: () => setState(() {
                              if (_expandedTagGroups.contains(groupKey)) {
                                _expandedTagGroups.remove(groupKey);
                              } else {
                                _expandedTagGroups.add(groupKey);
                              }
                            }),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                8,
                                16,
                                8,
                              ),
                              child: Row(
                                children: [
                                  AnimatedRotation(
                                    turns: expanded ? 0.5 : 0.0,
                                    duration: const Duration(milliseconds: 180),
                                    child: Icon(
                                      Symbols.keyboard_arrow_down_rounded,
                                      size: 20,
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          groupTitle,
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          '已显示 $visibleTagCount / ${group.tags.length}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: colorScheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Switch(
                                    value: groupVisible,
                                    onChanged: (v) =>
                                        notifier.setTagGroupVisible(
                                          group.name,
                                          v,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (expanded)
                            for (final tag in group.tags)
                              Opacity(
                                opacity: groupVisible ? 1.0 : 0.45,
                                child: SwitchListTile(
                                  contentPadding: const EdgeInsets.only(
                                    left: 44,
                                    right: 16,
                                  ),
                                  title: Text(tag.name),
                                  subtitle: Text(
                                    '${NumberUtils.formatCount(tag.count)} 话题',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                  value: visibility.isTagVisible(tag.name),
                                  onChanged: (v) =>
                                      notifier.setTagVisible(tag.name, v),
                                ),
                              ),
                        ],
                      );
                    }(),
                  ],
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.4,
          color: colorScheme.primary,
        ),
      ),
    );
  }
}

class _CategoryDot extends StatelessWidget {
  const _CategoryDot({required this.hex, this.size = 12});

  final String hex;
  final double size;

  @override
  Widget build(BuildContext context) {
    Color color;
    try {
      color = Color(int.parse('FF$hex', radix: 16));
    } catch (_) {
      color = Theme.of(context).colorScheme.primary;
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
