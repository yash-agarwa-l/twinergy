import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import 'app_bottom_bar.dart';
import 'app_header.dart';
import 'connection_banner.dart';
import 'shell_scope.dart';

/// Every screen is a PageScaffold: blurred header, a column capped at [maxWidth], 24 px page
/// padding, the connection banner and optional pull to refresh. Give either [children]
/// (boxes) or [slivers] (for long lists); space sections with AppSpace.section.
class PageScaffold extends StatelessWidget {
  const PageScaffold({
    super.key,
    this.title,
    this.showBack = false,
    this.actions = const [],
    this.onRefresh,
    this.children,
    this.slivers,
    this.maxWidth = AppSpace.maxWidth,
  }) : assert(
         (children == null) != (slivers == null),
         'Give children or slivers',
       );

  /// Null shows the TWINERGY wordmark.
  final String? title;
  final bool showBack;
  final List<Widget> actions;

  /// Enables pull to refresh.
  final Future<void> Function()? onRefresh;
  final List<Widget>? children;
  final List<Widget>? slivers;

  /// Column width; dashboards pass AppSpace.wideMaxWidth to use wide windows.
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final top = media.padding.top + AppHeader.height + AppSpace.header;
    final bottom =
        media.padding.bottom +
        (ShellScope.isInShell(context) ? AppBottomBar.height : 0) +
        AppSpace.page;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppHeader(
        title: title,
        showBack: showBack,
        actions: actions,
        maxWidth: maxWidth,
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final side =
              (constraints.maxWidth - maxWidth).clamp(
                    0,
                    double.infinity,
                  ) /
                  2 +
              AppSpace.page;
          final scroll = CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(side, top, side, bottom),
                sliver: SliverMainAxisGroup(
                  slivers: [
                    const SliverToBoxAdapter(child: ConnectionBanner()),
                    ...?slivers,
                    if (children != null)
                      SliverList(delegate: SliverChildListDelegate(children!)),
                  ],
                ),
              ),
            ],
          );
          return onRefresh == null
              ? scroll
              : RefreshIndicator(
                  onRefresh: onRefresh!,
                  edgeOffset: top,
                  child: scroll,
                );
        },
      ),
    );
  }
}
