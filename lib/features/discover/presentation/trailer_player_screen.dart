import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import '../../../core/metadata/models/media_models.dart';
import '../../../core/metadata/tmdb/tmdb_image_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/nextep_toast.dart';

/// In-app YouTube trailer player powered by native WebView so users never have
/// to leave NextEp to watch trailers and teasers.
class TrailerPlayerScreen extends StatefulWidget {
  const TrailerPlayerScreen({
    required this.title,
    required this.initialVideo,
    this.playlist = const [],
    super.key,
  });

  final String title;
  final MediaVideo initialVideo;
  final List<MediaVideo> playlist;

  @override
  State<TrailerPlayerScreen> createState() => _TrailerPlayerScreenState();
}

class _TrailerPlayerScreenState extends State<TrailerPlayerScreen> {
  static const String _embedOrigin = 'https://freddy777-01.github.io';
  static const String _embedBaseUrl = 'https://freddy777-01.github.io/NextEp/';

  // Keeps the same WebView PlatformView alive across portrait <-> landscape switches.
  final GlobalKey _webViewKey = GlobalKey(debugLabel: 'trailer_webview');

  late final WebViewController _controller;
  late MediaVideo _currentVideo;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _currentVideo = widget.initialVideo;
    _controller = _createController();
    _loadVideo(_currentVideo);
  }

  WebViewController _createController() {
    late final PlatformWebViewControllerCreationParams params;
    if (WebViewPlatform.instance is WebKitWebViewPlatform) {
      params = WebKitWebViewControllerCreationParams(
        allowsInlineMediaPlayback: true,
        mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
      );
    } else {
      params = const PlatformWebViewControllerCreationParams();
    }

    final controller = WebViewController.fromPlatformCreationParams(params)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF0E1413))
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (mounted) setState(() => _isLoading = false);
          },
          onNavigationRequest: (request) {
            final uri = Uri.tryParse(request.url);
            if (uri == null) return NavigationDecision.prevent;
            final host = uri.host.toLowerCase();
            final allowed = host.endsWith('youtube.com') ||
                host.endsWith('youtube-nocookie.com') ||
                host.endsWith('ytimg.com') ||
                host.endsWith('googlevideo.com') ||
                host.endsWith('github.io');
            return allowed
                ? NavigationDecision.navigate
                : NavigationDecision.prevent;
          },
        ),
      );

    if (controller.platform is AndroidWebViewController) {
      (controller.platform as AndroidWebViewController)
          .setMediaPlaybackRequiresUserGesture(false);
    }

    return controller;
  }

  void _loadVideo(MediaVideo video) {
    setState(() {
      _currentVideo = video;
      _isLoading = true;
    });

    final safeKey = Uri.encodeComponent(video.key);
    final safeOrigin = Uri.encodeQueryComponent(_embedOrigin);
    final embedUrl =
        'https://www.youtube-nocookie.com/embed/$safeKey?autoplay=1&playsinline=1&rel=0&modestbranding=1&fs=1&enablejsapi=1&origin=$safeOrigin';

    final html = '''
<!DOCTYPE html>
<html>
<head>
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
  <style>
    * { margin: 0; padding: 0; box-sizing: border-box; }
    html, body {
      width: 100%;
      height: 100%;
      background-color: #0E1413;
      overflow: hidden;
    }
    iframe {
      position: fixed;
      inset: 0;
      width: 100%;
      height: 100%;
      border: 0;
    }
  </style>
</head>
<body>
  <iframe
    src="$embedUrl"
    title="Trailer"
    referrerpolicy="strict-origin-when-cross-origin"
    allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share; fullscreen"
    allowfullscreen>
  </iframe>
</body>
</html>
''';

    _controller.loadHtmlString(html, baseUrl: _embedBaseUrl);
  }

  Future<void> _enterLandscape() async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  Future<void> _exitLandscape() async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
    ]);
  }

  Future<void> _restoreSystemUi() async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
  }

  Future<void> _openExternally() async {
    final uri = Uri.parse(TmdbImageConfig.youtubeWatchUrl(_currentVideo.key));
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && mounted) {
      NextEpToast.show(
        context,
        message: 'Could not open YouTube externally',
        icon: Icons.error_outline_rounded,
        bottomOffset: 24,
      );
    }
  }

  @override
  void dispose() {
    _restoreSystemUi();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final otherVideos =
        widget.playlist.length > 1 ? widget.playlist : const <MediaVideo>[];

    final playerSurface = Stack(
      fit: StackFit.expand,
      children: [
        WebViewWidget(key: _webViewKey, controller: _controller),
        if (_isLoading)
          const ColoredBox(
            color: Color(0xFF0E1413),
            child: Center(
              child: CircularProgressIndicator(color: AppColors.darkPrimary),
            ),
          ),
      ],
    );

    return Scaffold(
      backgroundColor: isLandscape
          ? const Color(0xFF0E1413)
          : theme.scaffoldBackgroundColor,
      appBar: isLandscape
          ? null
          : AppBar(
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface,
                    ),
                  ),
                  Text(
                    _currentVideo.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  tooltip: 'Fullscreen landscape',
                  icon: const Icon(Icons.screen_rotation_rounded),
                  onPressed: _enterLandscape,
                ),
                IconButton(
                  tooltip: 'Open in YouTube',
                  icon: const Icon(Icons.open_in_new_rounded),
                  onPressed: _openExternally,
                ),
              ],
            ),
      body: isLandscape
          ? Stack(
              children: [
                Positioned.fill(child: playerSurface),
                Positioned(
                  top: 12,
                  right: 12,
                  child: SafeArea(
                    child: IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0xB3182120),
                        foregroundColor: AppColors.darkText,
                      ),
                      tooltip: 'Exit landscape',
                      icon: const Icon(Icons.fullscreen_exit_rounded),
                      onPressed: _exitLandscape,
                    ),
                  ),
                ),
              ],
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final naturalHeight = constraints.maxWidth * 9 / 16;
                final playerHeight = math.min(
                  naturalHeight,
                  constraints.maxHeight * 0.55,
                );

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: constraints.maxWidth,
                      height: playerHeight,
                      child: playerSurface,
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: colors.primaryContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              _currentVideo.type.toUpperCase(),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.onPrimaryContainer,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _currentVideo.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: colors.onSurface,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (otherVideos.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                        child: Text(
                          'MORE VIDEOS',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.9,
                          ),
                        ),
                      ),
                      Expanded(
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                          itemCount: otherVideos.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final item = otherVideos[index];
                            final isActive = item.key == _currentVideo.key;
                            return Material(
                              color: isActive
                                  ? colors.primaryContainer
                                  : colors.surfaceContainer,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(
                                  color: isActive
                                      ? colors.primary
                                      : colors.outline,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: isActive ? null : () => _loadVideo(item),
                                child: Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: Row(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: Image.network(
                                          TmdbImageConfig.youtubeThumbnailUrl(
                                            item.key,
                                          ),
                                          width: 96,
                                          height: 54,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, _, _) => Container(
                                            width: 96,
                                            height: 54,
                                            color: colors.primaryContainer,
                                            child: Icon(
                                              Icons.play_arrow_rounded,
                                              color: colors.onPrimaryContainer,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.name,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.bodyMedium
                                                  ?.copyWith(
                                                color: isActive
                                                    ? colors.onPrimaryContainer
                                                    : colors.onSurface,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              isActive
                                                  ? 'Now Playing'
                                                  : item.type,
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                color: isActive
                                                    ? colors.primary
                                                    : colors.onSurfaceVariant,
                                                fontWeight: isActive
                                                    ? FontWeight.w600
                                                    : FontWeight.w400,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ] else
                      const Expanded(child: SizedBox.shrink()),
                  ],
                );
              },
            ),
    );
  }
}
