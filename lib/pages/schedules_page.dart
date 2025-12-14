import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:intl/intl.dart';
import '../services/api_service.dart';

class SchedulesPage extends StatefulWidget {
  final String? userRole;

  const SchedulesPage({super.key, this.userRole});

  @override
  State<SchedulesPage> createState() => _SchedulesPageState();
}

class _SchedulesPageState extends State<SchedulesPage> {
  List _schedules = [];
  bool _isLoading = false;
  bool _showCalendar = false;
  CalendarFormat _calendarFormat = CalendarFormat.month;
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;
  Set<int> _expandedSchedules = {};
  String _formatTimeTo24h(TimeOfDay time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    _selectedDay = _focusedDay;
    print('🚀 SchedulesPage initialisé');
    _loadSchedules();
  }

  Future<void> _loadSchedules() async {
    print('\n📥 === CHARGEMENT SCHEDULES ===');
    setState(() => _isLoading = true);
    final result = await ApiService.getSchedules();
    print('📬 Résultat: $result');
    setState(() => _isLoading = false);

    if (result['success']) {
      setState(() {
        _schedules = result['schedules'];
      });
      print('✅ ${_schedules.length} schedules chargés');
    } else {
      print('❌ Erreur chargement: ${result['message']}');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result['message']), backgroundColor: Colors.red),
        );
      }
    }
  }

  List _getEventsForDay(DateTime day) {
    return _schedules.where((schedule) {
      final dateDebut = DateTime.parse(schedule['date_debut']);
      final dateFin = DateTime.parse(schedule['date_fin']);
      return day.isAfter(dateDebut.subtract(const Duration(days: 1))) &&
          day.isBefore(dateFin.add(const Duration(days: 1)));
    }).toList();
  }

  bool _canManageSchedules() {
    return widget.userRole == 'secretaire' || widget.userRole == 'admin';
  }

  void _toggleCalendar() {
    setState(() {
      _showCalendar = !_showCalendar;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: Stack(
        children: [
          // Liste des schedules
          RefreshIndicator(
            onRefresh: _loadSchedules,
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _schedules.isEmpty
                ? _buildEmptyState()
                : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _schedules.length,
              itemBuilder: (context, index) {
                return _buildScheduleCard(_schedules[index]);
              },
            ),
          ),

          // Calendrier overlay
          if (_showCalendar)
            Positioned.fill(
              child: GestureDetector(
                onTap: _toggleCalendar,
                child: Container(
                  color: Colors.black54,
                  child: Center(
                    child: GestureDetector(
                      onTap: () {},
                      child: Container(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.9,
                          maxHeight: MediaQuery.of(context).size.height * 0.7,
                        ),
                        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.3),
                              blurRadius: 20,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              decoration: BoxDecoration(
                                color: Colors.cyan.shade600,
                                borderRadius: const BorderRadius.only(
                                  topLeft: Radius.circular(20),
                                  topRight: Radius.circular(20),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.calendar_today, color: Colors.white, size: 22),
                                  const SizedBox(width: 12),
                                  const Text(
                                    'Calendrier',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const Spacer(),
                                  IconButton(
                                    onPressed: _toggleCalendar,
                                    icon: const Icon(Icons.close, color: Colors.white, size: 24),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                  ),
                                ],
                              ),
                            ),
                            Flexible(
                              child: SingleChildScrollView(
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: TableCalendar(
                                    firstDay: DateTime.utc(2020, 1, 1),
                                    lastDay: DateTime.utc(2030, 12, 31),
                                    focusedDay: _focusedDay,
                                    calendarFormat: _calendarFormat,
                                    selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
                                    onDaySelected: (selectedDay, focusedDay) {
                                      setState(() {
                                        _selectedDay = selectedDay;
                                        _focusedDay = focusedDay;
                                      });
                                    },
                                    onFormatChanged: (format) {
                                      setState(() {
                                        _calendarFormat = format;
                                      });
                                    },
                                    eventLoader: _getEventsForDay,
                                    daysOfWeekHeight: 40,
                                    rowHeight: 48,
                                    calendarStyle: CalendarStyle(
                                      todayDecoration: BoxDecoration(
                                        color: Colors.cyan.shade300,
                                        shape: BoxShape.circle,
                                      ),
                                      selectedDecoration: BoxDecoration(
                                        color: Colors.cyan.shade600,
                                        shape: BoxShape.circle,
                                      ),
                                      markerDecoration: const BoxDecoration(
                                        color: Colors.orange,
                                        shape: BoxShape.circle,
                                      ),
                                      cellMargin: const EdgeInsets.all(4),
                                      defaultTextStyle: const TextStyle(fontSize: 14),
                                      weekendTextStyle: const TextStyle(fontSize: 14),
                                    ),
                                    headerStyle: const HeaderStyle(
                                      formatButtonVisible: true,
                                      titleCentered: true,
                                      formatButtonTextStyle: TextStyle(fontSize: 13),
                                      titleTextStyle: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(left: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FloatingActionButton(
              heroTag: 'calendar',
              onPressed: _toggleCalendar,
              backgroundColor: Colors.cyan.shade600,
              elevation: 6,
              child: Icon(
                _showCalendar ? Icons.close : Icons.calendar_today,
                color: Colors.white,
                size: 26,
              ),
            ),
            const SizedBox(width: 12),
            if (_canManageSchedules())
              FloatingActionButton(
                heroTag: 'add',
                onPressed: () => _showAddScheduleDialog(),
                backgroundColor: Colors.greenAccent,
                elevation: 6,
                child: const Icon(
                  Icons.add,
                  color: Colors.white,
                  size: 28,
                ),
              ),
          ],
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.event_busy,
            size: 80,
            color: Colors.grey.shade300,
          ),
          const SizedBox(height: 16),
          Text(
            'Aucun horaire',
            style: TextStyle(
              fontSize: 18,
              color: Colors.grey.shade500,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          if (_canManageSchedules())
            Text(
              'Appuyez sur + pour créer',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade400,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildScheduleCard(dynamic schedule) {
    final isExpanded = _expandedSchedules.contains(schedule['id']);
    final dateDebut = DateTime.parse(schedule['date_debut']);
    final dateFormatted = DateFormat('dd/MM/yyyy').format(dateDebut);
    final heureDebut = schedule['heure_debut'];
    final heureFin = schedule['heure_fin'];

    return GestureDetector(
      onTap: () {
        setState(() {
          if (isExpanded) {
            _expandedSchedules.remove(schedule['id']);
          } else {
            _expandedSchedules.add(schedule['id']);
          }
        });
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.cyan.shade50,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        children: [
                          Text(
                            dateFormatted,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.cyan.shade700,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$heureDebut - $heureFin',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.cyan.shade900,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            schedule['titre'],
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Par ${schedule['createur']}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_canManageSchedules())
                      PopupMenuButton(
                        icon: Icon(Icons.more_vert, color: Colors.grey.shade600),
                        itemBuilder: (context) => [
                          const PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              children: [
                                Icon(Icons.edit, size: 20),
                                SizedBox(width: 8),
                                Text('Modifier'),
                              ],
                            ),
                          ),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(Icons.delete, color: Colors.red, size: 20),
                                SizedBox(width: 8),
                                Text('Supprimer', style: TextStyle(color: Colors.red)),
                              ],
                            ),
                          ),
                        ],
                        onSelected: (value) {
                          if (value == 'edit') {
                            _showAddScheduleDialog(schedule: schedule);
                          } else if (value == 'delete') {
                            _deleteSchedule(schedule['id']);
                          }
                        },
                      ),
                  ],
                ),
              ),
              if (schedule['description'] != null && schedule['description'].isNotEmpty)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  padding: EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: isExpanded ? 12 : 0,
                  ),
                  height: isExpanded ? null : 0,
                  child: isExpanded
                      ? Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.description, size: 16, color: Colors.grey.shade600),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            schedule['description'],
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade700,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                      : const SizedBox.shrink(),
                ),
              Container(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isExpanded ? Icons.expand_less : Icons.expand_more,
                            size: 16,
                            color: Colors.grey.shade600,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isExpanded ? 'Réduire' : 'Détails',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    if (schedule['lieu'] != null && schedule['lieu'].isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.location_on,
                              size: 16,
                              color: Colors.orange.shade700,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              schedule['lieu'],
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.orange.shade900,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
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
  }

  // ============================================
  // ✅ FORMULAIRE AMÉLIORÉ (SANS VALEURS PAR DÉFAUT)
  // ============================================
  void _showAddScheduleDialog({dynamic schedule}) {
    final isEdit = schedule != null;
    final titreController = TextEditingController(text: schedule?['titre']);
    final descriptionController = TextEditingController(text: schedule?['description']);
    final lieuController = TextEditingController(text: schedule?['lieu']);

    // ✅ SUPPRESSION DES VALEURS PAR DÉFAUT
    DateTime? dateDebut = isEdit ? DateTime.parse(schedule['date_debut']) : null;
    DateTime? dateFin = isEdit ? DateTime.parse(schedule['date_fin']) : null;
    TimeOfDay? heureDebut = isEdit ? _parseTime(schedule['heure_debut']) : null;
    TimeOfDay? heureFin = isEdit ? _parseTime(schedule['heure_fin']) : null;

    String? errorMessage; // Pour afficher les erreurs de validation

    showDialog(
      context: context,
      builder: (BuildContext dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          // ✅ VALIDATION CLIENT AVANT SOUMISSION
          String? _validateForm() {
            if (titreController.text.trim().isEmpty) {
              return '❌ Le titre est requis';
            }
            if (dateDebut == null) {
              return '❌ La date de début est requise';
            }
            if (dateFin == null) {
              return '❌ La date de fin est requise';
            }
            if (heureDebut == null) {
              return '❌ L\'heure de début est requise';
            }
            if (heureFin == null) {
              return '❌ L\'heure de fin est requise';
            }

            // Vérifier date début dans le passé
            final now = DateTime.now();
            final today = DateTime(now.year, now.month, now.day);
            final dateDebutOnly = DateTime(dateDebut!.year, dateDebut!.month, dateDebut!.day);

            if (dateDebutOnly.isBefore(today)) {
              return '❌ Impossible de créer un horaire dans le passé';
            }

            // Si aujourd'hui, vérifier l'heure
            if (dateDebutOnly.isAtSameMomentAs(today)) {
              final dateTimeDebut = DateTime(
                dateDebut!.year,
                dateDebut!.month,
                dateDebut!.day,
                heureDebut!.hour,
                heureDebut!.minute,
              );
              if (dateTimeDebut.isBefore(now) || dateTimeDebut.isAtSameMomentAs(now)) {
                return '❌ Impossible de créer un horaire pour une heure passée';
              }
            }

            // Vérifier date fin >= date début
            if (dateFin!.isBefore(dateDebut!)) {
              return '❌ La date de fin doit être après ou égale à la date de début';
            }

            // Si même jour, vérifier heure fin > heure début
            final dateDebutDay = DateTime(dateDebut!.year, dateDebut!.month, dateDebut!.day);
            final dateFinDay = DateTime(dateFin!.year, dateFin!.month, dateFin!.day);

            if (dateDebutDay.isAtSameMomentAs(dateFinDay)) {
              final minutesDebut = heureDebut!.hour * 60 + heureDebut!.minute;
              final minutesFin = heureFin!.hour * 60 + heureFin!.minute;

              if (minutesFin <= minutesDebut) {
                return '❌ L\'heure de fin doit être après l\'heure de début';
              }

              // Vérifier durée minimale (15 minutes)
              if (minutesFin - minutesDebut < 15) {
                return '❌ La durée minimale est de 15 minutes';
              }
            }

            return null; // ✅ Tout est OK
          }

          bool canSubmit = _validateForm() == null;

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Row(
              children: [
                Icon(
                  isEdit ? Icons.edit : Icons.add_circle,
                  color: Colors.cyan.shade600,
                ),
                const SizedBox(width: 12),
                Text(isEdit ? 'Modifier l\'horaire' : 'Nouvel horaire'),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ✅ AFFICHAGE DES ERREURS
                  if (errorMessage != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.error_outline, color: Colors.red.shade700, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              errorMessage!,
                              style: TextStyle(
                                color: Colors.red.shade700,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Titre
                  TextField(
                    controller: titreController,
                    decoration: InputDecoration(
                      labelText: 'Titre *',
                      prefixIcon: const Icon(Icons.title),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      errorText: titreController.text.isEmpty ? 'Requis' : null,
                    ),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                  const SizedBox(height: 16),

                  // Date et Heure de début
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: dateDebut ?? DateTime.now(),
                              firstDate: DateTime.now(),
                              lastDate: DateTime(2030),
                            );
                            if (picked != null) {
                              setDialogState(() {
                                dateDebut = picked;
                                // Si date fin < date début, ajuster
                                if (dateFin != null && dateFin!.isBefore(picked)) {
                                  dateFin = picked;
                                }
                              });
                            }
                          },
                          icon: const Icon(Icons.calendar_today, size: 18),
                          label: Text(
                            dateDebut != null
                                ? DateFormat('dd/MM/yyyy').format(dateDebut!)
                                : 'Date début *',
                            style: TextStyle(
                              fontSize: 13,
                              color: dateDebut == null ? Colors.red : null,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            side: BorderSide(
                              color: dateDebut == null ? Colors.red : Colors.grey,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showTimePicker(
                              context: context,
                              initialTime: heureDebut ?? TimeOfDay.now(),
                            );
                            if (picked != null) {
                              setDialogState(() => heureDebut = picked);
                            }
                          },
                          icon: const Icon(Icons.access_time, size: 18),
                          label: Text(
                            heureDebut != null
                                ? _formatTimeTo24h(heureDebut!)  // ✅ Toujours 24h
                                : 'Heure *',
                            style: TextStyle(
                              fontSize: 13,
                              color: heureDebut == null ? Colors.red : null,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            side: BorderSide(
                              color: heureDebut == null ? Colors.red : Colors.grey,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Date et Heure de fin
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: dateFin ?? dateDebut ?? DateTime.now(),
                              firstDate: dateDebut ?? DateTime.now(),
                              lastDate: DateTime(2030),
                            );
                            if (picked != null) {
                              setDialogState(() => dateFin = picked);
                            }
                          },
                          icon: const Icon(Icons.calendar_today, size: 18),
                          label: Text(
                            dateFin != null
                                ? DateFormat('dd/MM/yyyy').format(dateFin!)
                                : 'Date fin *',
                            style: TextStyle(
                              fontSize: 13,
                              color: dateFin == null ? Colors.red : null,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            side: BorderSide(
                              color: dateFin == null ? Colors.red : Colors.grey,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showTimePicker(
                              context: context,
                              initialTime: heureFin ?? TimeOfDay.now(),
                            );
                            if (picked != null) {
                              setDialogState(() => heureFin = picked);
                            }
                          },
                          icon: const Icon(Icons.access_time, size: 18),
                          label: Text(
                            heureFin != null ? _formatTimeTo24h(heureFin!)  // ✅ Ici aussi
                            : 'Heure *',
                            style: TextStyle(
                              fontSize: 13,
                              color: heureFin == null ? Colors.red : null,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            side: BorderSide(
                              color: heureFin == null ? Colors.red : Colors.grey,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Lieu
                  TextField(
                    controller: lieuController,
                    decoration: InputDecoration(
                      labelText: 'Lieu',
                      prefixIcon: const Icon(Icons.location_on),
                      hintText: 'Ex: Salle 009',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Description
                  TextField(
                    controller: descriptionController,
                    decoration: InputDecoration(
                      labelText: 'Description',
                      prefixIcon: const Icon(Icons.description),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    maxLines: 3,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Annuler'),
              ),
              ElevatedButton(
                onPressed: canSubmit
                    ? () async {
                  final validationError = _validateForm();
                  if (validationError != null) {
                    setDialogState(() => errorMessage = validationError);
                    return;
                  }

                  Navigator.pop(dialogContext);

                  final data = {
                    'titre': titreController.text.trim(),
                    'description': descriptionController.text.trim(),
                    'lieu': lieuController.text.trim(),
                    'date_debut': dateDebut!.toIso8601String().split('T')[0],
                    'date_fin': dateFin!.toIso8601String().split('T')[0],
                    'heure_debut':
                    '${heureDebut!.hour.toString().padLeft(2, '0')}:${heureDebut!.minute.toString().padLeft(2, '0')}',
                    'heure_fin':
                    '${heureFin!.hour.toString().padLeft(2, '0')}:${heureFin!.minute.toString().padLeft(2, '0')}',
                  };

                  final result = isEdit
                      ? await ApiService.updateSchedule(schedule['id'], data)
                      : await ApiService.createSchedule(
                    titre: data['titre']!,
                    description: data['description'],
                    dateDebut: dateDebut!,
                    dateFin: dateFin!,
                    heureDebut: data['heure_debut']!,
                    heureFin: data['heure_fin']!,
                    lieu: data['lieu'],
                  );

                  if (mounted) {
                    if (result['success']) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(isEdit ? 'Horaire modifié ✅' : 'Horaire créé ✅'),
                          backgroundColor: Colors.green,
                        ),
                      );
                      _loadSchedules();
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(result['message'] ?? 'Erreur inconnue'),
                          backgroundColor: Colors.red,
                          duration: const Duration(seconds: 4),
                        ),
                      );
                    }
                  }
                }
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: canSubmit ? Colors.cyan.shade600 : Colors.grey,
                ),
                child: Text(isEdit ? 'Modifier' : 'Créer'),
              ),
            ],
          );
        },
      ),
    );
  }

  TimeOfDay _parseTime(String time) {
    final parts = time.split(':');
    return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
  }

  Future<void> _deleteSchedule(int scheduleId) async {
    final confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.warning, color: Colors.red),
            SizedBox(width: 12),
            Text('Confirmation'),
          ],
        ),
        content: const Text('Voulez-vous vraiment supprimer cet horaire ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final result = await ApiService.deleteSchedule(scheduleId);

      if (mounted) {
        if (result['success']) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Horaire supprimé ✅'),
              backgroundColor: Colors.green,
            ),
          );
          _loadSchedules();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(result['message'] ?? 'Erreur'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }
}
