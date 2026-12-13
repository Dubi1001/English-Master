import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class LearningResourcesPage extends StatelessWidget {
  const LearningResourcesPage({super.key});

  static final resources = <_LearningResource>[
    _LearningResource(
      title: '四级高频词汇精讲',
      subtitle: '陈正康老师授权 · 分单元讲解四级核心词汇',
      category: 'CET-4',
      bvid: 'BV1La411o7BJ',
    ),
    _LearningResource(
      title: '四六级高频词与词根词缀记忆',
      subtitle: '考虫四六级英语 · 六级核心词带刷与词根词缀方法',
      category: 'CET-4 / CET-6',
      bvid: 'BV1Uh411S792',
    ),
    _LearningResource(
      title: '六级词汇中英文循环朗读',
      subtitle: '适合跟读、听音和碎片时间复习',
      category: 'CET-6',
      bvid: 'BV1fT4y1L7NQ',
    ),
    _LearningResource(
      title: '四六级语境记忆词汇课',
      subtitle: '语境记忆课程笔记与词汇学习参考',
      category: 'CET-4 / CET-6',
      articleUrl: 'https://www.bilibili.com/read/mobile?id=19840942',
    ),
  ];

  Future<void> _open(BuildContext context, _LearningResource resource) async {
    final uri = Uri.parse(resource.url);
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('暂时无法打开哔哩哔哩链接，请稍后重试。')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('B站四六级学习资源')),
        body: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: const Color(0xFFFFE8E0),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('📚 课外拓展',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  SizedBox(height: 8),
                  Text('这里整理了四级、六级词汇讲解、跟读和语境记忆资源。点击卡片会跳转到哔哩哔哩观看。'),
                ],
              ),
            ),
            const SizedBox(height: 14),
            for (final resource in resources)
              Card(
                margin: const EdgeInsets.only(bottom: 12),
                color: Colors.white,
                child: ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFFFEEE8),
                    child: Icon(Icons.ondemand_video_rounded,
                        color: Color(0xFFCE8277)),
                  ),
                  title: Text(resource.title,
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(resource.subtitle),
                        const SizedBox(height: 6),
                        Text(resource.category,
                            style: const TextStyle(
                                color: Color(0xFFB4776E),
                                fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                  trailing: const Icon(Icons.open_in_new_rounded),
                  onTap: () => _open(context, resource),
                ),
              ),
            const SizedBox(height: 8),
            const Text(
              '说明：视频仅作为外部学习参考。本软件不下载或复制课程视频、付费讲义及未经授权的字幕/词表；软件内词库使用单独注明许可来源的数据，并为单词生成原创语境例句。',
              style: TextStyle(fontSize: 12, color: Colors.black54, height: 1.5),
            ),
          ],
        ),
      );
}

class _LearningResource {
  const _LearningResource({
    required this.title,
    required this.subtitle,
    required this.category,
    this.bvid,
    this.articleUrl,
  });

  final String title;
  final String subtitle;
  final String category;
  final String? bvid;
  final String? articleUrl;

  String get url =>
      articleUrl ?? 'https://www.bilibili.com/video/$bvid/';
}
