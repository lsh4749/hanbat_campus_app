import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../models/chat_models.dart';

class MediaMessageCard extends StatelessWidget {
  const MediaMessageCard({
    super.key,
    required this.message,
    required this.maxWidth,
  });

  final ChatMessage message;
  final double maxWidth;

  bool get _isVideo => message.type == ChatMessageType.video;

  void _openPreview(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => _MediaPreviewDialog(
        message: message,
        isVideo: _isVideo,
        onClose: () => Navigator.pop(dialogContext),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = message.mediaAccentColor ?? AppColors.primary;
    // 화면 폭이 좁거나 넓어도 미디어 카드 비율이 무너지지 않도록 폭을 제한.
    final cardWidth = maxWidth.clamp(160.0, 224.0);
    final cardHeight = _isVideo ? 156.0 : 210.0;

    return GestureDetector(
      onTap: () => _openPreview(context),
      child: Container(
        width: cardWidth,
        height: cardHeight,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: Colors.black.withValues(alpha: 0.08),
            width: 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _MediaVisualSurface(
              mediaUrl: message.mediaUrl,
              accentColor: accent,
              isVideo: _isVideo,
            ),
            if (_isVideo)
              const Center(
                child: _PlayOverlayIcon(size: 52, iconSize: 32, borderWidth: 1.8),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _buildCaptionOverlay(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCaptionOverlay() {
    final title = message.mediaTitle ?? (_isVideo ? '동영상' : '사진');

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 18, 10, 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            Colors.black.withValues(alpha: 0.62),
          ],
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (_isVideo && message.mediaDuration != null) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                message.mediaDuration!,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MediaPreviewDialog extends StatelessWidget {
  const _MediaPreviewDialog({
    required this.message,
    required this.isVideo,
    required this.onClose,
  });

  final ChatMessage message;
  final bool isVideo;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final accent = message.mediaAccentColor ?? AppColors.primary;
    final title = message.mediaTitle ??
        (isVideo ? '동영상 미리보기 (Mock)' : '사진 미리보기 (Mock)');

    return Dialog(
      backgroundColor: Colors.black,
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AspectRatio(
            aspectRatio: isVideo ? 16 / 10 : 4 / 5,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _MediaVisualSurface(
                  mediaUrl: message.mediaUrl,
                  accentColor: accent,
                  isVideo: isVideo,
                  large: true,
                ),
                if (isVideo)
                  const Center(
                    child: _PlayOverlayIcon(
                      size: 64,
                      iconSize: 38,
                      borderWidth: 1.5,
                      borderColor: Colors.white70,
                    ),
                  ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: IconButton(
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black45,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: onClose,
                    icon: const Icon(Icons.close_rounded),
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            color: AppColors.ink,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Icon(
                  isVideo ? Icons.videocam_rounded : Icons.photo_rounded,
                  color: Colors.white70,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (isVideo && message.mediaDuration != null)
                  Text(
                    message.mediaDuration!,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PlayOverlayIcon extends StatelessWidget {
  const _PlayOverlayIcon({
    required this.size,
    required this.iconSize,
    required this.borderWidth,
    this.borderColor = Colors.white,
  });

  final double size;
  final double iconSize;
  final double borderWidth;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.56),
        shape: BoxShape.circle,
        border: Border.all(color: borderColor, width: borderWidth),
      ),
      child: Icon(
        Icons.play_arrow_rounded,
        color: Colors.white,
        size: iconSize,
      ),
    );
  }
}

class _MediaVisualSurface extends StatelessWidget {
  const _MediaVisualSurface({
    required this.mediaUrl,
    required this.accentColor,
    required this.isVideo,
    this.large = false,
  });

  final String? mediaUrl;
  final Color accentColor;
  final bool isVideo;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final fallback = _MockMediaPlaceholder(
      accentColor: accentColor,
      isVideo: isVideo,
      large: large,
    );

    if (mediaUrl == null || mediaUrl!.isEmpty) {
      return fallback;
    }

    return Image.network(
      mediaUrl!,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => fallback,
      loadingBuilder: (_, child, progress) {
        return progress == null ? child : fallback;
      },
    );
  }
}

class _MockMediaPlaceholder extends StatelessWidget {
  const _MockMediaPlaceholder({
    required this.accentColor,
    required this.isVideo,
    this.large = false,
  });

  final Color accentColor;
  final bool isVideo;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accentColor.withValues(alpha: 0.72),
            accentColor.withValues(alpha: 0.96),
          ],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -18,
            top: -18,
            child: Container(
              width: large ? 130 : 88,
              height: large ? 130 : 88,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.12),
              ),
            ),
          ),
          Positioned(
            left: -24,
            bottom: 12,
            child: Container(
              width: large ? 150 : 104,
              height: large ? 150 : 104,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
          ),
          if (!isVideo)
            Center(
              child: Icon(
                Icons.photo_library_rounded,
                size: large ? 58 : 42,
                color: Colors.white.withValues(alpha: 0.86),
              ),
            ),
        ],
      ),
    );
  }
}

class MediaMiniThumbnail extends StatelessWidget {
  const MediaMiniThumbnail({
    super.key,
    required this.type,
    this.mediaUrl,
    this.accentColor,
    this.size = 42,
  });

  final ChatMessageType type;
  final String? mediaUrl;
  final Color? accentColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = accentColor ?? AppColors.primary;
    final isVideo = type == ChatMessageType.video;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: 0.75),
            color,
          ],
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (mediaUrl != null && mediaUrl!.isNotEmpty)
            Image.network(
              mediaUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          Center(
            child: Container(
              width: isVideo ? 22 : 24,
              height: isVideo ? 22 : 24,
              decoration: isVideo
                  ? BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      shape: BoxShape.circle,
                    )
                  : null,
              child: Icon(
                isVideo ? Icons.play_arrow_rounded : Icons.photo_rounded,
                size: isVideo ? 15 : 18,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
