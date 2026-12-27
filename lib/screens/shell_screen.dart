import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/agenda_store.dart';
import '../data/widget_bridge.dart';
import '../models/agenda_models.dart';
import '../screens/calendar_screen.dart';
import '../screens/journal_screen.dart';
import '../screens/today_screen.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/calendar_sync_sheet.dart';
import '../widgets/event_editor_sheet.dart';
import '../widgets/note_editor_sheet.dart';
import '../widgets/persona_motifs.dart';
import '../widgets/quick_add_sheet.dart';
import '../widgets/task_editor_sheet.dart';

class ShellScreen extends StatefulWidget {
  const ShellScreen({super.key, required this.store});

  final AgendaStore store;

  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  int _tabIndex = 0;
  DateTime _selectedDate = dateOnly(DateTime.now());
  late final PageController _pageController;
  late PersonaThemePreset _targetPreset;
  late PhantomThiefMask _phantomMask;
  late final AnimationController _enterController;
  late final AnimationController _exitController;
  bool _wipeVisible = false;
  bool _isTransitioning = false;
  bool _precached = false;
  bool _quickAddOpen = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _tabIndex);
    _targetPreset = widget.store.themePreset;
    _phantomMask = randomPhantomMask();
    _enterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 290),
    );
    _exitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );

    WidgetsBinding.instance.addObserver(this);
    widget.store.quickAddBridge.setListener(_handleQuickAddRequest);
    widget.store.widgetBridge.setListener(_handleWidgetAction);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkPendingQuickAdd();
      _checkPendingWidgetAction();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Reload SQLite so tasks checked off on Home Screen widgets sync immediately.
      widget.store.reload();
    }
  }

  Future<void> _checkPendingWidgetAction() async {
    final action = await widget.store.widgetBridge.consumePendingAction();
    if (action != null && mounted) {
      _handleWidgetAction(action);
    }
  }

  void _handleWidgetAction(WidgetLaunchAction action) {
    if (!mounted) return;
    DateTime targetDate = _selectedDate;
    if (action.openDateKey != null && action.openDateKey!.isNotEmpty) {
      targetDate = dateOnly(parseDateKey(action.openDateKey!));
      setState(() => _selectedDate = targetDate);
      if (_tabIndex != 0) {
        _selectTab(0);
      }
    }
    if (action.quickAddType == 'event') {
      _openEventEditor(initialDate: targetDate);
    } else if (action.quickAddType == 'task') {
      _openTaskEditor(initialDate: targetDate);
    }
  }

  Future<void> _checkPendingQuickAdd() async {
    final shouldOpen =
        await widget.store.quickAddBridge.consumePendingQuickAdd();
    if (shouldOpen && mounted) {
      _handleQuickAddRequest();
    }
  }

  Future<void> _handleQuickAddRequest() async {
    if (!mounted || _quickAddOpen || widget.store.isLoading) return;
    _quickAddOpen = true;
    try {
      final choice = await QuickAddSheet.show(
        context,
        selectedDate: _selectedDate,
      );
      if (!mounted || choice == null) return;
      switch (choice) {
        case QuickAddChoice.event:
          _openEventEditor(initialDate: _selectedDate);
        case QuickAddChoice.task:
          _openTaskEditor(initialDate: _selectedDate);
        case QuickAddChoice.note:
          _openNoteEditor(initialDate: _selectedDate);
      }
    } finally {
      _quickAddOpen = false;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precached) {
      _precached = true;
      precacheImage(const AssetImage('assets/images/p3r_emblem.png'), context);
      precacheImage(const AssetImage('assets/images/p5r_emblem.png'), context);
      precacheImage(
        const AssetImage('assets/images/phantom_thieves_logo.png'),
        context,
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.store.quickAddBridge.clearListener();
    widget.store.widgetBridge.clearListener();
    _pageController.dispose();
    _enterController.dispose();
    _exitController.dispose();
    super.dispose();
  }

  Future<void> _triggerThemeToggle() async {
    if (_isTransitioning) return;
    final next = widget.store.themePreset == PersonaThemePreset.tatsumi
        ? PersonaThemePreset.shibuya
        : PersonaThemePreset.tatsumi;

    if (MediaQuery.disableAnimationsOf(context)) {
      if (next == PersonaThemePreset.shibuya) {
        setState(() {
          _phantomMask = randomPhantomMask(exclude: _phantomMask);
        });
      }
      await widget.store.setThemePreset(next);
      return;
    }

    _isTransitioning = true;
    _enterController.value = 0;
    _exitController.value = 0;
    setState(() {
      _targetPreset = next;
      _wipeVisible = true;
    });

    try {
      await _enterController.forward(from: 0);
      if (!mounted) return;

      if (next == PersonaThemePreset.shibuya) {
        setState(() {
          _phantomMask = randomPhantomMask(exclude: _phantomMask);
        });
      }
      await widget.store.setThemePreset(next);
      await WidgetsBinding.instance.endOfFrame;
      await Future<void>.delayed(const Duration(milliseconds: 70));
      if (!mounted) return;

      await _exitController.forward(from: 0);
    } finally {
      if (mounted) {
        setState(() => _wipeVisible = false);
      }
      _isTransitioning = false;
    }
  }

  void _openSyncSheet() {
    CalendarSyncSheet.show(context, store: widget.store);
  }

  void _openEventEditor({AgendaEvent? event, DateTime? initialDate}) {
    EventEditorSheet.show(
      context,
      store: widget.store,
      event: event,
      initialDate: initialDate ?? _selectedDate,
    );
  }

  void _openTaskEditor({TaskItem? task, DateTime? initialDate}) {
    TaskEditorSheet.show(
      context,
      store: widget.store,
      task: task,
      initialDate: initialDate ?? _selectedDate,
    );
  }

  void _openNoteEditor({DailyNote? note, DateTime? initialDate}) {
    NoteEditorSheet.show(
      context,
      store: widget.store,
      note: note,
      initialDate: initialDate ?? _selectedDate,
    );
  }

  void _selectDate(DateTime date) {
    setState(() => _selectedDate = dateOnly(date));
  }

  void _selectTab(int index) {
    if (index == _tabIndex) return;
    HapticFeedback.selectionClick();
    setState(() => _tabIndex = index);
    if (MediaQuery.disableAnimationsOf(context)) {
      _pageController.jumpToPage(index);
    } else {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ReZyTokens.of(context);
    final isP5 = tokens.preset == PersonaThemePreset.shibuya;

    final fab = FloatingActionButton.extended(
      onPressed: _handleQuickAddRequest,
      backgroundColor: tokens.accent,
      foregroundColor: tokens.onAccent,
      elevation: 2,
      shape: isP5
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: tokens.ink.withOpacity(0.9), width: 1.5),
            )
          : BeveledRectangleBorder(
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(14),
                bottomRight: Radius.circular(14),
                topRight: Radius.circular(4),
                bottomLeft: Radius.circular(4),
              ),
              side: BorderSide(
                color: tokens.accentSecondary.withOpacity(0.75),
                width: 1.2,
              ),
            ),
      icon: isP5
          ? const PersonaStarIcon(
              size: 18,
              color: Colors.white,
              outlineColor: Color(0xFF19191E),
            )
          : const Icon(Icons.add_rounded),
      label: Text(
        'Tambah',
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: tokens.onAccent,
              fontWeight: FontWeight.w800,
            ),
      ),
    );

    return Stack(
      children: [
        Scaffold(
          body: StationeryCanvasBackground(
            phantomMask: _phantomMask,
            child: SafeArea(
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 580),
                  child: widget.store.isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : PageView(
                          controller: _pageController,
                          physics: const BouncingScrollPhysics(
                            parent: AlwaysScrollableScrollPhysics(),
                          ),
                          onPageChanged: (index) {
                            if (index != _tabIndex) {
                              HapticFeedback.selectionClick();
                              setState(() => _tabIndex = index);
                            }
                          },
                          children: [
                            TodayScreen(
                              key: const ValueKey('tab_today'),
                              store: widget.store,
                              selectedDate: _selectedDate,
                              onSelectDate: _selectDate,
                              onToggleTheme: _triggerThemeToggle,
                              onOpenSync: _openSyncSheet,
                              onOpenEventEditor: _openEventEditor,
                              onOpenTaskEditor: _openTaskEditor,
                              onOpenNoteEditor: _openNoteEditor,
                            ),
                            CalendarScreen(
                              key: const ValueKey('tab_calendar'),
                              store: widget.store,
                              selectedDate: _selectedDate,
                              onSelectDate: _selectDate,
                              onOpenSync: _openSyncSheet,
                              onOpenEventEditor: _openEventEditor,
                              onOpenTaskEditor: _openTaskEditor,
                              onOpenNoteEditor: _openNoteEditor,
                            ),
                            JournalScreen(
                              key: const ValueKey('tab_journal'),
                              store: widget.store,
                              onOpenTaskEditor: _openTaskEditor,
                              onOpenNoteEditor: _openNoteEditor,
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ),
          floatingActionButton: isP5
              ? Transform.rotate(angle: -0.025, child: fab)
              : fab,
          bottomNavigationBar: DecoratedBox(
            decoration: BoxDecoration(
              color: tokens.surface,
              border: Border(
                top: BorderSide(
                  color: isP5 ? tokens.ink.withOpacity(0.28) : tokens.border,
                  width: 1.2,
                ),
              ),
            ),
            child: SafeArea(
              top: false,
              child: NavigationBar(
                selectedIndex: _tabIndex,
                backgroundColor: Colors.transparent,
                elevation: 0,
                indicatorColor: tokens.accentSoft,
                indicatorShape: isP5
                    ? RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: BorderSide(
                          color: tokens.accent.withOpacity(0.55),
                          width: 1.1,
                        ),
                      )
                    : const BeveledRectangleBorder(
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(10),
                          bottomRight: Radius.circular(10),
                          topRight: Radius.circular(4),
                          bottomLeft: Radius.circular(4),
                        ),
                      ),
                labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                onDestinationSelected: _selectTab,
                destinations: [
                  NavigationDestination(
                    icon: Icon(Icons.today_outlined, color: tokens.inkMuted),
                    selectedIcon:
                        Icon(Icons.today_rounded, color: tokens.accent),
                    label: 'Hari Ini',
                  ),
                  NavigationDestination(
                    icon: Icon(
                      Icons.calendar_month_outlined,
                      color: tokens.inkMuted,
                    ),
                    selectedIcon: Icon(
                      Icons.calendar_month_rounded,
                      color: tokens.accent,
                    ),
                    label: 'Kalender',
                  ),
                  NavigationDestination(
                    icon:
                        Icon(Icons.menu_book_outlined, color: tokens.inkMuted),
                    selectedIcon:
                        Icon(Icons.menu_book_rounded, color: tokens.accent),
                    label: 'Catatan',
                  ),
                ],
              ),
            ),
          ),
        ),
        PersonaThemeSlashOverlay(
          visible: _wipeVisible,
          enterAnimation: _enterController,
          exitAnimation: _exitController,
          targetPreset: _targetPreset,
        ),
      ],
    );
  }
}
