import 'dart:convert';

import '../chat/chat_screen.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../app/app_theme.dart';
import '../app/widgets/hanbat_ui.dart';
import '../app/widgets/page_header.dart';
import '../app/widgets/pill_chip.dart';

import '../building/building_data.dart';

import 'lost_found_item.dart';
import 'lost_found_matcher.dart';
import 'lost_found_repository.dart';
import 'lost_found_write_screen.dart';

class LostFoundScreen extends StatefulWidget {
  const LostFoundScreen({super.key});

  @override
  State<LostFoundScreen> createState() => _LostFoundScreenState();
}

class _LostFoundScreenState extends State<LostFoundScreen> {
  final _repository = LostFoundRepository();
  final _searchController = TextEditingController();
  late final Stream<List<LostFoundItem>> _itemsStream;
  late final Future<CampusBuildings> _buildingsFuture;
  String _selectedType = '분실물';
  String _selectedBuildingCode = 'all';
  String _searchText = '';

  @override
  void initState() {
    super.initState();
    _itemsStream = _repository.watchAll();
    _buildingsFuture = CampusRepository.instance.loadBuildings();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openWriteScreen() async {
    // 등록 화면에서 저장에 성공한 유형만 돌려준다.
    final savedType = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const LostFoundWriteScreen()),
    );
    if (!mounted || savedType == null) return;
    setState(() {
      _selectedType = savedType;
      _searchText = '';
      _searchController.clear();
    });
    // 목록은 Firestore의 snapshots()가 자동으로 갱신한다.
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Firebase에 게시물이 등록됐어요.')));
  }

  Future<void> _openEditScreen(LostFoundItem item) async {
    final savedType = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => LostFoundWriteScreen(item: item)),
    );
    if (!mounted || savedType == null) return;
    _showMessage('게시물을 수정했어요.');
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _confirmReturned(LostFoundItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('반환 완료 처리'),
        content: Text(
          '「${item.title}」 게시물을 반환 완료로 표시할까요?\n'
          '완료되면 스마트 매칭에서 제외되고 수정할 수 없어요.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('반환 완료'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _repository.markReturned(item);
      _showMessage('반환 완료로 변경했어요. 추천 대상에서 제외돼요.');
    } on LostFoundException catch (e) {
      _showMessage(e.message);
    } catch (e) {
      _showMessage('상태 변경 중 오류가 발생했어요: $e');
    }
  }

  Future<void> _confirmDelete(LostFoundItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('게시물 삭제'),
        content: Text(
          '「${item.title}」 게시물을 삭제할까요?\n'
          '삭제한 게시물은 복구할 수 없어요.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _repository.delete(item);
      _showMessage('게시물을 삭제했어요.');
    } on LostFoundException catch (e) {
      _showMessage(e.message);
    } catch (e) {
      _showMessage('삭제 중 오류가 발생했어요: $e');
    }
  }

  String _readError(Object error) {
    if (error is FirebaseException) {
      if (error.code == 'permission-denied') {
        return '게시물을 읽을 권한이 없어요. Firebase 규칙을 확인해 주세요.';
      }
      if (error.code == 'unavailable') {
        return '네트워크 연결을 확인해 주세요.';
      }
      return 'Firebase 조회 오류: ${error.message ?? error.code}';
    }
    return '게시물을 불러오지 못했어요: $error';
  }

  bool _hasImage(LostFoundItem item) =>
      item.imageData != null || item.imageUrl != null;

  Widget _photoWidget(
    LostFoundItem item, {
    required double width,
    required double height,
    required BoxFit fit,
  }) {
    final data = item.imageData;
    if (data != null) {
      try {
        return Image.memory(
          base64Decode(data),
          width: width,
          height: height,
          fit: fit,
          errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
        );
      } on FormatException {
        return const Icon(Icons.broken_image_outlined);
      }
    }
    return Image.network(
      item.imageUrl!,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
    );
  }

  void _showDetail(LostFoundItem item) {
    final isOwner =
        _repository.currentUid != null &&
        item.authorId == _repository.currentUid;
    final isOpen = item.status == 'open';

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(item.title),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_hasImage(item)) ...[
                _photoWidget(
                  item,
                  height: 260,
                  width: 420,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 12),
              ],
              Text('구분: ${item.type}'),
              Text('종류: ${item.category}'),
              Text('장소: ${item.location}'),
              Text('날짜: ${item.eventDateLabel}'),
              Text('상태: ${isOpen ? '진행 중' : '반환 완료'}'),
              const SizedBox(height: 12),
              Text(item.description),
            ],
          ),
        ),
        actions: [
          if (!isOwner &&
              isOpen &&
              _repository.currentUid != null &&
              item.authorId.isNotEmpty)
            TextButton.icon(
              icon: const Icon(Icons.chat_bubble_outline),
              label: const Text('작성자에게 채팅'),
              onPressed: () {
                final myUid = _repository.currentUid!;
                final users = [myUid, item.authorId]..sort();
                final roomId = 'lost_found_${item.id}_${users[0]}_${users[1]}';

                Navigator.of(dialogContext).pop();

                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ChatScreen(
                      roomId: roomId,
                      roomTitle: '${item.title} 문의',
                      memberUids: [item.authorId],
                      isGroup: false,
                    ),
                  ),
                );
              },
            ),
          if (isOwner && isOpen)
            TextButton.icon(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _openEditScreen(item);
              },
              icon: const Icon(Icons.edit_outlined),
              label: const Text('수정'),
            ),
          if (isOwner && isOpen)
            TextButton.icon(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _confirmReturned(item);
              },
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('반환 완료'),
            ),
          if (isOwner)
            TextButton.icon(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _confirmDelete(item);
              },
              icon: const Icon(Icons.delete_outline),
              label: const Text('삭제'),
            ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('닫기'),
          ),
        ],
      ),
    );
  }

  void _showMatches(LostFoundItem source, List<LostFoundItem> all) {
    final matches = findLostFoundMatches(source, all);
    final targetType = source.type == '분실물' ? '습득물' : '분실물';
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('비슷한 $targetType 추천'),
        content: SizedBox(
          width: 520,
          height: matches.isEmpty ? 135 : 340,
          child: matches.isEmpty
              ? const Text(
                  '조건에 맞는 게시물이 아직 없어요.\n'
                  '같은 종류의 물품이 등록되면 여기에서 비교할 수 있어요.',
                )
              : ListView.separated(
                  itemCount: matches.length,
                  separatorBuilder: (_, __) => const Divider(),
                  itemBuilder: (context, index) {
                    final match = matches[index];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('${match.item.title} · ${match.score}점'),
                      subtitle: Text(
                        '${match.item.location}\n'
                        '${match.reasons.join(', ')}',
                      ),
                      isThreeLine: true,
                      onTap: () {
                        Navigator.of(dialogContext).pop();
                        _showDetail(match.item);
                      },
                    );
                  },
                ),
        ),
        actions: [
          const Padding(
            padding: EdgeInsets.only(right: 8),
            child: Text(
              '추천 점수는 같은 물품일 확률이나 소유권 확인이 아니에요.',
              style: TextStyle(fontSize: 11),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('닫기'),
          ),
        ],
      ),
    );
  }

  OutlineInputBorder _pillBorder(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(999),
    borderSide: BorderSide(color: color, width: 1.5),
  );

  /// 목록 한 줄: 사진(또는 아이콘) · 상태 배지 · 제목 · 장소/날짜 · 추천 버튼
  Widget _itemCard(LostFoundItem item, List<LostFoundItem> all) {
    final isOpen = item.status == 'open';
    return WhiteCard(
      onTap: () => _showDetail(item),
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(14),
      radius: 18,
      semanticLabel: '${item.title}, ${isOpen ? '진행 중' : '반환 완료'}',
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: _hasImage(item)
                ? _photoWidget(item, width: 56, height: 56, fit: BoxFit.cover)
                : SoftIconBox(
                    icon: Icons.inventory_2_outlined,
                    color: item.type == '분실물'
                        ? AppColors.coralText
                        : AppColors.tealText,
                    background: item.type == '분실물'
                        ? AppColors.coralBg
                        : AppColors.tealBg,
                    size: 56,
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    StatusBadge(
                      text: isOpen ? '진행 중' : '반환 완료',
                      color: isOpen ? AppColors.tealText : AppColors.muted,
                      background: isOpen ? AppColors.tealBg : AppColors.divider,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        item.category,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${item.location} · ${item.eventDateLabel}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: AppColors.inkSub),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: isOpen ? () => _showMatches(item, all) : null,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.navy,
              side: const BorderSide(color: AppColors.line, width: 1.5),
              shape: const StadiumBorder(),
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              textStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            icon: const Icon(Icons.auto_awesome_rounded, size: 16),
            label: const Text('추천'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openWriteScreen,
        icon: const Icon(Icons.add_rounded),
        label: const Text('물품 등록'),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AppPageHeader(title: '분실물 찾기'),

            // 분실물 / 습득물 전환
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Row(
                children: [
                  for (final type in const ['분실물', '습득물']) ...[
                    if (type == '습득물') const SizedBox(width: 6),
                    PillChip(
                      label: type,
                      selected: _selectedType == type,
                      onTap: () => setState(() => _selectedType = type),
                    ),
                  ],
                ],
              ),
            ),

            // 검색
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: TextField(
                controller: _searchController,
                style: const TextStyle(fontSize: 15),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: '물품 이름 또는 장소 검색',
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 13,
                  ),
                  border: _pillBorder(AppColors.line),
                  enabledBorder: _pillBorder(AppColors.line),
                  focusedBorder: _pillBorder(AppColors.navy),
                  suffixIcon: _searchText.isEmpty
                      ? const Icon(Icons.search_rounded, color: AppColors.navy)
                      : IconButton(
                          tooltip: '검색어 지우기',
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => setState(() {
                            _searchText = '';
                            _searchController.clear();
                          }),
                        ),
                ),
                onChanged: (value) => setState(() => _searchText = value),
              ),
            ),

            // 건물별 검색
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: FutureBuilder<CampusBuildings>(
                future: _buildingsFuture,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Text('건물 목록을 불러오지 못했어요.');
                  }
                  if (!snapshot.hasData) {
                    return const LinearProgressIndicator();
                  }
                  return DropdownButtonFormField<String>(
                    initialValue: _selectedBuildingCode,
                    isExpanded: true,
                    borderRadius: BorderRadius.circular(14),
                    decoration: InputDecoration(
                      isDense: true,
                      prefixIcon: const Icon(
                        Icons.location_on_outlined,
                        color: AppColors.navy,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: _pillBorder(AppColors.line),
                      enabledBorder: _pillBorder(AppColors.line),
                      focusedBorder: _pillBorder(AppColors.navy),
                    ),
                    items: [
                      const DropdownMenuItem<String>(
                        value: 'all',
                        child: Text('전체 건물'),
                      ),
                      for (final building in snapshot.data!.buildings)
                        DropdownMenuItem<String>(
                          value: building.code,
                          child: Text(
                            '${building.code} ${building.name}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _selectedBuildingCode = value);
                      }
                    },
                  );
                },
              ),
            ),

            Expanded(
              child: StreamBuilder<List<LostFoundItem>>(
                stream: _itemsStream,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(child: Text(_readError(snapshot.error!)));
                  }
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final query = _searchText.trim().toLowerCase();
                  final visible = snapshot.data!.where((item) {
                    if (item.type != _selectedType) return false;
                    if (_selectedBuildingCode != 'all' &&
                        item.buildingCode != _selectedBuildingCode) {
                      return false;
                    }
                    return item.title.toLowerCase().contains(query) ||
                        item.location.toLowerCase().contains(query);
                  }).toList();
                  if (visible.isEmpty) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: Text(
                          '등록된 게시물이나 검색 결과가 없어요.\n'
                          '오른쪽 아래 물품 등록 버튼으로 올려 보세요.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.muted,
                            fontSize: 15,
                            height: 1.5,
                          ),
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
                    itemCount: visible.length + 1,
                    separatorBuilder: (_, index) =>
                        SizedBox(height: index == 0 ? 2 : 10),
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return Text(
                          '$_selectedType ${visible.length}건',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.inkSub,
                          ),
                        );
                      }
                      return _itemCard(visible[index - 1], snapshot.data!);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
