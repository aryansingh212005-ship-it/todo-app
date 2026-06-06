import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

const String appShareLink = 'https://github.com/topics/todo-list-app';

class TodoApp extends StatelessWidget {
  const TodoApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(seedColor: Colors.teal);
    return MaterialApp(
      title: 'Classico — Todo',
      theme: ThemeData(
        colorScheme: scheme,
        useMaterial3: true,
        textTheme: Typography.blackMountainView.apply(
          bodyColor: Colors.grey[900],
          displayColor: Colors.grey[900],
        ),
      ),
      home: const TodoScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

enum Priority { low, medium, high, urgent }

enum Category { work, personal, shopping, health, other }

class Todo {
  String id;
  String title;
  String description;
  bool isCompleted;
  DateTime createdAt;
  DateTime? dueDate;
  Priority priority;
  Category category;

  Todo({
    required this.id,
    required this.title,
    required this.description,
    this.isCompleted = false,
    required this.createdAt,
    this.dueDate,
    this.priority = Priority.medium,
    this.category = Category.personal,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'isCompleted': isCompleted,
      'createdAt': createdAt.toIso8601String(),
      'dueDate': dueDate?.toIso8601String(),
      'priority': priority.toString(),
      'category': category.toString(),
    };
  }

  factory Todo.fromJson(Map<String, dynamic> json) {
    return Todo(
      id: json['id'],
      title: json['title'],
      description: json['description'],
      isCompleted: json['isCompleted'],
      createdAt: DateTime.parse(json['createdAt']),
      dueDate: json['dueDate'] != null ? DateTime.parse(json['dueDate']) : null,
      priority: Priority.values.firstWhere(
        (e) => e.toString() == json['priority'],
        orElse: () => Priority.medium,
      ),
      category: Category.values.firstWhere(
        (e) => e.toString() == json['category'],
        orElse: () => Category.personal,
      ),
    );
  }
}

class TodoScreen extends StatefulWidget {
  const TodoScreen({super.key});

  @override
  State<TodoScreen> createState() => _TodoScreenState();
}

class _TodoScreenState extends State<TodoScreen> {
  List<Todo> todos = [];
  List<Todo> filteredTodos = [];
  Category? selectedCategory;
  Priority? selectedPriority;
  bool showCompleted = true;
  bool showCreatedTime = true;

  final TextEditingController titleController = TextEditingController();
  final TextEditingController descriptionController = TextEditingController();
  DateTime? selectedDueDate;
  Priority selectedPriorityForAdd = Priority.medium;
  Category selectedCategoryForAdd = Category.personal;

  @override
  void initState() {
    super.initState();
    loadTodos();
  }

  @override
  void dispose() {
    titleController.dispose();
    descriptionController.dispose();
    super.dispose();
  }

  Future<void> saveTodos() async {
    final prefs = await SharedPreferences.getInstance();
    final todosJson = jsonEncode(todos.map((t) => t.toJson()).toList());
    await prefs.setString('todos', todosJson);
  }

  Future<void> loadTodos() async {
    final prefs = await SharedPreferences.getInstance();
    final todosJson = prefs.getString('todos');
    if (todosJson != null) {
      try {
        final decoded = jsonDecode(todosJson) as List;
        setState(() {
          todos = decoded.map((item) => Todo.fromJson(item)).toList();
          applyFilters();
        });
      } catch (e) {
        // ignore: avoid_print
        print('Error loading todos: $e');
      }
    } else {
      // First run: seed with sample todos if not initialized
      final initialized = prefs.getBool('initialized') ?? false;
      if (!initialized) {
        final sample = [
          Todo(
            id: DateTime.now().toString(),
            title: 'Welcome to Classico',
            description: 'This is a sample todo to get you started.',
            createdAt: DateTime.now(),
            priority: Priority.medium,
            category: Category.personal,
          ),
          Todo(
            id: DateTime.now().add(const Duration(seconds: 1)).toString(),
            title: 'Add tasks',
            description: 'Use the + button to add your own tasks.',
            createdAt: DateTime.now(),
            priority: Priority.low,
            category: Category.work,
          ),
          Todo(
            id: DateTime.now().add(const Duration(seconds: 2)).toString(),
            title: 'Export / Import',
            description: 'Try exporting your todos to the clipboard.',
            createdAt: DateTime.now(),
            priority: Priority.low,
            category: Category.other,
          ),
        ];
        setState(() {
          todos = sample;
          applyFilters();
        });
        await prefs.setString('todos', jsonEncode(todos.map((t) => t.toJson()).toList()));
        await prefs.setBool('initialized', true);
      }
    }
  }

  Future<void> exportTodos() async {
    final jsonStr = jsonEncode(todos.map((t) => t.toJson()).toList());
    await Clipboard.setData(ClipboardData(text: jsonStr));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Todos copied to clipboard')),
      );
    }
  }

