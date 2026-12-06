import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_theme.dart';
import '../models/chat_models.dart';
import 'chat_avatar.dart';
import 'media_message_card.dart';
import 'reply_preview.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.isMe,
    required this.isGroup,
    required this.isFirstInGroup,
    required this.isLastInGroup,
    required this.showReadStatus,
    required this.isHighlighted,
    required this.onReply,
    required this.onTapReplyReference,
  });

  final ChatMessage message;
  final bool isMe;
  final bool isGroup;
  final bool isFirstInGroup;
  final bool isLastInGroup;
  final bool showReadStatus;
  final bool isHighlighted;
  final VoidCallback onReply;
  final ValueChanged<String> onTapReplyReference;

  static const double _avatarSize = 34;
  static const double _avatarGap = 8;

  void _triggerReply() {
    HapticFeedback.lightImpact();
    onReply();
  }

  @override
  Widget build(BuildContext context) {
    // 말풍선 폭은 화면(브라우저 창) 전체가 아니라 채팅 목록이 실제로 차지하는 폭 기준.
    // 웹·태블릿처럼 앱이 좁게 그려지는 경우에도 말풍선이 밖으로 넘치지 않는다.
    return LayoutBuilder(
      builder: (context, constraints) =>
          _buildBubble(constraints.maxWidth * 0.70),
    );
  }

  Widget _buildBubble(double maxBubbleWidth) {
    return Dismissible(
      key: ValueKey('swipe_${message.id}'),
      // 내 메시지는 왼쪽으로, 상대 메시지는 오른쪽으로 당겨 답장.
      direction:
          isMe ? DismissDirection.endToStart : DismissDirection.startToEnd,
      dismissThresholds: const {
        DismissDirection.startToEnd: 0.18,
        DismissDirection.endToStart: 0.18,
      },
      // 스와이프 시 항목이 실제로 삭제되지 않도록 항상 false를 반환하고 답장만 트리거.
      confirmDismiss: (_) async {
        _triggerReply();
        return false;
      },
      background: _buildSwipeBackground(),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
        margin: EdgeInsets.only(
          top: isFirstInGroup ? 8 : 3,
          bottom: showReadStatus ? 6 : 1,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
        decoration: BoxDecoration(
          color: isHighlighted ? AppColors.blueBg : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment:
              isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            if (!isMe && isGroup && isFirstInGroup) _buildSenderName(),
            if (message.replyTo != null) _buildReplyReference(maxBubbleWidth),
            _buildMessageRow(maxBubbleWidth),
            if (showReadStatus) _buildReadStatus(),
          ],
        ),
      ),
    );
  }

  Widget _buildSwipeBackground() {
    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: const BoxDecoration(
            color: AppColors.blueBg,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.reply_rounded,
            size: 18,
            color: AppColors.primary,
          ),
        ),
      ),
    );
  }

  Widget _buildSenderName() {
    return Padding(
      padding: const EdgeInsets.only(
        left: _avatarSize + _avatarGap + 4,
        bottom: 4,
      ),
      child: Text(
        message.senderName,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Color(0xFF6B7280),
        ),
      ),
    );
  }

  Widget _buildReplyReference(double maxBubbleWidth) {
    final reply = message.replyTo!;
    return Padding(
      padding: EdgeInsets.only(left: isMe ? 0 : _avatarSize + _avatarGap),
      child: MessageReplyReference(
        reply: reply,
        isMe: isMe,
        maxWidth: maxBubbleWidth,
        onTap: () => onTapReplyReference(reply.messageId),
      ),
    );
  }

  Widget _buildMessageRow(double maxBubbleWidth) {
    return Row(
      mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (!isMe) ...[
          // 연속 메시지는 마지막 말풍선에만 아바타를 두고 위쪽은 같은 폭으로 정렬을 맞춤.
          if (isLastInGroup)
            ChatAvatar(
              color: message.senderAvatarColor,
              icon: Icons.person_rounded,
              size: _avatarSize,
            )
          else
            const SizedBox(width: _avatarSize),
          const SizedBox(width: _avatarGap),
        ],
        // 아바타를 뺀 남은 폭 안에서만 그려지도록 Flexible로 감싼다.
        Flexible(
          child: GestureDetector(
            onLongPress: _triggerReply,
            child: _buildContent(maxBubbleWidth),
          ),
        ),
      ],
    );
  }

  Widget _buildContent(double maxBubbleWidth) {
    if (message.isMedia) {
      return MediaMessageCard(
        message: message,
        maxWidth: maxBubbleWidth,
      );
    }

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxBubbleWidth),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isMe ? AppColors.primary : const Color(0xFFF0F2F5),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          message.text,
          style: TextStyle(
            fontSize: 14.5,
            height: 1.38,
            color: isMe ? Colors.white : AppColors.ink,
          ),
        ),
      ),
    );
  }

  Widget _buildReadStatus() {
    return Padding(
      padding: EdgeInsets.only(
        top: 4,
        left: isMe ? 32 : _avatarSize + _avatarGap + 4,
        right: isMe ? 4 : 32,
      ),
      child: Text(
        message.readStatusText,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: isMe ? TextAlign.right : TextAlign.left,
        style: const TextStyle(
          fontSize: 11,
          color: Color(0xFF9CA3AF),
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
