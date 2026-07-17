import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '高级记事本',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        visualDensity: VisualDensity.adaptivePlatformDensity,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.blue,
          foregroundColor: Colors.white,
          elevation: 2,
        ),
        cardTheme: CardTheme(
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      home: const NoteListPage(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class Note {
  final String id;
  String content;
  final DateTime createdAt;
  DateTime updatedAt;

  Note({
    required this.id,
    required this.content,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  String get title {
    final lines = content.trim().split('\n');
    return lines.isNotEmpty && lines.first.trim().isNotEmpty 
        ? lines.first.trim() 
        : '无标题笔记';
  }

  String get preview {
    if (content.trim().isEmpty) return '空笔记';
    final cleanContent = content.replaceAll('\n', ' ').trim();
    return cleanContent.length > 100 
        ? '${cleanContent.substring(0, 100)}...' 
        : cleanContent;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'content': content,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory Note.fromJson(Map<String, dynamic> json) {
    return Note(
      id: json['id'] as String,
      content: json['content'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );
  }

  Note copyWith({
    String? id,
    String? content,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Note(
      id: id ?? this.id,
      content: content ?? this.content,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class NoteStorage {
  static const String _key = 'notes_data';

  static Future<List<Note>> loadNotes() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final notesJsonString = prefs.getString(_key);
      
      if (notesJsonString == null || notesJsonString.isEmpty) {
        return [];
      }

      final List<dynamic> notesJsonList = json.decode(notesJsonString);
      return notesJsonList
          .map((jsonItem) => Note.fromJson(jsonItem as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('加载笔记失败: $e');
      return [];
    }
  }

  static Future<bool> saveNotes(List<Note> notes) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final notesJsonList = notes.map((note) => note.toJson()).toList();
      final notesJsonString = json.encode(notesJsonList);
      return await prefs.setString(_key, notesJsonString);
    } catch (e) {
      debugPrint('保存笔记失败: $e');
      return false;
    }
  }

  static Future<bool> clearAllNotes() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return await prefs.remove(_key);
    } catch (e) {
      debugPrint('清空笔记失败: $e');
      return false;
    }
  }
}

class NoteListPage extends StatefulWidget {
  const NoteListPage({super.key});

  @override
  State<NoteListPage> createState() => _NoteListPageState();
}

class _NoteListPageState extends State<NoteListPage> {
  List<Note> notes = [];
  List<Note> filteredNotes = [];
  bool isLoading = true;
  String searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadNotes();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadNotes() async {
    setState(() => isLoading = true);
    try {
      final loadedNotes = await NoteStorage.loadNotes();
      // 按修改时间倒序排列
      loadedNotes.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      setState(() {
        notes = loadedNotes;
        filteredNotes = loadedNotes;
        isLoading = false;
      });
    } catch (e) {
      setState(() => isLoading = false);
      _showError('加载笔记失败: $e');
    }
  }

  Future<void> _saveNotes() async {
    final success = await NoteStorage.saveNotes(notes);
    if (!success) {
      _showError('保存笔记失败');
    }
  }

  void _filterNotes(String query) {
    setState(() {
      searchQuery = query;
      if (query.isEmpty) {
        filteredNotes = notes;
      } else {
        filteredNotes = notes
            .where((note) => 
                note.content.toLowerCase().contains(query.toLowerCase()))
            .toList();
      }
    });
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
          action: SnackBarAction(
            label: '确定',
            textColor: Colors.white,
            onPressed: () {
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
            },
          ),
        ),
      );
    }
  }

  void _showSuccess(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _addNote() async {
    final newNote = await Navigator.push<Note>(
      context,
      MaterialPageRoute(
        builder: (context) => const NoteEditorPage(),
      ),
    );
    
    if (newNote != null && newNote.content.trim().isNotEmpty) {
      setState(() {
        notes.insert(0, newNote);
        _filterNotes(searchQuery);
      });
      await _saveNotes();
      _showSuccess('笔记已创建');
    }
  }

  Future<void> _editNote(Note note) async {
    final editedNote = await Navigator.push<Note>(
      context,
      MaterialPageRoute(
        builder: (context) => NoteEditorPage(initialNote: note),
      ),
    );
    
    if (editedNote != null) {
      setState(() {
        final index = notes.indexWhere((n) => n.id == editedNote.id);
        if (index != -1) {
          notes[index] = editedNote;
          // 重新排序
          notes.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
          _filterNotes(searchQuery);
        }
      });
      await _saveNotes();
      _showSuccess('笔记已更新');
    }
  }

  Future<void> _deleteNote(Note note) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除笔记'),
        content: Text('确定要删除"${note.title}"吗？此操作不可恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('删除'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      setState(() {
        notes.removeWhere((n) => n.id == note.id);
        _filterNotes(searchQuery);
      });
      await _saveNotes();
      _showSuccess('笔记已删除');
    }
  }

  Future<void> _clearAllNotes() async {
    if (notes.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清空所有笔记'),
        content: Text('确定要删除所有 ${notes.length} 条笔记吗？此操作不可恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('清空'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      setState(() {
        notes.clear();
        filteredNotes.clear();
      });
      await NoteStorage.clearAllNotes();
      _showSuccess('所有笔记已清空');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('我的笔记'),
        actions: [
          if (!isLoading && notes.isNotEmpty) ...[
            IconButton(
              icon: const Icon(Icons.search),
              onPressed: _showSearchDialog,
            ),
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'clear') {
                  _clearAllNotes();
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'clear',
                  child: Row(
                    children: [
                      Icon(Icons.delete_sweep, color: Colors.red),
                      SizedBox(width: 8),
                      Text('清空所有笔记'),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : _buildBody(),
      floatingActionButton: FloatingActionButton(
        onPressed: _addNote,
        tooltip: '添加笔记',
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildBody() {
    if (notes.isEmpty) {
      return _buildEmptyState();
    }

    if (filteredNotes.isEmpty && searchQuery.isNotEmpty) {
      return _buildNoSearchResults();
    }

    return RefreshIndicator(
      onRefresh: _loadNotes,
      child: Column(
        children: [
          if (searchQuery.isNotEmpty) _buildSearchHeader(),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              itemCount: filteredNotes.length,
              itemBuilder: (context, index) {
                final note = filteredNotes[index];
                return _buildNoteItem(note, index);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.note_add, size: 80, color: Colors.grey[400]),
          const SizedBox(height: 20),
          Text(
            '暂无笔记',
            style: TextStyle(fontSize: 18, color: Colors.grey[600]),
          ),
          const SizedBox(height: 10),
          Text(
            '点击下方按钮创建第一篇笔记',
            style: TextStyle(fontSize: 14, color: Colors.grey[500]),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _addNote,
            icon: const Icon(Icons.add),
            label: const Text('创建笔记'),
          ),
        ],
      ),
    );
  }

  Widget _buildNoSearchResults() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_off, size: 80, color: Colors.grey[400]),
          const SizedBox(height: 20),
          Text(
            '未找到相关笔记',
            style: TextStyle(fontSize: 18, color: Colors.grey[600]),
          ),
          const SizedBox(height: 10),
          Text(
            '尝试使用其他关键词搜索',
            style: TextStyle(fontSize: 14, color: Colors.grey[500]),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () {
              _searchController.clear();
              _filterNotes('');
            },
            child: const Text('清除搜索'),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: Colors.grey[100],
      child: Row(
        children: [
          Icon(Icons.search, color: Colors.grey[600]),
          const SizedBox(width: 8),
          Text(
            '搜索结果: ${filteredNotes.length} 条',
            style: TextStyle(color: Colors.grey[700]),
          ),
          const Spacer(),
          TextButton(
            onPressed: () {
              _searchController.clear();
              _filterNotes('');
            },
            child: const Text('清除'),
          ),
        ],
      ),
    );
  }

  Widget _buildNoteItem(Note note, int index) {
    final dateFormat = DateFormat('MM/dd HH:mm');
    
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _editNote(note),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      note.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.grey),
                    onPressed: () => _deleteNote(note),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              if (note.preview != note.title) ...[
                const SizedBox(height: 8),
                Text(
                  note.preview,
                  style: TextStyle(
                    color: Colors.grey[700],
                    fontSize: 14,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(Icons.access_time, size: 14, color: Colors.grey[500]),
                  const SizedBox(width: 4),
                  Text(
                    '修改于 ${dateFormat.format(note.updatedAt)}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[500],
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${note.content.length} 字符',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSearchDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('搜索笔记'),
        content: TextField(
          controller: _searchController,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: '输入关键词搜索...',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: _filterNotes,
        ),
        actions: [
          TextButton(
            onPressed: () {
              _searchController.clear();
              _filterNotes('');
              Navigator.pop(context);
            },
            child: const Text('清除'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }
}

class NoteEditorPage extends StatefulWidget {
  final Note? initialNote;

  const NoteEditorPage({super.key, this.initialNote});

  @override
  State<NoteEditorPage> createState() => _NoteEditorPageState();
}

class _NoteEditorPageState extends State<NoteEditorPage> {
  late TextEditingController _controller;
  late Note _currentNote;
  bool _hasChanges = false;

  @override
  void initState() {
    super.initState();
    _currentNote = widget.initialNote ??
        Note(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          content: '',
        );
    _controller = TextEditingController(text: _currentNote.content);
    _controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    final hasChanges = _controller.text != _currentNote.content;
    if (hasChanges != _hasChanges) {
      setState(() {
        _hasChanges = hasChanges;
      });
    }
  }

  Future<bool> _onWillPop() async {
    if (!_hasChanges) return true;

    final shouldLeave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('未保存的更改'),
        content: const Text('您有未保存的更改，确定要离开吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('离开'),
          ),
        ],
      ),
    );

    return shouldLeave ?? false;
  }

  void _saveAndExit() {
    final content = _controller.text.trim();
    
    if (content.isEmpty) {
      Navigator.pop(context);
      return;
    }
    
    final updatedNote = _currentNote.copyWith(
      content: content,
      updatedAt: DateTime.now(),
    );
    
    Navigator.pop(context, updatedNote);
  }

  void _showInfo() {
    final content = _controller.text;
    final lines = content.split('\n').length;
    final words = content.trim().isEmpty ? 0 : content.trim().split(RegExp(r'\s+')).length;
    final chars = content.length;
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('笔记信息'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('字符数: $chars'),
            Text('单词数: $words'),
            Text('行数: $lines'),
            const SizedBox(height: 8),
            Text('创建时间: ${DateFormat('yyyy/MM/dd HH:mm').format(_currentNote.createdAt)}'),
            Text('修改时间: ${DateFormat('yyyy/MM/dd HH:mm').format(_currentNote.updatedAt)}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: _onWillPop,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.initialNote == null ? '新建笔记' : '编辑笔记'),
          actions: [
            IconButton(
              icon: const Icon(Icons.info_outline),
              onPressed: _showInfo,
            ),
            IconButton(
              icon: Icon(
                Icons.save,
                color: _hasChanges ? Colors.white : Colors.white70,
              ),
              onPressed: _saveAndExit,
            ),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.all(16.0),
          child: TextField(
            controller: _controller,
            maxLines: null,
            expands: true,
            autofocus: true,
            style: const TextStyle(fontSize: 16, height: 1.5),
            decoration: const InputDecoration(
              hintText: '开始输入您的笔记内容...',
              border: InputBorder.none,
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ),
      ),
    );
  }
}