  Future<void> importTodosFromClipboard() async {
    final data = await Clipboard.getData('text/plain');
    final text = data?.text;
    if (text == null || text.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Clipboard is empty')), 
        );
      }
      return;
    }
    try {
      final decoded = jsonDecode(text) as List;
      final imported = decoded.map((item) => Todo.fromJson(item)).toList();
      setState(() {
        todos.addAll(imported);
        applyFilters();
      });
      await saveTodos();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Imported todos from clipboard')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to import: invalid JSON')),
        );
      }
    }
  }

  Future<void> copyAppLink() async {
    await Clipboard.setData(ClipboardData(text: appShareLink));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('App link copied to clipboard')),
      );
    }
  }

  void showSettingsDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Settings'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SwitchListTile(
              title: const Text('Show completed tasks'),
              value: showCompleted,
              onChanged: (value) {
                Navigator.of(context).pop();
                setState(() {
                  showCompleted = value;
                  applyFilters();
                });
              },
            ),
            SwitchListTile(
              title: const Text('Show note creation time'),
              value: showCreatedTime,
              onChanged: (value) {
                Navigator.of(context).pop();
                setState(() {
                  showCreatedTime = value;
                });
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('Version'),
              subtitle: const Text('1.1.0+1'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void exitApp() {
    if (kIsWeb) {
      return;
    }
    SystemNavigator.pop();
  }

  void applyFilters() {
    setState(() {
      filteredTodos = todos.where((todo) {
        bool categoryMatch =
            selectedCategory == null || todo.category == selectedCategory;
        bool priorityMatch =
            selectedPriority == null || todo.priority == selectedPriority;
        bool completedMatch = showCompleted || !todo.isCompleted;

        return categoryMatch && priorityMatch && completedMatch;
      }).toList();

      filteredTodos.sort((a, b) {
        if (a.isCompleted != b.isCompleted) {
          return a.isCompleted ? 1 : -1;
        }
        if (a.priority.index != b.priority.index) {
          return b.priority.index.compareTo(a.priority.index);
        }
        return b.createdAt.compareTo(a.createdAt);
      });
    });
  }

  void addTodo(String title, String description) {
    if (title.isEmpty) return;

    final newTodo = Todo(
      id: DateTime.now().toString(),
      title: title,
      description: description,
      createdAt: DateTime.now(),
      dueDate: selectedDueDate,
      priority: selectedPriorityForAdd,
      category: selectedCategoryForAdd,
    );

    setState(() {
      todos.add(newTodo);
      applyFilters();
    });

    saveTodos();
    titleController.clear();
    descriptionController.clear();
    selectedDueDate = null;
    selectedPriorityForAdd = Priority.medium;
    selectedCategoryForAdd = Category.personal;
    Navigator.of(context).pop();
  }

  void deleteTodo(String id) {
    setState(() {
      todos.removeWhere((todo) => todo.id == id);
      applyFilters();
    });
    saveTodos();
  }

  void toggleTodo(String id) {
    setState(() {
      final todo = todos.firstWhere((todo) => todo.id == id);
      todo.isCompleted = !todo.isCompleted;
      applyFilters();
    });
    saveTodos();
  }

  void showAddTodoDialog() {
    selectedDueDate = null;
    selectedPriorityForAdd = Priority.medium;
    selectedCategoryForAdd = Category.personal;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add New Todo'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.task),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.description),
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 16),
              StatefulBuilder(
                builder: (context, setDialogState) => Column(
                  children: [
                    DropdownButtonFormField<Priority>(
                      initialValue: selectedPriorityForAdd,
                      decoration: const InputDecoration(
                        labelText: 'Priority',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.flag),
                      ),
                      items: Priority.values.map((priority) {
                        return DropdownMenuItem(
                          value: priority,
                          child: Text(priority.name.toUpperCase()),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() {
                            selectedPriorityForAdd = value;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<Category>(
                      initialValue: selectedCategoryForAdd,
                      decoration: const InputDecoration(
                        labelText: 'Category',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.category),
                      ),
                      items: Category.values.map((category) {
                        return DropdownMenuItem(
                          value: category,
                          child: Text(category.name.toUpperCase()),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() {
                            selectedCategoryForAdd = value;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: () async {
                        final pickedDate = await showDatePicker(
                          context: context,
                          initialDate: DateTime.now(),
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(
                            const Duration(days: 365),
                          ),
                        );
                        if (pickedDate != null) {
                          setDialogState(() {
                            selectedDueDate = pickedDate;
                          });
                        }
                      },
                      icon: const Icon(Icons.calendar_today),
                      label: Text(
                        selectedDueDate == null
                            ? 'Select Due Date'
                            : 'Due: ${DateFormat('MMM dd, yyyy').format(selectedDueDate!)}',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () =>
                addTodo(titleController.text, descriptionController.text),
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  Color getPriorityColor(Priority priority) {
    switch (priority) {
      case Priority.low:
        return Colors.green;
      case Priority.medium:
        return Colors.orange;
      case Priority.high:
        return Colors.red;
      case Priority.urgent:
        return Colors.deepOrange;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const Padding(
          padding: EdgeInsets.only(left: 12.0),
          child: Icon(
            Icons.task_alt,
            size: 28,
          ),
        ),
        title: const Text('My Todos'),
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Copy app link',
            icon: const Icon(Icons.link),
            onPressed: copyAppLink,
          ),
          PopupMenuButton<bool>(
            tooltip: 'Filter todos',
            itemBuilder: (context) => [
              PopupMenuItem(
                value: true,
                child: Row(
                  children: [
                    if (showCompleted) const Icon(Icons.check),
                    const SizedBox(width: 8),
                    const Text('Show All'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: false,
                child: Row(
                  children: [
                    if (!showCompleted) const Icon(Icons.check),
                    const SizedBox(width: 8),
                    const Text('Active Only'),
                  ],
                ),
              ),
            ],
            onSelected: (value) {
              setState(() {
                showCompleted = value;
                applyFilters();
              });
            },
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'settings', child: Text('Settings')),
              const PopupMenuItem(value: 'exit', child: Text('Exit App')),
            ],
            onSelected: (value) {
              if (value == 'settings') {
                showSettingsDialog();
              } else if (value == 'exit') {
                exitApp();
              }
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Image.asset(
                  'assets/images/app_icon.png',
                  width: 44,
                  height: 44,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Classico Todo',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Desktop-ready tasks, notes, and reminders.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                FilterChip(
                  label: const Text('All'),
                  selected: selectedCategory == null,
                  onSelected: (_) {
                    setState(() {
                      selectedCategory = null;
                      applyFilters();
                    });
                  },
                ),
                const SizedBox(width: 8),
                ...Category.values.map((cat) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: FilterChip(
                      label: Text(cat.name),
                      selected: selectedCategory == cat,
                      onSelected: (_) {
                        setState(() {
                          selectedCategory = selectedCategory == cat
                              ? null
                              : cat;
                          applyFilters();
                        });
                      },
                    ),
                  );
                }),
              ],
            ),
          ),
          Expanded(
            child: filteredTodos.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.check_circle_outline,
                          size: 80,
                          color: Colors.grey[400],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No todos yet!',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Add one to get started',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 16),
                        Image.asset(
                          'assets/images/illustration.png',
                          height: 150,
                          fit: BoxFit.contain,
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 8,
                          children: [
                            ElevatedButton.icon(
                              onPressed: showAddTodoDialog,
                              icon: const Icon(Icons.add),
                              label: const Text('Add Todo'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () async {
                                // add sample todos again
                                final prefs = await SharedPreferences.getInstance();
                                await prefs.setBool('initialized', false);
                                await loadTodos();
                              },
                              icon: const Icon(Icons.auto_fix_high),
                              label: const Text('Add Sample Todos'),
                            ),
                            OutlinedButton.icon(
                              onPressed: importTodosFromClipboard,
                              icon: const Icon(Icons.input),
                              label: const Text('Import Todos'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    itemCount: filteredTodos.length,
                    padding: const EdgeInsets.all(16),
                    itemBuilder: (context, index) {
                      final todo = filteredTodos[index];
                      return TodoCard(
                        todo: todo,
                        onToggle: () => toggleTodo(todo.id),
                        onDelete: () => deleteTodo(todo.id),
                        getPriorityColor: getPriorityColor,
                        showCreatedTime: showCreatedTime,
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => showModalBottomSheet(
          context: context,
          builder: (context) => SafeArea(
            child: Wrap(
              children: [
                ListTile(
                  leading: const Icon(Icons.add),
                  title: const Text('Add Todo'),
                  onTap: () {
                    Navigator.of(context).pop();
                    showAddTodoDialog();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.copy),
                  title: const Text('Export Todos (clipboard)'),
                  onTap: () {
                    Navigator.of(context).pop();
                    exportTodos();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.input),
                  title: const Text('Import Todos (clipboard)'),
                  onTap: () {
                    Navigator.of(context).pop();
                    importTodosFromClipboard();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.link),
                  title: const Text('Copy App Link'),
                  onTap: () {
                    Navigator.of(context).pop();
                    copyAppLink();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.auto_fix_high),
                  title: const Text('Add Sample Todos'),
                  onTap: () async {
                    Navigator.of(context).pop();
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setBool('initialized', false);
                    await loadTodos();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.settings),
                  title: const Text('Settings'),
                  onTap: () {
                    Navigator.of(context).pop();
                    showSettingsDialog();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.exit_to_app),
                  title: const Text('Exit App'),
                  onTap: () {
                    Navigator.of(context).pop();
                    exitApp();
                  },
                ),
              ],
            ),
          ),
        ),
        tooltip: 'Menu',
        child: const Icon(Icons.menu),
      ),
    );
  }
}

class TodoCard extends StatelessWidget {
  final Todo todo;
  final VoidCallback onToggle;
  final VoidCallback onDelete;
  final Color Function(Priority) getPriorityColor;
  final bool showCreatedTime;

  const TodoCard({
    super.key,
    required this.todo,
    required this.onToggle,
    required this.onDelete,
    required this.getPriorityColor,
    required this.showCreatedTime,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      child: ListTile(
        leading: Checkbox(
          value: todo.isCompleted,
          onChanged: (_) => onToggle(),
        ),
        title: Text(
          todo.title,
          style: TextStyle(
            decoration: todo.isCompleted
                ? TextDecoration.lineThrough
                : TextDecoration.none,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              todo.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: Colors.grey[700]),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: getPriorityColor(todo.priority).withAlpha(51),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    todo.priority.name.toUpperCase(),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: getPriorityColor(todo.priority),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.blue.withAlpha(51),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    todo.category.name,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.blue,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (todo.dueDate != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.orange.withAlpha(51),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.calendar_today,
                          size: 12,
                          color: Colors.orange,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          DateFormat('MMM dd').format(todo.dueDate!),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.orange,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            if (showCreatedTime) ...[
              const SizedBox(height: 10),
              Text(
                'Created: ${DateFormat('MMM dd, yyyy HH:mm').format(todo.createdAt)}',
                style: TextStyle(color: Colors.grey[600], fontSize: 12),
              ),
            ],
          ],
        ),
        trailing: IconButton(
          icon: const Icon(Icons.delete, color: Colors.red),
          onPressed: onDelete,
        ),
      ),
    );
  }
}
