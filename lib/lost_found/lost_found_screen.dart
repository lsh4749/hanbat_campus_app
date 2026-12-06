import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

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
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Firebase에 게시물이 등록됐어요.')),
    );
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _confirmReturned(LostFoundItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('반환 완료 처리'),
        content: Text('「${item.title}」 게시물을 반환 완료로 표시할까요?\n'
            '완료되면 스마트 매칭에서 제외되고 수정할 수 없어요.'),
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
        content: Text('「${item.title}」 게시물을 삭제할까요?\n'
            '삭제한 게시물은 복구할 수 없어요.'),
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

  Widget _photoWidget(LostFoundItem item, {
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
          errorBuilder: (_, _, _) =>
              const Icon(Icons.broken_image_outlined),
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
    final isOwner = _repository.currentUid != null &&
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('분실물 찾아주기')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 850),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '캠퍼스 분실물 찾기',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 12,
                  children: ['분실물', '습득물'].map((type) {
                    return ChoiceChip(
                      label: Text(type),
                      selected: _selectedType == type,
                      onSelected: (_) => setState(() => _selectedType = type),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _searchController,
                  decoration: const InputDecoration(
                    hintText: '물품 이름 또는 장소 검색',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (value) => setState(() => _searchText = value),
                ),
                const SizedBox(height: 12),
                FutureBuilder<CampusBuildings>(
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
                      decoration: const InputDecoration(
                        labelText: '건물별 검색',
                        prefixIcon: Icon(Icons.location_on_outlined),
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        const DropdownMenuItem<String>(
                          value: 'all', child: Text('전체 건물'),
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
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Text('$_selectedType 목록',
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    FilledButton.icon(
                      onPressed: _openWriteScreen,
                      icon: const Icon(Icons.add),
                      label: const Text('물품 등록'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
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
                          child: Text('등록된 게시물이나 검색 결과가 없습니다.'),
                        );
                      }
                      return ListView.builder(
                        itemCount: visible.length,
                        itemBuilder: (context, index) {
                          final item = visible[index];
                          return Card(
                            child: ListTile(
                              leading: !_hasImage(item)
                                  ? const Icon(Icons.inventory_2_outlined)
                                  : ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: _photoWidget(
                                        item,
                                        width: 44,
                                        height: 44,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                              title: Text(item.title),
                              subtitle: Text(
                                '${item.location} · ${item.eventDateLabel}\n'
                                '${item.status == 'open' ? '진행 중' : '반환 완료'}',
                              ),
                              isThreeLine: true,
                              trailing: OutlinedButton.icon(
                                onPressed: item.status == 'open'
                                    ? () => _showMatches(item, snapshot.data!)
                                    : null,
                                icon: const Icon(Icons.auto_awesome_outlined),
                                label: const Text('추천'),
                              ),
                              onTap: () => _showDetail(item),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
