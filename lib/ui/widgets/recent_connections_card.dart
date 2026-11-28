import 'package:material_ui/material_ui.dart';

import '../../app/session_controller.dart';
import '../app_theme.dart';

/// 登录页的“最近连接”卡片：点一条即预填并立刻重连，右侧可删除该条记录。
class RecentConnectionsCard extends StatelessWidget {
  const RecentConnectionsCard({
    super.key,
    required this.connections,
    required this.busy,
    required this.onPick,
    required this.onDelete,
  });

  final List<RecentConnection> connections;
  final bool busy;
  final ValueChanged<RecentConnection> onPick;
  final ValueChanged<RecentConnection> onDelete;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.panel.withValues(alpha: 0.72),
      borderRadius: BorderRadius.circular(AppRadius.large),
      border: Border.all(color: AppColors.border),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 4),
            child: Row(
              children: [
                Text('最近连接', style: Theme.of(context).textTheme.titleMedium),
                const Spacer(),
                Text(
                  '${connections.length}',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
          ),
          for (final connection in connections)
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: busy ? null : () => onPick(connection),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 9,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: AppColors.bgSoft,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: const Icon(
                          Icons.history,
                          size: 16,
                          color: AppColors.muted,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              connection.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.text,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              connection.username.isEmpty
                                  ? '匿名访问'
                                  : connection.username,
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: '删除这条记录',
                        visualDensity: VisualDensity.compact,
                        onPressed: busy ? null : () => onDelete(connection),
                        icon: const Icon(Icons.close, size: 16),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
